import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

from stamp_version import copy_fingerprinted_pack, fingerprint_pack, format_version, select_pack, stamp_html


class VersionTests(unittest.TestCase):
    def test_integer_version_sequence(self):
        self.assertEqual(format_version(0), "1.000")
        self.assertEqual(format_version(1), "1.001")
        self.assertEqual(format_version(999), "1.999")
        self.assertEqual(format_version(1000), "2.000")

    def test_stamp_is_before_engine_script(self):
        html = '<script src="index.js"></script>'
        stamped = stamp_html(html, "1.042", "2026-12-11T15:00:00+00:00", "martinc2015")
        self.assertIn('window.chipdaleBuildVersion = "1.042"', stamped)
        self.assertIn('window.chipdaleBuildTime = "2026-12-11T15:00:00+00:00"', stamped)
        self.assertIn('window.chipdalePublishedText = "11/12/2026 - 12:00 hs"', stamped)
        self.assertIn('window.chipdaleCommitLogin = "martinc2015"', stamped)
        self.assertLess(stamped.index("chipdaleBuildVersion"), stamped.index("index.js"))

    def test_stamp_selects_only_fingerprinted_boot_files(self):
        html = '<script src="index.js"></script>'
        args = (html, "1.046", "2026-12-14T16:00:00-03:00", "martinc2015")
        out = stamp_html(*args, "engine-1234567890abcdef.bin", "index-loader-fedcba0987654321.js")
        self.assertIn('window.chipdaleCompactEngine = "engine-1234567890abcdef.bin";', out)
        self.assertIn('<script src="index-loader-fedcba0987654321.js"></script>', out)
        with self.assertRaises(ValueError):
            stamp_html(*args, "../engine.bin", "index.js")
        with self.assertRaises(ValueError):
            stamp_html(*args, "", "../index.js")

    def test_boot_preloads_the_two_fingerprinted_downloads_in_the_head(self):
        html = '<head><meta charset="utf-8"></head><script src="index.js"></script>'
        pack = "index-1212121212121212.pck"
        engine = "engine-1234567890abcdef.bin"
        out = stamp_html(html, "1.047", "2026-12-14T16:00:00-03:00",
                         compact_engine=engine, game_pack=pack)
        for name in (engine, pack):
            hint = f'<link rel="preload" as="fetch" href="{name}" crossorigin="anonymous">'
            self.assertIn(hint, out)
            self.assertLess(out.index(hint), out.index("</head>"))
        self.assertNotIn('href="index.wasm"', out)

    def test_author_is_only_a_github_login(self):
        html = '<script src="index.js"></script>'
        for invalid in ('martin@example.com', '</script>', 'a' * 40):
            stamped = stamp_html(html, "1.042", "2026-12-11T15:00:00+00:00", invalid)
            self.assertIn('window.chipdaleCommitLogin = "";', stamped)
            self.assertNotIn(f'window.chipdaleCommitLogin = "{invalid}";', stamped)

    def test_missing_engine_script_fails(self):
        with self.assertRaises(ValueError):
            stamp_html("<html></html>", "1.000", "2026-12-11T12:00:00-03:00")

    def test_game_pack_gets_a_name_derived_from_its_bytes(self):
        with TemporaryDirectory() as folder:
            root = Path(folder)
            legacy = root / "index.pck"
            legacy.write_bytes(b"menu nuevo")
            first = fingerprint_pack(root)
            self.assertRegex(first, r"^index-[a-f0-9]{16}\.pck$")
            self.assertEqual((root / first).read_bytes(), legacy.read_bytes())
            self.assertEqual(fingerprint_pack(root), first)
            legacy.write_bytes(b"otro juego")
            self.assertNotEqual(fingerprint_pack(root), first)
            previous = root / "previous.pck"
            previous.write_bytes(b"menu anterior")
            name = copy_fingerprinted_pack(previous, root)
            self.assertEqual((root / name).read_bytes(), b"menu anterior")
            self.assertEqual(legacy.read_bytes(), b"otro juego")

    def test_loader_uses_fingerprinted_pack_from_same_release(self):
        src = 'const GODOT_CONFIG = {"executable":"index","fileSizes":{"index.pck":123,"index.wasm":456}};'
        filename = "index-1234567890abcdef.pck"
        out = select_pack(src, filename)
        self.assertIn(f'"mainPack":"{filename}"', out)
        self.assertIn(f'"{filename}":123', out)
        self.assertIn('"executable":"index"', out)
        self.assertNotIn('"index.pck"', out)
        rebuilt = select_pack(src, filename, 789)
        self.assertIn(f'"{filename}":789', rebuilt)
        self.assertNotIn(f'"{filename}":123', rebuilt)
        with self.assertRaises(ValueError):
            select_pack(src, '../index.pck')


if __name__ == "__main__":
    unittest.main()
