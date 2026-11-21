#!/usr/bin/env bash
set -euo pipefail
project="$(realpath "${1:?usage: run-pine-relay-visual.sh EXACT_PROJECT OUTPUT}")"
output="$(realpath -m "${2:?set an output directory}")"
script="$(cd "$(dirname "$0")" && pwd)/check_pine_relay_visual.gd"
godot_bin="${GODOT_BIN:-godot}"
command -v xvfb-run >/dev/null || { echo 'xvfb-run is required (apt-get install xvfb xauth libgl1-mesa-dri)' >&2; exit 2; }
for f in assets/ui/maps/pine_forest.png assets/maps/pine_forest/groundcover_layout.dat assets/characters/original_endoskeleton/original-endoskeleton.glb; do
  [[ -s "$project/$f" ]] || { echo "Exact checkout required; missing $f" >&2; exit 2; }
done
mkdir -p "$output"
dest="$(mktemp -d "$output/m2-1280x800.XXXXXX")"
profile="$(mktemp -d)"
trap 'rm -rf -- "$profile"' EXIT
mkdir -p "$profile"/{data,config,cache}
export LC_ALL=C.UTF-8 XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS="${LP_NUM_THREADS:-5}"

echo "Evidence: $dest"
timeout 150 "$godot_bin" --headless --path "$project" --fixed-fps 60 \
  --script res://tests/test_normal_sortie.gd -- --mode=success "--evidence=$dest/m1-seed.json" 2>&1 | tee "$dest/m1-seed.log"
timeout 230 xvfb-run -a -s '-screen 0 1600x1000x24 -nolisten tcp' "$godot_bin" \
  --path "$project" --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x800 \
  --script "$script" -- --mode=relay "--evidence=$dest/m2-route.json" 2>&1 | tee "$dest/m2-route.log"
! grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dest/m1-seed.log" "$dest/m2-route.log"
grep -Eq '^SORTIE_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dest/m1-seed.log"
grep -Eq '^PINE_RELAY_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dest/m2-route.log"
for image in 01-m2-unlocked-menu 02-m2-debrief; do
  test -s "$dest/$image.png"
done
if cmp -s "$dest/01-m2-unlocked-menu.png" "$dest/02-m2-debrief.png"; then
  echo 'Menu and debrief produced identical frames' >&2
  exit 1
fi

# Reuse only the genuine M1+M2 clear above, not a hand-edited unlock.
timeout 230 xvfb-run -a -s '-screen 0 1600x1000x24 -nolisten tcp' "$godot_bin" \
  --path "$project" --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x800 \
  --script res://tests/test_pine_survey_input.gd -- --mode=survey "--visual-dir=$dest" "--evidence=$dest/m3-route.json" 2>&1 | tee "$dest/m3-route.log"
! grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dest/m3-route.log"
grep -Eq '^PINE_SURVEY_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dest/m3-route.log"
for image in 01-survey-focus 02-survey-settlement; do
  test -s "$dest/$image.png"
done
if cmp -s "$dest/01-survey-focus.png" "$dest/02-survey-settlement.png"; then
  echo 'Focus and settlement produced identical frames' >&2
  exit 1
fi

depot_seed="$profile/depot-console-m3.json"
cp "$profile/data/godot/app_userdata/FIELD 07 - Whitebox Recovery/arc_campaign_v1.json" "$depot_seed"

# Normal survey settlement unlocks the next, separate map in the same profile.
timeout 210 xvfb-run -a -s '-screen 0 1600x1000x24 -nolisten tcp' "$godot_bin" \
  --path "$project" --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x800 \
  --script res://tests/test_depot_input.gd -- --mode=depot "--visual-dir=$dest" "--evidence=$dest/m4-route.json" 2>&1 | tee "$dest/m4-route.log"
! grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dest/m4-route.log"
grep -Eq '^DEPOT_INPUT_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dest/m4-route.log"
for image in 01-depot-locked-gate 02-depot-settlement; do
  test -s "$dest/$image.png"
done
! cmp -s "$dest/01-depot-locked-gate.png" "$dest/02-depot-settlement.png"

# Two outcomes in independent copies of the genuinely earned unlock:
# peak flow invalidates an unfinished attempt; a separate valid route settles.
for mode in wet west; do
  dir="$profile/floodway-$mode"
  mkdir -p "$dir"/{data,config,cache}
  cp -a "$profile/data/." "$dir/data"
  XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache" \
    timeout 160 xvfb-run -a -s '-screen 0 1600x1000x24 -nolisten tcp' "$godot_bin" \
    --path "$project" --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x800 \
    --script res://tests/test_floodway_input.gd -- "--mode=$mode" "--visual-dir=$dest" "--evidence=$dest/m5-$mode.json" 2>&1 | tee "$dest/m5-$mode.log"
  ! grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dest/m5-$mode.log"
  grep -Eq '^FLOODWAY_INPUT_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dest/m5-$mode.log"
done
test -s "$dest/01-floodway-rising.png"
test -s "$dest/02-floodway-settlement.png"
! cmp -s "$dest/01-floodway-rising.png" "$dest/02-floodway-settlement.png"

# Continue from M5's verified actual west-route settlement.
dir="$profile/floodway-west"
XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache" \
  timeout 175 xvfb-run -a -s '-screen 0 1600x1000x24 -nolisten tcp' "$godot_bin" \
  --path "$project" --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x800 \
  --script res://tests/test_ridge_input.gd -- --mode=ridge "--visual-dir=$dest" "--evidence=$dest/m6-route.json" 2>&1 | tee "$dest/m6-route.log"
! grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dest/m6-route.log"
grep -Eq '^RIDGE_INPUT_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dest/m6-route.log"
test -s "$dest/01-ridge-defense.png"
test -s "$dest/02-ridge-settlement.png"
! cmp -s "$dest/01-ridge-defense.png" "$dest/02-ridge-settlement.png"

# A separate profile retains the six earned clears without changing the side route below.
inspect="$profile/ridge-inspector"
save='godot/app_userdata/FIELD 07 - Whitebox Recovery/arc_campaign_v1.json'
install -D "$dir/data/$save" "$inspect/data/$save"
mkdir -p "$inspect"/{home,config,cache}
HOME="$inspect/home" XDG_DATA_HOME="$inspect/data" XDG_CONFIG_HOME="$inspect/config" XDG_CACHE_HOME="$inspect/cache" \
  timeout 175 xvfb-run -a -s '-screen 0 1600x1000x24 -nolisten tcp' "$godot_bin" \
  --path "$project" --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x800 \
  --script res://tests/test_ridge_inspector_input.gd -- --mode=alert-cleanup "--visual-dir=$dest" "--evidence=$dest/ridge-inspector-visual.json" 2>&1 | tee "$dest/ridge-inspector-visual.log"
if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dest/ridge-inspector-visual.log"; then exit 1; fi
grep -Eq '^RIDGE_SIGNAL_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dest/ridge-inspector-visual.log"
test -s "$dest/01-ridge-inspector-charge.png"

# Capture actual charged pulse overlay on a fresh copy of the earned six clears.
pulse="$profile/ridge-pulse"
install -D "$dir/data/$save" "$pulse/data/$save"
mkdir -p "$pulse"/{home,config,cache}
HOME="$pulse/home" XDG_DATA_HOME="$pulse/data" XDG_CONFIG_HOME="$pulse/config" XDG_CACHE_HOME="$pulse/cache" \
  timeout 175 xvfb-run -a -s '-screen 0 1600x1000x24 -nolisten tcp' "$godot_bin" \
  --path "$project" --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x800 \
  --script res://tests/test_pulse_route.gd -- --mode=pulse "--visual-dir=$dest" "--evidence=$dest/ridge-pulse-visual.json" 2>&1 | tee "$dest/ridge-pulse-visual.log"
if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dest/ridge-pulse-visual.log"; then exit 1; fi
grep -Eq '^RIDGE_SIGNAL_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dest/ridge-pulse-visual.log"
test -s "$dest/01-ridge-pulse-charge.png"

# Capture the third actual weapon equipped through the normal inventory.
prism="$profile/ridge-prism"
install -D "$dir/data/$save" "$prism/data/$save"
mkdir -p "$prism"/{home,config,cache}
HOME="$prism/home" XDG_DATA_HOME="$prism/data" XDG_CONFIG_HOME="$prism/config" XDG_CACHE_HOME="$prism/cache" \
  timeout 150 xvfb-run -a -s '-screen 0 1600x1000x24 -nolisten tcp' "$godot_bin" \
  --path "$project" --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x800 \
  --script res://tests/test_prism_route.gd -- --mode=visual "--visual-dir=$dest" "--evidence=$dest/ridge-prism-visual.json" 2>&1 | tee "$dest/ridge-prism-visual.log"
if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dest/ridge-prism-visual.log"; then exit 1; fi
grep -Eq '^RIDGE_SIGNAL_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dest/ridge-prism-visual.log"
test -s "$dest/01-ridge-prism-equipped.png"

# A normal successful Ridge recovery earns the choice in an independent profile.
loadout="$profile/ridge-preparation"
install -D "$dir/data/$save" "$loadout/data/$save"
mkdir -p "$loadout"/{home,config,cache}
HOME="$loadout/home" XDG_DATA_HOME="$loadout/data" XDG_CONFIG_HOME="$loadout/config" XDG_CACHE_HOME="$loadout/cache" \
  timeout 170 "$godot_bin" --headless --path "$project" --fixed-fps 60 \
  --script res://tests/test_durable_pulse.gd -- --mode=recover "--evidence=$dest/ridge-prep-earned.json" 2>&1 | tee "$dest/ridge-prep-earned.log"
if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dest/ridge-prep-earned.log"; then exit 1; fi
grep -Eq '^RIDGE_SIGNAL_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dest/ridge-prep-earned.log"
HOME="$loadout/home" XDG_DATA_HOME="$loadout/data" XDG_CONFIG_HOME="$loadout/config" XDG_CACHE_HOME="$loadout/cache" \
  timeout 150 xvfb-run -a -s '-screen 0 1600x1000x24 -nolisten tcp' "$godot_bin" \
  --path "$project" --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x800 \
  --script res://tests/test_ridge_loadout_choice.gd -- --mode=visual "--visual-dir=$dest" "--evidence=$dest/ridge-prep-visual.json" 2>&1 | tee "$dest/ridge-prep-visual.log"
if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dest/ridge-prep-visual.log"; then exit 1; fi
grep -Eq '^RIDGE_SIGNAL_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dest/ridge-prep-visual.log"
test -s "$dest/01-ridge-prep-basic.png"
test -s "$dest/02-ridge-prep-pulse.png"
if cmp -s "$dest/01-ridge-prep-basic.png" "$dest/02-ridge-prep-pulse.png"; then exit 1; fi

art_seed="$profile/ridge-art-seed.json"
cp "$dir/data/$save" "$art_seed"

# The opt-in contract retains the previous six genuinely earned clears.
XDG_DATA_HOME="$dir/data" XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache" \
  timeout 175 xvfb-run -a -s '-screen 0 1600x1000x24 -nolisten tcp' "$godot_bin" \
  --path "$project" --fixed-fps 60 --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x800 \
  --script res://tests/test_ridge_signal_input.gd -- --mode=side "--visual-dir=$dest" "--evidence=$dest/ridge-signal-route.json" 2>&1 | tee "$dest/ridge-signal-route.log"
if grep -Eq 'SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$dest/ridge-signal-route.log"; then exit 1; fi
grep -Eq '^RIDGE_SIGNAL_RESULT\|[1-9][0-9]* steps\|0 failures$' "$dest/ridge-signal-route.log"
test -s "$dest/01-signal-cache.png"
test -s "$dest/02-signal-settlement.png"
! cmp -s "$dest/01-signal-cache.png" "$dest/02-signal-settlement.png"

# Scope this single-pair diagnostic to the first art candidate. Keep all previous
# visual acceptance evidence independent if the detached renderer fails.
if [[ "${GITHUB_SHA:-}" != "" ]] && [[ "$(git -C "$project" rev-parse HEAD^ 2>/dev/null)" == 6a7de89c043e6657c0b31309bb4c4420703be076 ]]; then
  mkdir -p "$dest/ridge-art-pair"
  if bash "$(dirname "$script")/run-ridge-art-pair.sh" "$project" "$art_seed" "$dest/ridge-art-pair"; then
    echo 'RIDGE_ART_PAIR_DIAGNOSTIC=captured'
  else
    if [[ ! -s "$dest/ridge-art-pair/step-result.log" ]]; then
      echo 'RIDGE_ART_PAIR=not_verified' > "$dest/ridge-art-pair/step-result.log"
    fi
    echo '::warning::Exact Ridge prop pixel pair not verified; see dedicated proof marker.'
  fi
fi

# First matching Dispatch Console source after its parent only; retain the
# existing main-route evidence if the optional four-frame renderer fails.
if [[ "${GITHUB_SHA:-}" != "" && "${GITHUB_RUN_ATTEMPT:-}" == 1 ]] && [[ "$(git -C "$project" rev-parse HEAD^ 2>/dev/null)" == 2dd0ba64fc3dcd76e60cb87e56c3689d29e69d68 ]]; then
  depot_proof="$dest/depot-console-pair"
  if bash "$(dirname "$script")/run-depot-console-pair.sh" "$project" "$depot_seed" "$depot_proof"; then
    echo 'DEPOT_CONSOLE_DIAGNOSTIC=captured'
  else
    mkdir -p "$depot_proof"
    if [[ ! -s "$depot_proof/status.log" ]]; then
      echo 'DEPOT_CONSOLE_PAIR=not_verified' > "$depot_proof/status.log"
    fi
    echo '::warning::Exact Depot Console pixel pair not verified; see dedicated proof marker.'
  fi
fi
