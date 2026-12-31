import io
import struct
import unittest

from tools.probe_headers import classify


class HeaderTests(unittest.TestCase):
    def test_reads_pe_header_at_declared_offset(self):
        image = bytearray(256)
        image[:2] = b"MZ"
        struct.pack_into("<I", image, 0x3C, 128)
        struct.pack_into("<4sHHIIIHHH", image, 128, b"PE\0\0", 0x14C,
                         1, 0, 0, 0, 2, 0, 0x010B)
        result = classify(io.BytesIO(image), len(image))
        self.assertEqual((result["format"], result["architecture"], result["pe_offset"]),
                         ("PE", "x86", 128))
        self.assertEqual(classify(io.BytesIO(image[:150]), 150)["confidence"], "unknown")

    def test_rejects_wave_markers_when_declared_range_exceeds_file(self):
        header = b"RIFF" + struct.pack("<I", 32) + b"WAVE"
        self.assertEqual(classify(io.BytesIO(header + bytes(28)), 40)["format"], "RIFF/WAVE")
        self.assertEqual(classify(io.BytesIO(header), len(header))["confidence"], "unknown")

    def test_one_plausible_slp_header_remains_probable(self):
        header = b"2.0N" + struct.pack("<I", 1) + bytes(56)
        self.assertEqual(classify(io.BytesIO(header), len(header))["confidence"], "probable")
        self.assertEqual(classify(io.BytesIO(header[:32]), 32)["confidence"], "unknown")
