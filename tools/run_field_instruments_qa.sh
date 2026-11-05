#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p artifacts/wenrexa-reference/tests artifacts/wenrexa-reference/qa/{cache,config,data}
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$PWD/artifacts/wenrexa-reference/qa/cache}"
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$PWD/artifacts/wenrexa-reference/qa/config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$PWD/artifacts/wenrexa-reference/qa/data}"
godot --headless --path . --log-file "$PWD/artifacts/wenrexa-reference/tests/instruments-engine.log" --audio-driver Dummy --fixed-fps 60 -s res://tests/test_field_instruments.gd > artifacts/wenrexa-reference/tests/instruments-headless.log 2>&1
# These two commands require an ordinary display; captures draw real Godot frames on demand.
godot --path . --log-file "$PWD/artifacts/wenrexa-reference/tests/rendered-1080-engine.log" --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 -s res://tests/test_field_instruments.gd > artifacts/wenrexa-reference/tests/rendered-1080.log 2>&1
godot --path . --log-file "$PWD/artifacts/wenrexa-reference/tests/rendered-720-engine.log" --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 -s res://tests/test_field_instruments.gd -- --720 > artifacts/wenrexa-reference/tests/rendered-720.log 2>&1
