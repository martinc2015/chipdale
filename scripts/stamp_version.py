#!/usr/bin/env python3
"""Copy the public Godot export and stamp its published build information."""

import argparse
import hashlib
import json
import os
import re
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


def verified_login(candidate: str) -> str:
    if re.fullmatch(r"[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?", candidate):
        return candidate
    return ""


def author_login() -> str:
    login = verified_login(os.environ.get("CHIPDALE_COMMIT_LOGIN", ""))
    if login:
        return login

    # Local preview / fallback when GitHub cannot return a linked author.
    address = git("show", "-s", "--format=%ae", "HEAD")
    match = re.fullmatch(r"(?:[0-9]+\+)?([^@]+)@users\.noreply\.github\.com", address)
    return verified_login(match[1]) if match else ""


def stamp_html(html: str, version: str, built_at: str, author: str = "") -> str:
    if html.count(ENGINE_SCRIPT) != 1:
        raise ValueError("No se encontró una única carga de index.js")

    published = datetime.fromisoformat(built_at).astimezone(
        ZoneInfo("America/Argentina/Cordoba")
    ).strftime("%d/%m/%Y - %H:%M hs")
    build_script = (
        "<script>"
        f"window.chipdaleBuildVersion = {json.dumps(version)};"
        f"window.chipdaleBuildTime = {json.dumps(built_at)};"
        f"window.chipdalePublishedText = {json.dumps(published)};"
        f"window.chipdaleCommitLogin = {json.dumps(verified_login(author))};"
        "</script>\n\t\t"
    )
    return html.replace(ENGINE_SCRIPT, build_script + ENGINE_SCRIPT, 1)


def fingerprint_pack(output: Path) -> str:
    pack = output / "index.pck"
    digest = hashlib.sha256(pack.read_bytes()).hexdigest()[:16]
    name = f"index-{digest}.pck"
    # Keep the stable filename available for an older cached HTML or local export.
    shutil.copy2(pack, output / name)
    return name


def select_pack(html: str, filename: str) -> str:
    if not re.fullmatch(r"index-[a-f0-9]{16}\.pck", filename):
        raise ValueError("Nombre de paquete no válido")
    config = "const GODOT_CONFIG = {"
    key = '"index.pck":'
    if html.count(config) != 1 or html.count(key) != 1:
        raise ValueError("No se encontró la configuración esperada del juego")
    encoded = json.dumps(filename)
    return html.replace(config, config + '"mainPack":' + encoded + ",", 1).replace(
        key, encoded + ":", 1
    )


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
    game_pack = fingerprint_pack(output)
    html = select_pack(html_path.read_text(encoding="utf-8"), game_pack)
    html_path.write_text(
        stamp_html(html, version, built_at, author_login()),
        encoding="utf-8",
    )
    print(f"Chip 'n Dale {version} — {built_at}")


if __name__ == "__main__":
    main()
