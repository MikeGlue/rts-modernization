"""Decode SLP sprites and JASC palettes from DRS archives in a private copy (read-only).

The layout follows the public openage notes (doc/media/slp-files.md) for SLP 2.0N.
Every row must fill exactly its declared width and end with 0x0F; anything else is
reported as a structural failure, so a wrong reading of the format fails loudly.
"""

import argparse
import json
from pathlib import Path
import struct
import sys
import zlib

from tools.inventory import is_link, snapshot
from tools.probe_drs import _open_regular, parse as parse_drs

TRANSPARENT, SHADOW, OUTLINE_PLAYER, OUTLINE_SHIELD = -1, 512, 513, 514
PLAYER_BASE = 256
MAX_SIDE = 4096
HEADER = struct.Struct("<4si24s")
FRAME = struct.Struct("<IIIIiiii")


class SlpError(ValueError):
    pass


def parse_palette(data):
    lines = data.decode("ascii").split()
    if len(lines) < 3 or lines[:2] != ["JASC-PAL", "0100"]:
        raise ValueError("not a JASC-PAL 0100 palette")
    count = int(lines[2])
    values = [int(value) for value in lines[3:3 + 3 * count]]
    if count != 256 or len(values) != 3 * count or any(not 0 <= v <= 255 for v in values):
        raise ValueError("palette must have 256 entries in range 0-255")
    return [tuple(values[i:i + 3]) for i in range(0, len(values), 3)]


def read_frames(data):
    if len(data) < HEADER.size:
        raise SlpError("shorter than the SLP header")
    version, count, _ = HEADER.unpack_from(data)
    if version != b"2.0N":
        raise SlpError(f"unsupported SLP version {version!r}")
    if not 0 < count <= 10000 or HEADER.size + FRAME.size * count > len(data):
        raise SlpError(f"frame count {count} does not fit the data")
    frames = []
    for index in range(count):
        cmd, outline, _, _, width, height, hx, hy = FRAME.unpack_from(data, HEADER.size + FRAME.size * index)
        if not (0 <= width <= MAX_SIDE and 0 <= height <= MAX_SIDE):
            raise SlpError(f"frame {index} size {width}x{height} out of range")
        if outline + 4 * height > len(data) or cmd + 4 * height > len(data):
            raise SlpError(f"frame {index} tables out of bounds")
        frames.append({"index": index, "width": width, "height": height, "hotspot": [hx, hy],
                       "cmd_table": cmd, "outline_table": outline})
    return frames


def decode_frame(data, frame, stats=None):
    """Return rows of pixel codes: -1 transparent, 0-255 colour, 256+n player shade n,
    512 shadow, 513 player outline, 514 shield outline."""
    width, height = frame["width"], frame["height"]
    edges = struct.unpack_from(f"<{2 * height}H", data, frame["outline_table"])
    starts = struct.unpack_from(f"<{height}I", data, frame["cmd_table"])
    rows, size = [], len(data)

    def byte(pos):
        if pos >= size:
            raise SlpError(f"frame {frame['index']} row {y} runs past the data")
        return data[pos]

    for y in range(height):
        left, right = edges[2 * y], edges[2 * y + 1]
        if left & 0x8000 or right & 0x8000:
            rows.append([TRANSPARENT] * width)
            continue
        if left + right > width:
            raise SlpError(f"frame {frame['index']} row {y} edges exceed width")
        row, pos = [TRANSPARENT] * left, starts[y]
        while True:
            cmd = byte(pos)
            pos += 1
            low = cmd & 0x0F
            if cmd == 0x0F:
                break
            if cmd & 0x03 in (0, 1):
                count = cmd >> 2
                if count == 0:
                    count = byte(pos)
                    pos += 1
                    if stats is not None:
                        stats["zero_count_lesser"] = stats.get("zero_count_lesser", 0) + 1
                if cmd & 0x03 == 0:
                    if pos + count > size:
                        raise SlpError(f"frame {frame['index']} row {y} draw runs past the data")
                    row.extend(data[pos:pos + count])
                    pos += count
                else:
                    row.extend([TRANSPARENT] * count)
            elif low in (0x02, 0x03):
                count = ((cmd & 0xF0) << 4) + byte(pos)
                pos += 1
                if low == 0x02:
                    if pos + count > size:
                        raise SlpError(f"frame {frame['index']} row {y} draw runs past the data")
                    row.extend(data[pos:pos + count])
                    pos += count
                else:
                    row.extend([TRANSPARENT] * count)
            elif low in (0x06, 0x07, 0x0A, 0x0B):
                count = cmd >> 4
                if count == 0:
                    count = byte(pos)
                    pos += 1
                if low in (0x06, 0x0A):
                    width_needed = count if low == 0x06 else 1
                    if pos + width_needed > size:
                        raise SlpError(f"frame {frame['index']} row {y} draw runs past the data")
                    shades = data[pos:pos + width_needed]
                    pos += width_needed
                    if max(shades, default=0) > 15:
                        raise SlpError(f"frame {frame['index']} row {y} player shade {max(shades)} above 15")
                    if stats is not None:
                        stats["player_shade_max"] = max(stats.get("player_shade_max", 0), max(shades, default=0))
                    if low == 0x06:
                        row.extend(PLAYER_BASE + shade for shade in shades)
                    else:
                        row.extend([PLAYER_BASE + shades[0]] * count)
                elif low == 0x07:
                    row.extend([byte(pos)] * count)
                    pos += 1
                else:
                    row.extend([SHADOW] * count)
            elif low == 0x0E:
                high = cmd >> 4
                if high <= 3:
                    pass
                elif high in (4, 6):
                    row.append(OUTLINE_PLAYER if high == 4 else OUTLINE_SHIELD)
                elif high in (5, 7):
                    count = byte(pos)
                    pos += 1
                    row.extend([OUTLINE_PLAYER if high == 5 else OUTLINE_SHIELD] * count)
                else:
                    raise SlpError(f"frame {frame['index']} row {y} unsupported extended command {cmd:#04x}")
            else:
                raise SlpError(f"frame {frame['index']} row {y} unknown command {cmd:#04x}")
            if stats is not None:
                stats.setdefault("commands", {})
                key = f"{cmd & 0x03:#x}" if cmd & 0x03 in (0, 1) else f"{cmd if low == 0x0E else low:#04x}"
                stats["commands"][key] = stats["commands"].get(key, 0) + 1
            if len(row) > width - right:
                raise SlpError(f"frame {frame['index']} row {y} overflows its width")
        if len(row) != width - right:
            raise SlpError(f"frame {frame['index']} row {y} filled {len(row) - left} of "
                           f"{width - left - right} pixels")
        row.extend([TRANSPARENT] * right)
        rows.append(row)
    return rows


def player_colour(palette, code, player):
    return palette[16 * player + (code - PLAYER_BASE)]


def to_rgba(rows, palette, player=1):
    out = bytearray()
    for row in rows:
        for code in row:
            if code == TRANSPARENT or code in (OUTLINE_PLAYER, OUTLINE_SHIELD):
                out += b"\0\0\0\0"
            elif code == SHADOW:
                out += b"\0\0\0\x80"
            elif code >= PLAYER_BASE:
                out += bytes(player_colour(palette, code, player)) + b"\xff"
            else:
                out += bytes(palette[code]) + b"\xff"
    return bytes(out)


def png_bytes(width, height, rgba):
    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    stride = 4 * width
    raw = b"".join(b"\0" + rgba[y * stride:(y + 1) * stride] for y in range(height))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def sheet(frames, background=(48, 48, 48), columns=10):
    """Composite (frame, rgba) pairs onto an opaque grid, aligned on their hotspots."""
    left = max((f["hotspot"][0] for f, _ in frames), default=0)
    top = max((f["hotspot"][1] for f, _ in frames), default=0)
    right = max((f["width"] - f["hotspot"][0] for f, _ in frames), default=1)
    bottom = max((f["height"] - f["hotspot"][1] for f, _ in frames), default=1)
    cell_w, cell_h = max(1, left + right) + 4, max(1, top + bottom) + 4
    cols = min(columns, len(frames)) or 1
    rows_n = (len(frames) + cols - 1) // cols
    width, height = cell_w * cols, cell_h * rows_n
    canvas = bytearray(bytes(background) * (width * height))
    for n, (frame, rgba) in enumerate(frames):
        ox = (n % cols) * cell_w + 2 + left - frame["hotspot"][0]
        oy = (n // cols) * cell_h + 2 + top - frame["hotspot"][1]
        for y in range(frame["height"]):
            for x in range(frame["width"]):
                r, g, b, a = rgba[4 * (y * frame["width"] + x):4 * (y * frame["width"] + x) + 4]
                if a == 0 or not (0 <= ox + x < width and 0 <= oy + y < height):
                    continue
                at = 3 * ((oy + y) * width + ox + x)
                if a == 255:
                    canvas[at:at + 3] = bytes((r, g, b))
                else:
                    canvas[at:at + 3] = bytes(c * (255 - a) // 255 for c in canvas[at:at + 3])
    rgba = bytearray()
    for i in range(0, len(canvas), 3):
        rgba += canvas[i:i + 3] + b"\xff"
    return width, height, bytes(rgba)


class Archive:
    """Read-only access to the entries of one DRS archive in the private copy."""

    def __init__(self, root, relative):
        self.relative = relative
        self.path, info = _open_regular(root, relative)
        self.before = snapshot(info)
        with self.path.open("rb", buffering=0) as stream:
            layout = parse_drs(stream, info.st_size)
        if layout["layout"] != "valid":
            raise ValueError(f"{relative}: DRS layout {layout['layout']}")
        self.entries = {(e["type"], e["id"]): e for e in layout["entries"]}

    def read(self, kind, entry_id):
        entry = self.entries.get((kind, entry_id))
        if entry is None:
            raise ValueError(f"{self.relative}: no {kind} entry {entry_id}")
        with self.path.open("rb", buffering=0) as stream:
            stream.seek(entry["offset"])
            return stream.read(entry["size"])

    def check_unchanged(self):
        if snapshot(self.path.lstat()) != self.before:
            raise ValueError(f"source changed while decoding: {self.relative}")


def sweep(archive):
    totals = {"entries": 0, "entries_failed": 0, "frames": 0, "frames_failed": 0,
              "failures": [], "catalog": []}
    stats = {}
    with archive.path.open("rb", buffering=0) as stream:
        for (kind, entry_id), entry in sorted(archive.entries.items()):
            if kind != "slp":
                continue
            stream.seek(entry["offset"])
            data = stream.read(entry["size"])
            totals["entries"] += 1
            try:
                frames = read_frames(data)
            except SlpError as exc:
                totals["entries_failed"] += 1
                totals["failures"].append({"id": entry_id, "error": str(exc)})
                continue
            failed = 0
            for frame in frames:
                totals["frames"] += 1
                try:
                    decode_frame(data, frame, stats)
                except (SlpError, struct.error) as exc:
                    failed += 1
                    if len(totals["failures"]) < 50:
                        totals["failures"].append({"id": entry_id, "error": str(exc)})
            totals["frames_failed"] += failed
            totals["entries_failed"] += failed > 0
            totals["catalog"].append({"id": entry_id, "frames": len(frames),
                                      "max_width": max(f["width"] for f in frames),
                                      "max_height": max(f["height"] for f in frames)})
    archive.check_unchanged()
    totals["stats"] = stats
    return totals


def _safe_output(source, output):
    if is_link(source.lstat()):
        raise ValueError("source root is a symlink or reparse point")
    root = source.resolve(strict=True)
    if not root.is_dir():
        raise ValueError("source root is not a directory")
    resolved = output.resolve()
    if resolved.is_relative_to(root):
        raise ValueError("output must be outside the source")
    return root, resolved


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", type=Path, required=True, help="private copy root")
    parser.add_argument("--output", type=Path, required=True, help="folder outside the source")
    commands = parser.add_subparsers(dest="command", required=True)
    check = commands.add_parser("sweep", help="decode every frame of every SLP and report failures")
    check.add_argument("archives", nargs="+", help="source-relative DRS paths")
    render = commands.add_parser("render", help="write PNG frames and a contact sheet for one SLP")
    render.add_argument("--archive", required=True)
    render.add_argument("--id", type=int, required=True)
    render.add_argument("--frames", default="all", help="comma-separated frame numbers or 'all'")
    render.add_argument("--palette-archive", default="Game/Data/INTERFAC.DRS")
    render.add_argument("--palette-id", type=int, default=50500)
    render.add_argument("--player", type=int, default=1, choices=range(1, 9))
    args = parser.parse_args(argv)
    try:
        root, output = _safe_output(args.source, args.output)
        if args.command == "sweep":
            results = {relative: sweep(Archive(root, relative)) for relative in args.archives}
            output.mkdir(parents=True, exist_ok=True)
            (output / "sweep.json").write_text(json.dumps(results, indent=1), encoding="utf-8")
            summary = {name: {k: v for k, v in r.items() if k not in ("catalog", "failures")}
                       for name, r in results.items()}
            print(json.dumps(summary, indent=2))
            return 0 if all(r["frames_failed"] == 0 and r["entries_failed"] == 0
                            for r in results.values()) else 1
        palettes = Archive(root, args.palette_archive)
        palette = parse_palette(palettes.read("bina", args.palette_id))
        archive = Archive(root, args.archive)
        data = archive.read("slp", args.id)
        frames = read_frames(data)
        wanted = (range(len(frames)) if args.frames == "all"
                  else [int(n) for n in args.frames.split(",")])
        rendered = []
        for n in wanted:
            if not 0 <= n < len(frames):
                raise ValueError(f"frame {n} is outside 0-{len(frames) - 1}")
            rendered.append((frames[n], to_rgba(decode_frame(data, frames[n]), palette, args.player)))
        palettes.check_unchanged()
        archive.check_unchanged()
        folder = output / f"{Path(args.archive).stem}-{args.id}"
        folder.mkdir(parents=True, exist_ok=True)
        for frame, rgba in rendered:
            if frame["width"] and frame["height"]:
                (folder / f"frame{frame['index']:03d}.png").write_bytes(
                    png_bytes(frame["width"], frame["height"], rgba))
        (folder / "sheet.png").write_bytes(png_bytes(*sheet(rendered)))
        report = {"archive": args.archive, "id": args.id, "palette": args.palette_id,
                  "player": args.player, "frames": [f for f, _ in rendered]}
        (folder / "render.json").write_text(json.dumps(report, indent=1), encoding="utf-8")
        print(json.dumps({"folder": str(folder), "frames": len(rendered)}))
        return 0
    except (OSError, ValueError, struct.error) as exc:
        print(f"SLP decode failed: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
