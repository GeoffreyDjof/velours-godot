#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
touch build/.gdignore
exec godot --windowed --fixed-fps 60 res://qa/Capture.tscn -- "$@"
