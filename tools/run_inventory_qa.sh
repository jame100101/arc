#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
for size in 720 1440; do
 godot --path . --rendering-driver opengl3 --audio-driver Dummy -s res://tests/test_wenrexa_inventory.gd -- --$size > artifacts/wenrexa/tests-rendered-${size}.log 2>&1
 for f in 01-inventory-reference 02-inventory-interaction 03-gameplay-preserved; do cp artifacts/wenrexa/$f.png artifacts/wenrexa/$f-${size}.png; done
done
