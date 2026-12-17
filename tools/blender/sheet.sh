#!/usr/bin/env bash
# Contact sheet via Godot: [ENV...] tools/blender/sheet.sh out.png "anim1,anim2" [WxH]   (see assets/dev/sheet.gd for ENV)
cd "$(dirname "$0")/../.."
[ "${IMPORT:-1}" = 1 ] && timeout 600 godot --headless --import 2>&1 | grep -E "ERROR|rror:" | head
ANIMS="$2" tools/shot.sh res://assets/dev/sheet.tscn "$PWD/shots/$1" 3 "${3:-1600x900}"
