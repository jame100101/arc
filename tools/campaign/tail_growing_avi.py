#!/usr/bin/env python3
"""Pipe one growing Godot MJPEG/PCM recording to stdout, within explicit limits."""
import argparse
import json
import os
from pathlib import Path
import sys
import time


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("avi", type=Path)
    ap.add_argument("producer_status", type=Path)
    ap.add_argument("--max-bytes", type=int, default=256 * 1024 * 1024)
    ap.add_argument("--stall-s", type=float, default=45)
    opts = ap.parse_args()
    if opts.max_bytes <= 0 or opts.stall_s <= 0:
        ap.error("limits must be positive")
    first = time.monotonic()
    last = first
    delivered = 0
    during = 0
    with_source = None
    try:
        while True:
            if with_source is None and opts.avi.is_file():
                with_source = opts.avi.open("rb", buffering=0)
            data = with_source.read(65536) if with_source else b""
            if data:
                delivered += len(data)
                if delivered > opts.max_bytes:
                    raise ValueError("capture input exceeds byte limit")
                if not opts.producer_status.exists():
                    during += len(data)
                sys.stdout.buffer.write(data)
                sys.stdout.buffer.flush()
                last = time.monotonic()
                continue
            if opts.producer_status.exists():
                # Writer creates status atomically only after closing the AVI.
                # Recheck size: it may have grown between the EOF and status checks.
                if with_source and os.fstat(with_source.fileno()).st_size > delivered:
                    continue
                rc = opts.producer_status.read_text().strip()
                if rc != "0" or not delivered or not during:
                    raise ValueError(f"recording not completed live (producer={rc}, bytes={delivered}, live={during})")
                print(json.dumps({"bytes": delivered, "live_bytes": during,
                                  "wall_s": round(time.monotonic() - first, 3)}), file=sys.stderr)
                return
            if time.monotonic() - last > opts.stall_s:
                raise TimeoutError("recording stopped supplying AVI bytes")
            time.sleep(0.05)
    finally:
        if with_source:
            with_source.close()


if __name__ == "__main__":
    try:
        main()
    except (OSError, TimeoutError, ValueError) as exc:
        sys.exit(str(exc))
