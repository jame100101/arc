#!/usr/bin/env bash
set -euo pipefail
here="$(cd -- "$(dirname -- "$0")" && pwd)"
source="$(realpath -- "${1:?imported same-run checkout or isolated trace fixture}")"
out="$(realpath -m -- "${2:?new result directory}")"
mode="${3:-pixels}"
pin=2dd0ba64fc3dcd76e60cb87e56c3689d29e69d68
g="$(realpath -- "${GODOT_BIN:?official Godot 4.6.3}")"
[[ $mode == pixels || $mode == local-trace ]]
[[ ! -e $out ]]
if [[ $mode == pixels ]]; then
  actual_sha="$(git -C "$source" rev-parse HEAD)"
  [[ $actual_sha == "$GITHUB_SHA" ]]
  [[ "$(git -C "$source" rev-parse HEAD^)" == "$pin" ]]
  [[ -z "$(git -C "$source" status --porcelain --untracked-files=no)" ]]
  # No game, existing test, input, art, or project change is allowed in this one-use proof commit.
  git -C "$source" diff --quiet "$pin" HEAD -- . ':!.github/workflows/arc-campaign.yml' \
    ':!tools/campaign/run-campaign-ads-stills.sh' ':!tools/campaign/test_campaign_ads_stills.gd' \
    ':!tools/campaign/validate_campaign_ads_stills.py' ':!tools/campaign/campaign-ads-stills.request' \
    ':!tools/campaign/check_depot_console.gd' ':!tools/campaign/run-depot-console-pair.sh' \
    ':!tools/campaign/run-pine-relay-visual.sh' ':!docs/ARC_PROGRESS.md'
  test -s "$source/.godot/global_script_class_cache.cfg"
  command -v xvfb-run >/dev/null
else
  actual_sha=isolated-fixture
fi
mkdir -p "$out"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp"/{home,config,data,cache}
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data" XDG_CACHE_HOME="$tmp/cache"
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=4 LC_ALL=C.UTF-8
[[ "$("$g" --version | tail -1)" == "4.6.3.stable.official.7d41c59c4" ]]
{
  printf 'source_pin %s\ncheckout %s\nmethod %s\n' "$pin" "$actual_sha" "$mode"
  "$g" --version
  sha256sum "$here/test_campaign_ads_stills.gd"
} > "$out/identity.txt"
common=(--path "$source" --fixed-fps 60 --script "$here/test_campaign_ads_stills.gd")
if [[ $mode == pixels ]]; then
  timeout -k 2 75 xvfb-run -a -s '-screen 0 1440x900x24 -nolisten tcp' "$g" --display-driver x11 --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 "${common[@]}" -- "--evidence=$out/route.json" "--still-dir=$out" > "$out/route.log" 2>&1 &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    if [[ -f $out/route.log ]] && grep -q '^STOW_STILL|begin|' "$out/route.log"; then
      age=$(( $(date +%s) - $(stat -c %Y "$out/route.log") ))
      if (( age >= 18 )); then
        printf 'Stopped bounded proof: no observable milestone progress for %d seconds.\n' "$age" > "$out/watchdog.log"
        kill -TERM "$pid" 2>/dev/null || true
        break
      fi
    fi
    sleep 0.25
  done
  rc=0
  wait "$pid" || rc=$?
  printf 'ads_renderer_exit=%s\n' "$rc" | tee "$out/renderer-exit.log"
  (( rc == 0 ))
  [[ ! -e "$out/watchdog.log" ]]
  grep -qi 'llvmpipe' "$out/route.log"
else
  timeout -k 2 75 "$g" --headless "${common[@]}" -- "--evidence=$out/route.json" > "$out/route.log" 2>&1
fi
! grep -Eq '^SCRIPT ERROR:|^ERROR:|SORTIE\|FAIL\|' "$out/route.log"
python3 "$here/validate_campaign_ads_stills.py" "$out" "$mode" | tee "$out/gate.log"
