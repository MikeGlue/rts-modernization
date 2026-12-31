"""Import original sprites, terrain and sounds from a private copy into Godot-ready content (read-only).

Writes transparent, hotspot-aligned PNG atlases, unpadded terrain tile grids, byte-identical
copies of the referenced WAVs and a manifest.json for the prototype's asset source. Output
belongs in the ignored game/content/ folder.
"""

import argparse
import hashlib
import json
import struct
import sys
from pathlib import Path

if __package__ in (None, ""):
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from tools.decode_slp import (Archive, SlpError, _safe_output, decode_frame, parse_palette,
                              png_bytes, read_frames, to_rgba)

MANIFEST_VERSION = 2
PALETTE = ("Game/Data/INTERFAC.DRS", 50500)
GRAPHICS = "Game/Data/GRAPHICS.DRS"
# Searched in order for SLPs without a fixed archive; the slice's IDs occur in only one of them.
GRAPHIC_ARCHIVES = ("Game/Data/graphics_x1.drs", GRAPHICS)
# Unit graphic role -> pose. Dying plays once, construction ("build") is chosen by progress.
PIECE_POSES = {"standing": "idle", "walking": "move", "attack": "attack", "dying": "dying",
               "construction": "build"}
PLAYBACK = {"dying": "once", "build": "progress"}
# Gate 36 decision: each prototype patch shows one NATURE object whose first resource storage
# holds that resource (M36-ART-001, revised by M36-ART-002): fruit tubs, carbon crystal rock,
# an ore mineral and a Nova bullion pile.
PATCH_OBJECTS = {"patch_food": 615, "patch_carbon": 217, "patch_ore": 102, "patch_nova": 66}
MAX_COMPOSITE_FRAMES = 64
# One-row sheets wrap into a grid below this width; some GPUs cannot load textures over 16384 px.
MAX_SHEET_WIDTH = 8192
DATA = "Game/Data"
DIRECTIONS = 5
SIDES = ("EMPIRE", "REBEL")
# Each pose names a DAT unit and either one of its own graphics or the graphic of its first
# task with the given action. Gate 33: unit 118 is the generic Worker and unit 120 the Forager,
# whose gather task (action 5) holds the work loop and the carrying walk. The suffix roles are
# DAT task fields, while choosing the Forager for the single prototype gather pose is a decision.
WORKER_POSES = {
    "idle": {"unit": 118, "graphic": "standing"},
    "move": {"unit": 118, "graphic": "walking"},
    "gather": {"unit": 120, "task_action": 5, "graphic": "proceeding"},
    "carry": {"unit": 120, "task_action": 5, "graphic": "carrying"},
}

TERRAIN_ARCHIVES = ("Game/Data/TERRAIN.DRS", "Game/Data/terrain_x1.drs")
# Gate 34 decision: the prototype's open ground uses GRASS1 and its blocked rectangle ROCK1, both
# resolved by DAT terrain name. Their 100 frames form a seamless, wrapping 10 x 10 pattern
# (M34-TER-001), so each sheet keeps frame f at column f % pattern, row f // pattern.
TERRAINS = {"ground": "GRASS1", "blocked": "ROCK1"}

# Gate 35: the expansion archive is searched first because the catalogued DAT is genie_x1.dat
# (decision; 12 resource IDs exist in both archives).
SOUND_ARCHIVES = ("Game/Data/sounds_x1.drs", "Game/Data/SOUNDS.DRS")
# Prototype piece -> DAT unit for (EMPIRE, REBEL), following specs/faction-mapping.md.
SOUND_PIECES = {"Worker": (118, 118), "Infantry": (307, 282), "Vehicle": (469, 475), "HQ": (109, 109),
                "Shelter": (70, 70), "Food Center": (68, 68), "Carbon Center": (562, 562),
                "Ore Center": (584, 584), "Nova Center": (323, 323), "Barracks": (87, 87), "Workshop": (101, 101)}
# Gate 36: the DAT names no alert sounds. Its 52 unreferenced interface WAVs (M36-SLICE-001) are
# mapped by listening; events stay silent until an ID is chosen.
INTERFACE_ARCHIVES = ("Game/Data/interfac_x1.drs", "Game/Data/INTERFAC.DRS")
ALERT_SOUNDS = {"built": 50330, "researched": 50324, "attacked": 50316}
# Gate 37: the in-match interface at the original's 1024 x 768 layout (M37-UI-001, M37-UI-002).
# SLP 51121 is the bottom panel seen in the user's Empire screenshot, SLP 50754 the menu, chat,
# diplomacy, objectives and tech-tree buttons, and bina 50006 the "Resolution Specific Rects".
INTERFACE = {"resolution": "1024x768", "panel": 51121, "buttons": 50754, "rects": 50006}
# Event -> unit sound field (M35-SND-001). "order" is the field that holds the trooper's attack
# voice and the worker's job voice; "fire" and "death" come from graphics.
SOUND_FIELDS = {"created": "created", "select": "selection", "move": "move", "order": "attack"}


def _graphic_sound(graphics, graphic_id):
    """The first sound on a graphic or, breadth first, on its delta layers (building explosions)."""
    pending, seen = [graphic_id], set()
    while pending:
        current = pending.pop(0)
        graphic = graphics.get(str(current))
        if current < 0 or current in seen or graphic is None:
            continue
        seen.add(current)
        if graphic.get("sound", -1) >= 0:
            return graphic["sound"]
        pending.extend(d["graphic"] for d in graphic.get("deltas", []))
    return -1


def sound_refs(catalog, pieces=SOUND_PIECES, sides=SIDES):
    """Resolve each piece's events to the WAV items each side's faction would hear."""
    table = catalog.get("sounds")
    if table is None:
        raise ValueError("catalog has no sound table; regenerate it with tools.dat_catalog")
    graphics = catalog.get("graphics", {})
    refs = {}
    for piece, unit_ids in pieces.items():
        events = {}
        for side, (faction_name, unit_id) in enumerate(zip(sides, unit_ids)):
            faction = catalog.get("factions", {}).get(faction_name, {})
            unit = faction.get("units", {}).get(str(unit_id))
            if unit is None or "sounds" not in unit:
                raise ValueError(f"catalog lacks unit {unit_id} sounds for {faction_name}")
            found = {event: unit["sounds"][field] for event, field in SOUND_FIELDS.items()}
            found["fire"] = _graphic_sound(graphics, unit.get("projectile_graphic", -1))
            found["death"] = _graphic_sound(graphics, unit["graphics"]["dying"])
            for event, sound_id in found.items():
                if sound_id < 0:
                    continue
                if str(sound_id) not in table:
                    raise ValueError(f"{piece}/{event}: sound {sound_id} is absent from the catalog")
                # Items marked with a civilisation are per-faction voices (hypothesis: civ = faction index).
                items = [{"resource": i["resource"], "file": i["file"], "probability": i["probability"]}
                         for i in table[str(sound_id)]["items"]
                         if i["resource"] >= 0 and i["civ"] in (-1, faction.get("index"))]
                if items:
                    events.setdefault(event, [[] for _ in sides])[side] = items
        refs[piece] = events
    return refs


def alert_refs(alerts=ALERT_SOUNDS, sides=SIDES):
    """Player alerts as an "Alert" piece; only side 0 hears them, from the interface archives."""
    events = {}
    for event, resource in alerts.items():
        if resource is not None:
            item = {"resource": resource, "file": "", "probability": 100, "archives": INTERFACE_ARCHIVES}
            events[event] = [[item]] + [[] for _ in sides[1:]]
    return {"Alert": events} if events else {}


def check_wav(data):
    """Accept only RIFF/WAVE files with uncompressed PCM samples, which Godot loads directly."""
    if len(data) < 12 or data[:4] != b"RIFF" or data[8:12] != b"WAVE":
        raise ValueError("not a RIFF/WAVE file")
    if struct.unpack_from("<I", data, 4)[0] + 8 != len(data):
        raise ValueError("RIFF length does not match the file")
    at, fmt, samples = 12, None, None
    while at + 8 <= len(data):
        kind, size = data[at:at + 4], struct.unpack_from("<I", data, at + 4)[0]
        if at + 8 + size > len(data):
            raise ValueError(f"chunk {kind!r} overruns the file length")
        if kind == b"fmt " and size >= 16:
            fmt = struct.unpack_from("<HHIIHH", data, at + 8)
        elif kind == b"data":
            samples = size
        at += 8 + size + size % 2
    if fmt is None or fmt[0] != 1 or fmt[1] not in (1, 2) or fmt[5] not in (8, 16):
        raise ValueError("not PCM with 1-2 channels of 8 or 16 bits")
    if samples is None:
        raise ValueError("no data chunk")
    return {"channels": fmt[1], "rate": fmt[2], "bits": fmt[5], "bytes": samples}


def terrain_refs(catalog, roles=TERRAINS):
    """Resolve each terrain role to its SLP through the catalog's DAT terrain table."""
    if "terrains" not in catalog:
        raise ValueError("catalog has no terrain table; regenerate it with tools.dat_catalog")
    by_name = {t["name"]: t for t in catalog["terrains"]}
    refs = {}
    for role, name in roles.items():
        found = by_name.get(name)
        if found is None or found["slp"] < 0:
            raise ValueError(f"{role}: no SLP-backed terrain {name}")
        refs[role] = {"id": found["slp"], "name": name, "terrain": found["id"]}
    return refs


def sprite_name(piece):
    """'Food Center' -> 'food_center'; the prototype asks for sprites by these names."""
    return piece.lower().replace(" ", "_")


def _layers(graphics, graphic_id, x=0, y=0, depth=0):
    """Flatten a graphic into (layer, x, y, slp, name) parts. A graphic with deltas is drawn as its
    deltas only: building main graphics carry a placeholder SLP number (M36-ART-001)."""
    graphic = graphics.get(str(graphic_id))
    if graphic is None or depth > 8:
        raise ValueError(f"graphic {graphic_id} is absent from the catalog")
    if not graphic.get("deltas"):
        return [(graphic.get("layer", 0), x, y, graphic["slp"], graphic["name"], graphic)] if graphic["slp"] >= 0 else []
    parts = []
    for delta in graphic["deltas"]:
        if delta.get("angle", -1) != -1:
            raise ValueError(f"{graphic['name']}: angle-specific deltas are not supported")
        parts += _layers(graphics, delta["graphic"], x + delta["x"], y + delta["y"], depth + 1)
    return parts


def graphic_ref(graphics, graphic_id, faction, playback="loop"):
    """One side of a pose: the graphic's SLP layers, their layout and timing.

    Mirrored graphics (every slice unit, M36-ART-001) are "facings": five stored directions for
    eight angles. Every other graphic is one row whose frames are animation frames,
    construction stages or look variants.
    """
    graphic = graphics.get(str(graphic_id))
    if graphic is None:
        raise ValueError(f"graphic {graphic_id} is absent from the catalog")
    parts = sorted(_layers(graphics, graphic_id), key=lambda p: p[0])
    if not parts:
        raise ValueError(f"{graphic['name']}: no SLP-backed graphic")
    facings = graphic.get("mirroring", 0) > 0
    duration = graphic.get("frame_duration", 0) or max(p[5].get("frame_duration", 0) for p in parts)
    return {"graphic": graphic["name"], "faction": faction, "layout": "facings" if facings else "single",
            "frame_duration": round(duration, 4), "playback": playback,
            "layers": [{"id": slp, "x": x, "y": y, "graphic": name} for _, x, y, slp, name, _ in parts]}


def sprite_refs(catalog, sides=SIDES, poses=WORKER_POSES, sprite="worker"):
    """Resolve each pose to one graphic per side from a tools.dat_catalog result."""
    graphics = catalog.get("graphics", {})
    refs = {sprite: {}}
    for pose, rule in poses.items():
        per_side = []
        for faction in sides:
            unit = catalog.get("factions", {}).get(faction, {}).get("units", {}).get(str(rule["unit"]))
            if unit is None:
                raise ValueError(f"catalog lacks unit {rule['unit']} for {faction}")
            if "task_action" in rule:
                rows = [t for t in unit["task_graphics"] if t["action"] == rule["task_action"]]
                graphic_id = rows[0]["graphics"].get(rule["graphic"], -1) if rows else -1
            else:
                graphic_id = unit["graphics"].get(rule["graphic"], -1)
            if str(graphic_id) not in graphics:
                raise ValueError(f"{sprite}/{pose}: {faction} has no SLP-backed graphic")
            per_side.append(graphic_ref(graphics, graphic_id, faction, PLAYBACK.get(pose, "loop")))
        refs[sprite][pose] = per_side
    return refs


def piece_refs(catalog, pieces=SOUND_PIECES, sides=SIDES):
    """Every prototype piece's poses from its units' standing, walking, attack, dying and
    construction graphics; a pose is left out when any side lacks it."""
    graphics = catalog.get("graphics", {})
    refs = {}
    for piece, unit_ids in pieces.items():
        poses = {}
        for role, pose in PIECE_POSES.items():
            per_side = []
            for faction, unit_id in zip(sides, unit_ids):
                unit = catalog.get("factions", {}).get(faction, {}).get("units", {}).get(str(unit_id))
                if unit is None:
                    raise ValueError(f"catalog lacks unit {unit_id} for {faction}")
                graphic_id = unit["graphics"].get(role, -1)
                if graphic_id >= 0:
                    per_side.append(graphic_ref(graphics, graphic_id, faction, PLAYBACK.get(pose, "loop")))
            if len(per_side) == len(sides):
                poses[pose] = per_side
        refs[sprite_name(piece)] = poses
    return refs


def object_refs(catalog, objects=PATCH_OBJECTS):
    """One idle pose per NATURE object; its frames are the object's look variants."""
    found = catalog.get("objects", {})
    refs = {}
    for name, object_id in objects.items():
        entry = found.get(str(object_id))
        if entry is None:
            raise ValueError(f"catalog lacks object {object_id}; regenerate it with --objects")
        refs[name] = {"idle": [graphic_ref(catalog.get("graphics", {}), entry["graphics"]["standing"],
                                           entry["name"], "variant")]}
    return refs


def check_catalog(root, catalog):
    """The catalog must come from the same private copy that supplies the sprites."""
    name = catalog.get("dat", "")
    if not name or "/" in name or "\\" in name or name in (".", ".."):
        raise ValueError("catalog does not name its DAT file")
    with (root / DATA / name).open("rb") as source:
        digest = hashlib.sha256(source.read()).hexdigest()
    if digest != catalog.get("sha256"):
        raise ValueError("catalog SHA-256 does not match the DAT in the source copy")


def atlas(frames, columns, max_width=None):
    """Lay (frame, rgba) pairs on a transparent grid with every hotspot at the same cell point.
    With ``max_width``, fewer columns are used when ``columns`` cells would be wider. The cell
    always contains the hotspot, even when every pixel lies to one side of it."""
    left = max(0, max(f["hotspot"][0] for f, _ in frames))
    top = max(0, max(f["hotspot"][1] for f, _ in frames))
    right = max(0, max(f["width"] - f["hotspot"][0] for f, _ in frames))
    bottom = max(0, max(f["height"] - f["hotspot"][1] for f, _ in frames))
    cell_w, cell_h = max(1, left + right) + 2, max(1, top + bottom) + 2
    if max_width is not None:
        columns = max(1, min(columns, max_width // cell_w))
    rows = (len(frames) + columns - 1) // columns
    width, height = cell_w * columns, cell_h * rows
    canvas = bytearray(4 * width * height)
    for n, (frame, rgba) in enumerate(frames):
        ox = (n % columns) * cell_w + 1 + left - frame["hotspot"][0]
        oy = (n // columns) * cell_h + 1 + top - frame["hotspot"][1]
        stride = 4 * frame["width"]
        for y in range(frame["height"]):
            at = 4 * ((oy + y) * width + ox)
            canvas[at:at + stride] = rgba[y * stride:(y + 1) * stride]
    return {"width": width, "height": height, "rgba": bytes(canvas), "columns": columns,
            "cell": [cell_w, cell_h], "anchor": [1 + left, 1 + top]}


def clamp_row(row, label):
    """Extend a row's first and last opaque colours over its transparent ends.

    Nearest sampling along a diamond's edge can land on the transparent pixels just
    outside it, which would draw a dark grid; the opaque pixels are unchanged.
    """
    opaque = [x for x in range(len(row) // 4) if row[4 * x + 3] == 255]
    if not opaque:
        raise SlpError(f"{label} has no opaque pixel")
    left, right = opaque[0], opaque[-1]
    if len(opaque) != right - left + 1:
        raise SlpError(f"{label} has a gap")
    return row[4 * left:4 * left + 4] * left + row[4 * left:4 * right + 4] + row[4 * right:4 * right + 4] * (
        len(row) // 4 - right - 1)


def terrain_sheet(role, frames):
    """Lay a k x k terrain pattern on an unpadded grid; tiles are 2:1 diamonds of odd size."""
    pattern = round(len(frames) ** 0.5)
    if not frames or pattern * pattern != len(frames):
        raise SlpError(f"{role}: {len(frames)} frames are not a square pattern")
    first = frames[0][0]
    width, height = first["width"], first["height"]
    if any((f["width"], f["height"]) != (width, height) for f, _ in frames):
        raise SlpError(f"{role}: frames are not one size")
    if any(list(f["hotspot"]) != [0, 0] for f, _ in frames):
        raise SlpError(f"{role}: hotspot is not the top-left corner")
    if height % 2 == 0 or width != 2 * height - 1:
        raise SlpError(f"{role}: {width} x {height} is not a 2:1 diamond tile")
    canvas = bytearray(4 * width * height * len(frames))
    stride, sheet_stride = 4 * width, 4 * width * pattern
    for n, (_, rgba) in enumerate(frames):
        ox, oy = (n % pattern) * width, (n // pattern) * height
        for y in range(height):
            at = (oy + y) * sheet_stride + 4 * ox
            canvas[at:at + stride] = clamp_row(rgba[y * stride:(y + 1) * stride], f"{role} frame {n} row {y}")
    return {"width": width * pattern, "height": height * pattern, "rgba": bytes(canvas),
            "tile": [width, height], "pattern": pattern}


def parse_rects(text, resolution):
    """Read one resolution's columns of the interface's "Resolution Specific Rects" table.

    The table is tab-separated text: a title row, a row naming each resolution above its
    four columns, a row of X/Y/Width/Height labels, then one row per item until a blank name.
    Returns {item: [x, y, width, height]}.
    """
    width, height = (int(v) for v in resolution.split("x"))
    rows = [line.rstrip("\r").split("\t") for line in text.split("\n")]
    start = next((n for n, row in enumerate(rows) if len(row) > 1 and row[1].strip() == "Resolution Specific Rects"),
                 None)
    if start is None or start + 3 > len(rows):
        raise ValueError("no Resolution Specific Rects table")
    column = next((n for n, cell in enumerate(rows[start + 1]) if cell.strip() == resolution), None)
    if column is None:
        raise ValueError(f"the rects table has no {resolution} column")
    rects = {}
    for row in rows[start + 3:]:
        name = row[0].strip()
        if not name:
            break
        try:
            values = [int(cell) for cell in row[column:column + 4]]
        except ValueError:
            values = []
        if len(values) != 4 or min(values) < 0 or 0 in values[2:] \
                or values[0] + values[2] > width or values[1] + values[3] > height:
            raise ValueError(f"{name}: {resolution} rectangle is not four non-negative integers with a size "
                             "inside the screen")
        rects[name] = values
    if not rects:
        raise ValueError("the rects table lists no items")
    return rects


def strip(frames, label):
    """Lay equal-size frames left to right with no padding; frame n starts at x = n * width."""
    width, height = frames[0][0]["width"], frames[0][0]["height"]
    if any((f["width"], f["height"]) != (width, height) for f, _ in frames):
        raise SlpError(f"{label}: frames are not one size")
    stride = 4 * width
    rgba = b"".join(b"".join(data[y * stride:(y + 1) * stride] for _, data in frames) for y in range(height))
    return {"width": width * len(frames), "height": height, "rgba": rgba, "cell": [width, height],
            "frames": len(frames)}


def interface_entry(find, palette, refs, pending):
    """Decode the bottom panel, the button strip and the layout rects named by ``refs``.

    ``find(kind, id)`` returns (archive, data). The panel must be as wide as the resolution;
    it sits at the bottom of the screen, so its top is the resolution's height minus its own.
    """
    width, height = (int(v) for v in refs["resolution"].split("x"))

    def source(kind, ident):
        relative, data = find(kind, ident)
        return data, {"archive": relative, "id": ident, "sha256": hashlib.sha256(data).hexdigest()}

    text, rects_source = source("bina", refs["rects"])
    rects = parse_rects(text.decode("latin-1"), refs["resolution"])
    data, panel_source = source("slp", refs["panel"])
    frames = read_frames(data)
    if len(frames) != 1 or frames[0]["width"] != width or not 0 < frames[0]["height"] <= height:
        raise SlpError(f"panel SLP {refs['panel']} is not one frame {width} pixels wide")
    panel = frames[0]
    pending["interface/panel.png"] = png_bytes(panel["width"], panel["height"],
                                               to_rgba(decode_frame(data, panel), palette))
    data, buttons_source = source("slp", refs["buttons"])
    laid = strip([(f, to_rgba(decode_frame(data, f), palette)) for f in read_frames(data)],
                 f"button SLP {refs['buttons']}")
    pending["interface/buttons.png"] = png_bytes(laid["width"], laid["height"], laid["rgba"])
    return {"resolution": [width, height], "rects": rects,
            "panel": {"sheet": "interface/panel.png", "size": [panel["width"], panel["height"]],
                      "source": panel_source},
            "buttons": {"sheet": "interface/buttons.png", "cell": laid["cell"], "frames": laid["frames"],
                        "source": buttons_source},
            "rects_source": rects_source}


def compose(layers):
    """Stack decoded layers into frames, bottom layer first, each placed at its offset.

    ``layers`` holds (x, y, [(frame, rgba), ...]). Composite frame n draws frame n modulo each
    layer's count, so a one-frame shadow stays put while an eight-frame light loop runs.
    Returns (frame, rgba) pairs whose hotspot is the shared origin.
    """
    count = max(len(frames) for _, _, frames in layers)
    if count > MAX_COMPOSITE_FRAMES:
        raise SlpError(f"{count} composite frames exceed {MAX_COMPOSITE_FRAMES}")
    out = []
    for n in range(count):
        placed = [(x - f["hotspot"][0], y - f["hotspot"][1], f, rgba)
                  for x, y, frames in layers for f, rgba in [frames[n % len(frames)]]]
        left = min(p[0] for p in placed)
        top = min(p[1] for p in placed)
        width = max(p[0] + p[2]["width"] for p in placed) - left
        height = max(p[1] + p[2]["height"] for p in placed) - top
        canvas = bytearray(4 * width * height)
        for px, py, f, rgba in placed:
            stride = 4 * f["width"]
            for y in range(f["height"]):
                src = rgba[y * stride:(y + 1) * stride]
                at = 4 * ((py - top + y) * width + px - left)
                dst = canvas[at:at + stride]
                if not any(dst):
                    canvas[at:at + stride] = src
                    continue
                for i in range(0, stride, 4):
                    alpha = src[i + 3]
                    if alpha == 255 or (alpha and not dst[i + 3]):
                        dst[i:i + 4] = src[i:i + 4]
                    elif alpha:
                        keep = 255 - alpha
                        out_a = alpha + dst[i + 3] * keep // 255
                        for c in range(3):
                            dst[i + c] = (src[i + c] * alpha + dst[i + c] * dst[i + 3] * keep // 255) // max(1, out_a)
                        dst[i + 3] = out_a
                canvas[at:at + stride] = dst
        out.append(({"width": width, "height": height, "hotspot": [-left, -top]}, bytes(canvas)))
    return out


def import_sprites(root, output, sprites, palette_ref=PALETTE, terrains=None, terrain_archives=TERRAIN_ARCHIVES,
                   sounds=None, sound_archives=SOUND_ARCHIVES, interface=None, interface_archives=INTERFACE_ARCHIVES):
    """Write one sheet per side (side n uses player colour n + 1), one sheet per terrain role,
    an unchanged copy of every referenced WAV and, with ``interface``, the in-match panel art."""
    archives = {}

    def archive(relative):
        if relative not in archives:
            archives[relative] = Archive(root, relative)
        return archives[relative]

    palette = parse_palette(archive(palette_ref[0]).read("bina", palette_ref[1]))
    pending, manifest = {}, {"version": MANIFEST_VERSION, "sprites": {}}
    for name, poses in sorted(sprites.items()):
        entry = manifest["sprites"][name] = {}
        for pose, refs in sorted(poses.items()):
            sides = []
            for side, ref in enumerate(refs):
                if "layers" not in ref:
                    ref = {"layout": "facings", "graphic": ref.get("graphic", ""), "faction": ref.get("faction", ""),
                           "layers": [{"id": ref["id"], "x": 0, "y": 0, "archive": ref["archive"]}]}
                decoded, sources = [], []
                for layer in ref["layers"]:
                    searched = [layer["archive"]] if "archive" in layer else list(GRAPHIC_ARCHIVES)
                    relative = next((r for r in searched if ("slp", layer["id"]) in archive(r).entries), None)
                    if relative is None:
                        raise ValueError(f"{name}/{pose}: no SLP {layer['id']} in {', '.join(searched)}")
                    data = archive(relative).read("slp", layer["id"])
                    decoded.append((layer["x"], layer["y"], [(f, to_rgba(decode_frame(data, f), palette, side + 1))
                                                             for f in read_frames(data)]))
                    sources.append({"archive": relative, "slp": layer["id"], "x": layer["x"], "y": layer["y"],
                                    "graphic": layer.get("graphic", ""), "sha256": hashlib.sha256(data).hexdigest()})
                if ref["layout"] == "facings":
                    for _, _, frames in decoded:
                        if len(frames) % DIRECTIONS:
                            raise SlpError(f"{name}/{pose}: {len(frames)} frames do not split into {DIRECTIONS} facings")
                    if len(decoded) == 1 and decoded[0][:2] == (0, 0):
                        frames = decoded[0][2]
                    else:
                        frames = []
                        for d in range(DIRECTIONS):
                            frames += compose([(x, y, layer[d * (len(layer) // DIRECTIONS):(d + 1) * (len(layer) // DIRECTIONS)])
                                               for x, y, layer in decoded])
                    directions = DIRECTIONS
                else:
                    frames, directions = compose(decoded), 1
                per_direction = len(frames) // directions
                laid = atlas(frames, per_direction, None if directions > 1 else MAX_SHEET_WIDTH)
                relative = f"sprites/{name}_{pose}_s{side}.png"
                pending[relative] = png_bytes(laid["width"], laid["height"], laid["rgba"])
                placed = {"sheet": relative, "cell": laid["cell"], "anchor": laid["anchor"],
                          "directions": directions, "frames_per_direction": per_direction,
                          "source": {"graphic": ref.get("graphic", ""), "faction": ref.get("faction", ""),
                                     "layers": sources}}
                if laid["columns"] != per_direction:
                    placed["columns"] = laid["columns"]
                if "frame_duration" in ref:
                    placed["frame_duration"] = ref["frame_duration"]
                if "playback" in ref:
                    placed["playback"] = ref["playback"]
                sides.append(placed)
            entry[pose] = {"sides": sides}
    if terrains:
        manifest["terrain"] = {}
    for role, ref in sorted((terrains or {}).items()):
        relative = next((r for r in terrain_archives if ("slp", ref["id"]) in archive(r).entries), None)
        if relative is None:
            raise ValueError(f"{role}: no SLP {ref['id']} in {', '.join(terrain_archives)}")
        data = archive(relative).read("slp", ref["id"])
        laid = terrain_sheet(role, [(f, to_rgba(decode_frame(data, f), palette)) for f in read_frames(data)])
        sheet_path = f"terrain/{role}.png"
        pending[sheet_path] = png_bytes(laid["width"], laid["height"], laid["rgba"])
        manifest["terrain"][role] = {"sheet": sheet_path, "tile": laid["tile"], "pattern": laid["pattern"],
                                     "source": {"archive": relative, "slp": ref["id"], "name": ref["name"],
                                                "sha256": hashlib.sha256(data).hexdigest()}}
    if sounds:
        manifest["sounds"] = {}
    for piece, events in sorted((sounds or {}).items()):
        entry = manifest["sounds"][piece] = {}
        for event, per_side in sorted(events.items()):
            sides = []
            for items in per_side:
                listed = []
                for item in items:
                    searched = item.get("archives", sound_archives)
                    relative = next((r for r in searched if ("wav", item["resource"]) in archive(r).entries), None)
                    if relative is None:
                        raise ValueError(f"{piece}/{event}: no WAV {item['resource']} in {', '.join(searched)}")
                    data = archive(relative).read("wav", item["resource"])
                    try:
                        check_wav(data)
                    except ValueError as exc:
                        raise ValueError(f"{piece}/{event}: WAV {item['resource']}: {exc}") from None
                    # Interface WAVs share the ID space with unit sounds, so they get their own folder.
                    path = f"sound/{'interface/' if 'archives' in item else ''}{item['resource']}.wav"
                    pending[path] = data
                    listed.append({"file": path, "probability": item["probability"],
                                   "source": {"archive": relative, "id": item["resource"], "name": item["file"],
                                              "sha256": hashlib.sha256(data).hexdigest()}})
                sides.append(listed)
            entry[event] = {"sides": sides}
    if interface:
        def find(kind, ident):
            relative = next((r for r in interface_archives if (kind, ident) in archive(r).entries), None)
            if relative is None:
                raise ValueError(f"interface: no {kind} {ident} in {', '.join(interface_archives)}")
            return relative, archive(relative).read(kind, ident)

        manifest["interface"] = interface_entry(find, palette, interface, pending)
    for opened in archives.values():
        opened.check_unchanged()
    for relative, png in pending.items():
        (output / relative).parent.mkdir(parents=True, exist_ok=True)
        (output / relative).write_bytes(png)
    (output / "manifest.json").write_text(json.dumps(manifest, indent=1), encoding="utf-8")
    return manifest


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", type=Path, required=True, help="private copy root")
    parser.add_argument("--output", type=Path, required=True,
                        help="content folder outside the source, normally game/content")
    parser.add_argument("--catalog", type=Path, required=True,
                        help="tools.dat_catalog JSON (under local/) for the same private copy")
    args = parser.parse_args(argv)
    try:
        root, output = _safe_output(args.source, args.output)
        catalog = json.loads(args.catalog.read_text(encoding="utf-8"))
        check_catalog(root, catalog)
        sprites = {**piece_refs(catalog), **object_refs(catalog)}
        sprites["worker"] = {**sprites.get("worker", {}), **sprite_refs(catalog)["worker"]}
        manifest = import_sprites(root, output, sprites, terrains=terrain_refs(catalog),
                                  sounds={**sound_refs(catalog), **alert_refs()}, interface=INTERFACE)
        print(json.dumps({"output": str(output), "sprites": {
            name: sorted(poses) for name, poses in manifest["sprites"].items()},
            "terrain": {role: entry["source"]["name"] for role, entry in manifest["terrain"].items()},
            "sounds": {piece: sorted(events) for piece, events in manifest["sounds"].items()},
            "interface": {"resolution": manifest["interface"]["resolution"],
                          "rects": len(manifest["interface"]["rects"])}}))
        return 0
    except (OSError, ValueError, struct.error) as exc:
        print(f"Content import failed: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
