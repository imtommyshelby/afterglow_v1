#define _USE_MATH_DEFINES
#include "core.h"
#include <algorithm>
#include <chrono>
#include <cmath>
#include <condition_variable>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <mutex>
#include <thread>

namespace sound {

int64_t now_ms() {
	return std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count();
}

std::string quote(const std::string &text) {
	std::string out = "\"";
	for (unsigned char c : text) {
		if (c == '"' || c == '\\') {
			out += '\\';
			out += (char)c;
		} else if (c < 32) {
			char code[8];
			snprintf(code, sizeof(code), "\\u%04x", c);
			out += code;
		} else {
			out += (char)c;
		}
	}
	return out + "\"";
}

void Ring::add(const float *l, const float *r, int step, int count) {
	uint64_t at = written.load(std::memory_order_relaxed);
	for (int i = 0; i < count; i++) {
		int k = (int)((at + i) & (SIZE - 1));
		left[k].store(l[i * step], std::memory_order_relaxed);
		right[k].store(r[i * step], std::memory_order_relaxed);
	}
	written.store(at + count, std::memory_order_release);
}

bool Ring::last(float *l, float *r, int count) const {
	uint64_t at = written.load(std::memory_order_acquire);
	if (at < (uint64_t)count) {
		return false;
	}
	for (int i = 0; i < count; i++) {
		int k = (int)((at - count + i) & (SIZE - 1));
		l[i] = left[k].load(std::memory_order_relaxed);
		r[i] = right[k].load(std::memory_order_relaxed);
	}
	return true;
}

void Source::feed(const float *l, const float *r, int step, int count) {
	if (count <= 0) {
		return;
	}
	ring.add(l, r, step, count);
	int64_t t = now_ms();
	last_data = t;
	for (int i = 0; i < count; i += 8) {
		if (std::fabs(l[i * step]) > 1e-6f || std::fabs(r[i * step]) > 1e-6f) {
			last_loud = t;
			break;
		}
	}
}

// ---- How loud are bass, mids and highs? The same scale as Godot's own analyser, so ear.gd hears both alike ----

static std::vector<float> band_edges = {25, 150, 300, 2000, 4000, 12000, 25, 12000};
static std::mutex band_lock;

void set_bands(const std::vector<float> &edges) {
	if (edges.size() == 8) {
		std::lock_guard<std::mutex> hold(band_lock);
		band_edges = edges;
	}
}

// Two real signals at once: left goes in as the real part, right as the imaginary part
static void fourier(float *re, float *im, int n) {
	for (int i = 1, j = 0; i < n; i++) {
		int bit = n >> 1;
		for (; j & bit; bit >>= 1) {
			j ^= bit;
		}
		j ^= bit;
		if (i < j) {
			std::swap(re[i], re[j]);
			std::swap(im[i], im[j]);
		}
	}
	static float turn_re[WINDOW / 2], turn_im[WINDOW / 2];
	static bool ready = false;
	if (!ready) {
		for (int i = 0; i < WINDOW / 2; i++) {
			turn_re[i] = (float)std::cos(2.0 * M_PI * i / WINDOW);
			turn_im[i] = (float)-std::sin(2.0 * M_PI * i / WINDOW);
		}
		ready = true;
	}
	for (int size = 2; size <= n; size <<= 1) {
		int half = size / 2, jump = n / size;
		for (int i = 0; i < n; i += size) {
			for (int k = 0; k < half; k++) {
				float wr = turn_re[k * jump], wi = turn_im[k * jump];
				float a = re[i + k + half] * wr - im[i + k + half] * wi;
				float b = re[i + k + half] * wi + im[i + k + half] * wr;
				re[i + k + half] = re[i + k] - a;
				im[i + k + half] = im[i + k] - b;
				re[i + k] += a;
				im[i + k] += b;
			}
		}
	}
}

void hear(const float *l, const float *r, int rate, float *bands) {
	static thread_local std::vector<float> re(WINDOW), im(WINDOW);
	for (int i = 0; i < WINDOW; i++) {
		float w = (float)(0.5 - 0.5 * std::cos(2.0 * M_PI * i / WINDOW));
		re[i] = l[i] * w;
		im[i] = r[i] * w;
	}
	fourier(re.data(), im.data(), WINDOW);
	std::vector<float> edges;
	{
		std::lock_guard<std::mutex> hold(band_lock);
		edges = band_edges;
	}
	const int half = WINDOW / 2;
	for (int b = 0; b < 4; b++) {
		int from = std::clamp((int)(edges[b * 2] * half / (rate * 0.5f)), 0, half - 1);
		int to = std::clamp((int)(edges[b * 2 + 1] * half / (rate * 0.5f)), from, half - 1);
		float most_l = 0, most_r = 0;
		for (int k = from; k <= to; k++) {
			int o = (WINDOW - k) & (WINDOW - 1);
			float lr = 0.5f * (re[k] + re[o]), li = 0.5f * (im[k] - im[o]);
			float rr = 0.5f * (im[k] + im[o]), ri = 0.5f * (re[o] - re[k]);
			most_l = std::max(most_l, lr * lr + li * li);
			most_r = std::max(most_r, rr * rr + ri * ri);
		}
		bands[b] = std::sqrt(most_l + most_r) / half;
	}
}

// ---- Which note is somebody singing? (McLeod's method: how well does the sound match itself, shifted?) ----

float pitch(const float *mono, int count, int rate, float *clear) {
	*clear = 0.0f;
	int slim = std::max(1, rate / 12000);
	int n = count / slim;
	float lower = (float)rate / slim;
	std::vector<float> x(n);
	float average = 0;
	for (int i = 0; i < n; i++) {
		float sum = 0;
		for (int k = 0; k < slim; k++) {
			sum += mono[i * slim + k];
		}
		x[i] = sum / slim;
		average += x[i] / n;
	}
	float power = 0;
	for (float &v : x) {
		v -= average;
		power += v * v / n;
	}
	if (power < 1e-7f) {
		return 0.0f;
	}
	int longest = std::min(n / 2, (int)(lower / 70.0f)), shortest = std::max(2, (int)(lower / 1000.0f));
	std::vector<float> match(longest + 2, 0.0f);
	for (int shift = 0; shift <= longest + 1 && shift < n; shift++) {
		float same = 0, size = 0;
		for (int i = 0; i + shift < n; i++) {
			same += x[i] * x[i + shift];
			size += x[i] * x[i] + x[i + shift] * x[i + shift];
		}
		match[shift] = size > 0 ? 2.0f * same / size : 0;
	}
	// Peaks between places where the match is negative. The first one that is nearly the best is the note
	std::vector<int> peaks;
	float best = 0;
	int i = 1;
	while (i <= longest && match[i] > 0) {
		i++;
	}
	while (i <= longest) {
		while (i <= longest && match[i] <= 0) {
			i++;
		}
		int top = i;
		while (i <= longest && match[i] > 0) {
			if (match[i] > match[top]) {
				top = i;
			}
			i++;
		}
		if (top <= longest && top >= shortest) {
			peaks.push_back(top);
			best = std::max(best, match[top]);
		}
	}
	for (int top : peaks) {
		if (match[top] >= best * 0.88f && match[top] > 0.5f) {
			float a = match[top - 1], b = match[top], c = match[top + 1];
			float bend = a - 2 * b + c;
			float exact = top + (std::fabs(bend) > 1e-9f ? 0.5f * (a - c) / bend : 0.0f);
			*clear = std::min(b, 1.0f);
			return lower / exact;
		}
	}
	return 0.0f;
}

// ---- One helper thread opens inputs, watches them and opens them again when something changes ----

// These are never cleaned up, because the helper may still wait for an answer from the computer when the program ends
static std::mutex &lock = *new std::mutex;
static std::condition_variable &wake = *new std::condition_variable;
static std::map<int, std::shared_ptr<Source>> &sources = *new std::map<int, std::shared_ptr<Source>>;
static std::vector<std::shared_ptr<Source>> &leaving = *new std::vector<std::shared_ptr<Source>>;
static std::thread &helper = *new std::thread;
static bool running = false;
static std::atomic<bool> finished{false};
static int next_id = 1;

static void look_after(Source &s) {
	int64_t t = now_ms();
	if (s.system) {
		std::string signature = system_signature(s);
		// No data for a while means that the computer took the input away without telling
		bool quiet = t - std::max(s.last_data.load(), s.opened_at) > 3000 + 2000 * std::min(s.tries, 13);
		if (quiet && s.silence_has_no_data) {
			quiet = s.kind == "computer" && system_something_plays();
		}
		if (signature != s.opened_with || s.lost || quiet) {
			system_close(s);
			s.system = nullptr;
			s.lost = false;
			s.state = OPENING;
			if (quiet) {
				s.tries++;
			}
			s.next_try = t + 250;
			return;
		}
		if (t - s.last_data < 1000) {
			s.tries = 0;
		}
	}
	if (!s.system && t >= s.next_try) {
		s.state = OPENING;
		s.opened_with = system_signature(s);
		if (system_open(s)) {
			s.opened_at = now_ms();
			s.opened++;
			s.state = RUNNING;
			std::lock_guard<std::mutex> hold(lock);
			s.error = "";
		} else {
			s.system = nullptr;
			s.tries++;
			// An app that is not open yet is cheap to look for. A broken device gets more rest between tries
			s.next_try = now_ms() + (s.state == WAITING ? 800 : std::min(1000 << std::min(s.tries - 1, 3), 8000));
		}
	}
}

static void help() {
	system_start();
	std::unique_lock<std::mutex> hold(lock);
	while (running) {
		std::vector<std::shared_ptr<Source>> all, gone;
		for (auto &s : sources) {
			all.push_back(s.second);
		}
		gone.swap(leaving);
		hold.unlock();
		for (auto &s : gone) {
			if (s->system) {
				system_close(*s);
				s->system = nullptr;
			}
		}
		for (auto &s : all) {
			if (!s->closing) {
				look_after(*s);
			}
		}
		hold.lock();
		if (running && leaving.empty()) {
			wake.wait_for(hold, std::chrono::milliseconds(sources.empty() ? 3000 : 400));
		}
	}
	for (auto &s : sources) {
		leaving.push_back(s.second);
	}
	sources.clear();
	auto gone = leaving;
	leaving.clear();
	hold.unlock();
	for (auto &s : gone) {
		if (s->system) {
			system_close(*s);
			s->system = nullptr;
		}
	}
	finished = true;
	wake.notify_all();
}

static void start_helper() {
	if (!running) {
		running = true;
		finished = false;
		helper = std::thread(help);
	}
}

void stop_everything() {
	{
		std::lock_guard<std::mutex> hold(lock);
		if (!running) {
			return;
		}
		running = false;
	}
	wake.notify_all();
	// While the computer still asks "may Afterglow listen?", the helper is stuck. Do not make the user wait for it
	{
		std::unique_lock<std::mutex> hold(lock);
		wake.wait_for(hold, std::chrono::milliseconds(1500), [] { return finished.load(); });
	}
	if (helper.joinable()) {
		if (finished) {
			helper.join();
		} else {
			system_stay_loaded();
			helper.detach();
		}
	}
	system_media_stop();
}

static std::shared_ptr<Source> find(const std::string &id) {
	std::lock_guard<std::mutex> hold(lock);
	auto f = sources.find(atoi(id.c_str()));
	return f == sources.end() ? nullptr : f->second;
}

static std::string number(double v) {
	char text[32];
	snprintf(text, sizeof(text), "%.7g", v);
	// Some countries write a comma here
	for (char *c = text; *c; c++) {
		if (*c == ',') {
			*c = '.';
		}
	}
	return std::isfinite(v) ? text : "0";
}

// Everything Godot asks for goes through here. Answers are JSON, or a plain word
std::string ask(const std::string &what, const std::string &value) {
	if (what == "version") {
		return "1";
	}
	if (what == "bands") {
		std::vector<float> edges;
		const char *at = value.c_str();
		while (*at) {
			char *end;
			edges.push_back((float)strtod(at, &end));
			if (end == at) {
				break;
			}
			at = *end ? end + 1 : end;
		}
		set_bands(edges);
		return "";
	}
	if (what == "open") {
		auto s = std::make_shared<Source>();
		size_t cut = value.find(':');
		s->kind = value.substr(0, cut);
		s->name = cut == std::string::npos ? "" : value.substr(cut + 1);
		if (s->kind != "computer" && s->kind != "app" && s->kind != "input") {
			return "0";
		}
		{
			std::lock_guard<std::mutex> hold(lock);
			s->id = next_id++;
			s->state = OPENING;
			sources[s->id] = s;
			start_helper();
		}
		wake.notify_all();
		return std::to_string(s->id);
	}
	if (what == "close") {
		auto s = find(value);
		if (s) {
			std::lock_guard<std::mutex> hold(lock);
			s->closing = true;
			sources.erase(s->id);
			leaving.push_back(s);
		}
		wake.notify_all();
		return "";
	}
	if (what == "hear") {
		auto s = find(value);
		if (!s) {
			return "";
		}
		float l[WINDOW], r[WINDOW], bands[4] = {0, 0, 0, 0};
		int64_t t = now_ms();
		// Old sound is not music any more
		if (s->state == RUNNING && t - s->last_data < 300 && s->ring.last(l, r, WINDOW)) {
			hear(l, r, s->rate, bands);
		}
		std::string out = "[";
		for (float b : bands) {
			out += number(b) + ",";
		}
		return out + std::to_string(s->state) + "," + std::to_string(s->last_loud ? t - s->last_loud : -1) + "," + std::to_string(s->opened) + "]";
	}
	if (what == "pitch") {
		auto s = find(value);
		if (!s) {
			return "";
		}
		float l[WINDOW], r[WINDOW], clear = 0, note = 0, loud = 0;
		if (s->state == RUNNING && now_ms() - s->last_data < 300 && s->ring.last(l, r, WINDOW)) {
			for (int i = 0; i < WINDOW; i++) {
				l[i] = 0.5f * (l[i] + r[i]);
				loud += l[i] * l[i] / WINDOW;
			}
			note = pitch(l, WINDOW, s->rate, &clear);
		}
		return "[" + number(note) + "," + number(clear) + "," + number(std::sqrt(loud)) + "]";
	}
	if (what == "error") {
		auto s = find(value);
		std::lock_guard<std::mutex> hold(lock);
		return s ? s->error : "";
	}
	if (what == "lose") {   // for tests: as if the input was pulled out
		auto s = find(value);
		if (s) {
			s->lost = true;
		}
		return "";
	}
	if (what == "inputs") {
		return system_inputs();
	}
	if (what == "battery") {
		return system_on_battery() ? "1" : "0";
	}
	if (what == "something plays") {
		return system_something_plays() ? "yes" : "no";
	}
	if (what == "permission") {
		return system_permission(value, false);
	}
	if (what == "ask permission") {
		return system_permission(value, true);
	}
	if (what == "media start") {
		system_media_start(value);
		return "";
	}
	if (what == "media stop") {
		system_media_stop();
		return "";
	}
	if (what == "media") {
		Playing p;
		if (!system_media(p)) {
			return "";
		}
		return "{\"title\":" + quote(p.title) + ",\"artist\":" + quote(p.artist) + ",\"album\":" + quote(p.album) + ",\"app\":" + quote(p.app) +
				",\"by\":" + quote(p.by) + ",\"playing\":" + (p.playing ? "true" : "false") + ",\"position\":" + number(p.position) +
				",\"duration\":" + number(p.duration) + ",\"cover\":" + std::to_string(p.cover) + "}";
	}
	if (what == "press") {
		system_press(value);
		return "";
	}
	return "";
}

bool bytes(const std::string &what, const std::string &value, std::vector<uint8_t> &data) {
	if (what == "cover") {
		return system_cover(data);
	}
	if (what == "decode") {
		std::string error;
		return system_decode(value, data, error);
	}
	return false;
}
}
