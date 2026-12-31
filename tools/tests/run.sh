#!/bin/sh
# Runs one test in a copy of the project with its own save folder, so your own city stays untouched.
# Use: tools/tests/run.sh <test without .gd> [words for the test]. Options: APP=1 starts it as build/Afterglow.app (may hear the computer),
# NAME=x gives the copy another name (to run the same test twice at once), FLAGS="--headless" goes to Godot.
HERE="$(cd "$(dirname "$0")" && pwd)"; SRC="$(cd "$HERE/../.." && pwd)"
TMP="${AFTERGLOW_TMP:-${TMPDIR:-/tmp}/afterglow_tests}"; T="$1"; N="${NAME:-$1}"; shift
GODOT="${GODOT:-$HOME/Downloads/Godot_mono.app/Contents/MacOS/Godot}"; D="$TMP/$N"
mkdir -p "$D"
rsync -a --delete --exclude .git --exclude references --exclude .godot --exclude tools --exclude native --exclude build --exclude docs "$SRC"/ "$D"/
rsync -a --exclude editor "$SRC/.godot/" "$D/.godot/"   # the imported models and pictures must be the newest ones
cp "$HERE/$T.gd" "$D/test_now.gd"
grep -q afterglow_sound "$D/.godot/extension_list.cfg" 2>/dev/null || echo "res://addons/afterglow_sound/sound.gdextension" >> "$D/.godot/extension_list.cfg"
sed -i.bak "s/config\/name=\"Afterglow\"/config\/name=\"AfterglowProbe$N\"/" "$D/project.godot"; rm "$D/project.godot.bak"
sed -i.bak "s#OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)#\"$TMP\"#" "$D/main.gd"; rm "$D/main.gd.bak"   # test postcards must not replace yours
printf '\n[autoload]\n\nTest="*res://test_now.gd"\n' >> "$D/project.godot"
[ -n "$KEEP" ] || rm -rf "$HOME/Library/Application Support/Godot/app_userdata/AfterglowProbe$N"
if [ -n "$APP" ]; then
	rm -f "$D/log.txt"
	open -n "$SRC/build/Afterglow.app" --args $FLAGS --log-file "$D/log.txt" --path "$D" -- "$TMP" "$@"
	for i in $(seq 1 ${WAIT:-60}); do sleep 1; grep -q "^END" "$D/log.txt" 2>/dev/null && break; done
	cat "$D/log.txt"
else
	perl -e "alarm ${WAIT:-60}; exec @ARGV" "$GODOT" $FLAGS --path "$D" -- "$TMP" "$@" 2>&1
fi | grep -vE '^$|Godot Engine v|^(Metal|Vulkan|OpenGL) |^END'
