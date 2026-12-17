#!/usr/bin/env bash
# Build build/web (release, no threads). Pass --debug for a debug build.
set -euo pipefail
cd "$(dirname "$0")/.."
mode=--export-release; [ "${1:-}" = --debug ] && mode=--export-debug
rm -rf build/web; mkdir -p build/web; touch build/.gdignore
godot --headless --import >/dev/null 2>&1 || true
godot --headless $mode Web build/web/index.html 2>&1 | grep -E 'ERROR|WARNING' || true
test -s build/web/index.wasm && test -s build/web/index.pck
touch build/web/.nojekyll
du -h build/web/index.wasm build/web/index.pck
