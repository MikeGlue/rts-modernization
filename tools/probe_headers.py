"""Classify bounded headers from explicitly selected, read-only local samples."""

import argparse
import json
from pathlib import Path
import stat
import struct
import sys

from tools.inventory import is_link


def classify(stream, size):
    head = stream.read(64)
    if head.startswith(b"MZ"):
        if len(head) == 64:
            offset, = struct.unpack_from("<I", head, 0x3C)
            if 64 <= offset <= size - 26:
                stream.seek(offset)
                pe = stream.read(26)
                if len(pe) == 26 and pe.startswith(b"PE\0\0"):
                    machine, sections = struct.unpack_from("<HH", pe, 4)
                    optional_size, flags = struct.unpack_from("<HH", pe, 20)
                    magic, = struct.unpack_from("<H", pe, 24)
                    if (sections and optional_size >= 2
                            and offset + 24 + optional_size + 40 * sections <= size):
                        return {
                            "confidence": "confirmed", "format": "PE",
                            "pe_offset": offset, "machine": f"0x{machine:04x}",
                            "architecture": {0x14C: "x86", 0x8664: "x64",
                                             0xAA64: "ARM64"}.get(machine, "unknown"),
                            "sections": sections, "optional_magic": f"0x{magic:04x}",
                            "dll_flag": bool(flags & 0x2000),
                        }
        return {"confidence": "unknown", "observation": "MZ marker without validated PE header"}
    if head[:4] == b"RIFF" and head[8:12] == b"WAVE":
        declared_size, = struct.unpack_from("<I", head, 4)
        if 12 <= declared_size + 8 <= size:
            return {"confidence": "confirmed", "format": "RIFF/WAVE",
                    "declared_container_bytes": declared_size + 8}
    if len(head) >= 32 and head[:4] in (b"2.0N", b"3.0 "):
        frames, = struct.unpack_from("<I", head, 4)
        if frames and 32 + 32 * frames <= size:
            return {"confidence": "probable", "format": "SLP-like",
                    "version_marker": head[:4].decode("ascii"),
                    "declared_frame_count": frames}
    return {"confidence": "unknown", "observation": "no supported bounded-header match"}


def probe(root, relative):
    path = Path(relative)
    if path.anchor or ".." in path.parts or not path.parts:
        raise ValueError(f"expected a source-relative file path: {relative}")
    sample = root
    for component in path.parts:
        sample /= component
        info = sample.lstat()
        if is_link(info):
            raise ValueError(f"symlink or reparse point in sample path: {relative}")
    if not stat.S_ISREG(info.st_mode):
        raise ValueError(f"not a regular file: {relative}")
    with sample.open("rb", buffering=0) as stream:
        return {"relative_path": path.as_posix(), "size_bytes": info.st_size,
                **classify(stream, info.st_size)}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True, help="private copy root")
    parser.add_argument("paths", nargs="+", help="explicit source-relative sample paths")
    args = parser.parse_args(argv)
    try:
        if is_link(args.source.lstat()):
            raise ValueError("source root is a symlink or reparse point")
        root = args.source.resolve(strict=True)
        if not root.is_dir():
            raise ValueError("source root is not a directory")
        results = [probe(root, relative) for relative in args.paths]
    except (OSError, ValueError) as exc:
        print(f"Header probe failed: {exc}", file=sys.stderr)
        return 2
    print(json.dumps(results, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
