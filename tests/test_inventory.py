import csv
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from unittest.mock import patch

from tools import inventory


class InventoryTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.source = Path(temp.name) / "source"
        self.output = Path(temp.name) / "reports"
        self.source.mkdir()

    def make_file(self, name, content=b"original"):
        path = self.source / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)
        return path

    def run_inventory(self, output=None):
        with redirect_stdout(io.StringIO()), redirect_stderr(io.StringIO()) as stderr:
            status = inventory.main(["--source", str(self.source),
                                     "--output", str(output or self.output)])
        return status, stderr.getvalue()

    def report(self, name):
        return json.loads((self.output / name).read_text(encoding="utf-8"))

    def link(self, path, target, *, directory=False):
        try:
            path.symlink_to(target, target_is_directory=directory)
        except NotImplementedError as exc:
            self.skipTest(f"symlink unavailable: {exc}")
        except OSError as exc:
            if isinstance(exc, PermissionError) or getattr(exc, "winerror", None) == 1314:
                self.skipTest(f"symlink unavailable: {exc}")
            raise

    def test_cli_writes_three_reports_with_distinct_relative_paths_and_hashes(self):
        large = b"x" * (2 * inventory.CHUNK_SIZE + 17)
        original = self.make_file("a/Same.DAT", large)
        self.make_file("b/Same.DAT", b"second")
        self.make_file("empty", b"")
        (self.source / "empty-dir").mkdir()
        before = original.stat().st_mtime_ns
        result = subprocess.run(
            [sys.executable, str(Path(inventory.__file__).resolve()),
             "--source", str(self.source), "--output", str(self.output)],
            capture_output=True, text=True, check=False,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        expected = [
            {"relative_path": path, "size_bytes": len(data), "extension": extension,
             "sha256": hashlib.sha256(data).hexdigest()}
            for path, data, extension in (
                ("a/Same.DAT", large, ".dat"), ("b/Same.DAT", b"second", ".dat"),
                ("empty", b"", ""),
            )
        ]
        self.assertEqual(self.report("inventory.json"), expected)
        with (self.output / "inventory.csv").open(encoding="utf-8", newline="") as stream:
            self.assertEqual(list(csv.DictReader(stream)), [
                {key: str(value) for key, value in row.items()} for row in expected
            ])
        summary = self.report("summary.json")
        self.assertEqual(summary["status"], "complete")
        self.assertEqual(summary["file_count"], 3)
        self.assertEqual(summary["hashed_file_count"], 3)
        self.assertEqual(summary["total_bytes"], len(large) + 6)
        self.assertEqual(summary["extensions"], {
            "": {"file_count": 1, "total_bytes": 0},
            ".dat": {"file_count": 2, "total_bytes": len(large) + 6},
        })
        self.assertEqual(summary["top_level_entries"], ["a", "b", "empty", "empty-dir"])
        self.assertEqual(original.stat().st_mtime_ns, before)
        self.assertEqual(original.read_bytes(), large)

    def test_permission_errors_keep_other_results_and_mark_reports_partial(self):
        denied_file = self.make_file("locked.bin")
        denied_directory = self.make_file("restricted/hidden.bin").parent
        self.make_file("ok.bin")
        real_open = open
        real_scandir = os.scandir

        def guarded_open(path, *args, **kwargs):
            if path == denied_file:
                raise PermissionError(13, "Access denied")
            return real_open(path, *args, **kwargs)

        def guarded_scandir(path):
            if path == denied_directory:
                raise PermissionError(13, "Access denied")
            return real_scandir(path)

        with patch.object(inventory, "open", guarded_open, create=True), \
                patch.object(inventory.os, "scandir", guarded_scandir):
            status, diagnostic = self.run_inventory()
        self.assertEqual(status, 1)
        self.assertIn("locked.bin", diagnostic)
        self.assertIn("restricted", diagnostic)
        locked, ok = self.report("inventory.json")
        self.assertEqual(locked["size_bytes"], len(b"original"))
        self.assertIsNone(locked["sha256"])
        self.assertIsNotNone(ok["sha256"])
        summary = self.report("summary.json")
        self.assertEqual(summary["status"], "partial")
        self.assertEqual(summary["hashed_file_count"], 1)
        self.assertEqual([(error["relative_path"], error["operation"])
                          for error in summary["errors"]],
                         [("locked.bin", "hash"), ("restricted", "list")])

    def test_rejects_output_equal_to_or_inside_source(self):
        nested = self.source / "missing" / "reports"
        for output in (self.source, nested):
            with self.subTest(output=output):
                status, diagnostic = self.run_inventory(output)
                self.assertEqual(status, 2)
                self.assertIn("outside the source", diagnostic)
        self.assertEqual(list(self.source.iterdir()), [])

    def test_rejects_output_alias_into_source(self):
        self.link(self.output, self.source, directory=True)
        status, diagnostic = self.run_inventory(self.output / "reports")
        self.assertEqual(status, 2)
        self.assertIn("outside the source", diagnostic)
        self.assertEqual(list(self.source.iterdir()), [])

    def test_does_not_follow_file_directory_or_broken_links(self):
        other = self.source.parent / "other"
        other.mkdir()
        external_file = other / "external"
        external_file.write_bytes(b"not part of source")
        self.make_file("regular")
        self.link(self.source / "external-link", external_file)
        self.link(self.source / "loop", self.source, directory=True)
        self.link(self.source / "broken", other / "missing")
        status, diagnostic = self.run_inventory()
        self.assertEqual(status, 0, diagnostic)
        self.assertEqual([row["relative_path"] for row in self.report("inventory.json")],
                         ["regular"])
        self.assertEqual([item["relative_path"] for item in self.report("summary.json")["skipped"]],
                         ["broken", "external-link", "loop"])

    def test_windows_reparse_point_is_excluded(self):
        self.make_file("junction/should-not-be-read")
        real_lstat = Path.lstat

        def reparse_lstat(path):
            info = real_lstat(path)
            if path == self.source / "junction":
                return type("ReparsePoint", (), {
                    "st_mode": info.st_mode,
                    "st_file_attributes": inventory.stat.FILE_ATTRIBUTE_REPARSE_POINT,
                })()
            return info

        with patch.object(Path, "lstat", reparse_lstat):
            status, diagnostic = self.run_inventory()
        self.assertEqual(status, 0, diagnostic)
        self.assertEqual(self.report("inventory.json"), [])
        self.assertEqual(self.report("summary.json")["skipped"], [
            {"relative_path": "junction", "reason": "link_or_reparse_point"},
        ])

    def test_exclusive_report_creation_never_overwrites_a_hardlink_to_source(self):
        original = self.make_file("data")
        self.output.mkdir()
        alias = self.output / "inventory.json"
        scan = inventory.scan

        def create_alias_after_preflight(source):
            rows, summary = scan(source)
            os.link(original, alias)
            return rows, summary

        with patch.object(inventory, "scan", create_alias_after_preflight):
            status, _ = self.run_inventory()
        self.assertEqual(status, 2)
        self.assertEqual(original.read_bytes(), b"original")
        self.assertEqual(alias.read_bytes(), b"original")
        self.assertEqual(list(self.output.iterdir()), [alias])


if __name__ == "__main__":
    unittest.main()
