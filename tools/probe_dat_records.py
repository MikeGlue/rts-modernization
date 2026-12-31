"""Verify selected SWGB VER 5.9 records without exporting DAT contents."""

import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import stat
import struct
import sys
import zlib

from tools.inventory import is_link


MAX_PACKED = 2 * 1024 * 1024
MAX_DECODED = 16 * 1024 * 1024
TARGETS = ((118, 70, b"UNIT-", "Worker"), (109, 80, b"BLDG-", "Command Center"))
FORAGER = (120, 70, b"UNIT-", "Forager")
PREFAB_SHELTER = (70, 80, b"BLDG-", "Prefab Shelter")
CARBON_GATHERERS = ((123, 70, b"UNIT-", "Carbon gatherer"), (218, 70, b"UNIT-", "Carbon gatherer"))
BASE_DAT_COUNTS = (7, 30, 51)
BASE_TASK_TABLE = (1121946, 1288240)
TASK_SIZE = 59


def decode_dat(packed):
    if len(packed) > MAX_PACKED:
        raise ValueError("compressed DAT exceeds the read limit")
    inflater = zlib.decompressobj(wbits=-15)
    decoded = inflater.decompress(packed, MAX_DECODED)
    if not inflater.eof or inflater.unused_data or inflater.unconsumed_tail:
        raise ValueError("incomplete or oversized raw DEFLATE stream, or trailing data")
    if len(decoded) < 30 or decoded[:8] != b"VER 5.9\0":
        raise ValueError("expected an SWGB VER 5.9 header")
    return decoded


def unit_trailer(data, offset, unit_id, name_prefix):
    # Offsets are relative to the type byte in the original SWGB layout.
    name_size, = struct.unpack_from("<H", data, offset + 1)
    damage_count = data[offset + 149]
    name_at = offset + 156 + 5 * damage_count
    name_end = name_at + name_size
    name = data[name_at:name_end]
    if not name.startswith(name_prefix) or not re.fullmatch(rb"[A-Z0-9 _-]+\0", name):
        return None

    secondary_name_size, = struct.unpack_from("<H", data, name_end)
    if secondary_name_size > 64:
        return None
    trailer = name_end + 2 + secondary_name_size
    if struct.unpack_from("<hh", data, trailer + 3) != (unit_id, unit_id):
        return None
    return trailer


def read_record(data, offset, unit_id, name_prefix):
    trailer = unit_trailer(data, offset, unit_id, name_prefix)
    if trailer is None:
        return None
    speed, = struct.unpack_from("<f", data, trailer + 7)
    capacity, = struct.unpack_from("<h", data, offset + 75)
    if not math.isfinite(speed) or speed < 0:
        return None

    # Movement and action blocks precede combat; its attack/armor lists vary.
    combat = trailer + 11 + 37 + 20
    attack_count, = struct.unpack_from("<h", data, combat + 2)
    if not 0 <= attack_count <= 64:
        return None
    armor_at = combat + 4 + 4 * attack_count
    armor_count, = struct.unpack_from("<h", data, armor_at)
    if not 0 <= armor_count <= 64:
        return None
    costs_at = armor_at + 2 + 4 * armor_count + 56
    costs = [struct.unpack_from("<hhh", data, costs_at + 6 * slot) for slot in range(3)]
    creation_time, = struct.unpack_from("<h", data, costs_at + 18)
    if capacity < 0 or creation_time < 0 or any(amount < 0 or flag not in (0, 1)
                                               for _, amount, flag in costs):
        return None

    return {
        "speed": speed,
        "resource_capacity": capacity,
        "cost_slots": [{"resource_id": resource, "amount": amount, "enabled": bool(flag)}
                       for resource, amount, flag in costs],
        "creation_time": creation_time,
    }


def probe_unit(data, target, reader):
    unit_id, kind, name_prefix, label = target
    signature = (rb"(?=" + re.escape(bytes([kind])) + rb"[\x01-\x40]\x00"
                 + re.escape(struct.pack("<h", unit_id)) + rb")")
    offsets = []
    fields = None
    for match in re.finditer(signature, data):
        try:
            record = reader(data, match.start(), unit_id, name_prefix)
        except (IndexError, struct.error):
            continue
        if record is None:
            continue
        if fields is not None and record != fields:
            raise ValueError(f"{label} (ID {unit_id}) records disagree on selected fields")
        fields = record
        offsets.append(match.start())
    if fields is None:
        raise ValueError(f"no corroborated {label} record found for ID {unit_id}")
    return {"id": unit_id, "label": label, "decoded_offsets": offsets, **fields}


def probe_records(data):
    return [probe_unit(data, target, read_record) for target in TARGETS]


def read_worker_action(data, offset, unit_id, name_prefix):
    trailer = unit_trailer(data, offset, unit_id, name_prefix)
    if trailer is None:
        return None
    action = trailer + 11 + 37
    return {
        "task_group": data[action + 14],
        "resource_capacity": struct.unpack_from("<h", data, offset + 75)[0],
        "drop_site_slots": struct.unpack_from("<hh", data, action + 10),
    }


def read_unit_class(data, offset, unit_id, name_prefix):
    if unit_trailer(data, offset, unit_id, name_prefix) is None:
        return None
    return {"class_id": struct.unpack_from("<h", data, offset + 9)[0]}


def read_gather_task(data, start, end, unit_id, target_class):
    if not 0 <= start <= end - 4 or end > len(data):
        raise ValueError("unit task table lies outside the DAT")
    count, = struct.unpack_from("<I", data, start)
    offset = start + 4
    if not 0 <= unit_id < count <= end - offset:
        raise ValueError("invalid indexed unit task table count")
    matches = []
    for index in range(count):
        if offset >= end or data[offset] not in (0, 1):
            raise ValueError("invalid unit task header flag")
        exists = data[offset]
        offset += 1
        if not exists:
            continue
        if offset + 2 > end:
            raise ValueError("truncated unit task count")
        task_count, = struct.unpack_from("<H", data, offset)
        offset += 2
        next_header = offset + task_count * TASK_SIZE
        if next_header > end:
            raise ValueError("unit tasks overrun their table")
        if index == unit_id:
            for task in range(offset, next_header, TASK_SIZE):
                action, target, target_unit, _, resource_in, multiplier, resource_out = (
                    struct.unpack_from("<7h", data, task + 5)
                )
                if (action, target, target_unit) == (5, target_class, -1):
                    matches.append({
                        "decoded_offset": task,
                        "task_id": struct.unpack_from("<h", data, task + 2)[0],
                        "action_type": action, "target_class": target,
                        "resource_in": resource_in, "resource_out": resource_out,
                        "resource_multiplier": multiplier,
                    })
        offset = next_header
    if offset != end:
        raise ValueError("unit task table does not end at the civilization list")
    if len(matches) != 1:
        raise ValueError("expected exactly one matching class-targeted gather task")
    return matches[0]


def probe_forage(data):
    if len(data) < 30 or struct.unpack_from("<H16xHH", data, 8) != BASE_DAT_COUNTS:
        raise ValueError("the forage probe requires the verified base-game DAT layout")
    worker = probe_unit(data, TARGETS[0], read_worker_action)
    forager = probe_unit(data, FORAGER, read_worker_action)
    berry = probe_unit(data, (59, 10, b"", "Berry Bush"), read_unit_class)
    if worker["task_group"] <= 0 or worker["task_group"] != forager["task_group"]:
        raise ValueError("worker and forager do not share a task group")
    start, end = BASE_TASK_TABLE
    task = read_gather_task(data, start, end, forager["id"], berry["class_id"])
    if end + 2 > len(data) or data[end:end + 2] != data[8:10]:
        raise ValueError("the civilization count after the task table does not match the DAT header")
    return {"worker": worker, "forager": forager, "berry_bush": berry, "gather_task": task}


def probe_observed(data):
    """Records compared against the Gate 8 E02/E03 observations."""
    return {
        "prefab_shelter": probe_unit(data, PREFAB_SHELTER, read_record),
        "carbon_gatherers": [probe_unit(data, target, read_worker_action)
                             for target in CARBON_GATHERERS],
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True, help="copied SWGB DAT")
    parser.add_argument("--sha256", required=True, help="expected SHA-256 from the private inventory")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--forage", action="store_true", help="probe the base-game forage task")
    mode.add_argument("--observed", action="store_true",
                      help="probe the Prefab Shelter and carbon-gatherer records")
    args = parser.parse_args(argv)
    try:
        info = args.source.lstat()
        if is_link(info) or not stat.S_ISREG(info.st_mode):
            raise ValueError("expected a regular DAT file, not a link or reparse point")
        with args.source.open("rb") as source:
            packed = source.read(MAX_PACKED + 1)
        digest = hashlib.sha256(packed).hexdigest()
        if digest != args.sha256.lower():
            raise ValueError("source SHA-256 does not match the inventory")
        data = decode_dat(packed)
        if args.forage:
            results = {"forage": probe_forage(data)}
        elif args.observed:
            results = {"observed": probe_observed(data)}
        else:
            results = {"records": probe_records(data)}
    except (OSError, ValueError, zlib.error) as exc:
        print(f"DAT probe failed: {exc}", file=sys.stderr)
        return 2
    print(json.dumps({"sha256": digest, **results}, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
