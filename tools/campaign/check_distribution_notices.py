#!/usr/bin/env python3
"""Stage or verify ARC notices against the exact source checkout. No release actions."""
import argparse
import hashlib
from pathlib import Path, PurePosixPath
import stat
import sys
from zipfile import BadZipFile, ZipFile

GODOT = {
    "Godot-LICENSE.txt": "0e3ba08d6b2e8cf435241829c96f10b74e4356fe",
    "Godot-COPYRIGHT.txt": "b07aaa42be2ad34862c8196f642381845f8d58ec",
}
LIMIT = 2 * 1024 * 1024
ASSET_NOTICES = (
    "DejaVu-Font.txt",
    "Noto-CJK.txt",
    "Noto-subset-verification.json",
    "KayKit_1.1_CC0.txt",
    "KayKit_Character_Animations_1.1_License.txt",
    "KayKit_Rifle_Reference_Provenance.json",
    "Quaternius_Assault_Rifle_CC0.txt",
    "Quaternius_Assault_Rifle_Provenance.json",
    "Quaternius_Melee_UAL1_Standard_License.txt",
    "Quaternius_Melee_UAL2_Standard_License.txt",
    "Quaternius_UAL1_License.txt",
    "Quaternius_UAL2_License.txt",
    "Quaternius_UBC_License.txt",
    "melee_asset_provenance.json",
    "rifle-gun-shot-02-PROVENANCE.md",
)


def checked_read(path):
    if not path.is_file() or not 0 < path.stat().st_size <= LIMIT:
        raise ValueError(f"missing, empty or oversized notice: {path}")
    return path.read_bytes()


def source_notices(source, godot, *, upstream_names=False):
    paths = {
        "THIRD_PARTY.md": "THIRD_PARTY.md",
        "licenses/Play-OFL.txt": "assets/ui/wenrexa/Play-OFL.txt",
        "licenses/README.md": "assets/ui/wenrexa/README.md",
        "licenses/Wenrexa-field-reference.md": "assets/ui/wenrexa/field-reference/README.md",
        "licenses/Pine-Forest-SOURCE_RECEIPT.json":
            "docs/validation/pine-integration/SOURCE_RECEIPT.json",
    }
    paths.update({f"licenses/{name}": f"assets/licenses/{name}" for name in ASSET_NOTICES})
    expected = {name: checked_read(source / path) for name, path in paths.items()}
    for name, digest in GODOT.items():
        filename = name.removeprefix("Godot-") if upstream_names else name
        value = checked_read(godot / filename)
        encoded = f"blob {len(value)}\0".encode() + value
        if hashlib.sha1(encoded).hexdigest() != digest:
            raise ValueError(f"{name}: expected Godot 4.6.3 notice")
        expected[f"licenses/{name}"] = value
    return expected


def stage(root, expected):
    if not root.is_dir():
        raise ValueError("staging root must already exist")
    # Check for conflicting paths before adding any files.
    for name, value in expected.items():
        path = root / name
        if any(part.is_symlink() for part in (path, path.parent)):
            raise ValueError(f"symlink at notice path: {name}")
        if path.exists() and checked_read(path) != value:
            raise ValueError(f"refusing to overwrite a different notice: {name}")
    for name, value in expected.items():
        path = root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        if not path.exists():
            with path.open("xb") as output:
                output.write(value)


def verify_open_archive(z, expected):
    entries = {}
    for info in z.infolist():
        name = info.filename.rstrip("/")
        parts = name.split("/")
        if not name or any(p in {"", ".", ".."} for p in parts) or "\\" in name or ":" in name:
            raise ValueError(f"ambiguous ZIP member path: {info.filename}")
        key = str(PurePosixPath(name)).casefold()
        if key in entries:
            raise ValueError(f"duplicate ZIP path: {name}")
        entries[key] = info
    for name, value in expected.items():
        info = entries.get(name.casefold())
        if info is None or info.filename != name or info.is_dir():
            raise ValueError(f"missing notice at ZIP root: {name}")
        if stat.S_IFMT(info.external_attr >> 16) not in (0, stat.S_IFREG):
            raise ValueError(f"notice is not a regular file: {name}")
        if info.file_size != len(value) or z.read(info) != value:
            raise ValueError(f"notice bytes differ from source: {name}")


def verify(archive, expected):
    with ZipFile(archive) as z:
        verify_open_archive(z, expected)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("action", choices=("stage", "verify"))
    p.add_argument("source", type=Path, help="exact build source checkout")
    p.add_argument("godot", type=Path, help="directory with official 4.6.3 notices")
    p.add_argument("target", type=Path, help="staging directory or distribution ZIP")
    args = p.parse_args()
    try:
        expected = source_notices(args.source, args.godot)
        (stage if args.action == "stage" else verify)(args.target, expected)
    except (OSError, ValueError, BadZipFile, RuntimeError) as error:
        print(f"notices: {error}", file=sys.stderr)
        return 1
    print(f"notices {args.action}: {len(expected)} exact files; no runtime or redistribution clearance")
    return 0


if __name__ == "__main__":
    sys.exit(main())
