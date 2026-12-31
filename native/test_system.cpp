// An empty computer, for test.cpp
#include "core.h"
namespace sound {
void system_start() {}
void system_stay_loaded() {}
bool system_open(Source &) { return false; }
void system_close(Source &) {}
std::string system_signature(const Source &) { return ""; }
std::string system_inputs() { return "{}"; }
bool system_on_battery() { return false; }
bool system_something_plays() { return false; }
std::string system_permission(const std::string &, bool) { return "unknown"; }
void system_media_start(const std::string &) {}
void system_media_stop() {}
bool system_media(Playing &) { return false; }
bool system_cover(std::vector<uint8_t> &) { return false; }
void system_press(const std::string &) {}
bool system_decode(const std::string &, std::vector<uint8_t> &, std::string &) { return false; }
}
