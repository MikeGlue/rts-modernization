"""Index DRS archives read-only and check that their entries are plain, recognizable files.

Layout reference (unverified until checked against this copy): openage doc/media/drs-files.md.
Both copyright-field lengths it mentions (40 and 60 bytes) are tried; a layout is accepted
only when every table and entry stays inside the file and entries do not overlap.
"""

import argparse
import hashlib
import json
from pathlib import Path
import stat
import struct
import sys

from tools.inventory import is_link, snapshot

COPYRIGHT_LENGTHS = (60, 40)
SLP_MARKERS = (b"2.0N", b"2.0P", b"3.0 ", b"4.0X", b"4.1X")
MAX_TABLES = 64


def _extension(raw):
    return raw[::-1].decode("ascii").strip()


def signature(head):
    if head[:4] == b"RIFF" and head[8:12] == b"WAVE":
        return "wav"
    if head[:4] in SLP_MARKERS:
        return "slp"
    if head.startswith(b"JASC-PAL"):
        return "palette"
    if head[:2] == b"BM" and len(head) >= 14:
        return "bmp"
    if head and sum(byte in b"\r\n\t" or 32 <= byte < 127 for byte in head) / len(head) > 0.97:
        return "text"
    return "other"


def _try_layout(stream, size, copyright_length):
    fixed = struct.Struct(f"<{copyright_length}s4s12sii")
    stream.seek(0)
    head = stream.read(fixed.size)
    if len(head) != fixed.size:
        return None, "file shorter than header"
    notice, version, ftype, table_count, first_file = fixed.unpack(head)
    if not version or any(byte not in b"0123456789." for byte in version):
        return None, "version field is not numeric"
    if not 1 <= table_count <= MAX_TABLES:
        return None, f"table count {table_count} out of range"
    tables_end = fixed.size + 12 * table_count
    stream.seek(fixed.size)
    raw_tables = stream.read(12 * table_count)
    if len(raw_tables) != 12 * table_count:
        return None, "table list truncated"
    tables, info_end = [], tables_end
    for index in range(table_count):
        raw_ext, info_offset, count = struct.unpack_from("<4sii", raw_tables, 12 * index)
        if any(byte < 0x20 or byte > 0x7E for byte in raw_ext):
            return None, f"table {index} extension is not printable ASCII"
        if count < 0 or info_offset < tables_end or info_offset + 12 * count > size:
            return None, f"table {index} entries out of bounds"
        tables.append((_extension(raw_ext), info_offset, count))
        info_end = max(info_end, info_offset + 12 * count)
    if not info_end <= first_file <= size:
        return None, "first-file offset does not follow the entry tables"
    entries = []
    for ext, info_offset, count in tables:
        stream.seek(info_offset)
        raw = stream.read(12 * count)
        for file_id, offset, length in struct.iter_unpack("<iii", raw):
            if length <= 0 or offset < first_file or offset + length > size:
                return None, f"{ext} entry {file_id} out of bounds"
            entries.append({"id": file_id, "type": ext, "offset": offset, "size": length})
    ordered = sorted(entries, key=lambda entry: entry["offset"])
    for before, after in zip(ordered, ordered[1:]):
        if before["offset"] + before["size"] > after["offset"]:
            return None, f"entries {before['id']} and {after['id']} overlap"
    for entry in entries:
        stream.seek(entry["offset"])
        entry["signature"] = signature(stream.read(min(entry["size"], 512)))
    covered = sum(entry["size"] for entry in entries)
    return {
        "copyright_length": copyright_length,
        "copyright_notice": notice.split(b"\0")[0].rstrip(b"\x1a").decode("ascii", "replace"),
        "version": version.decode("ascii"),
        "file_type": ftype.split(b"\0")[0].decode("ascii", "replace"),
        "first_file_offset": first_file,
        "tables": [{"type": ext, "entries": count} for ext, _, count in tables],
        "payload_bytes": covered,
        "unaccounted_bytes": size - first_file - covered,
        "entries": entries,
    }, None


def expected_signature(table_type):
    return {"slp": "slp", "wav": "wav"}.get(table_type)


def parse(stream, size):
    accepted, rejected = [], {}
    for length in COPYRIGHT_LENGTHS:
        layout, reason = _try_layout(stream, size, length)
        if layout:
            accepted.append(layout)
        else:
            rejected[str(length)] = reason
    if len(accepted) != 1:
        return {"layout": "ambiguous" if accepted else "unrecognized", "rejected": rejected}
    layout = accepted[0]
    checked = mismatched = unrecognized = 0
    by_table = {}
    for entry in layout["entries"]:
        counts = by_table.setdefault(entry["type"], {})
        counts[entry["signature"]] = counts.get(entry["signature"], 0) + 1
        unrecognized += entry["signature"] == "other"
        expected = expected_signature(entry["type"])
        if expected:
            checked += 1
            mismatched += entry["signature"] != expected
    ids = [entry["id"] for entry in layout["entries"]]
    layout.update({
        "layout": "valid",
        "rejected": rejected,
        "signatures_by_table": by_table,
        "typed_entries_checked": checked,
        "typed_entries_mismatched": mismatched,
        "unrecognized_entries": unrecognized,
        "duplicate_ids": len(ids) - len(set(ids)),
        "plaintext": bool(layout["entries"]) and mismatched == 0 and unrecognized == 0,
    })
    return layout


def _open_regular(root, relative):
    path = Path(relative)
    if path.anchor or ".." in path.parts or not path.parts:
        raise ValueError(f"expected a source-relative file path: {relative}")
    target = root
    for component in path.parts:
        target /= component
        info = target.lstat()
        if is_link(info):
            raise ValueError(f"symlink or reparse point in path: {relative}")
    if not stat.S_ISREG(info.st_mode):
        raise ValueError(f"not a regular file: {relative}")
    return target, info


def probe(root, relative):
    target, info = _open_regular(root, relative)
    before = snapshot(info)
    with target.open("rb", buffering=0) as stream:
        result = parse(stream, info.st_size)
        stream.seek(0)
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    if snapshot(target.lstat()) != before:
        raise ValueError(f"source changed while probing: {relative}")
    return {"relative_path": Path(relative).as_posix(), "size_bytes": info.st_size,
            "sha256": digest, **result}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", type=Path, required=True, help="private copy root")
    parser.add_argument("--output", type=Path, required=True, help="index folder (outside the source)")
    parser.add_argument("paths", nargs="+", help="source-relative DRS paths")
    args = parser.parse_args(argv)
    try:
        if is_link(args.source.lstat()):
            raise ValueError("source root is a symlink or reparse point")
        root = args.source.resolve(strict=True)
        if not root.is_dir():
            raise ValueError("source root is not a directory")
        output = args.output.resolve()
        if output.is_relative_to(root):
            raise ValueError("output must be outside the source")
        results = [probe(root, relative) for relative in args.paths]
        output.mkdir(parents=True, exist_ok=True)
        summary = []
        for result in results:
            name = result["relative_path"].replace("/", "__") + ".index.json"
            (output / name).write_text(json.dumps(result, indent=1), encoding="utf-8")
            summary.append({key: value for key, value in result.items() if key != "entries"})
        (output / "summary.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    except (OSError, ValueError) as exc:
        print(f"DRS probe failed: {exc}", file=sys.stderr)
        return 2
    print(json.dumps(summary, indent=2))
    return 0 if all(item.get("plaintext") for item in summary) else 1


if __name__ == "__main__":
    sys.exit(main())
