#!/usr/bin/env python3
"""Create a static, single-thread ARC preview tree. Does not deploy it."""
import argparse
import hashlib
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile
import sys

from check_distribution_notices import source_notices, stage

FILES = (
    "index.html", "index.js", "index.wasm", "index.pck", "index.png",
    "index.audio.worklet.js", "index.audio.position.worklet.js",
)
FORBIDDEN = ("reference-atlas", "map-terrain-example", "player-stats-example",
             "player-portrait-reference", "supply-red", "console-white", "exit-white",
             "arc_web_browser_probe")


# These are the only authored scenes for the public review. Player is the
# shared instance used by all three selected levels.
PREVIEW_SCENES = {
    "scenes/front_menu.tscn", "scenes/player.tscn", "scenes/field_run.tscn",
    "scenes/maps/depot_yard.tscn", "scenes/maps/floodway.tscn",
}
MAP_ART = {"training.png", "depot_yard.jpg", "floodway.jpg"}
PINE_SHARED = {"assets/maps/pine_forest/rocky_trail.jpg",
               "assets/maps/pine_forest/rocky_trail.jpg.import"}
OFF_SCOPE_PREFIXES = ("scripts/maps/pine_", "scripts/maps/ridge_", "scripts/enemies/pine_",
                      "scripts/enemies/ridge_", "scripts/campaign/ridge_relay_objective",
                      "scripts/level/", "scripts/ui/inventory_preview")


def _export(engine, workspace, output):
    for name, args in (
        ("import", ("--editor", "--import")),
        ("export", ("--export-release", "ARC Web Preview", str(output / "index.html"))),
    ):
        result = subprocess.run([str(engine), "--headless", "--path", str(workspace), *args],
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        if result.returncode or re.search(r"(?m)^\s*(?:SCRIPT )?ERROR:", result.stdout):
            raise ValueError(f"{name} failed:\n{result.stdout[-10000:]}")


def _allowed_source(path):
    name = path.rsplit("/", 1)[-1]
    if name in {"local", ".godot", "__pycache__"} or any(marker in name for marker in FORBIDDEN):
        return False
    if path.startswith(OFF_SCOPE_PREFIXES):
        return False
    if path.startswith("scenes/") and name.endswith(".tscn"):
        return path in PREVIEW_SCENES
    if path.startswith("assets/maps/pine_forest/"):
        return path in PINE_SHARED
    if path.startswith("assets/ui/maps/"):
        return name.removesuffix(".import") in MAP_ART
    return True


def _pack_entries(data):
    if len(data) < 40:
        raise ValueError("truncated PCK header")
    magic, version, major, minor, patch, flags, base, directory = struct.unpack_from("<4s5I2Q", data)
    if (magic, version, major, minor, patch, flags) != (b"GDPC", 3, 4, 6, 3, 2):
        raise ValueError("expected an unpackable Godot 4.6.3 v3 preview pack")
    if not 40 <= base <= directory <= len(data) - 4:
        raise ValueError("PCK directory out of range")
    count, = struct.unpack_from("<I", data, directory)
    if not 1 <= count <= 2000:
        raise ValueError("PCK entry count out of range")
    cursor = directory + 4
    entries = set()
    for _ in range(count):
        if cursor + 4 > len(data):
            raise ValueError("truncated PCK entry")
        length, = struct.unpack_from("<I", data, cursor)
        cursor += 4
        if not 1 <= length <= 4096 or cursor + length + 36 > len(data):
            raise ValueError("invalid PCK path length")
        path = data[cursor:cursor+length].rstrip(b"\0").decode()
        cursor += length
        offset, size, digest, entry_flags = struct.unpack_from("<QQ16sI", data, cursor)
        cursor += 36
        if (not path or path.startswith("/") or "\\" in path or "\0" in path
                or any(p in {".", "..", ""} for p in path.split("/"))
                or path in entries or entry_flags or base+offset+size > directory):
            raise ValueError(f"invalid PCK entry: {path}")
        if hashlib.md5(data[base+offset:base+offset+size], usedforsecurity=False).digest() != digest:
            raise ValueError(f"PCK integrity mismatch: {path}")
        entries.add(path)
    return entries


def verify_preview_pack(data):
    # UID cache can retain paths that were imported then excluded. Deny original
    # references there as well, but scenario path literals in scripts are fine.
    for marker in FORBIDDEN:
        if marker.encode() in data:
            raise ValueError(f"hold: excluded reference or QA asset marker: {marker}")
    entries = _pack_entries(data)
    scene_paths = {p.removesuffix(".remap") for p in entries
                   if p.startswith("scenes/") and p.endswith(".tscn.remap")}
    if scene_paths != PREVIEW_SCENES:
        raise ValueError(f"unexpected scene scope: {sorted(scene_paths ^ PREVIEW_SCENES)}")
    for path in entries:
        name = path.rsplit("/", 1)[-1]
        if (path.startswith(OFF_SCOPE_PREFIXES)
                or path.startswith("assets/maps/pine_forest/") and path not in PINE_SHARED
                or path.startswith("assets/ui/maps/") and name.removesuffix(".import") not in MAP_ART
                or path.startswith(".godot/imported/") and
                any(x in name for x in ("pine_forest.png", "ridge_outpost.png", "pine_near", "fir_near",
                                        "pine_far", "fir_far", "groundcover", "river_water"))):
            raise ValueError(f"PCK includes a map outside the preview: {path}")
    return len(entries)


# Godot mounts an independent in-memory copy of IDBFS in each runtime.
# Serialize cooperating ARC pages before startGame can populate that copy.
# Keep the same origin-wide name across preview releases, including cache paths.
SESSION_GUARD = r"""function arcStartExclusive(start) {
    return new Promise((resolve, reject) => {
        if (!navigator.locks || typeof navigator.locks.request !== 'function') {
            reject('浏览器不支持存档保护。请用支持 Web Locks 的浏览器通过 HTTPS 打开。');
            return;
        }
        navigator.locks.request('arc-web-userfs-v1', {mode: 'exclusive', ifAvailable: true}, async (lock) => {
            if (!lock) {
                reject('ARC 已在另一个标签页运行。关闭它后，再刷新此页。');
                return;
            }
            try {
                await start();
                resolve();
            } catch (error) {
                reject(error);
            }
            // The document owns the lock even after initialization. Destroying
            // the document releases it; never release while the FS may be live.
            await new Promise(() => {});
        }).catch(reject);
    });
}
"""


def guard_web_session(html):
    engine = "const engine = new Engine(GODOT_CONFIG);"
    start = "\t\tengine.startGame({"
    callbacks = "\t\t}).then(() => {\n\t\t\tsetStatusMode('hidden');"
    if [html.count(x) for x in (engine, start, callbacks)] != [1, 1, 1] or "arcStartExclusive" in html:
        raise ValueError("unexpected Godot Web shell; cannot protect the browser save")
    return (html.replace(engine, engine + "\n\n" + SESSION_GUARD)
            .replace(start, "\t\tarcStartExclusive(() => engine.startGame({")
            .replace(callbacks, "\t\t})).then(() => {\n\t\t\tsetStatusMode('hidden');"))


def build(engine, source, engine_notices, output):
    version = subprocess.check_output([str(engine), "--version"], text=True).strip()
    if version != "4.6.3.stable.official.7d41c59c4":
        raise ValueError("expected the official Godot 4.6.3 binary")
    if not (source / "project.godot").is_file() or output.is_relative_to(source):
        raise ValueError("use a valid source tree and an output directory outside it")
    notices = source_notices(source, engine_notices, upstream_names=True)
    output.mkdir(parents=True, exist_ok=False)
    # Godot's UID cache can retain the names of excluded sources if they
    # were imported first. Import only the clean preview resource subset.
    def ignore(directory, names):
        relative = Path(directory).relative_to(source)
        return {n for n in names if not _allowed_source((relative / n).as_posix())}

    with tempfile.TemporaryDirectory(prefix=".arc-web-build-", dir=output.parent) as tmp:
        workspace = Path(tmp)
        for name in ("assets", "scenes", "scripts", "shaders"):
            if (source / name).is_dir():
                shutil.copytree(source / name, workspace / name, ignore=ignore)
        for name in ("project.godot", "export_presets.cfg", "icon.svg", "icon.svg.import"):
            if (source / name).is_file():
                shutil.copyfile(source / name, workspace / name)
        _export(engine, workspace, output)

    files = sorted(x.name for x in output.iterdir())
    if files != sorted(FILES):
        raise ValueError(f"unexpected Web output files: {files}")
    html = (output / "index.html").read_text()
    if "const GODOT_THREADS_ENABLED = false;" not in html:
        raise ValueError("export requires cross-origin isolation; use the single-thread preset")
    (output / "index.html").write_text(guard_web_session(html), encoding="utf-8")
    with (output / "index.wasm").open("rb") as fp:
        if fp.read(8) != b"\0asm\1\0\0\0":
            raise ValueError("invalid WebAssembly file")
    count = verify_preview_pack((output / "index.pck").read_bytes())
    print(f"Verified {count} PCK entries and the exact three-level preview scope.")
    stage(output, notices)
    (output / ".nojekyll").touch()
    (output / "SHA256SUMS.txt").write_text("".join(
        f"{hashlib.sha256((output / name).read_bytes()).hexdigest()}  {name}\n" for name in FILES
    ))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--source", type=Path, required=True)
    p.add_argument("--godot-notices", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    a = p.parse_args()
    try:
        build(a.godot.resolve(), a.source.resolve(), a.godot_notices.resolve(), a.output.resolve())
    except (OSError, ValueError, subprocess.SubprocessError) as e:
        print(e, file=sys.stderr)
        return 1
    print("ARC Web Preview staged; browser and public distribution gates are separate.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
