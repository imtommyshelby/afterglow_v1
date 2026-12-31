// Sound on Windows. Computer sound and single apps come from WASAPI loopback, so no virtual cable is needed.
// Song titles come from the media controls that Windows itself shows (SMTC).
#define NOMINMAX
#include "core.h"
#include <windows.h>
#include <audioclient.h>
#include <audioclientactivationparams.h>
#include <audiopolicy.h>
#include <functiondiscoverykeys_devpkey.h>
#include <mfapi.h>
#include <mfidl.h>
#include <mfreadwrite.h>
#include <mmdeviceapi.h>
#include <tlhelp32.h>
#include <wrl/client.h>
#include <wrl/implements.h>
#include <algorithm>
#include <map>
#include <mutex>
#include <thread>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Media.Control.h>
#include <winrt/Windows.Storage.Streams.h>

using Microsoft::WRL::ComPtr;
namespace media_control = winrt::Windows::Media::Control;

namespace sound {

static std::string narrow(const wchar_t *text) {
	if (!text || !*text) {
		return "";
	}
	int size = WideCharToMultiByte(CP_UTF8, 0, text, -1, nullptr, 0, nullptr, nullptr);
	std::string out(size > 0 ? size - 1 : 0, 0);
	if (size > 1) {
		WideCharToMultiByte(CP_UTF8, 0, text, -1, &out[0], size, nullptr, nullptr);
	}
	return out;
}

static std::wstring widen(const std::string &text) {
	int size = MultiByteToWideChar(CP_UTF8, 0, text.c_str(), -1, nullptr, 0);
	std::wstring out(size > 0 ? size - 1 : 0, 0);
	if (size > 1) {
		MultiByteToWideChar(CP_UTF8, 0, text.c_str(), -1, &out[0], size);
	}
	return out;
}

// Every thread that talks to Windows sound has to say hello first
struct Hello {
	bool ok;
	Hello() { ok = SUCCEEDED(CoInitializeEx(nullptr, COINIT_MULTITHREADED)); }
	~Hello() {
		if (ok) {
			CoUninitialize();
		}
	}
};

static ComPtr<IMMDeviceEnumerator> devices() {
	ComPtr<IMMDeviceEnumerator> all;
	CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL, IID_PPV_ARGS(&all));
	return all;
}

static std::string device_id(IMMDevice *device) {
	LPWSTR id = nullptr;
	std::string out;
	if (device && SUCCEEDED(device->GetId(&id))) {
		out = narrow(id);
		CoTaskMemFree(id);
	}
	return out;
}

static std::string device_name(IMMDevice *device, UINT *form = nullptr) {
	ComPtr<IPropertyStore> facts;
	std::string out;
	if (device && SUCCEEDED(device->OpenPropertyStore(STGM_READ, &facts))) {
		PROPVARIANT v;
		PropVariantInit(&v);
		if (SUCCEEDED(facts->GetValue(PKEY_Device_FriendlyName, &v)) && v.vt == VT_LPWSTR) {
			out = narrow(v.pwszVal);
		}
		PropVariantClear(&v);
		if (form && SUCCEEDED(facts->GetValue(PKEY_AudioEndpoint_FormFactor, &v)) && v.vt == VT_UI4) {
			*form = v.uintVal;
		}
		PropVariantClear(&v);
	}
	return out;
}

static ComPtr<IMMDevice> normal_device(bool input) {
	ComPtr<IMMDevice> device;
	auto all = devices();
	if (all) {
		all->GetDefaultAudioEndpoint(input ? eCapture : eRender, input ? eCommunications : eConsole, &device);
	}
	return device;
}

static ComPtr<IMMDevice> find_input(const std::string &id) {
	if (id.empty()) {
		return normal_device(true);
	}
	ComPtr<IMMDevice> device;
	auto all = devices();
	DWORD state = 0;
	if (all && SUCCEEDED(all->GetDevice(widen(id).c_str(), &device)) && SUCCEEDED(device->GetState(&state)) && state == DEVICE_STATE_ACTIVE) {
		return device;
	}
	return nullptr;
}

static std::string program(DWORD pid) {
	HANDLE p = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
	if (!p) {
		return "";
	}
	wchar_t path[1024];
	DWORD size = 1024;
	std::string out = QueryFullProcessImageNameW(p, 0, path, &size) ? narrow(path) : "";
	CloseHandle(p);
	return out;
}

struct App {
	std::string name;
	bool playing = false;
	std::vector<DWORD> pids;
};

static std::string app_name(const std::string &path) {
	size_t from = path.find_last_of("\\/") + 1;
	std::string name = path.substr(from);
	if (name.size() > 4) {
		name.resize(name.size() - 4);
	}
	if (!name.empty()) {
		name[0] = (char)toupper((unsigned char)name[0]);
	}
	return name;
}

static std::map<std::string, App> apps() {
	std::map<std::string, App> found;
	auto all = devices();
	ComPtr<IMMDeviceCollection> list;
	UINT count = 0;
	if (!all || FAILED(all->EnumAudioEndpoints(eRender, DEVICE_STATE_ACTIVE, &list)) || FAILED(list->GetCount(&count))) {
		return found;
	}
	for (UINT d = 0; d < count; d++) {
		ComPtr<IMMDevice> device;
		ComPtr<IAudioSessionManager2> manager;
		ComPtr<IAudioSessionEnumerator> sessions;
		int many = 0;
		if (FAILED(list->Item(d, &device)) || FAILED(device->Activate(__uuidof(IAudioSessionManager2), CLSCTX_ALL, nullptr, (void **)manager.GetAddressOf())) ||
				FAILED(manager->GetSessionEnumerator(&sessions)) || FAILED(sessions->GetCount(&many))) {
			continue;
		}
		for (int i = 0; i < many; i++) {
			ComPtr<IAudioSessionControl> one;
			ComPtr<IAudioSessionControl2> more;
			DWORD pid = 0;
			if (FAILED(sessions->GetSession(i, &one)) || FAILED(one.As(&more)) || more->IsSystemSoundsSession() == S_OK || FAILED(more->GetProcessId(&pid)) || pid == 0 || pid == GetCurrentProcessId()) {
				continue;
			}
			std::string path = program(pid);
			if (path.empty()) {
				continue;
			}
			AudioSessionState state = AudioSessionStateInactive;
			one->GetState(&state);
			App &a = found[path];
			a.name = app_name(path);
			a.playing = a.playing || state == AudioSessionStateActive;
			a.pids.push_back(pid);
		}
	}
	return found;
}

// A browser plays sound from a helper. Windows can include all children, so start from the oldest parent of the same program
static DWORD oldest(DWORD pid, const std::string &path) {
	std::map<DWORD, DWORD> parent;
	HANDLE all = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
	if (all != INVALID_HANDLE_VALUE) {
		PROCESSENTRY32W p = {};
		p.dwSize = sizeof(p);
		for (BOOL more = Process32FirstW(all, &p); more; more = Process32NextW(all, &p)) {
			parent[p.th32ProcessID] = p.th32ParentProcessID;
		}
		CloseHandle(all);
	}
	for (int i = 0; i < 16; i++) {
		auto up = parent.find(pid);
		if (up == parent.end() || up->second == 0 || program(up->second) != path) {
			break;
		}
		pid = up->second;
	}
	return pid;
}

static DWORD app_pid(const std::string &path) {
	auto all = apps();
	auto a = all.find(path);
	return a == all.end() ? 0 : oldest(a->second.pids[0], path);
}

std::string system_signature(const Source &s) {
	Hello hello;
	if (s.kind == "input") {
		auto d = find_input(s.name);
		return d ? device_id(d.Get()) : "gone";
	}
	std::string text = device_id(normal_device(false).Get());
	return s.kind == "app" ? text + " " + std::to_string(app_pid(s.name)) : text;
}

struct Capture {
	ComPtr<IAudioClient> client;
	ComPtr<IAudioCaptureClient> reader;
	HANDLE ready = nullptr;
	std::thread thread;
	std::atomic<bool> stop{false};
	int channels = 2;
	int bits = 32;
	bool whole_numbers = false;
};

static void listen(Source *s, Capture *c) {
	Hello hello;
	std::vector<float> room;
	while (!c->stop) {
		WaitForSingleObject(c->ready, 100);
		UINT32 waiting = 0;
		HRESULT result;
		while (SUCCEEDED(result = c->reader->GetNextPacketSize(&waiting)) && waiting > 0) {
			BYTE *data = nullptr;
			UINT32 count = 0;
			DWORD flags = 0;
			if (FAILED(result = c->reader->GetBuffer(&data, &count, &flags, nullptr, nullptr))) {
				break;
			}
			room.assign((size_t)count * 2, 0.0f);
			if (!(flags & AUDCLNT_BUFFERFLAGS_SILENT) && data) {
				for (UINT32 i = 0; i < count; i++) {
					for (int k = 0; k < 2; k++) {
						int at = (int)i * c->channels + std::min(k, c->channels - 1);
						room[i * 2 + k] = !c->whole_numbers ? ((float *)data)[at] : c->bits == 16 ? ((int16_t *)data)[at] / 32768.0f : ((int32_t *)data)[at] / 2147483648.0f;
					}
				}
			}
			c->reader->ReleaseBuffer(count);
			s->feed(room.data(), room.data() + 1, 2, (int)count);
		}
		if (FAILED(result)) {
			s->lost = true;   // the device was unplugged or changed. The helper opens the new one
			break;
		}
	}
}

// Windows answers later, on another thread
class Answer : public Microsoft::WRL::RuntimeClass<Microsoft::WRL::RuntimeClassFlags<Microsoft::WRL::ClassicCom>, Microsoft::WRL::FtmBase, IActivateAudioInterfaceCompletionHandler> {
public:
	HANDLE done = CreateEventW(nullptr, TRUE, FALSE, nullptr);
	~Answer() { CloseHandle(done); }
	STDMETHOD(ActivateCompleted)(IActivateAudioInterfaceAsyncOperation *) override {
		SetEvent(done);
		return S_OK;
	}
};

static ComPtr<IAudioClient> process_sound(DWORD pid, bool everything_else) {
	ComPtr<IAudioClient> client;
	AUDIOCLIENT_ACTIVATION_PARAMS what = {};
	what.ActivationType = AUDIOCLIENT_ACTIVATION_TYPE_PROCESS_LOOPBACK;
	what.ProcessLoopbackParams.TargetProcessId = pid;
	what.ProcessLoopbackParams.ProcessLoopbackMode = everything_else ? PROCESS_LOOPBACK_MODE_EXCLUDE_TARGET_PROCESS_TREE : PROCESS_LOOPBACK_MODE_INCLUDE_TARGET_PROCESS_TREE;
	PROPVARIANT v = {};
	v.vt = VT_BLOB;
	v.blob.cbSize = sizeof(what);
	v.blob.pBlobData = (BYTE *)&what;
	auto answer = Microsoft::WRL::Make<Answer>();
	ComPtr<IActivateAudioInterfaceAsyncOperation> operation;
	if (FAILED(ActivateAudioInterfaceAsync(VIRTUAL_AUDIO_DEVICE_PROCESS_LOOPBACK, __uuidof(IAudioClient), &v, answer.Get(), &operation)) || WaitForSingleObject(answer->done, 4000) != WAIT_OBJECT_0) {
		return nullptr;
	}
	HRESULT result = E_FAIL;
	ComPtr<IUnknown> thing;
	if (FAILED(operation->GetActivateResult(&result, &thing)) || FAILED(result) || !thing || FAILED(thing.As(&client))) {
		return nullptr;
	}
	return client;
}

static bool start(Source &s, Capture *c, DWORD flags, const WAVEFORMATEX *format) {
	c->channels = format->nChannels;
	c->bits = format->wBitsPerSample;
	c->whole_numbers = format->wFormatTag == WAVE_FORMAT_PCM ||
			(format->wFormatTag == WAVE_FORMAT_EXTENSIBLE && ((const WAVEFORMATEXTENSIBLE *)format)->SubFormat.Data1 == WAVE_FORMAT_PCM);
	s.rate = (int)format->nSamplesPerSec;
	HRESULT result = c->client->Initialize(AUDCLNT_SHAREMODE_SHARED, flags | AUDCLNT_STREAMFLAGS_EVENTCALLBACK, 200000, 0, format, nullptr);
	c->ready = CreateEventW(nullptr, FALSE, FALSE, nullptr);
	if (FAILED(result) || FAILED(c->client->SetEventHandle(c->ready)) || FAILED(c->client->GetService(IID_PPV_ARGS(&c->reader))) || FAILED(c->client->Start())) {
		s.error = result == E_ACCESSDENIED ? "microphone permission" : "Windows could not start listening";
		s.state = result == E_ACCESSDENIED ? NO_PERMISSION : FAILED;
		return false;
	}
	s.silence_has_no_data = true;
	c->thread = std::thread(listen, &s, c);
	return true;
}

static bool open_device(Source &s, Capture *c, IMMDevice *device, bool loopback) {
	HRESULT result = device ? device->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr, (void **)c->client.ReleaseAndGetAddressOf()) : E_FAIL;
	WAVEFORMATEX *format = nullptr;
	if (FAILED(result) || FAILED(c->client->GetMixFormat(&format))) {
		s.error = result == E_ACCESSDENIED ? "microphone permission" : "not connected";
		s.state = result == E_ACCESSDENIED ? NO_PERMISSION : FAILED;
		return false;
	}
	bool ok = start(s, c, loopback ? AUDCLNT_STREAMFLAGS_LOOPBACK : 0, format);
	CoTaskMemFree(format);
	return ok;
}

bool system_open(Source &s) {
	Hello hello;
	auto *c = new Capture();
	bool ok = false;
	if (s.kind == "input") {
		ok = open_device(s, c, find_input(s.name).Get(), false);
	} else {
		DWORD pid = s.kind == "app" ? app_pid(s.name) : GetCurrentProcessId();
		if (!pid) {
			delete c;
			s.error = "app is not open";
			s.state = WAITING;
			return false;
		}
		// Windows 10 (2004) and later can leave out Afterglow itself, or listen to one app only
		c->client = process_sound(pid, s.kind == "computer");
		if (c->client) {
			WAVEFORMATEX format = {};
			format.wFormatTag = WAVE_FORMAT_IEEE_FLOAT;
			format.nChannels = 2;
			format.nSamplesPerSec = 48000;
			format.wBitsPerSample = 32;
			format.nBlockAlign = 8;
			format.nAvgBytesPerSec = 48000 * 8;
			ok = start(s, c, AUDCLNT_STREAMFLAGS_LOOPBACK | AUDCLNT_STREAMFLAGS_AUTOCONVERTPCM, &format);
		} else if (s.kind == "app") {
			s.error = "needs a newer Windows";
			s.state = FAILED;
		}
		if (!ok && s.kind == "computer") {
			if (c->ready) {
				CloseHandle(c->ready);
				c->ready = nullptr;
			}
			ok = open_device(s, c, normal_device(false).Get(), true);
		}
	}
	s.system = c;
	if (!ok) {
		system_close(s);
		s.system = nullptr;
	}
	return ok;
}

void system_close(Source &s) {
	Hello hello;
	auto *c = (Capture *)s.system;
	if (!c) {
		return;
	}
	c->stop = true;
	if (c->ready) {
		SetEvent(c->ready);
	}
	if (c->thread.joinable()) {
		c->thread.join();
	}
	if (c->client) {
		c->client->Stop();
	}
	c->reader.Reset();
	c->client.Reset();
	if (c->ready) {
		CloseHandle(c->ready);
	}
	delete c;
}

void system_start() {
	// Stays until the program ends, so Windows does not close its sound system between two checks
	CoInitializeEx(nullptr, COINIT_MULTITHREADED);
}

void system_stay_loaded() {
	HMODULE me;
	GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN, (LPCWSTR)system_stay_loaded, &me);
}

bool system_on_battery() {
	SYSTEM_POWER_STATUS s;
	return GetSystemPowerStatus(&s) && s.ACLineStatus == 0;
}

bool system_something_plays() {
	Hello hello;
	for (auto &a : apps()) {
		if (a.second.playing) {
			return true;
		}
	}
	return false;
}

std::string system_inputs() {
	Hello hello;
	std::string out = "{\"apps\":[";
	bool first = true;
	for (auto &a : apps()) {
		out += std::string(first ? "" : ",") + "{\"id\":" + quote(a.first) + ",\"name\":" + quote(a.second.name) + ",\"playing\":" + (a.second.playing ? "true" : "false") + "}";
		first = false;
	}
	out += "],\"inputs\":[";
	first = true;
	auto all = devices();
	std::string normal = device_id(normal_device(true).Get());
	ComPtr<IMMDeviceCollection> list;
	UINT count = 0;
	if (all && SUCCEEDED(all->EnumAudioEndpoints(eCapture, DEVICE_STATE_ACTIVE, &list))) {
		list->GetCount(&count);
	}
	for (UINT i = 0; i < count; i++) {
		ComPtr<IMMDevice> device;
		if (SUCCEEDED(list->Item(i, &device))) {
			std::string id = device_id(device.Get());
			out += std::string(first ? "" : ",") + "{\"id\":" + quote(id) + ",\"name\":" + quote(device_name(device.Get())) + ",\"normal\":" + (id == normal ? "true" : "false") + "}";
			first = false;
		}
	}
	UINT form = UnknownFormFactor;
	std::string name = device_name(normal_device(false).Get(), &form);
	std::string kind = form == Headphones || form == Headset ? "headphones" : form == Speakers ? "speakers" : "unknown";
	return out + "],\"output\":{\"name\":" + quote(name) + ",\"kind\":" + quote(kind) + "}}";
}

std::string system_permission(const std::string &, bool) {
	return "unknown";   // Windows tells us when an input is opened
}

// ---- What is playing? ----

static std::mutex media_lock;
static std::thread media_thread;
static std::atomic<bool> want_media{false};
static Playing now_playing;
static bool media_known = false;
static int64_t media_time = 0;
static std::vector<uint8_t> cover;
static std::vector<std::string> pressed;

static void watch_media() {
	winrt::init_apartment();
	media_control::GlobalSystemMediaTransportControlsSessionManager manager{nullptr};
	std::string last;
	int count = 0, cover_tries = 0;
	while (want_media) {
		try {
			if (!manager) {
				manager = media_control::GlobalSystemMediaTransportControlsSessionManager::RequestAsync().get();
			}
			auto session = manager.GetCurrentSession();
			std::vector<std::string> keys;
			{
				std::lock_guard<std::mutex> hold(media_lock);
				keys.swap(pressed);
			}
			if (session) {
				for (auto &key : keys) {
					if (key == "play") {
						session.TryPlayAsync().get();
					} else if (key == "pause") {
						session.TryPauseAsync().get();
					} else if (key == "toggle") {
						session.TryTogglePlayPauseAsync().get();
					} else if (key == "next") {
						session.TrySkipNextAsync().get();
					} else if (key == "previous") {
						session.TrySkipPreviousAsync().get();
					} else if (key.find("seek ") == 0) {
						session.TryChangePlaybackPositionAsync((int64_t)(atof(key.c_str() + 5) * 1e7)).get();
					}
				}
				Playing p;
				auto facts = session.TryGetMediaPropertiesAsync().get();
				auto line = session.GetTimelineProperties();
				p.title = winrt::to_string(facts.Title());
				p.artist = winrt::to_string(facts.Artist());
				p.album = winrt::to_string(facts.AlbumTitle());
				p.app = winrt::to_string(session.SourceAppUserModelId());
				p.by = "smtc";
				p.playing = session.GetPlaybackInfo().PlaybackStatus() == media_control::GlobalSystemMediaTransportControlsSessionPlaybackStatus::Playing;
				double end = std::chrono::duration<double>(line.EndTime() - line.StartTime()).count();
				p.duration = end > 0 ? end : -1.0;
				if (end > 0) {
					p.position = std::chrono::duration<double>(line.Position() - line.StartTime()).count();
					if (p.playing) {
						p.position += std::max(0.0, std::chrono::duration<double>(winrt::clock::now() - line.LastUpdatedTime()).count());
					}
					p.position = std::min(p.position, end);
				}
				std::string id = p.title + "|" + p.artist + "|" + p.app;
				if (id != last) {
					last = id;
					cover_tries = 6;
				}
				// The picture often comes a moment after the title
				std::vector<uint8_t> picture;
				if (cover_tries > 0) {
					cover_tries--;
					if (auto thumbnail = facts.Thumbnail()) {
						auto stream = thumbnail.OpenReadAsync().get();
						uint32_t size = (uint32_t)std::min<uint64_t>(stream.Size(), 1 << 24);
						winrt::Windows::Storage::Streams::DataReader reader(stream);
						reader.LoadAsync(size).get();
						picture.resize(size);
						reader.ReadBytes(picture);
					}
				}
				std::lock_guard<std::mutex> hold(media_lock);
				if (cover_tries > 0 && picture != cover) {
					cover = picture;
					count++;
				}
				p.cover = count;
				now_playing = p;
				media_known = !p.title.empty();
				media_time = now_ms();
			} else {
				std::lock_guard<std::mutex> hold(media_lock);
				media_known = false;
			}
		} catch (...) {
			// The player just closed, or this Windows has no media controls. Look again later
			manager = nullptr;
			std::lock_guard<std::mutex> hold(media_lock);
			media_known = false;
		}
		for (int i = 0; i < 10 && want_media; i++) {
			Sleep(50);
			std::lock_guard<std::mutex> hold(media_lock);
			if (!pressed.empty()) {
				break;
			}
		}
	}
	manager = nullptr;
	winrt::uninit_apartment();
}

void system_media_start(const std::string &) {
	if (!want_media.exchange(true)) {
		media_thread = std::thread(watch_media);
	}
}

void system_media_stop() {
	if (want_media.exchange(false) && media_thread.joinable()) {
		media_thread.join();
	}
}

bool system_media(Playing &p) {
	std::lock_guard<std::mutex> hold(media_lock);
	if (media_known) {
		p = now_playing;
		if (p.playing && p.duration > 0) {
			p.position = std::min(p.position + (now_ms() - media_time) / 1000.0, p.duration);
		}
	}
	return media_known;
}

bool system_cover(std::vector<uint8_t> &data) {
	std::lock_guard<std::mutex> hold(media_lock);
	data = cover;
	return !data.empty();
}

void system_press(const std::string &what) {
	std::lock_guard<std::mutex> hold(media_lock);
	pressed.push_back(what);
}

// ---- Opens MP3, FLAC, M4A, WAV and everything else Windows can play ----

bool system_decode(const std::string &path, std::vector<uint8_t> &data, std::string &error) {
	Hello hello;
	// Some editions of Windows come without the media part
	if (!LoadLibraryW(L"mfplat.dll") || !LoadLibraryW(L"mfreadwrite.dll")) {
		error = "Windows media is missing";
		return false;
	}
	if (FAILED(MFStartup(MF_VERSION, MFSTARTUP_LITE))) {
		error = "Windows media is missing";
		return false;
	}
	uint32_t rate = 0;
	{
		ComPtr<IMFSourceReader> reader;
		ComPtr<IMFMediaType> want, got;
		const DWORD audio = (DWORD)MF_SOURCE_READER_FIRST_AUDIO_STREAM;
		UINT32 channels = 0;
		if (SUCCEEDED(MFCreateSourceReaderFromURL(widen(path).c_str(), nullptr, &reader)) && SUCCEEDED(reader->SetStreamSelection((DWORD)MF_SOURCE_READER_ALL_STREAMS, FALSE)) &&
				SUCCEEDED(reader->SetStreamSelection(audio, TRUE)) && SUCCEEDED(MFCreateMediaType(&want)) && SUCCEEDED(want->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio)) &&
				SUCCEEDED(want->SetGUID(MF_MT_SUBTYPE, MFAudioFormat_PCM)) && SUCCEEDED(want->SetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, 16)) &&
				SUCCEEDED(reader->SetCurrentMediaType(audio, nullptr, want.Get())) && SUCCEEDED(reader->GetCurrentMediaType(audio, &got)) &&
				SUCCEEDED(got->GetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, &rate)) && SUCCEEDED(got->GetUINT32(MF_MT_AUDIO_NUM_CHANNELS, &channels)) && channels > 0) {
			data.resize(4);
			memcpy(data.data(), &rate, 4);
			while (true) {
				DWORD flags = 0;
				ComPtr<IMFSample> sample;
				ComPtr<IMFMediaBuffer> buffer;
				if (FAILED(reader->ReadSample(audio, 0, nullptr, &flags, nullptr, &sample)) || (flags & MF_SOURCE_READERF_ENDOFSTREAM)) {
					break;
				}
				BYTE *bytes = nullptr;
				DWORD size = 0;
				if (!sample || FAILED(sample->ConvertToContiguousBuffer(&buffer)) || FAILED(buffer->Lock(&bytes, nullptr, &size))) {
					continue;
				}
				size_t frames = size / 2 / channels, at = data.size();
				data.resize(at + frames * 4);
				for (size_t i = 0; i < frames; i++) {
					memcpy(&data[at + i * 4], bytes + i * channels * 2, 2);
					memcpy(&data[at + i * 4 + 2], bytes + (i * channels + (channels > 1 ? 1 : 0)) * 2, 2);
				}
				buffer->Unlock();
			}
		} else {
			error = "not a sound file";
		}
	}
	MFShutdown();
	return data.size() > 4;
}
}
