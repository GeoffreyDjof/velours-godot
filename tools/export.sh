#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
touch build/.gdignore

export_release() {
	mkdir -p "$(dirname "$2")"
	godot --headless --export-release "$1" "$2"
	test -s "$2"
}

case "${1:-all}" in
	macOS) export_release macOS build/macos/Velours.zip ;;
	Web) export_release Web build/web/index.html ;;
	all)
		export_release macOS build/macos/Velours.zip
		export_release Web build/web/index.html
		;;
	*) echo "Usage : $0 [macOS|Web|all]" >&2; exit 2 ;;
esac
