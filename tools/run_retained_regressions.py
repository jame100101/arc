#!/usr/bin/env python3
"""Fresh retained-only regression suite. No external runner/oracle dependency.

Runs exactly 33 retained jobs plus the separate 20-check removal gate.
Does not establish visual naturalness or run historical dual/shared-hilt tests.
"""
import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time

JOBS = [('test_retained_melee_motion', 60, 93), ('test_retained_melee_combo', 60, 105), ('test_retained_melee_no_audio', 60, 51), ('test_retained_melee_impact_clock', 60, 33), ('test_melee_body_combo', 60, 48), ('test_armor_system', 60, 46), ('test_full_armor_system', 60, 404), ('test_armor_inventory_slots', 60, 54), ('test_armor_inventory_text_fit', 60, 0), ('test_wenrexa_inventory', 60, 24), ('test_field_hud_minimal', 60, 19), ('test_field_mission', 60, 25), ('run_tests', 30, 112), ('test_stair_jitter', 30, 8), ('test_camera_motion', 30, 3), ('collision_regressions', 30, 8), ('camera_clearance_regressions', 30, 3), ('test_push_hand_contact', 30, 8), ('traverse_jitter_probe', 30, 4), ('run_tests', 60, 112), ('test_stair_jitter', 60, 8), ('test_camera_motion', 60, 3), ('collision_regressions', 60, 8), ('camera_clearance_regressions', 60, 3), ('test_push_hand_contact', 60, 8), ('traverse_jitter_probe', 60, 4), ('run_tests', 120, 112), ('test_stair_jitter', 120, 8), ('test_camera_motion', 120, 3), ('collision_regressions', 120, 8), ('camera_clearance_regressions', 120, 3), ('test_push_hand_contact', 120, 8), ('traverse_jitter_probe', 120, 4)]
CONTROLLERS = {"run_tests", "test_stair_jitter", "test_camera_motion", "collision_regressions", "camera_clearance_regressions", "test_push_hand_contact", "traverse_jitter_probe"}
ERROR = re.compile(r"^(?:SCRIPT\s+)?ERROR:|^(?:RESULT\|)?FAIL(?:[| :]|$)|\bAssertion failed\b|\bTraceback\b|\bException\b|Fontconfig error:", re.I)
WARNING = re.compile(r"\bWARN(?:ING)?\b", re.I)
FAILURES = re.compile(r"\b(?:fail|failed|failures)\s*[=:]\s*([1-9]\d*)", re.I)
PASS = re.compile(r"^(?:PASS[| ]|RESULT\|PASS\|)")

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def save(path, data):
    path.write_text(json.dumps(data, indent=2) + "\n")

def snapshot(project):
    result = {}
    for folder in ["scripts", "scenes", "assets", "tests", "tools"]:
        for path in sorted((project / folder).rglob("*")):
            if path.is_file() and not {".godot", "__pycache__", "local", "results"}.intersection(path.parts) and path.suffix not in [".uid", ".import"]:
                result[str(path.relative_to(project))] = sha(path)
    result["project.godot"] = sha(project / "project.godot")
    return result

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--out", type=Path, required=True, help="New output directory; existing paths are rejected")
    parser.add_argument("--runtime-manifest", type=Path, help="Optional pinned runtime JSON; defaults to project verification/retained/RUNTIME_MANIFEST.json when present")
    args = parser.parse_args()
    project, out = args.project.resolve(), args.out.resolve()
    out.mkdir(parents=True, exist_ok=False)
    env = os.environ.copy()
    userdir = out / "godot-user"
    userdir.mkdir()
    env.update({key: str(userdir) for key in ["HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME"]})
    env.update(UAL_EXTRAS="0", LP_NUM_THREADS="2")
    manifest = args.runtime_manifest
    if manifest is None:
        candidate = project / "verification/retained/RUNTIME_MANIFEST.json"
        manifest = candidate if candidate.exists() else None
    pinned = json.loads(manifest.read_text()) if manifest else {}
    def check_pins():
        return {"provided": manifest is not None, "tracked_files": len(pinned), "mismatches": [name for name, digest in pinned.items() if not (project / name).is_file() or sha(project / name) != digest]}
    pins_before = check_pins()
    save(out / "frozen-before.json", pins_before)
    if pins_before["mismatches"]:
        raise SystemExit("Pinned runtime mismatch; no tests run")
    if manifest:
        (out / "runtime_manifest.json").write_bytes(manifest.read_bytes())
    version = subprocess.run(["godot", "--version"], env=env, capture_output=True, text=True)
    (out / "godot-version.log").write_text(version.stdout + version.stderr)
    if version.returncode or "4.6.3.stable.official.7d41c59c4" not in version.stdout:
        raise SystemExit("Expected Godot 4.6.3 official; no tests run")
    before = snapshot(project)
    save(out / "sources-before.json", before)
    runner_before = sha(Path(__file__).resolve())
    rows = []
    def run(name, hz, expected, separate=False):
        label = name + (f"_{hz}" if name in CONTROLLERS else "")
        command = ["godot", "--headless", "--path", str(project), "--fixed-fps", str(hz), "--script", f"res://tests/{name}.gd"]
        if name in CONTROLLERS:
            command += ["--", f"--hz={hz}"]
        log = out / (label + ".log")
        tick = time.monotonic()
        started = datetime.datetime.now(datetime.timezone.utc).isoformat()
        with log.open("w") as handle:
            try:
                code = subprocess.run(command, cwd=project, env=env, stdout=handle, stderr=subprocess.STDOUT, timeout=600).returncode
            except subprocess.TimeoutExpired:
                code = 124
        lines = log.read_text().splitlines()
        def matches(pattern):
            return [{"line": i, "text": line} for i, line in enumerate(lines, 1) if pattern.search(line)]
        row = {"test": name, "hz": hz, "command": command, "started_utc": started, "seconds": round(time.monotonic()-tick, 3), "exit_code": code, "expected_pass_lines": expected, "pass_lines": sum(bool(PASS.match(line)) for line in lines), "errors": matches(ERROR), "warnings": matches(WARNING), "nonzero_failure_summaries": matches(FAILURES), "log": log.name, "log_sha256": sha(log), "source_sha256": before[f"tests/{name}.gd"], "separate_from_33_jobs": separate}
        row["accepted"] = code == 0 and row["pass_lines"] == expected and not row["errors"] and not row["warnings"] and not row["nonzero_failure_summaries"]
        if name == "test_armor_inventory_text_fit":
            row["accepted"] = row["accepted"] and "ARMOR_TEXT_FIT|failures=0" in lines
        if name == "test_retained_equipment_no_dual":
            row["accepted"] = row["accepted"] and "RESULT|RETAINED_NO_DUAL|passed=20|failed=0" in lines
        save(out / (label + ".result.json"), row)
        print(json.dumps(row), flush=True)
        return row
    assert len(JOBS) == 33 and sum(job[2] for job in JOBS) == 1340
    for name, hz, expected in JOBS:
        rows.append(run(name, hz, expected))
    removal = run("test_retained_equipment_no_dual", 60, 20, True)
    after = snapshot(project)
    save(out / "sources-after.json", after)
    pins_after = check_pins()
    save(out / "frozen-after.json", pins_after)
    changed = sorted(name for name in before.keys() | after.keys() if before.get(name) != after.get(name))
    summary = {"fresh_jobs": len(rows), "accepted_jobs": sum(row["accepted"] for row in rows), "expected_pass_assertions": 1340, "pass_assertions": sum(row["pass_lines"] for row in rows), "separate_removal": removal, "jobs": rows, "sources_unchanged": not changed, "changed_sources": changed, "runner_unchanged": runner_before == sha(Path(__file__).resolve()), "frozen_before": pins_before, "frozen_after": pins_after, "engine": version.stdout.strip(), "scope": "Retained singlehand/shield/spear, armor/UI and controller tests only. Historical dual/shared-hilt tests excluded. Exact external singlehand-baseline comparison and native visual review are separate, not rerun by this tool."}
    summary["all_checks_pass"] = all(row["accepted"] for row in rows) and removal["accepted"] and not changed and summary["runner_unchanged"] and not pins_after["mismatches"]
    save(out / "summary.json", summary)
    (out / "RESULT.md").write_text(f"Retained jobs: {summary['accepted_jobs']}/33; PASS assertions: {summary['pass_assertions']}/1340.\nSeparate removal gate: {removal['pass_lines']}/20; accepted: {removal['accepted']}.\nSource stability: {not changed}. All checks pass: {summary['all_checks_pass']}.\n\n" + summary["scope"] + "\n")
    print("SUMMARY " + json.dumps({key: summary[key] for key in ["fresh_jobs", "accepted_jobs", "pass_assertions", "sources_unchanged", "all_checks_pass"]}), flush=True)
    return 0 if summary["all_checks_pass"] else 1

if __name__ == "__main__":
    raise SystemExit(main())
