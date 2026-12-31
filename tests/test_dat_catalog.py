import contextlib
import hashlib
import io
import json
from pathlib import Path
import struct
import tempfile
import unittest
import zlib

from tools.dat_catalog import (CatalogError, build_catalog, main, read_factions, read_graphics, read_sounds,
                               read_terrains, read_unit)

GRAPHIC_COUNT = 70
UNIT_COUNT = 4
SOUND_COUNT = 20


def graphic(graphic_id, name, slp, deltas=(), angle_sounds=0, angles=8, sound=-1):
    record = bytearray(94)
    record[0:len(name)] = name
    record[25:25 + len(name)] = name
    struct.pack_into("<i", record, 50, slp)
    struct.pack_into("<hh", record, 68, len(deltas), sound)
    record[72] = angle_sounds
    struct.pack_into("<hhfff", record, 73, 8, angles, 1.0, 0.2, 0.0)
    struct.pack_into("<h", record, 90, graphic_id)
    for delta, x, y in deltas:
        record += struct.pack("<hhihhhh", delta, 0, 0, x, y, -1, 0)
    if angle_sounds:
        record += bytes(12 * angles)
    return bytes(record)


def graphic_table(count=GRAPHIC_COUNT):
    records = {n: graphic(n, b"G%d" % n, 100 + n) for n in range(count)}
    overrides = {5: None, 10: graphic(10, b"BLDG", 0, deltas=[(11, -86, 46), (12, 83, 44)]),
                 20: graphic(20, b"TASK-J", -1), 21: graphic(21, b"TASK-J-C1", 221),
                 22: graphic(22, b"TASK-J-C2", 222), 30: graphic(30, b"SOUNDS", 130, angle_sounds=1),
                 42: graphic(42, b"DIE", 142, sound=7), 50: graphic(50, b"PROJ", 150, sound=8)}
    records |= {n: r for n, r in overrides.items() if n < count}
    pointers = b"".join(struct.pack("<i", 0 if records[n] is None else 1) for n in range(count))
    return struct.pack("<H", count) + pointers + b"".join(r for r in records.values() if r)


def task(action, target_class, resource_in, proceeding, carrying):
    record = bytearray(59)
    struct.pack_into("<hhBhhhhhhh", record, 0, 1, 0, 0, action, target_class, -1, -1, resource_in, 0, -1)
    struct.pack_into("<hhhh", record, 47, -1, proceeding, -1, carrying)
    return bytes(record)


def task_table():
    rows = struct.pack("<I", UNIT_COUNT) + b"\0"
    rows += b"\x01" + struct.pack("<H", 2) + task(3, 17, -1, -1, -1) + task(5, 27, 16, 20, 31)
    rows += b"\0" + b"\x01" + struct.pack("<H", 0)
    return rows


def unit(unit_id, kind, name, *, hp=40, stand=40, walk=41, speed=0.8, copy_id=None, projectile=363,
         sounds=(-1, -1, -1, -1), site=-1):
    """sounds: created, selection, attack, move."""
    record = bytearray(400)
    struct.pack_into("<BHH", record, 0, kind, len(name), unit_id)
    struct.pack_into("<hhhhh", record, 9, 58, stand, -1, 42, -1)
    struct.pack_into("<h", record, 20, hp)
    struct.pack_into("<h", record, 39, sounds[0])
    struct.pack_into("<h", record, 75, 10)
    record[149] = 2
    struct.pack_into("<hh", record, 160, sounds[1], -1)
    position = 166
    record[position:position + len(name)] = name
    position += len(name)
    struct.pack_into("<HhBhhfh", record, position, 0, -1, 0,
                     unit_id if copy_id is None else copy_id, unit_id, speed, walk)
    struct.pack_into("<hh", record, position + 65, sounds[2], sounds[3])
    combat = position + 70
    struct.pack_into("<hhhh", record, combat, 1, 1, 4, 7)
    struct.pack_into("<hhhhh", record, combat + 8, 2, 3, 1, 4, 2)
    tail = combat + 18
    struct.pack_into("<hfif", record, tail, -1, 3.0, 0, 2.0)
    struct.pack_into("<hh", record, tail + 14, projectile, 60)
    struct.pack_into("<hhhff", record, tail + 42, 43, 1, 7, 3.0, 2.0)
    struct.pack_into("<9hhh", record, tail + 56, 0, 25, 1, 1, 35, 1, 2, 9, 4096, 16, 87)
    struct.pack_into("<h", record, tail + 121, site)
    return bytes(record)


def faction(internal, name, icon_set, units):
    header = b"\x01" + internal.ljust(20, b"\0") + struct.pack("<hhh", 3, 1, 2)
    header += name.ljust(20, b"\0") + struct.pack("<4h", 1, 2, 3, 4) + struct.pack("<3f", 0, 0, 0)
    header += bytes([icon_set]) + struct.pack("<h", UNIT_COUNT)
    header += b"".join(struct.pack("<i", 1 if n in units else 0) for n in range(UNIT_COUNT))
    return header + b"".join(units.values())


def terrain(name, slp_name, slp, flags=(1, 0)):
    record = bytearray(468)
    record[0:2] = bytes(flags)
    record[2:2 + len(name)] = name
    record[19:19 + len(slp_name)] = slp_name
    struct.pack_into("<i", record, 36, slp)
    return bytes(record)


def terrain_table(count=40):
    records = [terrain(b"T%d" % n, b"TERR-T%d" % n, 15000 + n) for n in range(count)]
    records[0] = terrain(b"GRASS1", b"TERR-GRASS1", 15010)
    records[5] = terrain(b"LEAVES", b"None", -1)
    return b"".join(records) + bytes(2 * 468)


def sound(sound_id, items):
    record = struct.pack("<hhhi", sound_id, 0, len(items), 300000)
    for name, resource, probability, civ in items:
        record += name.ljust(27, b"\0") + struct.pack("<ihhh", resource, probability, civ, -1)
    return record


def sound_table(count=SOUND_COUNT):
    records = {n: sound(n, [(b"S%d.wav" % n, 5000 + n, 100, -1)]) for n in range(count)}
    records[0] = sound(0, [])
    records[7] = sound(7, [(b"DIE1.wav", 7001, 60, -1), (b"DIE2.wav", 7002, 40, -1)])
    records[9] = sound(9, [(b"VOICE-E.wav", 9001, 100, 1), (b"VOICE-R.wav", 9002, 100, 2)])
    return struct.pack("<H", count) + b"".join(records[n] for n in range(count))


def projectile(unit_id, stand):
    record = bytearray(200)
    struct.pack_into("<BHH", record, 0, 60, 5, unit_id)
    struct.pack_into("<h", record, 11, stand)
    record[156:161] = b"PROJ\0"
    struct.pack_into("<HhBhh", record, 161, 0, -1, 0, unit_id, unit_id)
    return bytes(record)


def resource_object(unit_id, kind, stand, storages):
    """A NATURE map object: up to three (type, amount, flag) storages at offset 128."""
    record = bytearray(projectile(unit_id, stand))
    record[0] = kind
    for n, (resource, amount, flag) in enumerate(list(storages) + [(-1, 0.0, 0)] * (3 - len(storages))):
        struct.pack_into("<hfB", record, 128 + 7 * n, resource, amount, flag)
    return bytes(record)


def synthetic_dat(second_units=None, graphics=None, factions=2, sounds=None, nature=None):
    first_units = {1: unit(1, 70, b"UNIT-WORKERA2\0", stand=40, projectile=3, sounds=(11, 9, 12, 13)),
                   2: unit(2, 80, b"BLDG-MAIN\0", hp=2500, stand=10, site=11), 3: projectile(3, 50)}
    second = first_units | {1: unit(1, 70, b"UNIT-WORKERA2\0", stand=41)} if second_units is None else second_units
    blocks = [faction(b"CIV1", b"EMPIRE", 1, first_units), faction(b"CIV2", b"REBEL", 2, second)][:factions]
    if nature is not None:
        blocks.append(faction(b"NATURE", b"NATURE", 0, nature))
    count = 2 if nature is None else 3
    data = b"VER 5.9\0" + struct.pack("<H", count) + bytes(20)
    data += (sound_table() if sounds is None else sounds) + bytes(6)
    data += graphic_table() if graphics is None else graphics
    return data + bytes(16) + task_table() + struct.pack("<H", count) + b"".join(blocks) + bytes(8) + terrain_table()


class DatCatalogTests(unittest.TestCase):
    def test_catalogs_units_tasks_and_graphics_per_faction(self):
        catalog = build_catalog(synthetic_dat(), ["EMPIRE", "REBEL"], [1, 2])
        empire, rebel = catalog["factions"]["EMPIRE"], catalog["factions"]["REBEL"]
        self.assertEqual((empire["internal"], empire["icon_set"], empire["unique_ids"]), ("CIV1", 1, [1, 2, 3, 4]))
        worker = empire["units"]["1"]
        self.assertEqual((worker["name"], worker["class"], worker["hit_points"], worker["speed"]),
                         ("UNIT-WORKERA2", 58, 40, 0.8))
        self.assertEqual(worker["graphics"], {"standing": 40, "dying": 42, "walking": 41, "attack": 43, "construction": -1})
        self.assertEqual(worker["costs"], [{"resource_id": 0, "amount": 25}, {"resource_id": 1, "amount": 35}])
        self.assertEqual(worker["cost_slots"], [[0, 25, 1], [1, 35, 1], [2, 9, 4096]])
        self.assertEqual((worker["creation_time"], worker["train_location"]), (16, 87))
        self.assertEqual(worker["combat"]["attacks"], [{"class": 4, "amount": 7}])
        self.assertEqual(worker["combat"]["armors"], [{"class": 3, "amount": 1}, {"class": 4, "amount": 2}])
        self.assertEqual((worker["combat"]["range"], worker["combat"]["projectile"],
                          worker["combat"]["displayed_attack"]), (3.0, 3, 7))
        self.assertEqual(rebel["units"]["1"]["graphics"]["standing"], 41)
        self.assertEqual(worker["sounds"], {"created": 11, "selection": 9, "attack": 12, "move": 13})
        # The fire sound is the projectile's own graphic sound; a missing projectile is not an error.
        self.assertEqual(worker["projectile_graphic"], 50)
        self.assertEqual(rebel["units"]["1"]["projectile_graphic"], -1)
        self.assertEqual((catalog["graphics"]["42"]["sound"], catalog["graphics"]["50"]["sound"]), (7, 8))
        # Only sounds the catalogued units and graphics reference are kept.
        self.assertEqual(sorted(catalog["sounds"], key=int), ["7", "8", "9", "11", "12", "13"])
        self.assertEqual(catalog["sounds"]["9"]["items"], [
            {"file": "VOICE-E.wav", "resource": 9001, "probability": 100, "civ": 1},
            {"file": "VOICE-R.wav", "resource": 9002, "probability": 100, "civ": 2}])
        self.assertEqual(empire["units"]["2"]["hit_points"], 2500)
        # The neutral task graphic resolves to the sibling named for each faction's icon set.
        self.assertEqual([u["units"]["1"]["task_graphics"] for u in (empire, rebel)], [
            [{"task_id": 0, "action": 5, "target_class": 27, "target_unit": -1, "resource_in": 16,
              "graphics": {"proceeding": p, "carrying": 31}}] for p in (21, 22)])
        self.assertEqual([t["action"] for t in catalog["tasks"]["1"]], [3, 5])
        # Building deltas pull in their layer graphics; absent records stay absent.
        self.assertEqual(catalog["graphics"]["10"]["deltas"][1], {"graphic": 12, "x": 83, "y": 44, "angle": -1})
        self.assertTrue({"10", "11", "12", "21", "22", "31", "40", "41"} <= set(catalog["graphics"]))

    def test_buildings_name_their_construction_graphic_and_nature_objects_their_resources(self):
        nature = {1: resource_object(1, 30, 40, [(2, 350.0, 0)]), 2: resource_object(2, 10, 41, [(1, 100.0, 0),
                                                                                                    (0, 5.5, 1)])}
        catalog = build_catalog(synthetic_dat(nature=nature), ["EMPIRE"], [2], object_ids=[1, 2])
        self.assertEqual(catalog["factions"]["EMPIRE"]["units"]["2"]["graphics"]["construction"], 11)
        self.assertEqual(catalog["objects"]["1"], {"id": 1, "type": 30, "name": "PROJ", "class": 0,
                                                   "graphics": {"standing": 40, "dying": 0},
                                                   "resources": [{"type": 2, "amount": 350.0, "flag": 0}]})
        self.assertEqual([r["type"] for r in catalog["objects"]["2"]["resources"]], [1, 0])
        # Object graphics are catalogued alongside unit graphics.
        self.assertTrue({"11", "40", "41"} <= set(catalog["graphics"]))
        with self.assertRaisesRegex(CatalogError, "NATURE"):
            build_catalog(synthetic_dat(), ["EMPIRE"], [2], object_ids=[1])
        with self.assertRaisesRegex(CatalogError, "absent"):
            build_catalog(synthetic_dat(nature=nature), ["EMPIRE"], [2], object_ids=[7])

    def test_sound_table_is_one_strict_chain_of_consecutive_ids(self):
        sounds = read_sounds(synthetic_dat())
        self.assertEqual(len(sounds), SOUND_COUNT)
        self.assertEqual(sounds[0]["items"], [])
        self.assertEqual([(i["file"], i["probability"]) for i in sounds[7]["items"]],
                         [("DIE1.wav", 60), ("DIE2.wav", 40)])
        broken = bytearray(sound_table())
        struct.pack_into("<h", broken, 2 + 10, 5)
        with self.assertRaisesRegex(CatalogError, "no sound table"):
            read_sounds(synthetic_dat(sounds=bytes(broken)))
        with self.assertRaisesRegex(CatalogError, "no sound table"):
            read_sounds(synthetic_dat(sounds=sound_table(8)))

    def test_graphic_table_walk_handles_absent_records_and_angle_sounds(self):
        graphics = read_graphics(synthetic_dat())
        self.assertEqual(len(graphics), GRAPHIC_COUNT - 1)
        self.assertNotIn(5, graphics)
        self.assertEqual((graphics[31]["name"], graphics[31]["slp"]), ("G31", 131))
        self.assertEqual(graphics[69]["frame_duration"], 0.2)

    def test_a_false_count_inside_the_pointer_array_does_not_make_the_table_ambiguous(self):
        # Pointer 2's high half reads as count 67, whose records start where the real ones do.
        count, k = GRAPHIC_COUNT, 2
        pointers = [1] * count
        pointers[k] = ((count - k - 1) << 16) | 1
        table = struct.pack("<H", count) + struct.pack(f"<{count}i", *pointers)
        table += b"".join(graphic(n, b"G%d" % n, 100 + n) for n in range(count))
        graphics = read_graphics(b"VER 5.9\0" + bytes(22) + table)
        self.assertEqual(len(graphics), count)

    def test_rejects_short_or_broken_graphic_tables(self):
        with self.assertRaisesRegex(CatalogError, "no graphic table"):
            read_graphics(synthetic_dat(graphics=graphic_table(20)))
        broken = bytearray(graphic_table())
        struct.pack_into("<h", broken, 2 + 4 * GRAPHIC_COUNT + 94 + 90, 7)
        with self.assertRaisesRegex(CatalogError, "no graphic table"):
            read_graphics(synthetic_dat(graphics=bytes(broken)))

    def test_rejects_missing_duplicated_or_unknown_units_and_factions(self):
        data = synthetic_dat()
        empire = read_factions(data)[0]
        with self.assertRaisesRegex(CatalogError, "unit 0 is absent"):
            read_unit(data, empire, 0)
        worker = unit(1, 70, b"UNIT-WORKERA2\0")
        with self.assertRaisesRegex(CatalogError, "found 2"):
            build_catalog(synthetic_dat(second_units={1: worker + worker}), ["REBEL"], [1])
        with self.assertRaisesRegex(CatalogError, "found 0"):
            build_catalog(synthetic_dat(second_units={1: unit(1, 70, b"UNIT-WORKERA2\0", copy_id=9)}),
                          ["REBEL"], [1])
        with self.assertRaisesRegex(CatalogError, "unknown factions: NABOO"):
            build_catalog(data, ["NABOO"], [1])
        with self.assertRaisesRegex(CatalogError, "found 1 faction headers"):
            read_factions(synthetic_dat(factions=1))

    def test_terrain_table_is_the_single_longest_run_of_well_formed_records(self):
        terrains = read_terrains(synthetic_dat())
        self.assertEqual(len(terrains), 40)
        self.assertEqual(terrains[0], {"id": 0, "flags": [1, 0], "name": "GRASS1", "slp_name": "TERR-GRASS1",
                                       "slp": 15010})
        self.assertEqual((terrains[5]["name"], terrains[5]["slp"]), ("LEAVES", -1))
        self.assertEqual(terrains[39]["slp"], 15039)
        with self.assertRaisesRegex(CatalogError, "no terrain table"):
            read_terrains(bytes(64) + terrain_table(31))
        with self.assertRaisesRegex(CatalogError, "2 terrain tables of 32 records"):
            read_terrains(terrain_table(32) + bytes(8) + terrain_table(32))
        broken = bytearray(terrain_table(65))
        broken[32 * 468 + 2 + 3] = 7
        with self.assertRaisesRegex(CatalogError, "2 terrain tables of 32 records"):
            read_terrains(bytes(broken))

    def test_cli_checks_hash_and_never_writes_inside_the_source(self):
        packed = zlib.compress(synthetic_dat(), wbits=-15)
        digest = hashlib.sha256(packed).hexdigest()
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp, "copy")
            data = Path(source, "Game", "Data")
            data.mkdir(parents=True)
            dat = Path(data, "genie.dat")
            dat.write_bytes(packed)
            out = Path(temp, "local", "catalog.json")
            common = ["--source", str(source), "--dat", "genie.dat", "--factions", "EMPIRE", "--units", "1"]
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(main(common + ["--sha256", "0" * 64, "--output", str(out)]), 2)
                for inside in (source / "c.json", source / "Game" / "c.json", data / "c.json"):
                    self.assertEqual(main(common + ["--sha256", digest, "--output", str(inside)]), 2)
                escape = ["--source", str(source), "--dat", "../genie.dat", "--factions", "EMPIRE", "--units", "1"]
                self.assertEqual(main(escape + ["--sha256", digest, "--output", str(out)]), 2)
                self.assertEqual(main(common + ["--sha256", digest, "--output", str(out)]), 0)
            written = json.loads(out.read_text())
            self.assertEqual((written["dat"], written["sha256"]), ("genie.dat", digest))
            self.assertEqual([t["name"] for t in written["terrains"][:2]], ["GRASS1", "T1"])
            self.assertEqual(sorted(str(p.relative_to(source)) for p in source.rglob("*") if p.is_file()),
                             [str(Path("Game", "Data", "genie.dat"))])
            self.assertEqual(dat.read_bytes(), packed)

if __name__ == "__main__":
    unittest.main()
