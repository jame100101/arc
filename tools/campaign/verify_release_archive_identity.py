#!/usr/bin/env python3
"""Check a downloaded ARC ZIP or the desktop pair against the pinned build record."""
import argparse
import hashlib
import json
import plistlib
from pathlib import Path, PurePosixPath
import re
import stat
import struct
import sys
from xml.parsers.expat import ExpatError
from zipfile import BadZipFile, ZipFile

from check_distribution_notices import source_notices, verify_open_archive

MAX_ZIP = 512 * 1024 * 1024
MAX_PCK = 256 * 1024 * 1024
ARCHIVE_ERRORS = (OSError, ValueError, BadZipFile, RuntimeError, NotImplementedError)


def require(value, message):
    if not value:
        raise ValueError(message)


def digest(stream, first=b""):
    sha = hashlib.sha256(first)
    for chunk in iter(lambda: stream.read(1024 * 1024), b""):
        sha.update(chunk)
    return sha.hexdigest()


def hex_id(value, size, label):
    require(re.fullmatch(f"[0-9a-f]{{{size}}}", value),
            f"{label} must be {size} lowercase hex digits")
    return value


def regular_member(item, max_size, label):
    mode = item.external_attr >> 16
    require(0 < item.file_size <= max_size and not (item.flag_bits & 1)
            and stat.S_IFMT(mode) in (0, stat.S_IFREG), f"invalid {label} member")


def check_desktop_executable(z, files, pack, platform):
    if platform == "windows":
        name = str(pack.with_suffix(".exe"))
        require(name in files, "expected same-stem Windows EXE next to its PCK")
        item = files[name]
        regular_member(item, MAX_ZIP, "Windows executable")
        with z.open(item) as body:
            dos = body.read(64)
            require(len(dos) == 64 and dos[:2] == b"MZ", "invalid Windows executable header")
            pe_offset, = struct.unpack_from("<I", dos, 60)
            require(64 <= pe_offset <= min(1048576, item.file_size - 26),
                    "invalid Windows PE offset")
            body.seek(pe_offset)
            pe = body.read(26)
        require(len(pe) == 26 and pe[:6] == b"PE\0\0\x64\x86"
                and struct.unpack_from("<H", pe, 20)[0] >= 2
                and struct.unpack_from("<H", pe, 22)[0] & 0x2002 == 0x0002
                and pe[24:26] == b"\x0b\x02", "expected an x64 Windows executable")
        return name

    require(len(pack.parts) >= 4 and pack.parts[-4].endswith(".app")
            and pack.parts[-3:-1] == ("Contents", "Resources"),
            "expected macOS app Contents/Resources PCK")
    app = pack.parent.parent
    plist_name = str(app / "Info.plist")
    require(plist_name in files, "expected macOS app Info.plist")
    plist_item = files[plist_name]
    regular_member(plist_item, 64 * 1024, "macOS Info.plist")
    try:
        values = plistlib.loads(z.read(plist_item))
    except (ValueError, TypeError, OverflowError, ExpatError) as exc:
        raise ValueError("invalid macOS Info.plist") from exc
    exe = values.get("CFBundleExecutable") if isinstance(values, dict) else None
    require(isinstance(exe, str) and exe not in ("", ".", "..")
            and not any(c in exe for c in ("/", "\\", ":", "\0")),
            "invalid macOS bundle executable name")
    name = str(app / "MacOS" / exe)
    require(name in files, "macOS bundle executable is missing")
    item = files[name]
    regular_member(item, MAX_ZIP, "macOS executable")
    with z.open(item) as body:
        prefix = body.read(8)
        require(len(prefix) == 8 and prefix[:4] in (b"\xca\xfe\xba\xbe", b"\xca\xfe\xba\xbf"),
                "expected a universal Mach-O executable")
        count, = struct.unpack_from(">I", prefix, 4)
        require(2 <= count <= 16, "invalid universal Mach-O slice count")
        fmt = ">IIQQII" if prefix[3] == 0xbf else ">IIIII"
        size = struct.calcsize(fmt)
        entries = body.read(count * size)
    require(len(entries) == count * size, "truncated universal Mach-O table")
    ranges, cpus = [], set()
    for cpu, _, offset, length, *_ in struct.iter_unpack(fmt, entries):
        require(offset >= 8 + count * size and length >= 32 and offset + length <= item.file_size,
                "invalid universal Mach-O slice range")
        ranges.append((offset, offset + length))
        cpus.add(cpu)
    ranges.sort()
    require(all(x[1] <= y[0] for x, y in zip(ranges, ranges[1:])),
            "overlapping universal Mach-O slices")
    require({0x01000007, 0x0100000c} <= cpus, "expected Intel and Apple Silicon slices")
    return name


def check_build_record(z, files, revision):
    require("BUILD.txt" in files, "missing root BUILD.txt")
    item = files["BUILD.txt"]
    regular_member(item, 16 * 1024, "BUILD.txt")
    try:
        lines = z.read(item).decode("utf-8").splitlines()
    except UnicodeDecodeError as exc:
        raise ValueError("BUILD.txt is not UTF-8") from exc
    source = [line for line in lines if line.startswith("Source:")]
    engine = [line for line in lines if line.startswith("Godot:")]
    require(len(source) == 1 and source[0] == f"Source: {revision}",
            "BUILD.txt source differs from pinned revision")
    require(engine == ["Godot: 4.6.3 stable"], "BUILD.txt Godot version differs from pinned export version")


def verify(archive, platform, revision, expected_zip, expected_pck, notices=None):
    hex_id(revision, 40, "expected revision")
    hex_id(expected_zip, 64, "expected ZIP SHA-256")
    hex_id(expected_pck, 64, "expected PCK SHA-256")
    require(platform in ("windows", "macos"), "unsupported ARC release platform")
    # Hash and inspect the same open file. Never extract or run an archive member.
    with archive.open("rb") as stream:
        stream.seek(0, 2)
        zip_size = stream.tell()
        require(0 < zip_size <= MAX_ZIP, "ZIP size outside ARC release bounds")
        stream.seek(0)
        actual_zip = digest(stream)
        require(actual_zip == expected_zip, "downloaded ZIP SHA-256 differs from pinned build")
        stream.seek(0)
        with ZipFile(stream) as z:
            files = {}
            seen = set()
            for item in z.infolist():
                path = item.orig_filename.removesuffix("/")
                require(item.orig_filename == item.filename and path
                        and all(p not in {"", ".", ".."} and not p.endswith((" ", "."))
                                for p in path.split("/"))
                        and not any(c in path for c in ("\\", ":", "\0")),
                        "invalid or ambiguous ZIP path")
                key = path.casefold()
                require(key not in seen, "duplicate ZIP path")
                seen.add(key)
                if not item.is_dir():
                    files[path] = item
            check_build_record(z, files, revision)
            packs = [p for p in files if p.lower().endswith(".pck")]
            require(len(packs) == 1, "expected exactly one detached runtime PCK")
            path = PurePosixPath(packs[0])
            executable = check_desktop_executable(z, files, path, platform)
            item = files[str(path)]
            require(20 <= item.file_size <= MAX_PCK
                    and stat.S_IFMT(item.external_attr >> 16) in (0, stat.S_IFREG)
                    and not (item.flag_bits & 1), "invalid detached pack member")
            with z.open(item) as body:
                first = body.read(20)
                require(len(first) == 20 and first[:4] == b"GDPC"
                        and struct.unpack("<4I", first[4:]) in (
                            (2, 4, 6, 3), (3, 4, 6, 3)), "unexpected Godot PCK header")
                actual_pck = digest(body, first)
            require(actual_pck == expected_pck, "packed PCK SHA-256 differs from pinned build")
            if notices is not None:
                verify_open_archive(z, notices)
    return {
        "scope": "download identity only; does not establish source, signature or gameplay",
        "expected_build_revision": revision, "declared_build_revision": revision,
        "declared_godot": "4.6.3 stable", "platform": platform,
        "filename": archive.name, "zip_size": zip_size, "zip_sha256": actual_zip,
        "executable_path": executable, "pck_path": str(path), "pck_size": item.file_size, "pck_sha256": actual_pck,
        **({"exact_notice_count": len(notices)} if notices is not None else {}),
    }


def verify_pair(platform, archive, zip_sha, other_archive, other_sha, revision, pck_sha, notices, *, other_pck_sha=None):
    require(archive.resolve() != other_archive.resolve(), "desktop pair must use two download files")
    alternate = {"windows": "macos", "macos": "windows"}[platform]
    other_pck_sha = pck_sha if other_pck_sha is None else other_pck_sha
    results = {}
    for target, path, checksum, expected_pack in (
        (platform, archive, zip_sha, pck_sha),
        (alternate, other_archive, other_sha, other_pck_sha),
    ):
        try:
            results[target] = verify(path, target, revision, checksum, expected_pack, notices)
        except ARCHIVE_ERRORS as exc:
            raise ValueError(f"{target} download {path.name}: {exc}") from exc
    return {
        "scope": "archive identity and notice bytes only; native launch, signatures and gameplay not verified",
        "expected_build_revision": revision,
        **({"shared_pck_sha256": pck_sha} if pck_sha == other_pck_sha else {}),
        "exact_notice_count_per_archive": len(notices),
        "archives": results,
    }


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("platform", choices=("windows", "macos"))
    p.add_argument("archive", type=Path)
    p.add_argument("--revision", required=True, help="40-digit revision from pinned build record")
    p.add_argument("--zip-sha256", required=True, help="final signed/staged ZIP hash from that build")
    p.add_argument("--pack-sha256", required=True, help="runtime PCK hash from that build")
    p.add_argument("--peer", type=Path, help="other platform's downloaded ZIP from the same build")
    p.add_argument("--peer-zip-sha256", help="other platform's pinned ZIP hash")
    p.add_argument("--peer-pack-sha256", help="other platform's pinned PCK hash; defaults to primary PCK hash")
    p.add_argument("--project", type=Path, help="exact build checkout, required for a desktop pair")
    p.add_argument("--godot-notices", type=Path, help="pinned official Godot-*.txt directory")
    a = p.parse_args()
    if (a.peer is None) != (a.peer_zip_sha256 is None):
        p.error("--peer and --peer-zip-sha256 must be supplied together")
    if a.peer is None and a.peer_pack_sha256 is not None:
        p.error("--peer-pack-sha256 requires --peer")
    if (a.project is None) != (a.godot_notices is None):
        p.error("--project and --godot-notices must be supplied together")
    if a.peer is not None and a.project is None:
        p.error("the desktop pair also requires --project and --godot-notices")
    try:
        notices = source_notices(a.project, a.godot_notices) if a.project is not None else None
        if a.peer is None:
            result = verify(a.archive, a.platform, a.revision,
                            a.zip_sha256, a.pack_sha256, notices)
        else:
            result = verify_pair(a.platform, a.archive, a.zip_sha256, a.peer,
                                 a.peer_zip_sha256, a.revision, a.pack_sha256, notices,
                                 other_pck_sha=a.peer_pack_sha256)
        print(json.dumps(result, sort_keys=True))
    except ARCHIVE_ERRORS as exc:
        print(f"archive identity: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
