#!/usr/bin/env python3
"""Read evidence for an isolated ARC Depot first clear. Never writes a profile."""
import argparse
import hashlib
import json
from pathlib import Path
import sys

PROFILE = "arc_campaign_v1.json"
PINE = ["pine_recovery", "pine_relay", "pine_survey"]
DEPOT = "depot_dispatch"
FLOODWAY = "floodway_transit"
MANIFEST = "depot_manifest"
PRIOR_REWARDS = {"pine_recovery_token": 1, "relay_record": 1, "survey_report": 1}


def require(condition, detail):
    if not condition:
        raise ValueError(detail)


def read_file(directory, name=PROFILE):
    path = directory / name
    require(path.is_file() and 0 < path.stat().st_size <= 1024 * 1024,
            f"missing, empty or oversized profile: {path}")
    raw = path.read_bytes()
    data = json.loads(raw)
    require(isinstance(data, dict) and data.get("schema") == 1,
            f"not a schema 1 profile: {path}")
    return data, hashlib.sha256(raw).hexdigest()


def verify(before, settled, reopened):
    a, a_hash = read_file(before)
    b, b_hash = read_file(settled)
    c, c_hash = read_file(reopened)
    backup, backup_hash = read_file(settled, PROFILE + ".bak")
    _, reopen_backup_hash = read_file(reopened, PROFILE + ".bak")
    old = a["receipts"]
    new = b["receipts"]
    require(a["active"] == {} and a["completed_missions"] == PINE and
            a["unlocked_missions"] == PINE + [DEPOT] and a["stash"] == PRIOR_REWARDS,
            "seed must have exactly three Pine clears and one unopened Depot reward")
    require(len(old) == 3 and set(r["mission_id"] for r in old.values()) == set(PINE) and
            all(r["id"] == k and r["outcome"] == "extracted" for k, r in old.items()),
            "seed lacks three distinct successful Pine receipts")
    require(b["active"] == {} and b["completed_missions"] == PINE + [DEPOT] and
            b["unlocked_missions"] == PINE + [DEPOT, FLOODWAY],
            "Depot not finished or Floodway not newly unlocked")
    require(all(new.get(k) == r for k, r in old.items()), "an old receipt changed")
    sortie_id = f"sortie-{int(a['next_sortie'])}"
    require(set(new) - set(old) == {sortie_id}, "not exactly one new expected sortie")
    require(new[sortie_id] == {"id": sortie_id, "mission_id": DEPOT,
                               "outcome": "extracted", "rewards": {MANIFEST: 1}},
            "new receipt is not a successful Depot extraction paying one manifest")
    require(b["stash"] == dict(PRIOR_REWARDS, depot_manifest=1),
            "manifest duplicated or another inventory item changed")
    require(b["next_sortie"] == a["next_sortie"] + 1 and b["generation"] > a["generation"],
            "unexpected sortie serial or generation")
    active = backup["active"]
    require(backup["generation"] == b["generation"] - 1 and
            active.get("id") == sortie_id and active.get("mission_id") == DEPOT and
            active.get("extraction_confirmed") is True and
            active.get("interactions") == ["depot_power", "depot_transmitted"] and
            backup["receipts"] == old and
            backup["stash"] == a["stash"], "backup is not the pre-payout state")
    require(b_hash == c_hash and c == b and backup_hash == reopen_backup_hash,
            "main or backup changed after reopening")
    return {"scope": "read-only save evidence; not native gameplay or rendering proof",
            "first_clear": sortie_id, "manifest": 1, "total_receipts": len(new),
            "new_unlock": FLOODWAY, "seed_sha256": a_hash,
            "settled_sha256": b_hash, "backup_sha256": backup_hash,
            "reopened_sha256": c_hash, "reopened_backup_sha256": reopen_backup_hash}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ("before", "settled", "reopened"):
        parser.add_argument(arg, type=Path, help="directory containing the copied profile")
    args = parser.parse_args()
    try:
        require(len({p.resolve() for p in (args.before, args.settled, args.reopened)}) == 3,
                "provide three separate snapshot directories")
        print(json.dumps(verify(args.before, args.settled, args.reopened), sort_keys=True))
    except (OSError, ValueError, KeyError, TypeError, AttributeError, OverflowError) as exc:
        print(f"Depot readback failed: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
