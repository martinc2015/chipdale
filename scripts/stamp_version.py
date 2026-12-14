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
DECODER_DIRECTORY = Path("vendor/chipdale-brotli-2.3.2")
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


def stamp_html(html: str, version: str, built_at: str, author: str = "",
               compact_engine: str = "", loader: str = "index.js",
               game_pack: str = "") -> str:
    if html.count(ENGINE_SCRIPT) != 1:
        raise ValueError("No se encontró una única carga de index.js")

    if compact_engine and not re.fullmatch(r"engine-[a-f0-9]{16}\.bin", compact_engine):
        raise ValueError("Nombre del motor compacto no válido")
    if loader != "index.js" and not re.fullmatch(r"index-loader-[a-f0-9]{16}\.js", loader):
        raise ValueError("Nombre del cargador no válido")
    if game_pack and not re.fullmatch(r"index-[a-f0-9]{16}\.pck", game_pack):
        raise ValueError("Nombre de paquete no válido")
    if compact_engine and game_pack:
        # fetch() in the loader uses same-origin credentials. Matching the
        # preload request lets Chromium reuse it rather than download twice.
        charset = '<meta charset="utf-8">'
        if html.count(charset) != 1:
            raise ValueError("No se encontró la cabecera de carga")
        hints = "".join(
            f'\n\t\t<link rel="preload" as="fetch" href="{name}" crossorigin="anonymous">'
            for name in (compact_engine, game_pack)
        )
        html = html.replace(charset, charset + hints, 1)
    published = datetime.fromisoformat(built_at).astimezone(
        ZoneInfo("America/Argentina/Cordoba")
    ).strftime("%d/%m/%Y - %H:%M hs")
    build_script = (
        "<script>"
        f"window.chipdaleBuildVersion = {json.dumps(version)};"
        f"window.chipdaleBuildTime = {json.dumps(built_at)};"
        f"window.chipdalePublishedText = {json.dumps(published)};"
        f"window.chipdaleCommitLogin = {json.dumps(verified_login(author))};"
        f"window.chipdaleCompactEngine = {json.dumps(compact_engine)};"
        "</script>\n\t\t"
    )
    return html.replace(ENGINE_SCRIPT, build_script + f'<script src="{loader}"></script>', 1)


def fingerprint_pack(output: Path) -> str:
    return copy_fingerprinted_pack(output / "index.pck", output)


def copy_fingerprinted_pack(pack: Path, output: Path) -> str:
    digest = hashlib.sha256(pack.read_bytes()).hexdigest()[:16]
    name = f"index-{digest}.pck"
    destination = output / name
    if not destination.exists():
        shutil.copy2(pack, destination)
    return name


def select_pack(html: str, filename: str, pack_size: int | None = None) -> str:
    if not re.fullmatch(r"index-[a-f0-9]{16}\.pck", filename):
        raise ValueError("Nombre de paquete no válido")
    config = "const GODOT_CONFIG = {"
    key = '"index.pck":'
    if html.count(config) != 1 or html.count(key) != 1:
        raise ValueError("No se encontró la configuración esperada del juego")
    encoded = json.dumps(filename)
    if pack_size is None:
        html = html.replace(key, encoded + ":", 1)
    else:
        if pack_size <= 0:
            raise ValueError("Tamaño de paquete no válido")
        html, count = re.subn(r'"index\.pck":\s*\d+', f"{encoded}:{pack_size}", html)
        if count != 1:
            raise ValueError("No se encontró el tamaño esperado del paquete")
    return html.replace(config, config + '"mainPack":' + encoded + ",", 1)


def build_fast_engine(output: Path) -> tuple[str, str]:
    """Publish a Brotli sibling without removing the stock WebAssembly fallback."""
    wasm = output / "index.wasm"
    temporary = output / "engine.tmp"
    subprocess.run(["node", "-e", """
        const fs = require('node:fs');
        const zlib = require('node:zlib');
        const [input, output] = process.argv.slice(1);
        const data = fs.readFileSync(input);
        const packed = zlib.brotliCompressSync(data, { params: {
            [zlib.constants.BROTLI_PARAM_QUALITY]: 11,
            [zlib.constants.BROTLI_PARAM_SIZE_HINT]: data.length,
        } });
        if (!zlib.brotliDecompressSync(packed).equals(data)) throw Error('WASM mismatch');
        fs.writeFileSync(output, packed);
    """, str(wasm), str(temporary)], check=True)
    compact_engine = f"engine-{hashlib.sha256(temporary.read_bytes()).hexdigest()[:16]}.bin"
    temporary.rename(output / compact_engine)
    loader = (output / "index.js").read_bytes()
    loader_name = f"index-loader-{hashlib.sha256(loader).hexdigest()[:16]}.js"
    (output / loader_name).write_bytes(loader)
    return compact_engine, loader_name


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--pack", type=Path, default=ROOT / "index.pck")
    parser.add_argument("--previous-pack", type=Path)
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
        source = args.pack if filename == "index.pck" else ROOT / filename
        shutil.copy2(source, output / filename)

    shutil.copytree(ROOT / DECODER_DIRECTORY, output / DECODER_DIRECTORY)

    html_path = output / "index.html"
    game_pack = fingerprint_pack(output)
    if args.previous_pack is not None:
        copy_fingerprinted_pack(args.previous_pack, output)
    html = select_pack(
        html_path.read_text(encoding="utf-8"), game_pack, (output / game_pack).stat().st_size
    )
    compact_engine, loader = build_fast_engine(output)
    html_path.write_text(
        stamp_html(html, version, built_at, author_login(), compact_engine, loader, game_pack),
        encoding="utf-8",
    )
    print(f"Chip 'n Dale {version} — {built_at}")


if __name__ == "__main__":
    main()
