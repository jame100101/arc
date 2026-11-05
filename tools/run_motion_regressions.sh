#!/usr/bin/env bash
# Matched physics/render rates; real 30-render/60-physics footage is separate.
set -euo pipefail
cd "$(dirname "$0")/.."
export UAL_EXTRAS=0
mkdir -p artifacts/verification artifacts/motion-review/tests
if [ "$#" -eq 0 ]; then set -- 30 60 120; fi
for hz in "$@"; do
  for test in run_tests test_stair_jitter test_camera_motion collision_regressions camera_clearance_regressions test_push_hand_contact traverse_jitter_probe; do
    log="artifacts/motion-review/tests/final_${test}_${hz}.log"
    "${GODOT:-godot}" --headless --path . --fixed-fps "$hz" -s "res://tests/$test.gd" -- --hz="$hz" >"$log" 2>&1
    echo "PASS $test at $hz Hz"
    grep 'SUMMARY\|PASS low_posture' "$log" | tail -1 || true
  done
done
