// Checks the parts that need no sound card. Run: native/test.sh
#include "core.h"
#include <chrono>
#include <cmath>
#include <cstdio>
#include <cstdlib>
using namespace sound;
int main() {
	int wrong = 0;
	std::vector<float> l(WINDOW), r(WINDOW);
	// Sung notes from a low man's voice to a high child's voice, with overtones, breath and vibrato
	for (int rate : {16000, 44100, 48000, 96000}) {
		for (float hz = 82; hz < 900; hz *= 1.06f) {
			for (int kind = 0; kind < 3; kind++) {
				double phase = 0;
				for (int i = 0; i < WINDOW; i++) {
					phase += 2 * M_PI * hz / rate;
					double v = kind == 0 ? sin(phase) : kind == 1 ? sin(phase) * .4 + sin(2 * phase) * .8 + sin(3 * phase) * .5 + sin(4 * phase) * .2 : fmod(phase / (2 * M_PI), 1.0) - .5;
					l[i] = (float)(v * .1 + ((rand() % 2000) / 1000.0 - 1) * .008);
				}
				if (rate == 96000 && hz < 100) continue;   // the window is too short there
				float clear, found = pitch(l.data(), WINDOW, rate, &clear);
				if (std::fabs(12 * log2(found / hz)) > .35 || clear < .6) {
					wrong++;
					printf("pitch %d Hz kind %d: %.1f heard as %.1f (%.2f)\n", rate, kind, hz, found, clear);
				}
			}
		}
	}
	for (float &v : l) v = ((rand() % 2000) / 1000.0f - 1) * .1f;
	float clear, note = pitch(l.data(), WINDOW, 48000, &clear);
	printf("noise: %.0f Hz, clear %.2f (should be under .6)\n", note, clear);
	wrong += clear > .6f;
	float bands[4];
	auto t = std::chrono::steady_clock::now();
	for (int i = 0; i < 1000; i++) hear(l.data(), r.data(), 48000, bands);
	double a = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t).count() / 1000;
	t = std::chrono::steady_clock::now();
	for (int i = 0; i < 1000; i++) pitch(l.data(), WINDOW, 48000, &clear);
	double b = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t).count() / 1000;
	printf("one look: bands %.3f ms, pitch %.3f ms\nwrong: %d\n", a, b, wrong);
	return wrong > 0;
}
