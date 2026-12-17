#!/usr/bin/env bash
# tools/shot.sh res://path/scene.tscn /abs/out.png [frames] [WxH] [site id]
cd "$(dirname "$0")/.."
s=${4:-1280x720}
timeout 300 xvfb-run -a -s "-screen 0 ${s}x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution "$s" res://core/shot.tscn -- "$1" "$2" "${3:-60}" ${5:-} 2>&1 | grep -vE 'V-Sync|set_use_vsync|^$|^Godot Engine|^OpenGL'
