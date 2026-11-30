#!/usr/bin/env python3
"""Create a static, single-thread ARC preview tree. Does not deploy it."""
import argparse
import hashlib
from pathlib import Path
import re
import shutil
import tempfile
import subprocess
import sys

from check_distribution_notices import source_notices, stage

FILES = (
    "index.html", "index.js", "index.wasm", "index.pck", "index.png",
    "index.audio.worklet.js", "index.audio.position.worklet.js",
)
FORBIDDEN = ("reference-atlas", "map-terrain-example", "player-stats-example",
             "player-portrait-reference", "supply-red", "console-white", "exit-white",
             "arc_web_browser_probe")


def _export(engine, workspace, output):
    for name, args in (
        ("import", ("--editor", "--import")),
        ("export", ("--export-release", "ARC Web Preview", str(output / "index.html"))),
    ):
        result = subprocess.run([str(engine), "--headless", "--path", str(workspace), *args],
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        if result.returncode or re.search(r"(?m)^\s*(?:SCRIPT )?ERROR:", result.stdout):
            raise ValueError(f"{name} failed:\n{result.stdout[-10000:]}")


def _ignore(_path, names):
    return {n for n in names if n in {"local", ".godot", "__pycache__"}
            or any(marker in n for marker in FORBIDDEN)}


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
    with tempfile.TemporaryDirectory(prefix=".arc-web-build-", dir=output.parent) as tmp:
        workspace = Path(tmp)
        for name in ("assets", "scenes", "scripts", "shaders"):
            if (source / name).is_dir():
                shutil.copytree(source / name, workspace / name, ignore=_ignore)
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
    with (output / "index.wasm").open("rb") as fp:
        if fp.read(8) != b"\0asm\1\0\0\0":
            raise ValueError("invalid WebAssembly file")
    with (output / "index.pck").open("rb") as fp:
        if fp.read(4) != b"GDPC":
            raise ValueError("invalid PCK header")
        data = fp.read()
        for marker in FORBIDDEN:
            if marker.encode() in data:
                raise ValueError(f"hold: excluded reference or QA asset marker: {marker}")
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
