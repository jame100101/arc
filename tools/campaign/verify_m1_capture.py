#!/usr/bin/env python3
"""Reject incomplete or mixed M1 image sets before encoding."""
import argparse
import json
from pathlib import Path

EVENTS = (
    "menu", "forest", "picked_up", "inventory", "selected", "resumed",
    "battery", "supply_b", "console", "exit_countdown", "settlement",
    "returned_menu", "last_menu",
)


def verify(take):
    take = Path(take)
    route = take / "route.json"
    if route.is_symlink() or not route.is_file():
        raise ValueError("missing take-local route receipt")
    receipt = json.loads(route.read_text(encoding="utf-8"))
    if (
        receipt["schema"] != 2 or receipt["rendered"] is not True
        or receipt["failures"] != [] or receipt["sample_rate"] != 10
        or receipt["fps"] != 30 or (receipt["width"], receipt["height"]) != (1280, 720)
    ):
        raise ValueError("expected a successful rendered 720p take")
    if not all(step["pass"] is True for step in receipt["steps"]) or not receipt["steps"]:
        raise ValueError("route assertions did not pass")
    frames = receipt["frames"]
    count = receipt["sample_count"]
    if type(frames) is not int or type(count) is not int or not 250 <= count <= 600:
        raise ValueError("invalid sample count")
    # Capture starts before the first scene; finish can precede that frame's draw.
    if frames < 1 or abs(count - (frames // 3)) > 1:
        raise ValueError("sample count does not match the recorded cadence")
    events = receipt["events"]
    offsets = [mark["frame"] for mark in events]
    if (
        tuple(mark["id"] for mark in events) != EVENTS
        or any(type(i) is not int for i in offsets)
        or not 0 <= offsets[0] < offsets[-1] < frames
        or any(a >= b for a, b in zip(offsets, offsets[1:]))
    ):
        raise ValueError("route milestones are missing or out of order")
    ordered = [take / f"m1-{i:04d}.jpg" for i in range(count)]
    if {p.name for p in take.iterdir()} != {"route.json", *(p.name for p in ordered)}:
        raise ValueError("missing or unexpected files in the take")
    if any(p.is_symlink() or not p.is_file() or p.stat().st_size == 0 for p in ordered):
        raise ValueError("invalid frame file")
    return count


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("take", type=Path)
    args = parser.parse_args()
    try:
        print(verify(args.take))
    except (OSError, ValueError, KeyError, IndexError, TypeError) as exc:
        parser.exit(2, f"Capture rejected: {exc}\n")
