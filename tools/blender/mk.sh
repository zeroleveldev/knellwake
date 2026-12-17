#!/usr/bin/env bash
# Run one build script and show only the interesting output: mk.sh races.py human
cd "$(dirname "$0")"; s=$1; shift
blender --background --python-exit-code 1 --python "$s" ${1:+--} "$@" 2>&1 | grep -avE "INFO|^Blender|^$|Draco"
