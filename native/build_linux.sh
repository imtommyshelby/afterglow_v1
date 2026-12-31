#!/bin/sh
# Builds the Linux part. Needs: g++, pkg-config, libpulse-dev, libdbus-1-dev. It works with PulseAudio and with PipeWire.
set -e
cd "$(dirname "$0")"
OUT=../addons/afterglow_sound/linux
mkdir -p "$OUT"
g++ -std=c++17 -O2 -fPIC -shared -fvisibility=hidden -Wall -static-libstdc++ -static-libgcc -o "$OUT/libafterglow_sound.so" \
	godot.cpp core.cpp linux.cpp $(pkg-config --cflags --libs libpulse dbus-1) -ldl -pthread
echo "built $OUT/libafterglow_sound.so"
