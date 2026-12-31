"""Catalog selected SWGB VER 5.9 factions, units and graphics from a copied DAT (read-only).

The layout follows the openage and genieutils readers cited in the evidence log. Tables are
walked strictly: every present record must chain to the next. The task table must also end
exactly where the faction count begins; the graphic table's end is not checked, so candidates
that share a first record are merged instead.
"""

import argparse
import hashlib
import json
from pathlib import Path
import re
import stat
import struct
import sys

if __package__ in (None, ""):
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from tools.decode_slp import _safe_output
from tools.inventory import is_link
from tools.probe_dat_records import MAX_PACKED, TASK_SIZE, decode_dat, unit_trailer

DATA = Path("Game", "Data")
GRAPHIC_SIZE = 94
DELTA_SIZE = 16
ANGLE_SOUND_SIZE = 12
NAME_SIZE = 20
GRAPHIC_NAME_SIZE = 25
CREATABLE_TYPES = (70, 80)
BUILDING_TYPE = 80
# Gate 36: map objects such as resource piles belong to the NATURE faction and use simpler types.
OBJECT_TYPES = (10, 20, 30, 70)
NATURE = "NATURE"
STORAGE_AT, STORAGES = 128, 3
MIN_GRAPHIC_RECORDS = 64
MAX_DELTAS = 256
# Observed in genie_x1.dat and GENIE.DAT (M34-TER-001): 468-byte terrain records holding two flag
# bytes, a 17-byte name, a 17-byte SLP name and the SLP ID.
TERRAIN_SIZE = 468
TERRAIN_NAME_SIZE = 17
MIN_TERRAINS = 32
TERRAIN_START = re.compile(rb"(?=[\x00\x01]{2}[!-~][ -~]{0,15}\x00)")
MAX_ANGLES = 128
# Observed in genie_x1.dat (M35-SND-001): an int16 count, then records of int16 id, int16 delay,
# int16 item count and int32 cache time, each followed by 37-byte items holding a 27-byte file
# name, an int32 DRS resource ID, an int16 probability, an int16 civilisation and an int16 icon set.
SOUND_HEADER = 10
SOUND_ITEM = 37
SOUND_NAME_SIZE = 27
MIN_SOUNDS = 16
MAX_SOUND_ITEMS = 64
PROJECTILE_TYPE = 60
TEXT = re.compile(rb"[\x20-\x7e]*")


class CatalogError(ValueError):
    pass


def _text(data, offset, size):
    field = data[offset:offset + size]
    end = field.find(b"\0")
    if end < 0 or not TEXT.fullmatch(field[:end]):
        return None
    return field[:end].decode("ascii")


def _graphic_length(data, at):
    deltas, = struct.unpack_from("<h", data, at + 68)
    angle_sounds = data[at + 72]
    angles, = struct.unpack_from("<h", data, at + 75)
    if not 0 <= deltas <= MAX_DELTAS or angle_sounds not in (0, 1) or not 0 <= angles <= MAX_ANGLES:
        return None
    return GRAPHIC_SIZE + DELTA_SIZE * deltas + (ANGLE_SOUND_SIZE * angles if angle_sounds else 0)


def _walk_graphics(data, count_at):
    count, = struct.unpack_from("<H", data, count_at)
    at = count_at + 2 + 4 * count
    graphics = {}
    for graphic_id in range(count):
        if not struct.unpack_from("<i", data, count_at + 2 + 4 * graphic_id)[0]:
            continue
        if at + GRAPHIC_SIZE > len(data):
            return None
        name = _text(data, at, GRAPHIC_NAME_SIZE)
        length = _graphic_length(data, at)
        if name is None or length is None or struct.unpack_from("<h", data, at + 90)[0] != graphic_id:
            return None
        if at + length > len(data):
            return None
        frames, angles, = struct.unpack_from("<hh", data, at + 73)
        speed, frame_duration, replay_delay = struct.unpack_from("<fff", data, at + 77)
        deltas = []
        for n in range(struct.unpack_from("<h", data, at + 68)[0]):
            delta, _, _, x, y, angle, _ = struct.unpack_from("<hhihhhh", data, at + GRAPHIC_SIZE + DELTA_SIZE * n)
            deltas.append({"graphic": delta, "x": x, "y": y, "angle": angle})
        graphics[graphic_id] = {
            "id": graphic_id, "name": name, "file": _text(data, at + 25, GRAPHIC_NAME_SIZE) or "",
            "slp": struct.unpack_from("<i", data, at + 50)[0], "layer": data[at + 56],
            "frames": frames, "angles": angles, "frame_duration": round(frame_duration, 4),
            "replay_delay": round(replay_delay, 4), "sequence_type": data[at + 89],
            "mirroring": data[at + 92], "sound": struct.unpack_from("<h", data, at + 70)[0], "deltas": deltas,
        }
        at += length
    return graphics


def read_graphics(data, search_limit=None):
    """Return {graphic id: header}. Short coincidental chains are rejected; one table must remain."""
    limit = len(data) - 2 if search_limit is None else min(search_limit, len(data) - 2)
    found = {}
    for count_at in range(30, limit):
        count, = struct.unpack_from("<H", data, count_at)
        first = count_at + 2 + 4 * count
        if count < MIN_GRAPHIC_RECORDS or first + GRAPHIC_SIZE > len(data):
            continue
        pointers = struct.unpack_from(f"<{min(count, 8)}i", data, count_at + 2)
        first_id = next((n for n, p in enumerate(pointers) if p), None)
        if first_id is None or struct.unpack_from("<h", data, first + 90)[0] != first_id:
            continue
        if _text(data, first, GRAPHIC_NAME_SIZE) is None:
            continue
        graphics = _walk_graphics(data, count_at)
        if graphics and len(graphics) >= MIN_GRAPHIC_RECORDS:
            # A false count inside the real pointer array can walk a prefix of the same records.
            if first in found and len(found[first]) >= len(graphics):
                continue
            found[first] = graphics
            if len(found) > 1:
                raise CatalogError("more than one position parses as the graphic table")
    if not found:
        raise CatalogError("no graphic table found")
    return next(iter(found.values()))


def _walk_sounds(data, count_at, count):
    at = count_at + 2
    sounds = {}
    for sound_id in range(count):
        if at + SOUND_HEADER > len(data):
            return None
        found_id, _, items, _ = struct.unpack_from("<hhhi", data, at)
        if found_id != sound_id or not 0 <= items <= MAX_SOUND_ITEMS:
            return None
        at += SOUND_HEADER
        if at + SOUND_ITEM * items > len(data):
            return None
        rows = []
        for item in range(at, at + SOUND_ITEM * items, SOUND_ITEM):
            name = _text(data, item, SOUND_NAME_SIZE)
            resource, probability, civ, _ = struct.unpack_from("<ihhh", data, item + SOUND_NAME_SIZE)
            if name is None or not 0 <= probability <= 100:
                return None
            rows.append({"file": name, "resource": resource, "probability": probability, "civ": civ})
        sounds[sound_id] = {"id": sound_id, "items": rows}
        at += SOUND_ITEM * items
    return sounds


def read_sounds(data, search_limit=None):
    """Return {sound id: items}: the single strict chain of sound records with ids 0..count-1."""
    limit = len(data) - 4 if search_limit is None else min(search_limit, len(data) - 4)
    found = []
    for count_at in range(0, limit):
        count, first_id = struct.unpack_from("<Hh", data, count_at)
        if count < MIN_SOUNDS or first_id != 0:
            continue
        sounds = _walk_sounds(data, count_at, count)
        if sounds is not None:
            found.append(sounds)
    if len(found) != 1:
        raise CatalogError("no sound table found" if not found else f"{len(found)} positions parse as the sound table")
    return found[0]


def read_factions(data):
    """Return faction headers with the byte range that holds each faction's unit records."""
    declared, = struct.unpack_from("<H", data, 8)
    headers = []
    for match in re.finditer(rb"(?=\x01[A-Za-z0-9 _-]{1,19}\x00)", data):
        at = match.start()
        if at + 57 > len(data):
            break
        internal, name = _text(data, at + 1, NAME_SIZE), _text(data, at + 27, NAME_SIZE)
        if not internal or not name:
            continue
        if not headers and data[at - 2:at] != data[8:10]:
            continue
        resources, tech_tree, team_bonus = struct.unpack_from("<hhh", data, at + 21)
        if not 0 < resources <= 1024:
            continue
        units_at = at + 55 + 4 * resources
        if units_at + 3 > len(data):
            continue
        unit_count, = struct.unpack_from("<h", data, units_at + 1)
        if not 0 < unit_count <= 4096 or units_at + 3 + 4 * unit_count > len(data):
            continue
        if headers and (resources, unit_count) != (headers[0]["resource_count"], headers[0]["unit_count"]):
            continue
        pointers = struct.unpack_from(f"<{unit_count}i", data, units_at + 3)
        headers.append({
            "index": len(headers), "internal": internal, "name": name, "offset": at,
            "resource_count": resources, "tech_tree": tech_tree, "team_bonus": team_bonus,
            "unique_ids": list(struct.unpack_from("<4h", data, at + 47)),
            "starting_resources": [round(v, 3) for v in struct.unpack_from(f"<{resources}f", data, at + 55)[:7]],
            "icon_set": data[units_at], "unit_count": unit_count,
            "present": [n for n, p in enumerate(pointers) if p],
            "units_start": units_at + 3 + 4 * unit_count,
        })
    if len(headers) != declared:
        raise CatalogError(f"found {len(headers)} faction headers, but the DAT declares {declared}")
    for n, header in enumerate(headers):
        header["end"] = headers[n + 1]["offset"] if n + 1 < len(headers) else len(data)
    return headers


def read_tasks(data, factions):
    """Walk the shared unit task table, which ends just before the faction count."""
    end = factions[0]["offset"] - 2
    if end < 4 or data[end:end + 2] != data[8:10]:
        raise CatalogError("the faction list is not preceded by the declared faction count")
    count = factions[0]["unit_count"]
    starts = [m.start() for m in re.finditer(re.escape(struct.pack("<I", count)), data[:end])]
    tables = [t for t in (_walk_tasks(data, start, end, count) for start in starts) if t is not None]
    if len(tables) != 1:
        raise CatalogError(f"expected exactly one unit task table, found {len(tables)}")
    return tables[0]


def _walk_tasks(data, start, end, count):
    at = start + 4
    tasks = {}
    for unit_id in range(count):
        if at >= end or data[at] not in (0, 1):
            return None
        exists = data[at]
        at += 1
        if not exists:
            continue
        if at + 2 > end:
            return None
        task_count, = struct.unpack_from("<H", data, at)
        at += 2
        if at + task_count * TASK_SIZE > end:
            return None
        rows = []
        for task in range(at, at + task_count * TASK_SIZE, TASK_SIZE):
            action, target_class, target_unit, _, resource_in, multiplier, resource_out = (
                struct.unpack_from("<7h", data, task + 5))
            moving, proceeding, working, carrying = struct.unpack_from("<4h", data, task + 47)
            rows.append({
                "task_id": struct.unpack_from("<h", data, task + 2)[0], "action": action,
                "target_class": target_class, "target_unit": target_unit,
                "resource_in": resource_in, "resource_out": resource_out,
                "resource_multiplier": multiplier,
                "graphics": {"moving": moving, "proceeding": proceeding,
                             "working": working, "carrying": carrying},
            })
        tasks[unit_id] = rows
        at += task_count * TASK_SIZE
    return tasks if at == end else None


def read_unit(data, faction, unit_id):
    """Read one creatable unit or building record from a faction block."""
    if unit_id not in faction["present"]:
        raise CatalogError(f"unit {unit_id} is absent from {faction['name']}")
    found = []
    for kind in CREATABLE_TYPES:
        signature = re.compile(rb"(?=" + bytes([kind]) + rb"[\x01-\x40]\x00" + re.escape(struct.pack("<h", unit_id)) + rb")")
        for match in signature.finditer(data, faction["units_start"], faction["end"]):
            try:
                record = _creatable(data, match.start(), unit_id, kind)
            except (IndexError, struct.error):
                continue
            if record is not None:
                found.append(record)
    if len(found) != 1:
        raise CatalogError(f"expected one record for unit {unit_id} in {faction['name']}, found {len(found)}")
    return found[0]


def _creatable(data, at, unit_id, kind):
    trailer = unit_trailer(data, at, unit_id, b"")
    if trailer is None:
        return None
    name_size, = struct.unpack_from("<H", data, at + 1)
    damage_count = data[at + 149]
    name = data[at + 156 + 5 * damage_count:at + 156 + 5 * damage_count + name_size - 1].decode("ascii")
    combat = trailer + 11 + 37 + 20
    base_armor, attack_count = struct.unpack_from("<hh", data, combat)
    if not 0 <= attack_count <= 64:
        return None
    attacks = [struct.unpack_from("<hh", data, combat + 4 + 4 * n) for n in range(attack_count)]
    armor_at = combat + 4 + 4 * attack_count
    armor_count, = struct.unpack_from("<h", data, armor_at)
    if not 0 <= armor_count <= 64:
        return None
    armors = [struct.unpack_from("<hh", data, armor_at + 2 + 4 * n) for n in range(armor_count)]
    tail = armor_at + 2 + 4 * armor_count
    costs_at = tail + 56
    costs = [struct.unpack_from("<hhh", data, costs_at + 6 * n) for n in range(3)]
    creation_time, train_location = struct.unpack_from("<hh", data, costs_at + 18)
    # Flags are not strictly 0/1 (base DAT Rebel Forager: 4096), so only amounts are checked.
    if creation_time < 0 or any(amount < 0 for _, amount, _ in costs):
        return None
    selection_at = at + 150 + 5 * damage_count
    return {
        "id": unit_id, "type": kind, "name": name, "offset": at,
        # Observed sound fields (M35-SND-001); roles come from the file names they resolve to.
        "sounds": {"created": struct.unpack_from("<h", data, at + 39)[0],
                   "selection": struct.unpack_from("<h", data, selection_at)[0],
                   "attack": struct.unpack_from("<h", data, trailer + 63)[0],
                   "move": struct.unpack_from("<h", data, trailer + 65)[0]},
        "class": struct.unpack_from("<h", data, at + 9)[0],
        "hit_points": struct.unpack_from("<h", data, at + 20)[0],
        "resource_capacity": struct.unpack_from("<h", data, at + 75)[0],
        "speed": round(struct.unpack_from("<f", data, trailer + 7)[0], 4),
        "graphics": {
            "standing": struct.unpack_from("<h", data, at + 11)[0],
            "dying": struct.unpack_from("<h", data, at + 15)[0],
            "walking": struct.unpack_from("<h", data, trailer + 11)[0],
            "attack": struct.unpack_from("<h", data, tail + 42)[0],
            # Observed in all 14 slice buildings (M36-ART-001): the BLDG-CNST graphic for the faction.
            "construction": struct.unpack_from("<h", data, tail + 121)[0] if kind == BUILDING_TYPE else -1,
        },
        "combat": {
            "base_armor": base_armor,
            "attacks": [{"class": c, "amount": a} for c, a in attacks],
            "armors": [{"class": c, "amount": a} for c, a in armors],
            "range": round(struct.unpack_from("<f", data, tail + 2)[0], 3),
            "reload": round(struct.unpack_from("<f", data, tail + 10)[0], 3),
            "projectile": struct.unpack_from("<h", data, tail + 14)[0],
            "displayed_attack": struct.unpack_from("<h", data, tail + 46)[0],
            "displayed_range": round(struct.unpack_from("<f", data, tail + 48)[0], 3),
            "displayed_reload": round(struct.unpack_from("<f", data, tail + 52)[0], 3),
        },
        "costs": [{"resource_id": r, "amount": a} for r, a, flag in costs if flag == 1],
        "cost_slots": [list(slot) for slot in costs],
        "creation_time": creation_time,
        "train_location": train_location,
    }


def read_object(data, faction, unit_id):
    """Read a map object's name, class, graphics and resource storages (M36-ART-001)."""
    if unit_id not in faction["present"]:
        raise CatalogError(f"object {unit_id} is absent from {faction['name']}")
    found = []
    for kind in OBJECT_TYPES:
        signature = re.compile(rb"(?=" + bytes([kind]) + rb"[\x01-\x40]\x00" + re.escape(struct.pack("<h", unit_id)) + rb")")
        for match in signature.finditer(data, faction["units_start"], faction["end"]):
            at = match.start()
            try:
                if unit_trailer(data, at, unit_id, b"") is None:
                    continue
                name_size, = struct.unpack_from("<H", data, at + 1)
                name_at = at + 156 + 5 * data[at + 149]
                storages = [struct.unpack_from("<hfB", data, at + STORAGE_AT + 7 * n) for n in range(STORAGES)]
            except (IndexError, struct.error):
                continue
            found.append({"id": unit_id, "type": kind, "name": data[name_at:name_at + name_size - 1].decode("ascii"),
                          "class": struct.unpack_from("<h", data, at + 9)[0],
                          "graphics": {"standing": struct.unpack_from("<h", data, at + 11)[0],
                                       "dying": struct.unpack_from("<h", data, at + 15)[0]},
                          "resources": [{"type": t, "amount": round(a, 3), "flag": f}
                                        for t, a, f in storages if t >= 0]})
    if len(found) != 1:
        raise CatalogError(f"expected one object record {unit_id} in {faction['name']}, found {len(found)}")
    return found[0]


def projectile_graphic(data, faction, unit_id):
    """Return a projectile unit's standing graphic, or -1 when the record is absent."""
    if unit_id < 0 or unit_id not in faction["present"]:
        return -1
    signature = re.compile(rb"(?=" + bytes([PROJECTILE_TYPE]) + rb"[\x01-\x40]\x00"
                           + re.escape(struct.pack("<h", unit_id)) + rb")")
    found = []
    for match in signature.finditer(data, faction["units_start"], faction["end"]):
        try:
            if unit_trailer(data, match.start(), unit_id, b"") is not None:
                found.append(struct.unpack_from("<h", data, match.start() + 11)[0])
        except (IndexError, struct.error):
            continue
    if len(found) != 1:
        raise CatalogError(f"expected one projectile record {unit_id} in {faction['name']}, found {len(found)}")
    return found[0]


def _terrain_record(data, offset):
    if offset < 0 or offset + TERRAIN_SIZE > len(data) or data[offset] > 1 or data[offset + 1] > 1:
        return None
    names = []
    for start in (offset + 2, offset + 2 + TERRAIN_NAME_SIZE):
        field = data[start:start + TERRAIN_NAME_SIZE]
        end = field.find(0)
        if end <= 0 or any(c < 32 or c > 126 for c in field[:end]) or any(field[end:]):
            return None
        names.append(field[:end].decode("ascii"))
    slp = struct.unpack_from("<i", data, offset + 2 + 2 * TERRAIN_NAME_SIZE)[0]
    if slp < -1:
        return None
    return {"flags": [data[offset], data[offset + 1]], "name": names[0], "slp_name": names[1], "slp": slp}


def read_terrains(data):
    """Return the terrain table: the single longest run of chained, well-formed terrain records."""
    runs = {}
    for match in TERRAIN_START.finditer(data):
        start = match.start()
        if _terrain_record(data, start) is None:
            continue
        while _terrain_record(data, start - TERRAIN_SIZE) is not None:
            start -= TERRAIN_SIZE
        if start in runs:
            continue
        records = []
        while (record := _terrain_record(data, start + len(records) * TERRAIN_SIZE)) is not None:
            records.append({"id": len(records)} | record)
        runs[start] = records
    longest = max((len(r) for r in runs.values()), default=0)
    if longest < MIN_TERRAINS:
        raise CatalogError(f"no terrain table of at least {MIN_TERRAINS} records")
    tables = [r for r in runs.values() if len(r) == longest]
    if len(tables) != 1:
        raise CatalogError(f"{len(tables)} terrain tables of {longest} records")
    return tables[0]


def faction_variant(graphics, by_name, graphic_id, icon_set):
    """Resolve a faction-neutral task graphic to its '-C<icon set>' sibling.

    Hypothesis, not an observed engine rule: neutral task graphics have no SLP and no deltas,
    while per-set siblings named '<name>-C1'...'-C8' do; unit records already use the sibling
    whose suffix equals the faction's icon set.
    """
    graphic = graphics.get(graphic_id)
    if graphic is None:
        raise CatalogError(f"graphic {graphic_id} is referenced but absent")
    if graphic["slp"] >= 0 or graphic["deltas"]:
        return graphic_id
    variant = by_name.get(f"{graphic['name']}-C{icon_set}")
    if variant is None:
        raise CatalogError(f"graphic {graphic_id} has no set {icon_set} variant")
    return variant


def build_catalog(data, faction_names, unit_ids, graphic_search_limit=None, object_ids=()):
    """Catalog the named factions' units and NATURE objects with every referenced graphic resolved."""
    factions = {f["name"]: f for f in read_factions(data)}
    missing = [n for n in faction_names if n not in factions]
    if missing:
        raise CatalogError(f"unknown factions: {', '.join(missing)}")
    first_faction = min(f["offset"] for f in factions.values())
    if graphic_search_limit is None:
        graphic_search_limit = first_faction
    graphics = read_graphics(data, graphic_search_limit)
    names = {}
    for graphic_id, graphic in graphics.items():
        names.setdefault(graphic["name"], []).append(graphic_id)
    by_name = {name: ids[0] for name, ids in names.items() if len(ids) == 1}
    tasks = read_tasks(data, list(factions.values()))
    table = read_sounds(data, graphic_search_limit)
    result = {"factions": {}, "graphics": {}, "tasks": {}, "sounds": {}}
    wanted = set()
    for name in faction_names:
        faction = factions[name]
        units = {}
        for unit_id in unit_ids:
            unit = read_unit(data, faction, unit_id)
            unit["projectile_graphic"] = projectile_graphic(data, faction, unit["combat"]["projectile"])
            unit["task_graphics"] = [
                {**{k: row[k] for k in ("task_id", "action", "target_class", "target_unit", "resource_in")},
                 "graphics": {role: faction_variant(graphics, by_name, g, faction["icon_set"])
                              for role, g in row["graphics"].items() if g >= 0}}
                for row in tasks.get(unit_id, []) if any(g >= 0 for g in row["graphics"].values())
            ]
            units[str(unit_id)] = unit
            wanted.update(g for g in unit["graphics"].values() if g >= 0)
            if unit["projectile_graphic"] >= 0:
                wanted.add(unit["projectile_graphic"])
            for row in unit["task_graphics"]:
                wanted.update(row["graphics"].values())
        result["factions"][name] = {k: v for k, v in faction.items() if k != "present"} | {"units": units}
    if object_ids:
        if NATURE not in factions:
            raise CatalogError("objects need the NATURE faction")
        result["objects"] = {str(i): read_object(data, factions[NATURE], i) for i in object_ids}
        wanted.update(g for o in result["objects"].values() for g in o["graphics"].values() if g >= 0)
    for unit_id in unit_ids:
        rows = tasks.get(unit_id, [])
        result["tasks"][str(unit_id)] = rows
        for row in rows:
            wanted.update(g for g in row["graphics"].values() if g >= 0)
    pending = list(wanted)
    while pending:
        graphic_id = pending.pop()
        graphic = graphics.get(graphic_id)
        if graphic is None:
            raise CatalogError(f"graphic {graphic_id} is referenced but absent")
        if str(graphic_id) in result["graphics"]:
            continue
        result["graphics"][str(graphic_id)] = graphic
        pending.extend(d["graphic"] for d in graphic["deltas"] if d["graphic"] >= 0)
    heard = {s for f in result["factions"].values() for u in f["units"].values() for s in u["sounds"].values()}
    heard |= {g["sound"] for g in result["graphics"].values()}
    for sound_id in sorted(s for s in heard if s >= 0):
        if sound_id not in table:
            raise CatalogError(f"sound {sound_id} is referenced but absent")
        result["sounds"][str(sound_id)] = table[sound_id]
    return result


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--source", type=Path, required=True, help="root of the separate game copy")
    parser.add_argument("--dat", required=True, help="DAT file name under Game/Data, e.g. genie_x1.dat")
    parser.add_argument("--sha256", required=True, help="expected SHA-256 from the private inventory")
    parser.add_argument("--factions", nargs="+", required=True, help="faction names, e.g. EMPIRE REBEL")
    parser.add_argument("--units", nargs="+", type=int, required=True, help="unit IDs to catalog")
    parser.add_argument("--objects", nargs="*", type=int, default=[], help="NATURE object IDs to catalog")
    parser.add_argument("--output", type=Path, required=True, help="JSON file under the ignored local/ folder")
    args = parser.parse_args(argv)
    try:
        if not args.dat or Path(args.dat).name != args.dat or args.dat in (".", ".."):
            raise CatalogError("--dat must be a file name under Game/Data")
        root, output = _safe_output(args.source, args.output)
        dat = root / DATA / args.dat
        info = dat.lstat()
        if is_link(info) or not stat.S_ISREG(info.st_mode) or not dat.resolve().is_relative_to(root):
            raise CatalogError("expected a regular DAT file inside the copy, not a link or reparse point")
        with dat.open("rb") as source:
            packed = source.read(MAX_PACKED + 1)
        digest = hashlib.sha256(packed).hexdigest()
        if digest != args.sha256.lower():
            raise CatalogError("source SHA-256 does not match the inventory")
        data = decode_dat(packed)
        catalog = build_catalog(data, args.factions, args.units, object_ids=args.objects) | {"terrains": read_terrains(data)}
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(json.dumps({"dat": args.dat, "sha256": digest, **catalog}, indent=1),
                          encoding="utf-8")
    except (OSError, ValueError, struct.error) as exc:
        print(f"DAT catalog failed: {exc}", file=sys.stderr)
        return 2
    print(json.dumps({"output": str(output), "factions": args.factions, "units": len(args.units),
                      "graphics": len(catalog["graphics"]), "sounds": len(catalog["sounds"]),
                      "terrains": len(catalog["terrains"])}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
