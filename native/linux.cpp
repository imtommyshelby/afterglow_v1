// Sound on Linux. libpulse talks to PulseAudio, and to PipeWire too, because PipeWire answers in the same language.
// Song titles come from MPRIS, which nearly every Linux player speaks. GStreamer opens FLAC and M4A files.
#include "core.h"
#include <algorithm>
#include <cstdlib>
#include <cstring>
#include <dbus/dbus.h>
#include <dlfcn.h>
#include <fstream>
#include <iterator>
#include <map>
#include <mutex>
#include <pulse/pulseaudio.h>
#include <thread>
#include <unistd.h>

namespace sound {

// ---- One connection to the sound server, opened again when it goes away ----

struct App {
	std::string name;
	bool playing = false;
	uint32_t stream = PA_INVALID_INDEX, sink = PA_INVALID_INDEX;
};
struct Input {
	std::string id, name;
};

static std::mutex server_lock;       // one question at a time
static pa_threaded_mainloop *loop = nullptr;
static pa_context *context = nullptr;
static std::map<std::string, App> found_apps;
static std::vector<Input> found_inputs;
static std::map<uint32_t, std::string> monitors;   // of each output
static std::string normal_output, normal_input, output_name, output_port, output_form;

static void changed(pa_context *, void *) {
	pa_threaded_mainloop_signal(loop, 0);
}

static bool connect() {
	if (!loop) {
		loop = pa_threaded_mainloop_new();
		if (!loop || pa_threaded_mainloop_start(loop) < 0) {
			return false;
		}
	}
	pa_threaded_mainloop_lock(loop);
	if (context && !PA_CONTEXT_IS_GOOD(pa_context_get_state(context))) {
		pa_context_disconnect(context);
		pa_context_unref(context);
		context = nullptr;
	}
	if (!context) {
		context = pa_context_new(pa_threaded_mainloop_get_api(loop), "Afterglow listens");
		pa_context_set_state_callback(context, changed, nullptr);
		if (pa_context_connect(context, nullptr, PA_CONTEXT_NOAUTOSPAWN, nullptr) >= 0) {
			while (true) {
				pa_context_state_t state = pa_context_get_state(context);
				if (state == PA_CONTEXT_READY || !PA_CONTEXT_IS_GOOD(state)) {
					break;
				}
				pa_threaded_mainloop_wait(loop);
			}
		}
	}
	bool ok = pa_context_get_state(context) == PA_CONTEXT_READY;
	pa_threaded_mainloop_unlock(loop);
	return ok;
}

static void finish(pa_operation *o) {
	if (!o) {
		return;
	}
	while (pa_operation_get_state(o) == PA_OPERATION_RUNNING && PA_CONTEXT_IS_GOOD(pa_context_get_state(context))) {
		pa_threaded_mainloop_wait(loop);
	}
	pa_operation_unref(o);
}

static std::string text(const char *s) {
	return s ? s : "";
}

// Looks at outputs, inputs and playing programs
static bool look() {
	if (!connect()) {
		return false;
	}
	pa_threaded_mainloop_lock(loop);
	found_apps.clear();
	found_inputs.clear();
	monitors.clear();
	finish(pa_context_get_server_info(context, [](pa_context *, const pa_server_info *i, void *) {
		normal_output = i ? text(i->default_sink_name) : "";
		normal_input = i ? text(i->default_source_name) : "";
		pa_threaded_mainloop_signal(loop, 0);
	}, nullptr));
	finish(pa_context_get_sink_info_list(context, [](pa_context *, const pa_sink_info *i, int end, void *) {
		if (end || !i) {
			pa_threaded_mainloop_signal(loop, 0);
			return;
		}
		monitors[i->index] = text(i->monitor_source_name);
		if (normal_output == text(i->name)) {
			output_name = text(i->description);
			output_port = i->active_port ? text(i->active_port->name) : "";
			output_form = text(pa_proplist_gets(i->proplist, PA_PROP_DEVICE_FORM_FACTOR));
		}
	}, nullptr));
	finish(pa_context_get_source_info_list(context, [](pa_context *, const pa_source_info *i, int end, void *) {
		if (end || !i) {
			pa_threaded_mainloop_signal(loop, 0);
			return;
		}
		if (i->monitor_of_sink == PA_INVALID_INDEX) {
			found_inputs.push_back({text(i->name), text(i->description)});
		}
	}, nullptr));
	finish(pa_context_get_sink_input_info_list(context, [](pa_context *, const pa_sink_input_info *i, int end, void *) {
		if (end || !i) {
			pa_threaded_mainloop_signal(loop, 0);
			return;
		}
		std::string pid = text(pa_proplist_gets(i->proplist, PA_PROP_APPLICATION_PROCESS_ID));
		std::string name = text(pa_proplist_gets(i->proplist, PA_PROP_APPLICATION_NAME));
		if (name.empty() || pid == std::to_string(getpid())) {
			return;
		}
		App &a = found_apps[name];
		if (a.name.empty() || (!a.playing && !i->corked)) {
			a.name = name;
			a.playing = !i->corked;
			a.stream = i->index;
			a.sink = i->sink;
		}
	}, nullptr));
	pa_threaded_mainloop_unlock(loop);
	return true;
}

void system_start() {}

void system_stay_loaded() {
	Dl_info info;
	if (dladdr((void *)system_stay_loaded, &info)) {
		dlopen(info.dli_fname, RTLD_NOW | RTLD_NODELETE);
	}
}

std::string system_signature(const Source &s) {
	std::lock_guard<std::mutex> hold(server_lock);
	if (!look()) {
		return "no sound server";
	}
	if (s.kind == "input") {
		std::string want = s.name.empty() ? normal_input : s.name;
		bool here = std::any_of(found_inputs.begin(), found_inputs.end(), [&](const Input &i) { return i.id == want; });
		return here ? want : "gone";
	}
	if (s.kind == "app") {
		auto a = found_apps.find(s.name);
		return a == found_apps.end() ? "closed" : std::to_string(a->second.stream) + " " + std::to_string(a->second.sink);
	}
	return normal_output;
}

static void heard(pa_stream *stream, size_t, void *data) {
	Source &s = *(Source *)data;
	while (pa_stream_readable_size(stream) > 0) {
		const void *sound = nullptr;
		size_t size = 0;
		if (pa_stream_peek(stream, &sound, &size) < 0 || size == 0) {
			break;
		}
		if (sound) {
			s.feed((const float *)sound, (const float *)sound + 1, 2, (int)(size / 8));
		}
		pa_stream_drop(stream);
	}
}

bool system_open(Source &s) {
	std::lock_guard<std::mutex> hold(server_lock);
	if (!look()) {
		s.error = "no sound server";
		s.state = FAILED;
		return false;
	}
	std::string from;
	uint32_t only = PA_INVALID_INDEX;
	if (s.kind == "input") {
		from = s.name.empty() ? normal_input : s.name;
		if (!std::any_of(found_inputs.begin(), found_inputs.end(), [&](const Input &i) { return i.id == from; })) {
			s.error = "not connected";
			s.state = FAILED;
			return false;
		}
	} else if (s.kind == "app") {
		auto a = found_apps.find(s.name);
		if (a == found_apps.end()) {
			s.error = "app is not open";
			s.state = WAITING;
			return false;
		}
		from = monitors[a->second.sink];
		only = a->second.stream;
	} else {
		from = normal_output + ".monitor";
	}
	pa_threaded_mainloop_lock(loop);
	pa_sample_spec format = {PA_SAMPLE_FLOAT32NE, 48000, 2};
	pa_stream *stream = pa_stream_new(context, "Afterglow listens", &format, nullptr);
	bool ok = stream != nullptr;
	if (ok) {
		pa_stream_set_read_callback(stream, heard, &s);
		pa_stream_set_state_callback(stream, [](pa_stream *, void *) { pa_threaded_mainloop_signal(loop, 0); }, nullptr);
		if (only != PA_INVALID_INDEX) {
			pa_stream_set_monitor_stream(stream, only);
		}
		pa_buffer_attr room;
		memset(&room, 0xff, sizeof(room));
		room.fragsize = 48000 * 8 / 50;   // 20 ms at a time
		ok = pa_stream_connect_record(stream, from.c_str(), &room, (pa_stream_flags_t)(PA_STREAM_ADJUST_LATENCY | PA_STREAM_DONT_MOVE)) >= 0;
		while (ok && pa_stream_get_state(stream) == PA_STREAM_CREATING) {
			pa_threaded_mainloop_wait(loop);
		}
		ok = ok && pa_stream_get_state(stream) == PA_STREAM_READY;
		if (!ok) {
			pa_stream_set_state_callback(stream, nullptr, nullptr);
			pa_stream_set_read_callback(stream, nullptr, nullptr);
			pa_stream_disconnect(stream);
			pa_stream_unref(stream);
		} else {
			pa_stream_set_state_callback(stream, [](pa_stream *st, void *data) {
				if (!PA_STREAM_IS_GOOD(pa_stream_get_state(st))) {
					((Source *)data)->lost = true;
				}
				pa_threaded_mainloop_signal(loop, 0);
			}, &s);
		}
	}
	pa_threaded_mainloop_unlock(loop);
	s.rate = 48000;
	s.silence_has_no_data = true;
	if (!ok) {
		s.error = "the sound server refused";
		s.state = FAILED;
		return false;
	}
	s.system = stream;
	return true;
}

void system_close(Source &s) {
	std::lock_guard<std::mutex> hold(server_lock);
	pa_stream *stream = (pa_stream *)s.system;
	if (!stream || !loop) {
		return;
	}
	pa_threaded_mainloop_lock(loop);
	pa_stream_set_state_callback(stream, nullptr, nullptr);
	pa_stream_set_read_callback(stream, nullptr, nullptr);
	pa_stream_disconnect(stream);
	pa_stream_unref(stream);
	pa_threaded_mainloop_unlock(loop);
}

bool system_on_battery() {
	// On a laptop, one of the batteries says "Discharging" while it is not plugged in
	for (const char *n : {"BAT0", "BAT1", "BAT2", "BATT", "battery"}) {
		std::ifstream f(std::string("/sys/class/power_supply/") + n + "/status");
		std::string word;
		if (f >> word && word == "Discharging") {
			return true;
		}
	}
	return false;
}

bool system_something_plays() {
	std::lock_guard<std::mutex> hold(server_lock);
	return look() && std::any_of(found_apps.begin(), found_apps.end(), [](const std::pair<const std::string, App> &a) { return a.second.playing; });
}

std::string system_inputs() {
	std::lock_guard<std::mutex> hold(server_lock);
	look();
	std::string out = "{\"apps\":[";
	bool first = true;
	for (auto &a : found_apps) {
		out += std::string(first ? "" : ",") + "{\"id\":" + quote(a.first) + ",\"name\":" + quote(a.second.name) + ",\"playing\":" + (a.second.playing ? "true" : "false") + "}";
		first = false;
	}
	out += "],\"inputs\":[";
	first = true;
	for (auto &i : found_inputs) {
		out += std::string(first ? "" : ",") + "{\"id\":" + quote(i.id) + ",\"name\":" + quote(i.name) + ",\"normal\":" + (i.id == normal_input ? "true" : "false") + "}";
		first = false;
	}
	std::string where = output_port + " " + output_form;
	std::string kind = where.find("headphone") != std::string::npos || where.find("headset") != std::string::npos ? "headphones"
			: normal_output.find("bluez") != std::string::npos ? "bluetooth"
			: where.find("speaker") != std::string::npos ? "speakers"
														 : "unknown";
	return out + "],\"output\":{\"name\":" + quote(output_name) + ",\"kind\":" + quote(kind) + "}}";
}

std::string system_permission(const std::string &, bool) {
	return "unknown";
}

// ---- What is playing? (MPRIS) ----

static std::mutex media_lock;
static std::thread media_thread;
static std::atomic<bool> want_media{false};
static Playing now_playing;
static bool media_known = false;
static int64_t media_time = 0;
static std::string cover_file;
static std::vector<std::string> pressed;
static const char *PLAYER = "org.mpris.MediaPlayer2.Player";
static const char *PLACE = "/org/mpris/MediaPlayer2";

static DBusMessage *ask_bus(DBusConnection *bus, DBusMessage *question) {
	DBusMessage *answer = dbus_connection_send_with_reply_and_block(bus, question, 1000, nullptr);
	dbus_message_unref(question);
	return answer;
}

static std::string read_text(DBusMessageIter *at) {
	int kind = dbus_message_iter_get_arg_type(at);
	if (kind == DBUS_TYPE_STRING || kind == DBUS_TYPE_OBJECT_PATH) {
		const char *s = nullptr;
		dbus_message_iter_get_basic(at, &s);
		return text(s);
	}
	if (kind == DBUS_TYPE_ARRAY) {   // several artists
		std::string all;
		DBusMessageIter in;
		dbus_message_iter_recurse(at, &in);
		while (dbus_message_iter_get_arg_type(&in) == DBUS_TYPE_STRING) {
			all += (all.empty() ? "" : ", ") + read_text(&in);
			dbus_message_iter_next(&in);
		}
		return all;
	}
	return "";
}

static double read_number(DBusMessageIter *at) {
	DBusBasicValue v;
	memset(&v, 0, sizeof(v));
	switch (dbus_message_iter_get_arg_type(at)) {
		case DBUS_TYPE_INT64:
			dbus_message_iter_get_basic(at, &v);
			return (double)v.i64;
		case DBUS_TYPE_UINT64:
			dbus_message_iter_get_basic(at, &v);
			return (double)v.u64;
		case DBUS_TYPE_INT32:
			dbus_message_iter_get_basic(at, &v);
			return (double)v.i32;
		case DBUS_TYPE_DOUBLE:
			dbus_message_iter_get_basic(at, &v);
			return v.dbl;
		default:
			return 0;
	}
}

// Walks through a list of "name: value" and calls take for each
template <typename F>
static void each(DBusMessageIter *list, F take) {
	if (dbus_message_iter_get_arg_type(list) != DBUS_TYPE_ARRAY) {
		return;
	}
	DBusMessageIter row, pair, value;
	dbus_message_iter_recurse(list, &row);
	while (dbus_message_iter_get_arg_type(&row) == DBUS_TYPE_DICT_ENTRY) {
		dbus_message_iter_recurse(&row, &pair);
		std::string key = read_text(&pair);
		dbus_message_iter_next(&pair);
		if (dbus_message_iter_get_arg_type(&pair) == DBUS_TYPE_VARIANT) {
			dbus_message_iter_recurse(&pair, &value);
			take(key, &value);
		}
		dbus_message_iter_next(&row);
	}
}

static std::vector<std::string> players(DBusConnection *bus) {
	std::vector<std::string> names;
	DBusMessage *answer = ask_bus(bus, dbus_message_new_method_call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "ListNames"));
	DBusMessageIter at, in;
	if (answer && dbus_message_iter_init(answer, &at) && dbus_message_iter_get_arg_type(&at) == DBUS_TYPE_ARRAY) {
		dbus_message_iter_recurse(&at, &in);
		while (dbus_message_iter_get_arg_type(&in) == DBUS_TYPE_STRING) {
			std::string name = read_text(&in);
			if (name.find("org.mpris.MediaPlayer2.") == 0 && name.find("playerctld") == std::string::npos) {
				names.push_back(name);
			}
			dbus_message_iter_next(&in);
		}
	}
	if (answer) {
		dbus_message_unref(answer);
	}
	return names;
}

static bool facts(DBusConnection *bus, const std::string &player, Playing &p, std::string &picture) {
	DBusMessage *question = dbus_message_new_method_call(player.c_str(), PLACE, "org.freedesktop.DBus.Properties", "GetAll");
	dbus_message_append_args(question, DBUS_TYPE_STRING, &PLAYER, DBUS_TYPE_INVALID);
	DBusMessage *answer = ask_bus(bus, question);
	if (!answer) {
		return false;
	}
	DBusMessageIter at;
	if (dbus_message_get_type(answer) == DBUS_MESSAGE_TYPE_METHOD_RETURN && dbus_message_iter_init(answer, &at)) {
		each(&at, [&](const std::string &key, DBusMessageIter *value) {
			if (key == "PlaybackStatus") {
				p.playing = read_text(value) == "Playing";
			} else if (key == "Position") {
				p.position = read_number(value) / 1e6;
			} else if (key == "Metadata") {
				each(value, [&](const std::string &name, DBusMessageIter *v) {
					if (name == "xesam:title") {
						p.title = read_text(v);
					} else if (name == "xesam:artist") {
						p.artist = read_text(v);
					} else if (name == "xesam:album") {
						p.album = read_text(v);
					} else if (name == "mpris:length") {
						p.duration = read_number(v) / 1e6;
					} else if (name == "mpris:artUrl") {
						picture = read_text(v);
					}
				});
			}
		});
	}
	dbus_message_unref(answer);
	p.app = player.substr(23);
	p.by = "mpris";
	return !p.title.empty();
}

static std::string file_from(const std::string &url) {
	if (url.find("file://") != 0) {
		return "";   // pictures on the internet are left alone: Afterglow does not go online for them
	}
	std::string out;
	for (size_t i = 7; i < url.size(); i++) {
		if (url[i] == '%' && i + 2 < url.size()) {
			out += (char)strtol(url.substr(i + 1, 2).c_str(), nullptr, 16);
			i += 2;
		} else {
			out += url[i];
		}
	}
	return out;
}

static void watch_media() {
	DBusConnection *bus = nullptr;
	std::string chosen;
	int count = 0;
	while (want_media) {
		if (bus && !dbus_connection_get_is_connected(bus)) {
			dbus_connection_unref(bus);
			bus = nullptr;
		}
		if (!bus) {
			bus = dbus_bus_get_private(DBUS_BUS_SESSION, nullptr);
			if (bus) {
				dbus_connection_set_exit_on_disconnect(bus, FALSE);
			}
		}
		if (bus) {
			std::vector<std::string> keys;
			double position = 0;
			{
				std::lock_guard<std::mutex> hold(media_lock);
				keys.swap(pressed);
				position = now_playing.position + (now_playing.playing ? (now_ms() - media_time) / 1000.0 : 0.0);
			}
			for (auto &key : keys) {
				if (chosen.empty()) {
					break;
				}
				static const std::map<std::string, const char *> words = {{"play", "Play"}, {"pause", "Pause"}, {"toggle", "PlayPause"}, {"next", "Next"}, {"previous", "Previous"}};
				auto word = words.find(key);
				DBusMessage *m = nullptr;
				if (word != words.end()) {
					m = dbus_message_new_method_call(chosen.c_str(), PLACE, PLAYER, word->second);
				} else if (key.find("seek ") == 0) {
					m = dbus_message_new_method_call(chosen.c_str(), PLACE, PLAYER, "Seek");
					dbus_int64_t by = (dbus_int64_t)((atof(key.c_str() + 5) - position) * 1e6);
					dbus_message_append_args(m, DBUS_TYPE_INT64, &by, DBUS_TYPE_INVALID);
				}
				if (m) {
					DBusMessage *answer = ask_bus(bus, m);
					if (answer) {
						dbus_message_unref(answer);
					}
				}
			}
			// The player that plays wins. Otherwise stay with the last one
			Playing best;
			std::string picture, best_name;
			for (auto &name : players(bus)) {
				Playing p;
				std::string art;
				if (facts(bus, name, p, art) && (best_name.empty() || (p.playing && !best.playing) || (p.playing == best.playing && name == chosen))) {
					best = p;
					best_name = name;
					picture = file_from(art);
				}
			}
			chosen = best_name;
			std::lock_guard<std::mutex> hold(media_lock);
			if (picture != cover_file) {
				cover_file = picture;
				count++;
			}
			best.cover = count;
			now_playing = best;
			media_known = !best_name.empty();
			media_time = now_ms();
		}
		for (int i = 0; i < 10 && want_media; i++) {
			usleep(50000);
			std::lock_guard<std::mutex> hold(media_lock);
			if (!pressed.empty()) {
				break;
			}
		}
	}
	if (bus) {
		dbus_connection_close(bus);
		dbus_connection_unref(bus);
	}
}

void system_media_start(const std::string &) {
	if (!want_media.exchange(true)) {
		dbus_threads_init_default();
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
	std::string file;
	{
		std::lock_guard<std::mutex> hold(media_lock);
		file = cover_file;
	}
	if (file.empty()) {
		return false;
	}
	std::ifstream in(file, std::ios::binary);
	data.assign(std::istreambuf_iterator<char>(in), std::istreambuf_iterator<char>());
	return !data.empty() && data.size() < (1 << 24);
}

void system_press(const std::string &what) {
	std::lock_guard<std::mutex> hold(media_lock);
	pressed.push_back(what);
}

// ---- Opens MP3, FLAC, M4A, WAV with GStreamer. It is loaded only if this computer has it ----

bool system_decode(const std::string &path, std::vector<uint8_t> &data, std::string &error) {
	static void *gst = dlopen("libgstreamer-1.0.so.0", RTLD_NOW | RTLD_GLOBAL);
	static void *sink = dlopen("libgstapp-1.0.so.0", RTLD_NOW | RTLD_GLOBAL);
	static void *objects = dlopen("libgobject-2.0.so.0", RTLD_NOW | RTLD_GLOBAL);
	if (!gst || !sink || !objects) {
		error = "GStreamer is missing";
		return false;
	}
	auto init = (int (*)(int *, char ***, void **))dlsym(gst, "gst_init_check");
	auto parse = (void *(*)(const char *, void **))dlsym(gst, "gst_parse_launch");
	auto by_name = (void *(*)(void *, const char *))dlsym(gst, "gst_bin_get_by_name");
	auto set_state = (int (*)(void *, int))dlsym(gst, "gst_element_set_state");
	auto pull = (void *(*)(void *))dlsym(sink, "gst_app_sink_pull_sample");
	auto buffer_of = (void *(*)(void *))dlsym(gst, "gst_sample_get_buffer");
	auto size_of = (size_t(*)(void *))dlsym(gst, "gst_buffer_get_size");
	auto extract = (size_t(*)(void *, size_t, void *, size_t))dlsym(gst, "gst_buffer_extract");
	auto drop = (void (*)(void *))dlsym(gst, "gst_mini_object_unref");
	auto unref = (void (*)(void *))dlsym(objects, "g_object_unref");
	auto set = (void (*)(void *, const char *, ...))dlsym(objects, "g_object_set");
	if (!init || !parse || !by_name || !set_state || !pull || !buffer_of || !size_of || !extract || !drop || !unref || !set || !init(nullptr, nullptr, nullptr)) {
		error = "GStreamer is too old";
		return false;
	}
	void *line = parse("filesrc name=from ! decodebin ! audioconvert ! audioresample ! audio/x-raw,format=S16LE,channels=2,rate=48000,layout=interleaved ! appsink name=to sync=false max-buffers=64", nullptr);
	if (!line) {
		error = "GStreamer parts are missing";
		return false;
	}
	void *from = by_name(line, "from"), *to = by_name(line, "to");
	set(from, "location", path.c_str(), nullptr);
	set_state(line, 4);   // play
	uint32_t rate = 48000;
	data.resize(4);
	memcpy(data.data(), &rate, 4);
	while (void *sample = pull(to)) {   // nothing more comes at the end, or after an error
		if (void *buffer = buffer_of(sample)) {
			size_t size = size_of(buffer), at = data.size();
			data.resize(at + size);
			extract(buffer, 0, data.data() + at, size);
		}
		drop(sample);
	}
	set_state(line, 1);   // off
	unref(from);
	unref(to);
	unref(line);
	return data.size() > 4;
}
}
