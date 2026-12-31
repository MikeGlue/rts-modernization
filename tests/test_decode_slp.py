import contextlib
import io
import json
from pathlib import Path
import struct
import tempfile
import unittest
import zlib

from tests.test_probe_drs import build_drs
from tools.decode_slp import (OUTLINE_PLAYER, OUTLINE_SHIELD, PLAYER_BASE, SHADOW, TRANSPARENT,
                              SlpError, decode_frame, main, parse_palette, png_bytes, read_frames,
                              sheet, to_rgba)

ROWS = [
    (1, 1, bytes([0x08, 5, 6, 0x27, 9, 0x0F])),
    (0x8000, 0x8000, b""),
    (0, 0, bytes([0x16, 3, 0x05, 0x1B, 0x4E, 0x7E, 1, 0x02, 1, 7, 0x0F])),
]
EXPECTED = [
    [TRANSPARENT, 5, 6, 9, 9, TRANSPARENT],
    [TRANSPARENT] * 6,
    [PLAYER_BASE + 3, TRANSPARENT, SHADOW, OUTLINE_PLAYER, OUTLINE_SHIELD, 7],
]


def build_slp(rows=ROWS, width=6, version=b"2.0N"):
    height = len(rows)
    outline = 32 + 32
    commands = outline + 4 * height
    data_start = commands + 4 * height
    starts, body = [], b""
    for _, _, data in rows:
        starts.append(data_start + len(body))
        body += data
    return (struct.pack("<4si24s", version, 1, b"synthetic")
            + struct.pack("<IIIIiiii", commands, outline, 0, 0, width, height, 3, 2)
            + b"".join(struct.pack("<HH", left, right) for left, right, _ in rows)
            + struct.pack(f"<{height}I", *starts) + body)


def palette_text(count=256):
    lines = ["JASC-PAL", "0100", str(count)] + [f"{i} {i} {255 - i}" for i in range(count)]
    return ("\r\n".join(lines) + "\r\n").encode("ascii")


class SlpTests(unittest.TestCase):
    def test_palette_parses_and_rejects_bad_input(self):
        palette = parse_palette(palette_text())
        self.assertEqual((len(palette), palette[16]), (256, (16, 16, 239)))
        for bad in (b"JASC-PAL\r\n0100\r\n2\r\n1 2 3\r\n", palette_text().replace(b"\r\n0 0 255", b"\r\n0 0 300"),
                    palette_text(255), b"JASC-PAL", b"RIFF"):
            with self.assertRaises(ValueError):
                parse_palette(bad)

    def test_decodes_every_command_family_to_exact_width(self):
        data = build_slp()
        frames = read_frames(data)
        self.assertEqual((frames[0]["width"], frames[0]["height"], frames[0]["hotspot"]), (6, 3, [3, 2]))
        self.assertEqual(decode_frame(data, frames[0]), EXPECTED)

    def test_decodes_long_counts_next_byte_counts_and_extended_commands(self):
        row = (bytes([0x12, 0x00]) + bytes(range(256)) + bytes([0x00, 3, 1, 2, 3, 0x01, 2, 0x0A, 2, 5,
               0x07, 2, 9, 0x0B, 1, 0x2E, 0x5E, 1, 0x6E, 0x03, 2, 0x0F]))
        data = build_slp([(0, 0, row)], width=270)
        expected = (list(range(256)) + [1, 2, 3, TRANSPARENT, TRANSPARENT, PLAYER_BASE + 5,
                    PLAYER_BASE + 5, 9, 9, SHADOW, OUTLINE_PLAYER, OUTLINE_SHIELD, TRANSPARENT, TRANSPARENT])
        self.assertEqual(decode_frame(data, read_frames(data)[0]), [expected])
        data = build_slp([(0, 0, bytes([0x13, 0x00, 0x0F]))], width=256)
        self.assertEqual(decode_frame(data, read_frames(data)[0]), [[TRANSPARENT] * 256])

    def test_sheet_aligns_frames_on_their_hotspots(self):
        red, green = bytes((255, 0, 0, 255)), bytes((0, 255, 0, 255))
        width, height, rgba = sheet([({"width": 1, "height": 1, "hotspot": [0, 0]}, red),
                                     ({"width": 1, "height": 1, "hotspot": [1, 1]}, green)])
        self.assertEqual((width, height), (12, 6))
        pixel = lambda x, y: rgba[4 * (y * width + x):4 * (y * width + x) + 4]
        self.assertEqual((pixel(3, 3), pixel(8, 2)), (red, green))

    def test_structural_errors_fail_loudly(self):
        cases = {
            "filled 3 of 4": [(1, 1, bytes([0x08, 5, 6, 0x05, 0x0F]))],
            "overflows": [(1, 1, bytes([0x14, 1, 2, 3, 4, 5, 0x0F]))],
            "unsupported extended": [(0, 0, bytes([0x8E, 0x0F]))],
            "past the data": [(0, 0, bytes([0x18, 1, 2]))],
            "player shade 16 above 15": [(0, 0, bytes([0x1A, 16, 0x0F]))],
        }
        for message, rows in cases.items():
            data = build_slp(rows)
            with self.assertRaisesRegex(SlpError, message):
                decode_frame(data, read_frames(data)[0])
        with self.assertRaisesRegex(SlpError, "unsupported SLP version"):
            read_frames(build_slp(version=b"4.0X"))

    def test_rgba_uses_player_one_shades_and_png_round_trips(self):
        rgba = to_rgba(EXPECTED, parse_palette(palette_text()), player=1)
        pixel = lambda y, x: rgba[4 * (6 * y + x):4 * (6 * y + x) + 4]
        self.assertEqual(pixel(0, 1), bytes((5, 5, 250, 255)))
        self.assertEqual(pixel(2, 0), bytes((19, 19, 236, 255)))
        self.assertEqual(pixel(2, 2), b"\0\0\0\x80")
        self.assertEqual(pixel(2, 3), b"\0\0\0\0")
        png = png_bytes(6, 3, rgba)
        self.assertEqual(png[:8], b"\x89PNG\r\n\x1a\n")
        self.assertEqual(struct.unpack(">II", png[16:24]), (6, 3))
        length = struct.unpack(">I", png[33:37])[0]
        raw = zlib.decompress(png[41:41 + length])
        self.assertEqual(raw, b"".join(b"\0" + rgba[24 * y:24 * (y + 1)] for y in range(3)))

    def test_cli_renders_and_sweeps_without_touching_source(self):
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp, "copy")
            source.mkdir()
            Path(source, "GFX.DRS").write_bytes(build_drs(tables=[(b" pls", [(1, build_slp())])]))
            Path(source, "BAD.DRS").write_bytes(
                build_drs(tables=[(b" pls", [(1, build_slp([(0, 0, bytes([0x08, 1, 0x0F]))]))])]))
            Path(source, "PAL.DRS").write_bytes(build_drs(tables=[(b"anib", [(50500, palette_text())])]))
            before = {path.name: path.stat().st_mtime_ns for path in source.iterdir()}
            out = Path(temp, "out")

            def run(*args):
                with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                    return main(["--source", str(source), "--output", str(out), *args])

            self.assertEqual(run("render", "--archive", "GFX.DRS", "--id", "1",
                                 "--palette-archive", "PAL.DRS"), 0)
            folder = out / "GFX-1"
            self.assertEqual(sorted(p.name for p in folder.iterdir()),
                             ["frame000.png", "render.json", "sheet.png"])
            self.assertEqual(json.loads((folder / "render.json").read_text())["frames"][0]["width"], 6)
            self.assertEqual(run("sweep", "GFX.DRS"), 0)
            self.assertEqual(run("sweep", "GFX.DRS", "BAD.DRS"), 1)
            self.assertEqual(run("render", "--archive", "GFX.DRS", "--id", "2",
                                 "--palette-archive", "PAL.DRS"), 2)
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(main(["--source", str(source), "--output", str(source / "x"),
                                       "sweep", "GFX.DRS"]), 2)
            self.assertEqual({path.name: path.stat().st_mtime_ns for path in source.iterdir()}, before)


if __name__ == "__main__":
    unittest.main()
