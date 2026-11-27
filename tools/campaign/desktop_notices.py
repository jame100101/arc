#!/usr/bin/env python3
"""Stage notices for the next ARC distribution or compare them in a completed ZIP."""

import argparse
import hashlib
from pathlib import Path
import sys
from zipfile import BadZipFile, ZipFile


ENGINE_NOTICES = {
    "LICENSE.txt": "0e3ba08d6b2e8cf435241829c96f10b74e4356fe",
    "COPYRIGHT.txt": "b07aaa42be2ad34862c8196f642381845f8d58ec",
}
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


def git_blob_sha(data):
    return hashlib.sha1(b"blob " + str(len(data)).encode("ascii") + b"\0" + data).hexdigest()


def expected_notices(project, engine):
    pine = project / "docs/validation/pine-integration"
    files = {"THIRD_PARTY.md": project / "THIRD_PARTY.md"}
    files.update({f"licenses/{name}": project / "assets/licenses" / name for name in ASSET_NOTICES})
    files.update({
        "licenses/Play-OFL.txt": project / "assets/ui/wenrexa/Play-OFL.txt",
        "licenses/Pine-Forest-SOURCE_RECEIPT.json": pine / "SOURCE_RECEIPT.json",
    })
    data = {name: path.read_bytes() for name, path in files.items()}
    for name, pinned_sha in ENGINE_NOTICES.items():
        notice = (engine / name).read_bytes()
        if git_blob_sha(notice) != pinned_sha:
            raise ValueError(f"not the pinned Godot 4.6.3 notice: {name}")
        data[f"licenses/Godot-{name}"] = notice
    if any(not value.strip() for value in data.values()):
        raise ValueError("empty notice")
    return data


def stage(target, data):
    target.mkdir(exist_ok=False)
    (target / "licenses").mkdir()
    for name, value in data.items():
        (target / name).write_bytes(value)


def verify(archive_path, data):
    with ZipFile(archive_path) as archive:
        members = {}
        for entry in archive.infolist():
            if entry.filename in data:
                if entry.filename in members:
                    raise ValueError(f"duplicate notice: {entry.filename}")
                members[entry.filename] = entry
        for name, value in data.items():
            entry = members.get(name)
            if entry is None:
                raise ValueError(f"missing notice: {name}")
            if entry.file_size != len(value) or archive.read(entry) != value:
                raise ValueError(f"notice differs from source: {name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("stage", "verify"))
    parser.add_argument("target", type=Path, help="a new output directory or a completed ZIP")
    parser.add_argument("--project", type=Path, required=True, help="verified ARC source tree for the build")
    parser.add_argument("--godot-notices", type=Path, required=True, help="directory with the pinned LICENSE.txt and COPYRIGHT.txt")
    args = parser.parse_args()
    try:
        data = expected_notices(args.project, args.godot_notices)
        (stage if args.action == "stage" else verify)(args.target, data)
    except (OSError, BadZipFile, ValueError, RuntimeError) as error:
        print(f"ARC desktop notices: {error}", file=sys.stderr)
        return 1
    print(f"ARC desktop notices: {args.action} passed ({len(data)} files)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
