#!/usr/bin/env bash
set -euo pipefail
project="$(realpath "${1:?project path required}")"
out="$(realpath -m "${2:?evidence directory required}")"
godot="${GODOT_BIN:-godot}"
mkdir -p "$out"
export UAL_EXTRAS=0
for suite in profile input; do
  dir="$out/$suite"
  export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
  mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
  if [[ "$suite" == profile ]]; then
    for mode in write read recover; do
      timeout 40 "$godot" --headless --path "$project" --script res://tests/test_sortie_service.gd -- "$mode" 2>&1 | tee "$dir/$mode.log"
      ! grep -Eq 'SCRIPT ERROR:|^ERROR:|^FAIL ' "$dir/$mode.log"
      grep -Eq 'ARC_CAMPAIGN_SUMMARY [1-9][0-9]* PASS 0 FAIL' "$dir/$mode.log"
    done
  else
    for mode in success verify verify_replay verify_failure verify_restart; do
      timeout 110 "$godot" --headless --path "$project" --fixed-fps 60 --script res://tests/test_normal_sortie.gd -- "--mode=$mode" "--evidence=$dir/$mode.json" 2>&1 | tee "$dir/$mode.log"
      ! grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/$mode.log"
      test -s "$dir/$mode.json"
    done
  fi
done
dir="$out/recon"
export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
timeout 90 "$godot" --headless --path "$project" --fixed-fps 60 --script res://tests/test_recon.gd 2>&1 | tee "$dir/isolated.log"
! grep -Eq 'SCRIPT ERROR:|^ERROR:|^FAIL ' "$dir/isolated.log"
grep -Eq 'ARC_RECON_SUMMARY [1-9][0-9]* PASS 0 FAIL' "$dir/isolated.log"
timeout 90 "$godot" --headless --path "$project" --fixed-fps 60 --script res://tests/test_pine_recon_route.gd 2>&1 | tee "$dir/pine-route.log"
! grep -Eq 'SCRIPT ERROR:|^ERROR:' "$dir/pine-route.log"
grep -Eq '^PINE_RECON_PATROL_PROBE .*"pass":true' "$dir/pine-route.log"
dir="$out/recon-encounter"
export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
timeout 180 "$godot" --headless --path "$project" --fixed-fps 60 --script res://tests/test_normal_sortie.gd -- --mode=verify_recon "--evidence=$dir/encounter.json" 2>&1 | tee "$dir/encounter.log"
! grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/encounter.log"
test -s "$dir/encounter.json"
grep -Fq 'SORTIE_RESULT|28 steps|0 failures' "$dir/encounter.log"

dir="$out/relay-profile"
export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
for mode in write read; do
  timeout 45 "$godot" --headless --path "$project" --script res://tests/test_pine_relay_progression.gd -- "$mode" 2>&1 | tee "$dir/$mode.log"
  ! grep -Eq 'SCRIPT ERROR:|^ERROR:|^FAIL ' "$dir/$mode.log"
  grep -Eq 'ARC_PINE_RELAY_SUMMARY [1-9][0-9]* PASS 0 FAIL' "$dir/$mode.log"
done
dir="$out/relay-input"
export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
for mode in locked success relay read; do
  script=test_pine_relay_input.gd
  pattern='PINE_RELAY_RESULT\|[1-9][0-9]* steps\|0 failures'
  if [[ "$mode" == success ]]; then
    script=test_normal_sortie.gd
    pattern='SORTIE_RESULT\|[1-9][0-9]* steps\|0 failures'
  fi
  timeout 240 "$godot" --headless --path "$project" --fixed-fps 60 --script "res://tests/$script" -- "--mode=$mode" "--evidence=$dir/$mode.json" 2>&1 | tee "$dir/$mode.log"
  ! grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/$mode.log"
  grep -Eq "$pattern" "$dir/$mode.log"
  test -s "$dir/$mode.json"
done

# First two missions ran via the normal earlier input sequence and unlocked M3.
for mode in survey read; do
  script=test_pine_survey_input.gd
  if [[ "$mode" == survey ]]; then script=test_pine_survey_blocker.gd; fi
  timeout 240 "$godot" --headless --path "$project" --fixed-fps 60 \
    --script "res://tests/$script" -- "--mode=$mode" "--evidence=$dir/survey-$mode.json" 2>&1 | tee "$dir/survey-$mode.log"
  ! grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/survey-$mode.log"
  grep -Eq 'PINE_SURVEY_RESULT\|[1-9][0-9]* steps\|0 failures' "$dir/survey-$mode.log"
  test -s "$dir/survey-$mode.json"
done

(
  restart_dir="$out/depot-restart"
  mkdir -p "$restart_dir"/{home,data,config,cache}
  cp -a "$XDG_DATA_HOME/." "$restart_dir/data"
  export HOME="$restart_dir/home" XDG_DATA_HOME="$restart_dir/data" XDG_CONFIG_HOME="$restart_dir/config" XDG_CACHE_HOME="$restart_dir/cache"
  timeout 160 "$godot" --headless --path "$project" --fixed-fps 60 \
    --script res://tests/test_depot_input.gd -- --mode=restart "--evidence=$restart_dir/restart.json" 2>&1 | tee "$restart_dir/restart.log"
  ! grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$restart_dir/restart.log"
  grep -Eq 'DEPOT_INPUT_RESULT\|[1-9][0-9]* steps\|0 failures' "$restart_dir/restart.log"
  test -s "$restart_dir/restart.json"
)
# Depot is unlocked only by the preceding three real menu/scene clears.
for mode in depot read; do
  timeout 220 "$godot" --headless --path "$project" --fixed-fps 60 \
    --script res://tests/test_depot_input.gd -- "--mode=$mode" "--evidence=$dir/depot-$mode.json" 2>&1 | tee "$dir/depot-$mode.log"
  ! grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/depot-$mode.log"
  grep -Eq 'DEPOT_INPUT_RESULT\|[1-9][0-9]* steps\|0 failures' "$dir/depot-$mode.log"
  test -s "$dir/depot-$mode.json"
done

dir="$out/survey-profile"
export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
timeout 45 "$godot" --headless --path "$project" --script res://tests/test_pine_survey_profile.gd 2>&1 | tee "$dir/service.log"
! grep -Eq 'SCRIPT ERROR:|^ERROR:|^FAIL ' "$dir/service.log"
grep -Fq 'ARC_PINE_SURVEY_SERVICE 18 PASS 0 FAIL' "$dir/service.log"
timeout 40 "$godot" --headless --path "$project" --script res://tests/test_depot_binding.gd 2>&1 | tee "$dir/depot-bind.log"
! grep -Eq 'SCRIPT ERROR:|^ERROR:|^FAIL ' "$dir/depot-bind.log"
grep -Fq 'ARC_DEPOT_BINDING 8 checks 0 FAIL' "$dir/depot-bind.log"
timeout 40 "$godot" --headless --path "$project" --fixed-fps 60 --script res://tests/test_depot_geometry.gd 2>&1 | tee "$dir/depot-geometry.log"
! grep -Eq 'SCRIPT ERROR:|^ERROR:|^FAIL ' "$dir/depot-geometry.log"
grep -Fq 'DEPOT_GEOMETRY_FINAL failures=0' "$dir/depot-geometry.log"

# Copy the genuinely earned M1–M4 profile, independently for each route.
flood_seed="$out/relay-input/data"
for mode in locked east wet west; do
  (
    dir="$out/floodway-$mode"
    mkdir -p "$dir"/{home,data,config,cache}
    if [[ "$mode" != locked ]]; then cp -a "$flood_seed/." "$dir/data"; fi
    export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
    if [[ "$mode" == east || "$mode" == west ]]; then modes=("$mode" read); else modes=("$mode"); fi
    for step in "${modes[@]}"; do
      timeout 160 "$godot" --headless --path "$project" --fixed-fps 60 \
        --script res://tests/test_floodway_input.gd -- "--mode=$step" "--evidence=$dir/$step.json" 2>&1 | tee "$dir/$step.log"
      ! grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/$step.log"
      grep -Eq '^FLOODWAY_INPUT_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dir/$step.log"
      test -s "$dir/$step.json"
    done
  )
done

# The west success above earned all five predecessor clear records.
for mode in locked interrupt failure ridge; do
  (
    dir="$out/ridge-$mode"
    mkdir -p "$dir"/{home,data,config,cache}
    if [[ "$mode" != locked ]]; then cp -a "$out/floodway-west/data/." "$dir/data"; fi
    export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
    if [[ "$mode" == ridge ]]; then modes=(ridge read); else modes=("$mode"); fi
    for step in "${modes[@]}"; do
      timeout 175 "$godot" --headless --path "$project" --fixed-fps 60 \
        --script res://tests/test_ridge_input.gd -- "--mode=$step" "--evidence=$dir/$step.json" 2>&1 | tee "$dir/$step.log"
      ! grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/$step.log"
      grep -Eq '^RIDGE_INPUT_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dir/$step.log"
      test -s "$dir/$step.json"
    done
  )
done

timeout 40 "$godot" --headless --path "$project" --script res://tests/test_ridge_relay_objective.gd 2>&1 | tee "$out/ridge-state.log"
! grep -Eq 'SCRIPT ERROR:|^ERROR:|^FAIL ' "$out/ridge-state.log"
grep -Fq 'ARC_RIDGE_OBJECTIVE 20 checks 0 failures' "$out/ridge-state.log"

# The optional contract is attached only after the actual sixth main clear.
for mode in locked abandon failure side; do
  (
    dir="$out/ridge-signal-$mode"
    mkdir -p "$dir"/{home,data,config,cache}
    if [[ "$mode" != locked ]]; then cp -a "$out/ridge-ridge/data/." "$dir/data"; fi
    export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
    if [[ "$mode" == side ]]; then modes=(side replay read); else modes=("$mode"); fi
    for step in "${modes[@]}"; do
      timeout 165 "$godot" --headless --path "$project" --fixed-fps 60 \
        --script res://tests/test_ridge_signal_input.gd -- "--mode=$step" "--evidence=$dir/$step.json" 2>&1 | tee "$dir/$step.log"
      if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/$step.log"; then exit 1; fi
      grep -Eq '^RIDGE_SIGNAL_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dir/$step.log"
      test -s "$dir/$step.json"
    done
  )
done

# Exercise inspector-only behavior from genuine M5/M6 save checkpoints.
for mode in cover alert-cleanup disable bypass main; do
  (
    dir="$out/ridge-inspector-$mode"
    mkdir -p "$dir"/{home,data,config,cache}
    seed="$out/ridge-ridge/data"
    if [[ "$mode" == main ]]; then seed="$out/floodway-west/data"; fi
    save='godot/app_userdata/FIELD 07 - Whitebox Recovery/arc_campaign_v1.json'
    install -D "$seed/$save" "$dir/data/$save"
    export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
    timeout 175 "$godot" --headless --path "$project" --fixed-fps 60 \
      --script res://tests/test_ridge_inspector_input.gd -- "--mode=$mode" "--evidence=$dir/result.json" 2>&1 | tee "$dir/result.log"
    if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/result.log"; then exit 1; fi
    grep -Eq '^RIDGE_SIGNAL_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dir/result.log"
    test -s "$dir/result.json"
  )
done

# Real original rifle from normal forest deployment and a clean independent profile.
(
  dir="$out/rifle-identity"
  mkdir -p "$dir"/{home,data,config,cache}
  export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
  timeout 120 "$godot" --headless --path "$project" --fixed-fps 60 \
    --script res://tests/test_original_rifle_identity.gd -- "--evidence=$dir/rifle-identity.json" 2>&1 | tee "$dir/rifle-identity.log"
  if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/rifle-identity.log"; then exit 1; fi
  grep -Fxq 'SORTIE_RESULT|24 steps|0 failures' "$dir/rifle-identity.log"
  test -s "$dir/rifle-identity.json"
)

# Real menu/inputs for both equipped identities, with independent earned profiles.
for mode in pulse damage main; do
  (
    dir="$out/ridge-pulse-$mode"
    mkdir -p "$dir"/{home,data,config,cache}
    seed="$out/ridge-ridge/data"
    if [[ "$mode" == main ]]; then seed="$out/floodway-west/data"; fi
    save='godot/app_userdata/FIELD 07 - Whitebox Recovery/arc_campaign_v1.json'
    install -D "$seed/$save" "$dir/data/$save"
    export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
    timeout 175 "$godot" --headless --path "$project" --fixed-fps 60 \
      --script res://tests/test_pulse_route.gd -- "--mode=$mode" "--evidence=$dir/result.json" 2>&1 | tee "$dir/result.log"
    if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/result.log"; then exit 1; fi
    grep -Eq '^RIDGE_SIGNAL_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dir/result.log"
    test -s "$dir/result.json"
  )
done

# Three coexisting weapons and both dependency-free, authored encounter geometries.
for mode in prism clear masked; do
  (
    dir="$out/ridge-prism-$mode"
    mkdir -p "$dir"/{home,data,config,cache}
    save='godot/app_userdata/FIELD 07 - Whitebox Recovery/arc_campaign_v1.json'
    install -D "$out/ridge-ridge/data/$save" "$dir/data/$save"
    export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
    timeout 180 "$godot" --headless --path "$project" --fixed-fps 60 \
      --script res://tests/test_prism_route.gd -- "--mode=$mode" "--evidence=$dir/result.json" 2>&1 | tee "$dir/result.log"
    if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/result.log"; then exit 1; fi
    grep -Eq '^RIDGE_SIGNAL_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dir/result.log"
    test -s "$dir/result.json"
  )
done

# Durable entitlement service fence; a controlled fixture, not route evidence.
(
  dir="$out/ridge-durable-service"
  mkdir -p "$dir"/{home,data,config,cache}
  export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
  timeout 50 "$godot" --headless --path "$project" \
    --script res://tests/test_durable_pulse_service.gd 2>&1 | tee "$dir/result.log"
  if grep -Eq 'SCRIPT ERROR:|^ERROR:|^FAIL\|' "$dir/result.log"; then exit 1; fi
  grep -Fxq 'DURABLE_SERVICE_RESULT|50|0' "$dir/result.log"
)

# Use genuine earlier settlements; the fresh process receives the unmodified
# canonical save from the earlier successful normal Ridge recovery run below.
for mode in recover recover-old abandon failed basic issue replay scope-ridge scope-training; do
  (
    dir="$out/ridge-durable-$mode"
    mkdir -p "$dir"/{home,data,config,cache}
    case "$mode" in
      recover-old) seed="$out/ridge-signal-side/data";;
      basic|issue|replay|scope-*) seed="$out/ridge-durable-recover/data";;
      *) seed="$out/ridge-ridge/data";;
    esac
    save='godot/app_userdata/FIELD 07 - Whitebox Recovery/arc_campaign_v1.json'
    install -D "$seed/$save" "$dir/data/$save"
    export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
    timeout 175 "$godot" --headless --path "$project" --fixed-fps 60 \
      --script res://tests/test_durable_pulse.gd -- "--mode=$mode" "--evidence=$dir/result.json" 2>&1 | tee "$dir/result.log"
    if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/result.log"; then exit 1; fi
    grep -Eq '^RIDGE_SIGNAL_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dir/result.log"
    test -s "$dir/result.json"
  )
done

# Exercise actual eligible chooser input and cancellation on authentic copies.
for mode in basic mouse keyboard hidden cancel leave-context; do
  (
    dir="$out/ridge-prep-$mode"
    mkdir -p "$dir"/{home,data,config,cache}
    seed="$out/ridge-durable-recover/data"
    if [[ "$mode" == hidden ]]; then seed="$out/ridge-ridge/data"; fi
    save='godot/app_userdata/FIELD 07 - Whitebox Recovery/arc_campaign_v1.json'
    install -D "$seed/$save" "$dir/data/$save"
    export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
    timeout 120 "$godot" --headless --path "$project" --fixed-fps 60 \
      --script res://tests/test_ridge_loadout_choice.gd -- "--mode=$mode" "--evidence=$dir/result.json" 2>&1 | tee "$dir/result.log"
    if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/result.log"; then exit 1; fi
    grep -Eq '^RIDGE_SIGNAL_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dir/result.log"
    test -s "$dir/result.json"
  )
done

# Make the committed conclusion visible on ordinary re-entry and after a real
# failed optional sortie, not only immediately after the sixth reward.
for mode in empty read fail read_failed; do
  (
    dir="$out/conclusion-$mode"
    mkdir -p "$dir"/{home,data,config,cache}
    save='godot/app_userdata/FIELD 07 - Whitebox Recovery/arc_campaign_v1.json'
    case "$mode" in
      read|fail) install -D "$out/ridge-ridge/data/$save" "$dir/data/$save";;
      read_failed) install -D "$out/conclusion-fail/data/$save" "$dir/data/$save";;
    esac
    export HOME="$dir/home" XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache"
    timeout 120 "$godot" --headless --path "$project" --fixed-fps 60 \
      --script res://tests/test_campaign_conclusion_input.gd -- "--mode=$mode" "--evidence=$dir/result.json" 2>&1 | tee "$dir/result.log"
    if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dir/result.log"; then exit 1; fi
    grep -Eq '^RIDGE_SIGNAL_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dir/result.log"
    test -s "$dir/result.json"
  )
done
