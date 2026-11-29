#!/usr/bin/env python3
"""Compatibility CLI for staging or verifying the complete ARC notice set."""

import argparse
from pathlib import Path
import sys
from zipfile import BadZipFile

from check_distribution_notices import source_notices, stage, verify


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("stage", "verify"))
    parser.add_argument("target", type=Path, help="a new output directory or a completed ZIP")
    parser.add_argument("--project", type=Path, required=True, help="verified ARC source tree for the build")
    parser.add_argument("--godot-notices", type=Path, required=True, help="directory with the pinned LICENSE.txt and COPYRIGHT.txt")
    args = parser.parse_args()
    try:
        expected = source_notices(args.project, args.godot_notices, upstream_names=True)
        if args.action == "stage":
            args.target.mkdir(exist_ok=False)
            stage(args.target, expected)
        else:
            verify(args.target, expected)
    except (OSError, BadZipFile, ValueError, RuntimeError) as error:
        print(f"ARC desktop notices: {error}", file=sys.stderr)
        return 1
    print(f"ARC desktop notices: {args.action} passed ({len(expected)} exact files)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
