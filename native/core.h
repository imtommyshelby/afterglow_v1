// Afterglow's sound extension. This part is the same on every computer.
// It keeps the last second of sound from each input, works out how loud bass, mids and highs are, finds the pitch of a
// voice, and reopens an input by itself when headphones or speakers change. Sound is never written to disk or sent anywhere.
#pragma once
#include <atomic>
#include <cstdint>
#include <memory>
#include <string>
#include <vector>

namespace sound {

// The last bit of sound. One thread writes, another reads
struct Ring {
	static const int SIZE = 1 << 15;
	std::vector<std::atomic<float>> left = std::vector<std::atomic<float>>(SIZE);
	std::vector<std::atomic<float>> right = std::vector<std::atomic<float>>(SIZE);
	std::atomic<uint64_t> written{0};
	void add(const float *l, const float *r, int step, int count);
	bool last(float *l, float *r, int count) const;
};

enum State { WAITING = 0, OPENING = 1, RUNNING = 2, NO_PERMISSION = 3, FAILED = 4 };

struct Source {
	int id = 0;
	std::string kind;               // "computer", "app" or "input"
	std::string name;               // which app or which input. Empty: the normal one
	Ring ring;
	std::atomic<int> state{WAITING};
	std::atomic<int> rate{48000};
	std::atomic<int64_t> last_data{0};   // when the computer last handed over sound, even silence
	std::atomic<int64_t> last_loud{0};   // when it last was more than pure silence
	std::atomic<bool> lost{false};       // the platform noticed that the input is gone
	std::atomic<bool> closing{false};
	std::atomic<int> opened{0};          // how often it was opened. More than 1: it recovered by itself
	bool silence_has_no_data = false;    // some systems hand over nothing at all while nothing plays
	std::string opened_with;             // the devices and programs it was built on
	std::string error;
	void *system = nullptr;              // belongs to the platform file
	int tries = 0;
	int64_t next_try = 0;
	int64_t opened_at = 0;
	void feed(const float *l, const float *r, int step, int count);
};

struct Playing {
	std::string title, artist, album, app, by;
	bool playing = false;
	double position = -1.0, duration = -1.0;
	int cover = 0;                       // goes up when the picture changes
};

int64_t now_ms();
std::string quote(const std::string &text);   // as JSON

// Each platform writes these: mac.mm, windows.cpp, linux.cpp
void system_start();
void system_stay_loaded();   // keeps this code in memory until the program ends
bool system_open(Source &s);
void system_close(Source &s);
std::string system_signature(const Source &s);   // changes when a source has to be opened again
std::string system_inputs();                      // JSON: apps, inputs, output
bool system_on_battery();                         // so the city can draw fewer pictures and save power
bool system_something_plays();                    // does any other program play sound right now?
std::string system_permission(const std::string &what, bool ask);   // "yes", "no", "ask" or "unknown"
void system_media_start(const std::string &folder);
void system_media_stop();
bool system_media(Playing &p);
bool system_cover(std::vector<uint8_t> &data);
void system_press(const std::string &what);
bool system_decode(const std::string &path, std::vector<uint8_t> &data, std::string &error);

// What Godot calls
std::string ask(const std::string &what, const std::string &value);
bool bytes(const std::string &what, const std::string &value, std::vector<uint8_t> &data);
void stop_everything();

// Also used by the tests
void set_bands(const std::vector<float> &edges);
void hear(const float *l, const float *r, int rate, float *bands);   // 2048 of each, gives 4 bands
const int WINDOW = 2048;
float pitch(const float *mono, int count, int rate, float *clear);
}
