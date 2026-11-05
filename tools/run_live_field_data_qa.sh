#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p artifacts/live-field-data/tests artifacts/live-field-data/qa/{cache,config,data}
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$PWD/artifacts/live-field-data/qa/cache}"
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$PWD/artifacts/live-field-data/qa/config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$PWD/artifacts/live-field-data/qa/data}"
godot --headless --path . --log-file "$PWD/artifacts/live-field-data/tests/live-engine.log" --audio-driver Dummy --fixed-fps 60 -s res://tests/test_live_field_data.gd > artifacts/live-field-data/tests/live-headless.log 2>&1
# These captures require an ordinary display. All snapshots render the actual Godot scene.
godot --path . --log-file "$PWD/artifacts/live-field-data/tests/rendered-1080-engine.log" --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 -s res://tests/test_live_field_data.gd > artifacts/live-field-data/tests/rendered-1080.log 2>&1
godot --path . --log-file "$PWD/artifacts/live-field-data/tests/rendered-720-engine.log" --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 -s res://tests/test_live_field_data.gd -- --720 > artifacts/live-field-data/tests/rendered-720.log 2>&1
