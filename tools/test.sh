#!/usr/bin/env bash
# Import, then run headless tests. Usage: tools/test.sh [area ...]
set -uo pipefail
cd "$(dirname "$0")/.."
log=$(mktemp); trap 'rm -f "$log"' EXIT
timeout 600 godot --headless --import >"$log" 2>&1
timeout 900 godot --headless -s tests/runner.gd -- "$@" >>"$log" 2>&1; code=$?
grep -vE '^(Godot Engine|$|\[|.*(update_scripts_classes|first_scan|loading_editor|reimport))' "$log"
if grep -qE 'SCRIPT ERROR|Parse Error|Compile Error' "$log"; then echo "SCRIPT ERRORS FOUND"; exit 1; fi
exit $code
