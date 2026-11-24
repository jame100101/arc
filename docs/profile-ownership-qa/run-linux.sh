#!/usr/bin/env bash
# Test-only. Never use the player's project user:// or kill another game process.
set -euo pipefail
umask 077
here="$(cd "$(dirname "$0")" && pwd)"
src="$(realpath "${1:?exact ARC source root required}")"
godot="$(realpath "${2:?Godot 4.6.3 Linux executable required}")"
[[ -f "$src/project.godot" && -x "$godot" && $(uname -s) == Linux ]]
runroot="$(mktemp -d "${TMPDIR:-/tmp}/arc-profile-overlap.XXXXXXXX")"
printf 'QA directory: %s\n' "$runroot"
project="$runroot/project"
mkdir -p "$project" "$runroot/version/"{home,config,data,cache}
isolated() {
  local data="$1"; shift
  export HOME="$data/home" XDG_DATA_HOME="$data/data" XDG_CACHE_HOME="$data/cache" XDG_CONFIG_HOME="$data/config" UAL_EXTRAS=0
  exec "$godot" "$@"
}
(isolated "$runroot/version" --headless --version) >"$runroot/version.log" 2>&1
grep -Eq '^4\.6\.3\.stable\.official' "$runroot/version.log"
# Copy first, reject links before Godot opens anything. Do not copy the source
# import cache, Git metadata, output data, or developer-specific overrides.
for entry in project.godot icon.svg assets scenes scripts tests; do
  cp -RP -- "$src/$entry" "$project/"
done
test -z "$(find "$project" -type l -print -quit)"
cp "$here/repro.gd" "$project/tests/_arc_overlap_probe.gd"
import="$runroot/import"
mkdir -p "$import/"{home,config,data,cache}
(timeout 120 bash -c '
  base="$1"; shift
  export HOME="$base/home" XDG_DATA_HOME="$base/data" XDG_CACHE_HOME="$base/cache" XDG_CONFIG_HOME="$base/config" UAL_EXTRAS=0
  exec "$@"
' _ "$import" "$godot" --headless --editor --import --path "$project") >"$import/import.log" 2>&1
if grep -Eq '^(ERROR:|SCRIPT ERROR:)' "$import/import.log"; then exit 1; fi

case_run() (
  local name="$1" r="$runroot/$1" pid rc wait_count
  mkdir -p "$r/"{home,config,data,cache}
  local save="$r/data/godot/app_userdata/FIELD 07 - Whitebox Recovery/arc_campaign_v1.json"
  local args=(--headless --fixed-fps 60 --path "$project" --script res://tests/_arc_overlap_probe.gd --)
  (isolated "$r" "${args[@]}" --mode=owner "--evidence=$r/A.json") >"$r/A.log" 2>&1 &
  pid=$!
  # Consult Bash's child-job table before sending a cleanup signal. Never
  # discover candidate PIDs by scanning the desktop or looking up a game name.
  owned_job_live() { jobs -pr | grep -Fxq "$pid"; }
  trap 'if [[ -n "$pid" ]] && owned_job_live; then kill -TERM "$pid"; wait "$pid" || true; fi' EXIT
  for ((wait_count=0; wait_count<500; wait_count++)); do
    grep -Fxq 'PROFILE_OWNER|OWNS_LIVE_SORTIE' "$r/A.log" && break
    owned_job_live
    sleep .1
  done
  grep -Fxq 'PROFILE_OWNER|OWNS_LIVE_SORTIE' "$r/A.log"
  grep -Fxq "PROFILE_OWNER|PID|$pid|owner" "$r/A.log"
  cp "$save" "$r/before.json"
  if [[ "$name" == ended ]]; then
    owned_job_live
    kill -TERM "$pid"
    rc=0; wait "$pid" || rc=$?
    printf '%s\n' "$rc" >"$r/A.exit"
    [[ "$rc" == 143 ]]
    if owned_job_live; then return 1; fi
    cmp "$r/before.json" "$save"
    printf 'A=%s ended before B\n' "$pid" >"$r/timeline.log"
    pid=
  else
    owned_job_live
    printf 'A=%s alive before B\n' "$pid" >"$r/timeline.log"
  fi
  timeout 75 bash -c '
    base="$1"; shift
    export HOME="$base/home" XDG_DATA_HOME="$base/data" XDG_CACHE_HOME="$base/cache" XDG_CONFIG_HOME="$base/config" UAL_EXTRAS=0
    exec "$@"
  ' _ "$r" "$godot" "${args[@]}" --mode=listener "--evidence=$r/B.json" >"$r/B.log" 2>&1
  grep -Fxq 'SORTIE_RESULT|2 steps|0 failures' "$r/B.log"
  cp "$save" "$r/after-B.json"
  if [[ "$name" == overlap ]]; then
    owned_job_live
    printf 'A=%s alive after B\n' "$pid" >>"$r/timeline.log"
    touch "$r/continue-A"
    for ((wait_count=0; wait_count<1400; wait_count++)); do
      owned_job_live 2>/dev/null || break
      sleep .1
    done
    if owned_job_live; then return 1; fi
    wait "$pid"
    pid=
    cmp "$save" "$r/after-B.json"
    grep -Fxq 'SORTIE_RESULT|25 steps|0 failures' "$r/A.log"
  fi
  if grep -Eq '^(ERROR:|SCRIPT ERROR:)' "$r"/{A,B}.log; then return 1; fi
)
case_run overlap
case_run ended
cmp "$runroot"/{overlap,ended}/before.json
cmp "$runroot"/{overlap,ended}/after-B.json
printf 'REPRODUCED: overlapping live sortie was abandoned; confirmed-ended control correctly recovered.\n'
