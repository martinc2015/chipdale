import unittest

from stamp_version import format_version, stamp_html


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

    def test_author_is_only_a_github_login(self):
        html = '<script src="index.js"></script>'
        for invalid in ('martin@example.com', '</script>', 'a' * 40):
            stamped = stamp_html(html, "1.042", "2026-12-11T15:00:00+00:00", invalid)
            self.assertIn('window.chipdaleCommitLogin = "";', stamped)
            self.assertNotIn(f'window.chipdaleCommitLogin = "{invalid}";', stamped)

    def test_missing_engine_script_fails(self):
        with self.assertRaises(ValueError):
            stamp_html("<html></html>", "1.000", "2026-12-11T12:00:00-03:00")


if __name__ == "__main__":
    unittest.main()
