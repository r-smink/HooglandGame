#!/usr/bin/env sh
# Exports the Windows build. Set GODOT to a Godot 4.8 binary with export templates installed.
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
godot="${GODOT:-$root/tools/godot/Godot_v4.8-stable_win64_console.exe}"
mkdir -p "$root/build/windows"
"$godot" --headless --path "$root/game" --import
# The output path comes from export_presets.cfg.
"$godot" --headless --path "$root/game" --export-release "Windows"
test -f "$root/build/windows/HooglandCity.exe"
echo "BUILD OK: build/windows/HooglandCity.exe"
