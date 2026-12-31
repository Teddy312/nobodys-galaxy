#!/bin/sh
# Puts the test app together in a folder of its own, with the game art it borrows.
#   tools/planet_test/build.sh <empty folder>
set -e
here=$(cd "$(dirname "$0")" && pwd)
game=$here/../..
mkdir -p "$1/scripts" "$1/art"
cp -r "$game/scripts/models" "$1/scripts/"
for f in glow.gd mesh_kit.gd pixel.gd hull.gdshader; do cp "$game/scripts/$f" "$1/scripts/"; done
cp "$game/art/cockpit.png" "$1/art/"
cp "$game/icon.svg" "$here/main.gd" "$here/world.gd" "$1/"
cp "$here/project.godot.txt" "$1/project.godot"
cp "$here/export_presets.cfg.txt" "$1/export_presets.cfg"
printf '[gd_scene format=3]\n[ext_resource type="Script" path="res://main.gd" id="1"]\n[node name="Main" type="Node"]\nscript = ExtResource("1")\n' > "$1/main.tscn"
