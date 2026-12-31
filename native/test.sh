#!/bin/sh
cd "$(dirname "$0")" && c++ -std=c++17 -O2 -o "${TMPDIR:-/tmp}/afterglow_sound_test" test.cpp core.cpp test_system.cpp -pthread && "${TMPDIR:-/tmp}/afterglow_sound_test"
