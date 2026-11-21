#!/usr/bin/env python3
"""Fail-closed metadata only checks for the ARC Linux package smoke."""
import hashlib
import json
import os
import pathlib
import re
import struct
import sys

LIMIT = 4 * 1024 * 1024

def require(value, message):
    if not value:
        raise ValueError(message)

def sha(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()

def pck_info(path):
    """Godot 4.6.3 file_access_pack.cpp: unencrypted, ordinary standalone V2/V3 only."""
    with path.open("rb") as stream:
        length = path.stat().st_size
        def read(n):
            data = stream.read(n)
            require(len(data) == n, "truncated PCK directory")
            return data
        def one(fmt):
            return struct.unpack("<" + fmt, read(struct.calcsize("<" + fmt)))[0]
        magic = read(4)
        version, major, minor, patch, flags = [one("I") for _ in range(5)]
        require(magic == b"GDPC" and version in (2,3) and (major, minor, patch) == (4,6,3), "unexpected PCK header")
        require(flags & ~2 == 0, "encrypted / sparse / unsupported PCK flags")
        base = one("Q")
        if version == 3:
            directory = one("Q")
            require(40 <= directory < length, "invalid directory offset")
            stream.seek(directory)
        else:
            read(64)
        size = one("I")
        require(0 < size <= 250_000, "invalid pack entry count")
        names = set()
        for _ in range(size):
            n = one("I")
            require(0 < n < 32768, "path length out of range")
            path_data = read(n).rstrip(b"\x00").decode("utf-8", "strict")
            norm = path_data.removeprefix("res://")
            require(norm and not norm.startswith("/") and ".." not in norm.split("/") and norm not in names, "malformed or duplicate pack path")
            offset, content_size = one("Q"), one("Q")
            read(16)  # stored MD5; no extraction needed
            file_flags = one("I")
            require(file_flags == 0 and base + offset + content_size <= length, "unexpected entry flags or data bounds")
            names.add(norm)
        return (major, minor, patch), names

def pck(path):
    engine, names = pck_info(path)
    expected = ("scenes/front_menu.tscn", "scenes/maps/pine_forest.tscn", "scenes/maps/depot_yard.tscn",
                "scenes/maps/floodway.tscn", "scenes/maps/ridge_outpost.tscn",
                "scripts/campaign/campaign_session.gd", "assets/ui/wenrexa/reference-atlas.jpg",
                "assets/ui/wenrexa/field-reference/player-portrait-reference.png",
                "assets/ui/wenrexa/field-reference/supply-red.png",
                "assets/ui/wenrexa/field-reference/console-white.png",
                "assets/ui/wenrexa/field-reference/exit-white.png")
    def entry(name):
        # Godot may replace original path by a remap or an import record.
        return name in names or name + ".remap" in names or name + ".import" in names or (name.endswith(".gd") and name[:-3] + ".gdc" in names)
    absent = [name for name in expected if not entry(name)]
    require(not absent, "missing expected pack paths: " + ", ".join(absent))
    vendor_paths = [item for item in expected if item.startswith("assets/ui/wenrexa/")]
    for item in vendor_paths:
        leaf = item.rsplit("/", 1)[-1]
        imported = ".godot/imported/" + leaf + "-"
        require(item in names or any(name.startswith(imported) and name.endswith(".ctex") for name in names),
                "missing actual packed texture payload: " + leaf)
    excluded = ("tests/", "tools/", "docs/", "verification/", "assets/animations/local/")
    require(not any(name.startswith(excluded) for name in names), "excluded source/test/local files present in pack")
    print(json.dumps({"engine": engine, "pack_sha256": sha(path), "pack_entries": len(names),
                      "required_game_paths": len(expected), "wenrexa_paths_verified": len(vendor_paths),
                      "public_redistribution": "blocked-unresolved-image-provenance", "excluded_sources": True}))

def notices(folder):
    req = ["THIRD_PARTY.md", "licenses/Play-OFL.txt", "licenses/README.md",
           "licenses/Godot-LICENSE.txt", "licenses/Godot-COPYRIGHT.txt", "licenses/Wenrexa-field-reference.md",
           "licenses/Noto-CJK.txt", "licenses/DejaVu-Font.txt"]
    for file in req:
        require((folder / file).is_file() and (folder / file).stat().st_size > 0, "missing notice: " + file)
    text = (folder / "THIRD_PARTY.md").read_text()
    require("Wenrexa" in text and "不公开" in text, "Wenrexa distribution caveat missing")
    for suffix in ("UBC", "UAL1", "UAL2"):
        require((folder / "licenses" / ("Quaternius_" + suffix + "_License.txt")).stat().st_size > 0,
                "missing Quaternius Standard notice: " + suffix)
    print(json.dumps({"third_party_sha256": sha(folder / "THIRD_PARTY.md"),
                      "external_notice_gate": True, "public_redistribution": "blocked-unresolved-image-provenance"}))

def profile(path, step, number, row):
    require(path.is_file() and 0 < path.stat().st_size <= LIMIT, "primary absent or invalid size")
    state = json.loads(path.read_bytes())
    require(state.get("schema") == 1 and state.get("character_id") == "human", "unexpected fresh profile")
    require(state.get("stash") == {} and state.get("growth") == {} and state.get("loadout") == {}
            and state.get("completed_missions") == [] and state.get("unlocked_missions") == ["pine_recovery"],
            "unexpected unlock/reward/profile mutation")
    require(state.get("next_sortie") == number + 1, "wrong sortie counter")
    receipts = state.get("receipts")
    require(isinstance(receipts, dict), "invalid receipts")
    enrolled = step == "active"
    expected_ids = {f"sortie-{index}" for index in range(1, number + (0 if enrolled else 1))}
    require(set(receipts) == expected_ids, "wrong terminal receipts")
    for key, receipt in receipts.items():
        require(receipt == {"id": key, "mission_id": "pine_recovery", "outcome": "abandoned", "rewards": {}},
                "wrong abandonment receipt")
    active = state.get("active")
    require(isinstance(active, dict), "invalid active shape")
    if enrolled:
        require(active.get("id") == f"sortie-{number}" and active.get("mission_id") == "pine_recovery"
                and active.get("character_id") == "human" and active.get("interactions") == []
                and active.get("extraction_confirmed") is False, "wrong active sortie")
    else:
        require(not active, "abandoned profile still active")
    generation = state.get("generation")
    require(generation == number * 2 - int(enrolled), "unexpected generation / extra write")
    print(json.dumps({"stage": row, "kind": step, "generation": generation, "next_sortie": state["next_sortie"],
                      "active_id": active.get("id"), "receipts_count": len(receipts),
                      "main_count": 0, "stash_entries": 0, "primary_sha256": sha(path)}))

try:
    command, file, *extra = sys.argv[1:]
    path = pathlib.Path(file)
    if command == "pck":
        pck(path)
    elif command == "notices":
        notices(path)
    elif command == "profile":
        step, number, label = extra
        require(step in {"active", "abandoned"} and int(number) in (1,2), "unsupported smoke profile stage")
        profile(path, step, int(number), label)
    else:
        raise ValueError("unknown check")
except (ValueError, OSError, TypeError, KeyError, struct.error) as exc:
    print(f"check_package: {exc}", file=sys.stderr)
    sys.exit(1)
