#!/bin/sh
# Loads every script and shader once, and shows their mistakes. Takes a few seconds.
HERE="$(cd "$(dirname "$0")" && pwd)"; cd "$HERE/../.."
F="$(mktemp -d)/check.gd"
cat > "$F" <<'G'
extends SceneTree
func walk(d):
	for f in DirAccess.get_files_at(d):
		if f.get_extension() in ["gd", "gdshader"]:
			load(d.path_join(f))
	for x in DirAccess.get_directories_at(d):
		if not x.begins_with(".") and x not in ["addons", "build", "tools", "native", "references", "docs"]:
			walk(d.path_join(x))
func _init():
	walk("res://")
	print("checked")
	quit()
G
OUT="$("${GODOT:-$HOME/Downloads/Godot_mono.app/Contents/MacOS/Godot}" --headless --path . -s "$F" 2>&1 | grep -E "ERROR|WARN|at: GDScript|checked" -A1 | grep -vE "^--|Godot Engine")"
echo "$OUT"
[ "$OUT" = "checked" ]
