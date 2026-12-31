#!/bin/sh
# Makes build/Afterglow.app for testing on this Mac: Godot itself, with Afterglow's name and the reasons macOS shows
# when it asks for permission. Use:  tools/mac_app.sh  then  open build/Afterglow.app --args --path "$PWD"
set -e
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/Downloads/Godot_mono.app}"
APP=build/Afterglow.app
[ -d "$APP" ] && { echo "$APP is already there. macOS forgets its permissions when it is made again, so delete it yourself first if you want that."; exit 0; }
mkdir -p build
touch build/.gdignore
cp -Rc "$GODOT" "$APP"
mv "$APP/Contents/MacOS/Godot" "$APP/Contents/MacOS/Afterglow"
P="$APP/Contents/Info.plist"
set_text() { /usr/libexec/PlistBuddy -c "Delete :$1" "$P" 2>/dev/null || true; /usr/libexec/PlistBuddy -c "Add :$1 string $2" "$P"; }
set_text CFBundleExecutable Afterglow
set_text CFBundleIdentifier io.github.imtommyshelby.afterglow
set_text CFBundleName Afterglow
set_text CFBundleDisplayName Afterglow
set_text NSAudioCaptureUsageDescription "Afterglow listens to the music playing on this Mac, so the city can move with it. The sound never leaves your computer."
set_text NSMicrophoneUsageDescription "Afterglow uses the microphone only for karaoke, or when you choose it as an input. The sound never leaves your computer."
set_text NSAppleEventsUsageDescription "Afterglow asks Spotify or Music which song is playing, and can pause or skip it when you press a button."
for k in CFBundleDocumentTypes UTExportedTypeDeclarations UTImportedTypeDeclarations; do /usr/libexec/PlistBuddy -c "Delete :$k" "$P" 2>/dev/null || true; done
xattr -cr "$APP"
codesign --force --deep --sign - "$APP" 2>&1 | tail -1
echo "made $APP"
