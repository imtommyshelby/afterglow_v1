// Sound on a Mac. Computer sound and single apps come from Core Audio taps (macOS 14.2 and later), so no virtual cable is needed.
// Song titles come from mediaremote-adapter, and from Spotify or Music by AppleScript when that does not work.
#import <AppKit/AppKit.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreAudio/AudioHardwareTapping.h>
#import <CoreAudio/CATapDescription.h>
#import <CoreAudio/CoreAudio.h>
#import <IOKit/ps/IOPowerSources.h>
#import <IOKit/ps/IOPSKeys.h>
#include "core.h"
#include <algorithm>
#include <dlfcn.h>
#include <libproc.h>
#include <map>
#include <mutex>
#include <set>
#include <signal.h>

namespace sound {

template <typename T>
static T get(AudioObjectID object, AudioObjectPropertySelector what, T other, AudioObjectPropertyScope scope = kAudioObjectPropertyScopeGlobal) {
	AudioObjectPropertyAddress at = {what, scope, kAudioObjectPropertyElementMain};
	UInt32 size = sizeof(T);
	T value = other;
	return AudioObjectGetPropertyData(object, &at, 0, nullptr, &size, &value) == noErr ? value : other;
}

static std::string get_text(AudioObjectID object, AudioObjectPropertySelector what) {
	CFStringRef s = get<CFStringRef>(object, what, nullptr);
	if (!s) {
		return "";
	}
	NSString *text = (__bridge_transfer NSString *)s;
	return text.UTF8String ? text.UTF8String : "";
}

static std::vector<AudioObjectID> get_list(AudioObjectID object, AudioObjectPropertySelector what, AudioObjectPropertyScope scope = kAudioObjectPropertyScopeGlobal) {
	AudioObjectPropertyAddress at = {what, scope, kAudioObjectPropertyElementMain};
	UInt32 size = 0;
	std::vector<AudioObjectID> list;
	if (AudioObjectGetPropertyDataSize(object, &at, 0, nullptr, &size) == noErr && size) {
		list.resize(size / sizeof(AudioObjectID));
		if (AudioObjectGetPropertyData(object, &at, 0, nullptr, &size, list.data()) != noErr) {
			list.clear();
		}
		list.resize(size / sizeof(AudioObjectID));
	}
	return list;
}

static AudioObjectID own_process() {
	pid_t me = getpid();
	AudioObjectPropertyAddress at = {kAudioHardwarePropertyTranslatePIDToProcessObject, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain};
	AudioObjectID object = kAudioObjectUnknown;
	UInt32 size = sizeof(object);
	AudioObjectGetPropertyData(kAudioObjectSystemObject, &at, sizeof(me), &me, &size, &object);
	return object;
}

// A browser plays sound from a helper deep inside its folder. This finds the app that the user knows
static std::string app_folder(pid_t pid) {
	char path[PROC_PIDPATHINFO_MAXSIZE] = {0};
	if (proc_pidpath(pid, path, sizeof(path)) <= 0) {
		return "";
	}
	std::string text = path;
	size_t end = text.find(".app/");
	return end == std::string::npos ? "" : text.substr(0, end + 4);
}

struct App {
	std::string name;
	bool playing = false;
	std::vector<AudioObjectID> parts;
};

static std::map<std::string, App> apps() {
	std::map<std::string, App> all;
	if (@available(macOS 14.2, *)) {
		for (AudioObjectID p : get_list(kAudioObjectSystemObject, kAudioHardwarePropertyProcessObjectList)) {
			pid_t pid = get<pid_t>(p, kAudioProcessPropertyPID, -1);
			if (pid <= 0 || pid == getpid()) {
				continue;
			}
			std::string folder = app_folder(pid);
			if (folder.empty() || folder.find("/System/Library/") == 0) {
				continue;
			}
			App &a = all[folder];
			if (a.name.empty()) {
				size_t from = folder.rfind('/') + 1;
				a.name = folder.substr(from, folder.size() - from - 4);
			}
			a.playing = a.playing || get<UInt32>(p, kAudioProcessPropertyIsRunningOutput, 0);
			a.parts.push_back(p);
		}
	}
	return all;
}

static AudioObjectID default_device(bool input) {
	return get<AudioObjectID>(kAudioObjectSystemObject, input ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectUnknown);
}

static int channels(AudioObjectID device, bool input) {
	int count = 0;
	AudioObjectPropertyAddress at = {kAudioDevicePropertyStreamConfiguration, input ? kAudioObjectPropertyScopeInput : kAudioObjectPropertyScopeOutput, kAudioObjectPropertyElementMain};
	UInt32 size = 0;
	if (AudioObjectGetPropertyDataSize(device, &at, 0, nullptr, &size) == noErr && size) {
		std::vector<uint8_t> room(size);
		AudioBufferList *list = (AudioBufferList *)room.data();
		if (AudioObjectGetPropertyData(device, &at, 0, nullptr, &size, list) == noErr) {
			for (UInt32 i = 0; i < list->mNumberBuffers; i++) {
				count += list->mBuffers[i].mNumberChannels;
			}
		}
	}
	return count;
}

static AudioObjectID find_input(const std::string &name) {
	if (name.empty()) {
		return default_device(true);
	}
	for (AudioObjectID d : get_list(kAudioObjectSystemObject, kAudioHardwarePropertyDevices)) {
		if (get_text(d, kAudioDevicePropertyDeviceUID) == name && channels(d, true) > 0) {
			return d;
		}
	}
	return kAudioObjectUnknown;
}

static std::string rate_text(AudioObjectID device) {
	return std::to_string((int)get<Float64>(device, kAudioDevicePropertyNominalSampleRate, 0));
}

std::string system_signature(const Source &s) {
	if (s.kind == "input") {
		AudioObjectID d = find_input(s.name);
		return d == kAudioObjectUnknown ? "gone" : get_text(d, kAudioDevicePropertyDeviceUID) + " " + rate_text(d);
	}
	std::string text;
	AudioObjectID out = default_device(false);
	text = get_text(out, kAudioDevicePropertyDeviceUID) + " " + rate_text(out);
	if (s.kind == "app") {
		auto all = apps();
		auto a = all.find(s.name);
		if (a != all.end()) {
			std::vector<AudioObjectID> parts = a->second.parts;
			std::sort(parts.begin(), parts.end());
			for (AudioObjectID p : parts) {
				text += " " + std::to_string(p);
			}
		}
	}
	return text;
}

struct Tap {
	AudioObjectID tap = kAudioObjectUnknown;
	AudioObjectID device = kAudioObjectUnknown;
	bool own_device = false;
	AudioDeviceIOProcID io = nullptr;
};

static OSStatus arrived(AudioObjectID, const AudioTimeStamp *, const AudioBufferList *in, const AudioTimeStamp *, AudioBufferList *, const AudioTimeStamp *, void *data) {
	Source &s = *(Source *)data;
	if (!in || in->mNumberBuffers == 0 || !in->mBuffers[0].mData) {
		return noErr;
	}
	const AudioBuffer &a = in->mBuffers[0];
	int ch = std::max<int>(1, a.mNumberChannels);
	int count = a.mDataByteSize / sizeof(float) / ch;
	const float *l = (const float *)a.mData;
	const float *r = ch > 1 ? l + 1 : l;
	if (ch == 1 && in->mNumberBuffers > 1 && in->mBuffers[1].mData && in->mBuffers[1].mNumberChannels == 1) {
		r = (const float *)in->mBuffers[1].mData;
	}
	s.feed(l, r, ch, count);
	return noErr;
}

static bool fail(Source &s, const std::string &why, Tap *t) {
	s.error = why;
	s.state = FAILED;
	if (t) {
		s.system = t;
		system_close(s);
		s.system = nullptr;
	}
	return false;
}

void system_close(Source &s) {
	Tap *t = (Tap *)s.system;
	if (!t) {
		return;
	}
	if (t->io) {
		AudioDeviceStop(t->device, t->io);
		AudioDeviceDestroyIOProcID(t->device, t->io);
	}
	if (t->own_device) {
		AudioHardwareDestroyAggregateDevice(t->device);
	}
	if (t->tap != kAudioObjectUnknown) {
		if (@available(macOS 14.2, *)) {
			AudioHardwareDestroyProcessTap(t->tap);
		}
	}
	delete t;
}

bool system_open(Source &s) {
	@autoreleasepool {
		Tap *t = new Tap();
		if (s.kind == "input") {
			if (system_permission("microphone", false) != "yes") {
				delete t;
				s.error = "microphone permission";
				s.state = NO_PERMISSION;
				return false;
			}
			t->device = find_input(s.name);
			if (t->device == kAudioObjectUnknown) {
				return fail(s, "not connected", t);
			}
			s.rate = (int)get<Float64>(t->device, kAudioDevicePropertyNominalSampleRate, 48000);
		} else {
			if (@available(macOS 14.2, *)) {
				CATapDescription *what = nil;
				if (s.kind == "app") {
					auto all = apps();
					auto a = all.find(s.name);
					if (a == all.end()) {
						delete t;
						s.error = "app is not open";
						s.state = WAITING;
						return false;
					}
					NSMutableArray *parts = [NSMutableArray array];
					for (AudioObjectID p : a->second.parts) {
						[parts addObject:@(p)];
					}
					what = [[CATapDescription alloc] initStereoMixdownOfProcesses:parts];
				} else {
					// Everything except Afterglow itself, so it never hears its own voice
					AudioObjectID me = own_process();
					what = [[CATapDescription alloc] initStereoGlobalTapButExcludeProcesses:me == kAudioObjectUnknown ? @[] : @[ @(me) ]];
				}
				what.name = @"Afterglow";
				what.privateTap = YES;
				what.muteBehavior = CATapUnmuted;
				if (AudioHardwareCreateProcessTap(what, &t->tap) != noErr || t->tap == kAudioObjectUnknown) {
					t->tap = kAudioObjectUnknown;
					return fail(s, "macOS refused to share the sound", t);
				}
				AudioStreamBasicDescription format = get<AudioStreamBasicDescription>(t->tap, kAudioTapPropertyFormat, {});
				s.rate = format.mSampleRate > 0 ? (int)format.mSampleRate : 48000;
				NSString *uid = [NSString stringWithFormat:@"afterglow-%@", NSUUID.UUID.UUIDString];
				NSDictionary *plan = @{
					@kAudioAggregateDeviceNameKey : @"Afterglow listens",
					@kAudioAggregateDeviceUIDKey : uid,
					@kAudioAggregateDeviceIsPrivateKey : @YES,
					@kAudioAggregateDeviceIsStackedKey : @NO,
					@kAudioAggregateDeviceTapAutoStartKey : @YES,
					@kAudioAggregateDeviceTapListKey : @[ @{@kAudioSubTapUIDKey : what.UUID.UUIDString, @kAudioSubTapDriftCompensationKey : @YES} ],
				};
				if (AudioHardwareCreateAggregateDevice((__bridge CFDictionaryRef)plan, &t->device) != noErr) {
					t->device = kAudioObjectUnknown;
					return fail(s, "macOS could not open the sound tap", t);
				}
				t->own_device = true;
				s.silence_has_no_data = true;
			} else {
				return fail(s, "needs macOS 14.2 or later", t);
			}
		}
		if (AudioDeviceCreateIOProcID(t->device, arrived, &s, &t->io) != noErr) {
			t->io = nullptr;
			return fail(s, "macOS could not start listening", t);
		}
		if (AudioDeviceStart(t->device, t->io) != noErr) {
			return fail(s, "macOS could not start listening", t);
		}
		s.system = t;
		return true;
	}
}

void system_start() {}

void system_stay_loaded() {
	Dl_info info;
	if (dladdr((void *)system_stay_loaded, &info)) {
		dlopen(info.dli_fname, RTLD_NOW | RTLD_NODELETE);
	}
}

bool system_on_battery() {
	CFTypeRef info = IOPSCopyPowerSourcesInfo();
	if (!info) {
		return false;
	}
	CFStringRef kind = IOPSGetProvidingPowerSourceType(info);
	bool yes = kind && CFStringCompare(kind, CFSTR(kIOPSBatteryPowerValue), 0) == kCFCompareEqualTo;
	CFRelease(info);
	return yes;
}

bool system_something_plays() {
	for (auto &a : apps()) {
		if (a.second.playing) {
			return true;
		}
	}
	return false;
}

std::string system_inputs() {
	@autoreleasepool {
		std::string out = "{\"apps\":[";
		bool first = true;
		for (auto &a : apps()) {
			out += std::string(first ? "" : ",") + "{\"id\":" + quote(a.first) + ",\"name\":" + quote(a.second.name) + ",\"playing\":" + (a.second.playing ? "true" : "false") + "}";
			first = false;
		}
		out += "],\"inputs\":[";
		first = true;
		AudioObjectID normal = default_device(true);
		for (AudioObjectID d : get_list(kAudioObjectSystemObject, kAudioHardwarePropertyDevices)) {
			if (channels(d, true) == 0) {
				continue;
			}
			std::string uid = get_text(d, kAudioDevicePropertyDeviceUID);
			if (uid.find("afterglow-") == 0) {
				continue;
			}
			out += std::string(first ? "" : ",") + "{\"id\":" + quote(uid) + ",\"name\":" + quote(get_text(d, kAudioObjectPropertyName)) + ",\"normal\":" + (d == normal ? "true" : "false") + "}";
			first = false;
		}
		AudioObjectID speaker = default_device(false);
		UInt32 how = get<UInt32>(speaker, kAudioDevicePropertyTransportType, 0);
		UInt32 plug = get<UInt32>(speaker, kAudioDevicePropertyDataSource, 0, kAudioObjectPropertyScopeOutput);
		std::string kind = "unknown";
		if (how == kAudioDeviceTransportTypeBuiltIn) {
			kind = plug == 'hdpn' ? "headphones" : "speakers";
		} else if (how == kAudioDeviceTransportTypeBluetooth || how == kAudioDeviceTransportTypeBluetoothLE) {
			kind = "bluetooth";
		}
		return out + "],\"output\":{\"name\":" + quote(get_text(speaker, kAudioObjectPropertyName)) + ",\"kind\":" + quote(kind) + "}}";
	}
}

std::string system_permission(const std::string &what, bool ask) {
	if (what != "microphone") {
		// macOS has no official way to look this up. It asks by itself when listening starts
		return "unknown";
	}
	switch ([AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeAudio]) {
		case AVAuthorizationStatusAuthorized:
			return "yes";
		case AVAuthorizationStatusNotDetermined:
			if (ask) {
				[AVCaptureDevice requestAccessForMediaType:AVMediaTypeAudio completionHandler:^(BOOL) {}];
			}
			return "ask";
		default:
			return "no";
	}
}

// ---- What is playing? ----

static std::mutex media_lock;
static NSMutableDictionary *media = nil;      // the latest facts from mediaremote-adapter
static NSData *cover = nil;
static NSString *cover_text = nil;
static int cover_count = 0;
static NSTask *adapter = nil;
static NSString *adapter_script = nil, *adapter_framework = nil;
static bool adapter_works = false, want_media = false;
static Playing script_says;
static bool script_knows = false;
static dispatch_source_t script_timer = nil;
static int64_t script_time = 0;

static dispatch_queue_t media_queue() {
	static dispatch_queue_t q = dispatch_queue_create("afterglow.media", DISPATCH_QUEUE_SERIAL);
	return q;
}

static void take_line(NSData *line) {
	NSDictionary *d = [NSJSONSerialization JSONObjectWithData:line options:0 error:nil];
	NSDictionary *facts = [d isKindOfClass:NSDictionary.class] ? d[@"payload"] : nil;
	if (![facts isKindOfClass:NSDictionary.class]) {
		return;
	}
	std::lock_guard<std::mutex> hold(media_lock);
	adapter_works = true;
	if (!media || ![d[@"diff"] boolValue]) {
		media = [NSMutableDictionary dictionary];
	}
	for (NSString *key in facts) {
		if (facts[key] == NSNull.null) {
			[media removeObjectForKey:key];
		} else {
			media[key] = facts[key];
		}
	}
	NSString *art = media[@"artworkData"];
	if (art != cover_text && ![art isEqualToString:cover_text]) {
		cover_text = art;
		cover = art ? [[NSData alloc] initWithBase64EncodedString:art options:NSDataBase64DecodingIgnoreUnknownCharacters] : nil;
		cover_count++;
	}
}

static NSString *run(NSString *program, NSArray *args) {
	NSTask *task = [NSTask new];
	task.executableURL = [NSURL fileURLWithPath:program];
	task.arguments = args;
	NSPipe *out = [NSPipe pipe];
	task.standardOutput = out;
	task.standardError = NSFileHandle.fileHandleWithNullDevice;
	if (![task launchAndReturnError:nil]) {
		return nil;
	}
	NSData *data = [out.fileHandleForReading readDataToEndOfFile];
	[task waitUntilExit];
	return task.terminationStatus == 0 ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
}

// Only when the adapter does not work. Never starts an app that is closed
static void ask_apps() {
	{
		std::lock_guard<std::mutex> hold(media_lock);
		if (adapter_works || !want_media) {
			return;
		}
	}
	Playing p;
	bool found = false;
	for (NSString *name in @[ @"Spotify", @"Music" ]) {
		NSString *bundle = [name isEqualToString:@"Spotify"] ? @"com.spotify.client" : @"com.apple.Music";
		if ([NSRunningApplication runningApplicationsWithBundleIdentifier:bundle].count == 0) {
			continue;
		}
		NSString *length = [name isEqualToString:@"Spotify"] ? @"((duration of t) / 1000)" : @"(duration of t)";
		NSString *code = [NSString stringWithFormat:@"tell application \"%@\"\nif player state is stopped then return \"\"\nset t to current track\n"
													 "set text item delimiters to linefeed\nreturn {name of t, artist of t, album of t, (player state as text), (player position as text), (%@ as text)} as text\nend tell", name, length];
		NSString *answer = run(@"/usr/bin/osascript", @[ @"-e", code ]);
		NSArray<NSString *> *rows = [[answer stringByTrimmingCharactersInSet:NSCharacterSet.newlineCharacterSet] componentsSeparatedByString:@"\n"];
		if (rows.count < 6) {
			continue;
		}
		bool plays = [rows[3] isEqualToString:@"playing"];
		if (found && !plays) {
			continue;
		}
		found = true;
		p.title = rows[0].UTF8String;
		p.artist = rows[1].UTF8String;
		p.album = rows[2].UTF8String;
		p.playing = plays;
		p.position = [[rows[4] stringByReplacingOccurrencesOfString:@"," withString:@"."] doubleValue];
		p.duration = [[rows[5] stringByReplacingOccurrencesOfString:@"," withString:@"."] doubleValue];
		p.app = name.UTF8String;
		p.by = "applescript";
		if (plays) {
			break;
		}
	}
	std::lock_guard<std::mutex> hold(media_lock);
	script_says = p;
	script_knows = found;
	script_time = now_ms();
}

static void start_adapter() {
	if (!adapter_script || ![NSFileManager.defaultManager fileExistsAtPath:adapter_script]) {
		return;
	}
	NSTask *task = [NSTask new];
	task.executableURL = [NSURL fileURLWithPath:@"/usr/bin/perl"];
	task.arguments = @[ adapter_script, adapter_framework, @"stream", @"--debounce=80" ];
	NSPipe *out = [NSPipe pipe];
	task.standardOutput = out;
	task.standardError = NSFileHandle.fileHandleWithNullDevice;
	NSMutableData *rest = [NSMutableData data];
	out.fileHandleForReading.readabilityHandler = ^(NSFileHandle *file) {
		NSData *data = file.availableData;
		if (data.length == 0) {
			file.readabilityHandler = nil;
			return;
		}
		[rest appendData:data];
		while (true) {
			NSRange end = [rest rangeOfData:[NSData dataWithBytes:"\n" length:1] options:0 range:NSMakeRange(0, rest.length)];
			if (end.location == NSNotFound) {
				break;
			}
			@autoreleasepool {
				take_line([rest subdataWithRange:NSMakeRange(0, end.location)]);
			}
			[rest replaceBytesInRange:NSMakeRange(0, end.location + 1) withBytes:nullptr length:0];
		}
	};
	task.terminationHandler = ^(NSTask *) {
		{
			std::lock_guard<std::mutex> hold(media_lock);
			adapter_works = false;
			media = nil;
			if (!want_media) {
				return;
			}
		}
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_SEC), media_queue(), ^{
			bool again;
			{
				std::lock_guard<std::mutex> hold(media_lock);
				again = want_media;
			}
			if (again) {
				start_adapter();
			}
		});
	};
	if ([task launchAndReturnError:nil]) {
		std::lock_guard<std::mutex> hold(media_lock);
		adapter = task;
	}
}

void system_media_start(const std::string &folder) {
	{
		std::lock_guard<std::mutex> hold(media_lock);
		if (want_media) {
			return;
		}
		want_media = true;
	}
	NSString *place = @(folder.c_str());
	dispatch_async(media_queue(), ^{
		adapter_script = [place stringByAppendingPathComponent:@"mediaremote-adapter.pl"];
		adapter_framework = [place stringByAppendingPathComponent:@"MediaRemoteAdapter.framework"];
		start_adapter();
		script_timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, media_queue());
		dispatch_source_set_timer(script_timer, dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), 3 * NSEC_PER_SEC, NSEC_PER_SEC);
		dispatch_source_set_event_handler(script_timer, ^{
			@autoreleasepool {
				ask_apps();
			}
		});
		dispatch_resume(script_timer);
	});
}

void system_media_stop() {
	NSTask *task;
	{
		std::lock_guard<std::mutex> hold(media_lock);
		want_media = false;
		task = adapter;
		adapter = nil;
		media = nil;
		script_knows = false;
	}
	dispatch_sync(media_queue(), ^{
		if (script_timer) {
			dispatch_source_cancel(script_timer);
			script_timer = nil;
		}
	});
	if (task.running) {
		[task terminate];
	}
}

bool system_media(Playing &p) {
	@autoreleasepool {
		std::lock_guard<std::mutex> hold(media_lock);
		if (media && media[@"title"]) {
			auto text = [](id v) { return std::string([v isKindOfClass:NSString.class] ? [v UTF8String] : ""); };
			p.title = text(media[@"title"]);
			p.artist = text(media[@"artist"]);
			p.album = text(media[@"album"]);
			p.playing = [media[@"playing"] boolValue];
			std::string owner = text(media[@"parentApplicationBundleIdentifier"]);
			p.app = owner.empty() ? text(media[@"bundleIdentifier"]) : owner;
			p.duration = media[@"duration"] ? [media[@"duration"] doubleValue] : -1.0;
			if (media[@"elapsedTime"]) {
				p.position = [media[@"elapsedTime"] doubleValue];
				static NSISO8601DateFormatter *reader = [NSISO8601DateFormatter new];
				NSDate *then = [media[@"timestamp"] isKindOfClass:NSString.class] ? [reader dateFromString:media[@"timestamp"]] : nil;
				if (p.playing && then) {
					double speed = media[@"playbackRate"] ? [media[@"playbackRate"] doubleValue] : 1.0;
					p.position += -then.timeIntervalSinceNow * (speed > 0 ? speed : 1.0);
				}
				if (p.duration > 0) {
					p.position = std::min(p.position, p.duration);
				}
			}
			p.cover = cover_count;
			p.by = "mediaremote";
			return true;
		}
		if (script_knows && !adapter_works) {
			p = script_says;
			if (p.playing) {
				p.position += (now_ms() - script_time) / 1000.0;
			}
			return true;
		}
		return false;
	}
}

bool system_cover(std::vector<uint8_t> &data) {
	std::lock_guard<std::mutex> hold(media_lock);
	if (!cover || !media) {
		return false;
	}
	const uint8_t *from = (const uint8_t *)cover.bytes;
	data.assign(from, from + cover.length);
	return true;
}

void system_press(const std::string &what) {
	std::string key = what;
	dispatch_async(media_queue(), ^{
		@autoreleasepool {
			bool by_adapter;
			std::string app;
			{
				std::lock_guard<std::mutex> hold(media_lock);
				by_adapter = adapter_works;
				app = script_says.app;
			}
			static const std::map<std::string, NSString *> codes = {{"play", @"0"}, {"pause", @"1"}, {"toggle", @"2"}, {"next", @"4"}, {"previous", @"5"}};
			auto code = codes.find(key);
			if (by_adapter) {
				if (key.find("seek ") == 0) {
					NSString *micros = [NSString stringWithFormat:@"%lld", (long long)(atof(key.c_str() + 5) * 1e6)];
					run(@"/usr/bin/perl", @[ adapter_script, adapter_framework, @"seek", micros ]);
				} else if (code != codes.end()) {
					run(@"/usr/bin/perl", @[ adapter_script, adapter_framework, @"send", code->second ]);
				}
			} else if (!app.empty()) {
				static const std::map<std::string, NSString *> words = {{"play", @"play"}, {"pause", @"pause"}, {"toggle", @"playpause"}, {"next", @"next track"}, {"previous", @"previous track"}};
				auto word = words.find(key);
				NSString *say = word != words.end() ? word->second : key.find("seek ") == 0 ? [NSString stringWithFormat:@"set player position to %f", atof(key.c_str() + 5)] : nil;
				if (say) {
					run(@"/usr/bin/osascript", @[ @"-e", [NSString stringWithFormat:@"tell application \"%s\" to %@", app.c_str(), say] ]);
				}
			}
		}
	});
}

// ---- Opens MP3, FLAC, M4A, WAV and everything else macOS can play ----

bool system_decode(const std::string &path, std::vector<uint8_t> &data, std::string &error) {
	@autoreleasepool {
		ExtAudioFileRef file = nullptr;
		NSURL *url = [NSURL fileURLWithPath:@(path.c_str())];
		if (ExtAudioFileOpenURL((__bridge CFURLRef)url, &file) != noErr) {
			error = "could not open";
			return false;
		}
		AudioStreamBasicDescription in = {}, out = {};
		UInt32 size = sizeof(in);
		ExtAudioFileGetProperty(file, kExtAudioFileProperty_FileDataFormat, &size, &in);
		SInt64 frames = 0;
		size = sizeof(frames);
		ExtAudioFileGetProperty(file, kExtAudioFileProperty_FileLengthFrames, &size, &frames);
		out.mSampleRate = in.mSampleRate > 48000 ? 48000 : in.mSampleRate;
		out.mFormatID = kAudioFormatLinearPCM;
		out.mFormatFlags = kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked;
		out.mBitsPerChannel = 16;
		out.mChannelsPerFrame = 2;
		out.mBytesPerFrame = out.mBytesPerPacket = 4;
		out.mFramesPerPacket = 1;
		if (ExtAudioFileSetProperty(file, kExtAudioFileProperty_ClientDataFormat, sizeof(out), &out) != noErr) {
			ExtAudioFileDispose(file);
			error = "not a sound file";
			return false;
		}
		uint32_t rate = (uint32_t)out.mSampleRate;
		data.reserve(4 + (size_t)std::max<SInt64>(frames, 0) * 4);
		data.resize(4);
		memcpy(data.data(), &rate, 4);
		std::vector<uint8_t> part(1 << 18);
		while (true) {
			AudioBufferList list;
			list.mNumberBuffers = 1;
			list.mBuffers[0] = {2, (UInt32)part.size(), part.data()};
			UInt32 count = (UInt32)part.size() / 4;
			if (ExtAudioFileRead(file, &count, &list) != noErr || count == 0) {
				break;
			}
			data.insert(data.end(), part.begin(), part.begin() + count * 4);
		}
		ExtAudioFileDispose(file);
		return data.size() > 4;
	}
}
}
