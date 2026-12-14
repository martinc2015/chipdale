#!/usr/bin/env python3
"""Losslessly reblock the baked music resource after regenerating it in Godot.

Run from the repo with: python scripts/repack_mobile_music.py
Requires the optional Python zstandard package (not a game/build dependency).
The on-disk RSCC layout follows Godot's core/io/file_access_compressed.cpp.
"""

from pathlib import Path
from struct import pack, unpack_from

from zstandard import ZstdCompressor, ZstdDecompressor

MAGIC = b"RSCC"
ZSTD = 2
BLOCK_SIZE = 1 << 20
ROOT = Path(__file__).resolve().parents[1]


def unpack_resource(data: bytes) -> bytes:
    magic, mode, size, total = unpack_from("<4sIII", data)
    if magic != MAGIC or mode != ZSTD or not size:
        raise ValueError("Expected a Zstandard-compressed Godot RSCC resource")
    count = total // size + 1
    sizes = unpack_from(f"<{count}I", data, 16)
    offset = 16 + 4 * count
    decoder = ZstdDecompressor()
    blocks = []
    for i, n in enumerate(sizes):
        expected = min(size, total - size * i)
        block = decoder.decompress(data[offset:offset + n], max_output_size=expected)
        if len(block) != expected:
            raise ValueError("Invalid decompressed block size")
        blocks.append(block)
        offset += n
    if data[offset:] != MAGIC:
        raise ValueError("Missing RSCC footer")
    return b"".join(blocks)


def pack_resource(raw: bytes) -> bytes:
    encoder = ZstdCompressor(level=19)
    blocks = [encoder.compress(raw[i:i + BLOCK_SIZE])
              for i in range(0, len(raw) + 1, BLOCK_SIZE)]
    return (pack("<4sIII", MAGIC, ZSTD, BLOCK_SIZE, len(raw))
            + pack(f"<{len(blocks)}I", *(len(block) for block in blocks))
            + b"".join(blocks) + MAGIC)


def main() -> None:
    resource = ROOT / "rescate-godot" / "mobile_music.res"
    original = resource.read_bytes()
    raw = unpack_resource(original)
    smaller = pack_resource(raw)
    if unpack_resource(smaller) != raw:
        raise RuntimeError("Repacking changed the original resource")
    if len(smaller) < len(original):
        resource.write_bytes(smaller)
    print(f"Music resource: {len(original):,} → {min(len(original), len(smaller)):,} bytes (lossless)")


if __name__ == "__main__":
    main()
