#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p artifacts/arc-light/final-tests artifacts/arc-light/qa/{cache,config,data}
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$PWD/artifacts/arc-light/qa/cache}"
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$PWD/artifacts/arc-light/qa/config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$PWD/artifacts/arc-light/qa/data}"
godot --headless --path . --log-file "$PWD/artifacts/arc-light/final-tests/arc-headless-engine.log" --audio-driver Dummy --fixed-fps 60 -s res://tests/test_arc_light_hud.gd > artifacts/arc-light/final-tests/arc-headless.log 2>&1
# Rendered captures need an ordinary desktop/display. No browser or local user-machine access is used by this script.
godot --path . --log-file "$PWD/artifacts/arc-light/final-tests/engine-1080.log" --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 -s res://tests/test_arc_light_hud.gd -- --capture-on-demand > artifacts/arc-light/final-tests/rendered-1080.log 2>&1
godot --path . --log-file "$PWD/artifacts/arc-light/final-tests/engine-720.log" --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 -s res://tests/test_arc_light_hud.gd -- --720 --capture-on-demand > artifacts/arc-light/final-tests/rendered-720.log 2>&1
