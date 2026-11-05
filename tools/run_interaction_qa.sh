#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
godot --path . --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 -s res://tests/test_wenrexa_interaction.gd > artifacts/interaction/interaction-rendered.log 2>&1
godot --path . --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 -s res://tests/test_wenrexa_interaction.gd -- --720 > artifacts/interaction/interaction-rendered-720.log 2>&1
