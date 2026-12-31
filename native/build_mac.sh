#!/bin/sh
# Builds the Mac part. Needs only Apple's command line tools: xcode-select --install
set -e
cd "$(dirname "$0")"
OUT=../addons/afterglow_sound
mkdir -p "$OUT/mac"
clang++ -std=c++17 -O2 -fobjc-arc -fvisibility=hidden -arch arm64 -arch x86_64 -mmacosx-version-min=13.0 -dynamiclib -Wall \
	-framework AppKit -framework AudioToolbox -framework AVFoundation -framework CoreAudio -framework IOKit \
	-install_name @rpath/libafterglow_sound.dylib -o "$OUT/mac/libafterglow_sound.dylib" godot.cpp core.cpp mac.mm
codesign --force --sign - "$OUT/mac/libafterglow_sound.dylib"
echo "built $OUT/mac/libafterglow_sound.dylib"

# mediaremote-adapter tells us the song title and cover (BSD 3-Clause, see its LICENSE)
M=mediaremote-adapter
F="$OUT/mac/MediaRemoteAdapter.framework"
mkdir -p "$F"
clang -dynamiclib -O2 -fobjc-arc -fvisibility=default -arch arm64 -arch x86_64 -mmacosx-version-min=11.0 -I$M/include -I$M/src \
	-framework Foundation -framework AppKit -weak_framework UniformTypeIdentifiers -install_name @rpath/MediaRemoteAdapter.framework/MediaRemoteAdapter \
	-o "$F/MediaRemoteAdapter" $M/src/adapter/*.m $M/src/private/*.m $M/src/utility/*.m
codesign --force --sign - "$F/MediaRemoteAdapter"
cp $M/bin/mediaremote-adapter.pl "$OUT/mac/"
cp $M/LICENSE "$OUT/mac/MediaRemoteAdapter-LICENSE.txt"
echo "built $F"
