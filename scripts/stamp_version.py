#!/usr/bin/env python3
"""Copy the public Godot export and stamp its published build information."""

import argparse
import json
import shutil
import subprocess
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo


ROOT = Path(__file__).resolve().parents[1]
WORKFLOW = ".github/workflows/version-deploy.yml"
PUBLIC_FILES = (
    "index.html",
    "index.js",
    "index.wasm",
    "index.pck",
    "index.png",
    "index.icon.png",
    "index.apple-touch-icon.png",
    "index.audio.position.worklet.js",
    "index.audio.worklet.js",
    "web-display.css",
    "web-display.js",
)
ENGINE_SCRIPT = '<script src="index.js"></script>'


def git(*arguments: str) -> str:
    return subprocess.check_output(
        ["git", *arguments],
        cwd=ROOT,
        text=True,
    ).strip()


def format_version(commits_after_anchor: int) -> str:
    if commits_after_anchor < 0:
        raise ValueError("El número de commits no puede ser negativo")
    thousandths = 1000 + commits_after_anchor
    return f"{thousandths // 1000}.{thousandths % 1000:03d}"


def published_version() -> str:
    introductions = git(
        "log",
        "--first-parent",
        "--diff-filter=A",
        "--format=%H",
        "--",
        WORKFLOW,
    ).splitlines()
    if not introductions:
        raise RuntimeError("No se encontró el commit que introdujo el workflow")

    anchor = introductions[-1]
    count = int(git("rev-list", "--count", f"{anchor}..HEAD"))
    return format_version(count)


def stamp_html(html: str, version: str, built_at: str) -> str:
    if html.count(ENGINE_SCRIPT) != 1:
        raise ValueError("No se encontró una única carga de index.js")

    build_script = (
        "<script>"
        f"window.chipdaleBuildVersion = {json.dumps(version)};"
        f"window.chipdaleBuildTime = {json.dumps(built_at)};"
        "</script>\n\t\t"
    )
    return html.replace(ENGINE_SCRIPT, build_script + ENGINE_SCRIPT, 1)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()

    version = published_version()
    built_at = datetime.now(
        ZoneInfo("America/Argentina/Cordoba")
    ).isoformat(timespec="seconds")

    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    if any(output.iterdir()):
        parser.error("--output debe ser un directorio vacío")

    for filename in PUBLIC_FILES:
        shutil.copy2(ROOT / filename, output / filename)

    html_path = output / "index.html"
    html_path.write_text(
        stamp_html(html_path.read_text(encoding="utf-8"), version, built_at),
        encoding="utf-8",
    )
    print(f"Chip 'n Dale {version} — {built_at}")


if __name__ == "__main__":
    main()
