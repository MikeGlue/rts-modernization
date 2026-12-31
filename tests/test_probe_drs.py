import contextlib
import io
import json
from pathlib import Path
import struct
import tempfile
import unittest
from unittest import mock

from tools.probe_drs import main, parse


def build_drs(copyright_length=60, tables=None, overlap=False):
    tables = tables or [(b" pls", [(1, b"2.0N" + bytes(28))]),
                        (b" vaw", [(2, b"RIFF" + struct.pack("<I", 4) + b"WAVE" + bytes(4))]),
                        (b"anib", [(3, b"JASC-PAL\r\n")])]
    header_size = copyright_length + 4 + 12 + 8
    info_offset = header_size + 12 * len(tables)
    first_file = info_offset + 12 * sum(len(files) for _, files in tables)
    table_list, infos, payload = b"", b"", b""
    offset = first_file
    for ext, files in tables:
        table_list += struct.pack("<4sii", ext, info_offset + len(infos), len(files))
        for file_id, data in files:
            start = offset - 4 if overlap and payload else offset
            infos += struct.pack("<iii", file_id, start, len(data))
            payload += data
            offset += len(data)
    header = struct.pack(f"<{copyright_length}s4s12sii", b"Synthetic notice\x1a", b"1.00",
                         b"swbg", len(tables), first_file)
    return header + table_list + infos + payload


class DrsTests(unittest.TestCase):
    def test_accepts_exactly_one_copyright_length(self):
        for length in (60, 40):
            image = build_drs(length)
            result = parse(io.BytesIO(image), len(image))
            self.assertEqual((result["layout"], result["copyright_length"]), ("valid", length))
            self.assertEqual([table["type"] for table in result["tables"]], ["slp", "wav", "bina"])
            self.assertTrue(result["plaintext"])
            self.assertEqual(result["unaccounted_bytes"], 0)

    def test_rejects_overlapping_and_truncated_archives(self):
        overlapping = build_drs(overlap=True)
        result = parse(io.BytesIO(overlapping), len(overlapping))
        self.assertEqual(result["layout"], "unrecognized")
        self.assertRegex(result["rejected"]["60"], "overlap")
        image = build_drs()
        result = parse(io.BytesIO(image[:-5]), len(image) - 5)
        self.assertEqual(result["layout"], "unrecognized")
        self.assertEqual(result["rejected"]["60"], "bina entry 3 out of bounds")

    def test_unrecognized_or_mistyped_payload_is_not_reported_as_plaintext(self):
        image = build_drs(tables=[(b" pls", [(1, bytes(32))])])
        result = parse(io.BytesIO(image), len(image))
        self.assertEqual((result["layout"], result["typed_entries_mismatched"]), ("valid", 1))
        self.assertFalse(result["plaintext"])
        image = build_drs(tables=[(b"anib", [(1, b"rule set\r\n"), (2, b"BM" + bytes(20)),
                                             (3, bytes(range(200, 232)))])])
        result = parse(io.BytesIO(image), len(image))
        self.assertEqual(result["signatures_by_table"]["bina"], {"text": 1, "bmp": 1, "other": 1})
        self.assertFalse(result["plaintext"])

    def test_cli_writes_index_outside_source_and_refuses_output_inside(self):
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp, "copy")
            (source / "Data").mkdir(parents=True)
            archive = source / "Data" / "SAMPLE.DRS"
            archive.write_bytes(build_drs())
            before = archive.stat().st_mtime_ns
            output = Path(temp, "index")
            run = lambda out: main(["--source", str(source), "--output", str(out), "Data/SAMPLE.DRS"])
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(run(output), 0)
                inside = source / "out"
                self.assertEqual(run(inside), 2)
            index = json.loads((output / "Data__SAMPLE.DRS.index.json").read_text(encoding="utf-8"))
            self.assertEqual([entry["id"] for entry in index["entries"]], [1, 2, 3])
            self.assertEqual(archive.stat().st_mtime_ns, before)
            self.assertEqual(sorted(path.name for path in source.rglob("*")), ["Data", "SAMPLE.DRS"])
            self.assertFalse(inside.exists())

    def _cli(self, source, output, *paths):
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()) as err:
            code = main(["--source", str(source), "--output", str(output), *paths])
        return code, err.getvalue()

    def test_cli_exit_codes_for_mistyped_archive_and_case_variant_output(self):
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp, "copy")
            source.mkdir()
            Path(source, "BAD.DRS").write_bytes(build_drs(tables=[(b" pls", [(1, bytes(32))])]))
            self.assertEqual(self._cli(source, Path(temp, "out"), "BAD.DRS")[0], 1)
            variant = Path(temp, "COPY", "x")
            if Path(temp, "COPY").exists():
                self.assertEqual(self._cli(source, variant, "BAD.DRS")[0], 2)
                self.assertFalse(variant.exists())

    def test_cli_refuses_symlinked_archive_and_changed_source(self):
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp, "copy")
            source.mkdir()
            archive = Path(source, "SAMPLE.DRS")
            archive.write_bytes(build_drs())
            with mock.patch("tools.probe_drs.snapshot", side_effect=[("before",), ("after",)]):
                code, err = self._cli(source, Path(temp, "out1"), "SAMPLE.DRS")
            self.assertEqual(code, 2)
            self.assertIn("source changed", err)
            try:
                Path(source, "LINK.DRS").symlink_to(archive)
            except OSError:
                self.skipTest("symlinks are not available")
            code, err = self._cli(source, Path(temp, "out2"), "LINK.DRS")
            self.assertEqual(code, 2)
            self.assertIn("symlink", err)
            self.assertFalse(Path(temp, "out2").exists())


if __name__ == "__main__":
    unittest.main()
