import contextlib
import hashlib
import io
import json
from pathlib import Path
import struct
import tempfile
import unittest
import zlib

from tests.test_decode_slp import palette_text
from tests.test_probe_drs import build_drs
from tools.decode_slp import SlpError
from tools.import_content import (INTERFACE_ARCHIVES, alert_refs, atlas, check_catalog, check_wav, compose, graphic_ref,
                                   import_sprites, main, object_refs, parse_rects, piece_refs, sound_refs, sprite_refs,
                                   terrain_refs)


def build_multi_slp(frames):
    """frames: list of (width, hotspot, rows) where rows are command bytes per row."""
    header = struct.pack("<4si24s", b"2.0N", len(frames), b"synthetic")
    info_end = 32 + 32 * len(frames)
    infos, body = [], b""
    for width, hotspot, rows in frames:
        outline = info_end + len(body)
        commands = outline + 4 * len(rows)
        data_start = commands + 4 * len(rows)
        starts, data = [], b""
        for row in rows:
            starts.append(data_start + len(data))
            data += row
        body += (b"".join(struct.pack("<HH", 0, 0) for _ in rows)
                 + struct.pack(f"<{len(rows)}I", *starts) + data)
        infos.append(struct.pack("<IIIIiiii", commands, outline, 0, 0, width, len(rows), *hotspot))
    return header + b"".join(infos) + body


def png_pixels(png):
    width, height = struct.unpack(">II", png[16:24])
    length = struct.unpack(">I", png[33:37])[0]
    raw = zlib.decompress(png[41:41 + length])
    stride = 4 * width + 1
    return width, height, lambda x, y: raw[y * stride + 1 + 4 * x:y * stride + 5 + 4 * x]


# Two-pixel frames: palette colour 7 then player shade 2; hotspots differ per frame.
FRAME = (2, None, [bytes([0x04, 7, 0x16, 2, 0x0F])])
TEN = [(2, [n % 2, 0], FRAME[2]) for n in range(10)]


def tile(colour, width=5, height=3, hotspot=(0, 0)):
    return (width, list(hotspot), [bytes([width << 2]) + bytes([colour] * width) + b"\x0f"] * height)


def diamond(top, middle):
    """A 5 x 3 diamond: one pixel on the top and bottom rows, a full middle row."""
    point = bytes([(2 << 2) | 1, 1 << 2, top, (2 << 2) | 1, 0x0F])
    return (5, [0, 0], [point, bytes([5 << 2]) + bytes([middle] * 5) + b"\x0f", point])


def wav(samples=b"\x80\x81", fmt=1, extra=b""):
    chunks = b"fmt " + struct.pack("<IHHIIHH", 16, fmt, 1, 22050, 22050, 1, 8) + extra
    chunks += b"data" + struct.pack("<I", len(samples)) + samples + (b"\0" if len(samples) % 2 else b"")
    return b"RIFF" + struct.pack("<I", 4 + len(chunks)) + b"WAVE" + chunks


class ImportTests(unittest.TestCase):
    def test_copies_referenced_wavs_byte_for_byte_with_their_sources(self):
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp, "copy")
            source.mkdir()
            first, second = wav(b"\x01\x02\x03"), wav(b"\x09", extra=b"LIST" + struct.pack("<I", 2) + b"ab")
            Path(source, "X1.DRS").write_bytes(build_drs(tables=[(b" vaw", [(2, first)])]))
            Path(source, "BASE.DRS").write_bytes(build_drs(tables=[(b" vaw", [(2, wav(b"\x07")), (3, second)])]))
            Path(source, "PAL.DRS").write_bytes(build_drs(tables=[(b"anib", [(9, palette_text())])]))
            before = {p.name: (p.stat().st_mtime_ns, p.read_bytes()) for p in source.iterdir()}
            out = Path(temp, "content")
            item = lambda resource, chance=100: {"resource": resource, "file": f"S{resource}.wav", "probability": chance}
            sounds = {"Worker": {"select": [[item(2)], [item(2), item(3, 40)]], "death": [[], [item(3)]]}}
            manifest = import_sprites(source, out, {}, palette_ref=("PAL.DRS", 9), sounds=sounds,
                                      sound_archives=("X1.DRS", "BASE.DRS"))
            select = manifest["sounds"]["Worker"]["select"]["sides"]
            self.assertEqual([[(i["file"], i["probability"]) for i in side] for side in select],
                             [[("sound/2.wav", 100)], [("sound/2.wav", 100), ("sound/3.wav", 40)]])
            # The first archive that holds a resource wins; files are the archive bytes unchanged.
            self.assertEqual(select[0][0]["source"], {"archive": "X1.DRS", "id": 2, "name": "S2.wav",
                                                      "sha256": hashlib.sha256(first).hexdigest()})
            self.assertEqual(((out / "sound/2.wav").read_bytes(), (out / "sound/3.wav").read_bytes()), (first, second))
            self.assertEqual(manifest["sounds"]["Worker"]["death"]["sides"][0], [])
            self.assertEqual(json.loads((out / "manifest.json").read_text()), manifest)
            self.assertEqual({p.name: (p.stat().st_mtime_ns, p.read_bytes()) for p in source.iterdir()}, before)
            with self.assertRaisesRegex(ValueError, "no WAV 8"):
                import_sprites(source, Path(temp, "other"), {}, palette_ref=("PAL.DRS", 9),
                               sounds={"Worker": {"select": [[item(8)]]}}, sound_archives=("X1.DRS", "BASE.DRS"))
            self.assertFalse(Path(temp, "other").exists())

    def test_alerts_come_only_from_the_interface_archives_and_only_side_zero_hears_them(self):
        self.assertEqual(alert_refs({"built": None}), {})
        refs = alert_refs({"built": 7, "researched": None})
        self.assertEqual(list(refs["Alert"]), ["built"])
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp, "copy")
            Path(source, "Game", "Data").mkdir(parents=True)
            alert = wav(b"\x05\x06")
            # A unit sound with the same ID must not be chosen for an alert.
            Path(source, "X1.DRS").write_bytes(build_drs(tables=[(b" vaw", [(7, wav(b"\x01"))])]))
            Path(source, INTERFACE_ARCHIVES[1]).write_bytes(build_drs(tables=[(b" vaw", [(7, alert)])]))
            Path(source, INTERFACE_ARCHIVES[0]).write_bytes(build_drs(tables=[(b" vaw", [(8, wav())])]))
            Path(source, "PAL.DRS").write_bytes(build_drs(tables=[(b"anib", [(9, palette_text())])]))
            unit = {"resource": 7, "file": "S7.wav", "probability": 100}
            manifest = import_sprites(source, Path(temp, "content"), {}, palette_ref=("PAL.DRS", 9),
                                      sounds={**refs, "Worker": {"select": [[unit]]}}, sound_archives=("X1.DRS",))
            sides = manifest["sounds"]["Alert"]["built"]["sides"]
            self.assertEqual([len(side) for side in sides], [1, 0])
            self.assertEqual(sides[0][0]["source"]["archive"], INTERFACE_ARCHIVES[1])
            self.assertEqual(Path(temp, "content", sides[0][0]["file"]).read_bytes(), alert)
            worker = manifest["sounds"]["Worker"]["select"]["sides"][0][0]["file"]
            self.assertEqual(Path(temp, "content", worker).read_bytes(), wav(b"\x01"))

    def test_only_uncompressed_pcm_wavs_are_accepted(self):
        self.assertEqual(check_wav(wav(b"\x01\x02")), {"channels": 1, "rate": 22050, "bits": 8, "bytes": 2})
        for message, data in {"not a RIFF": b"RIFX" + wav()[4:], "not PCM": wav(fmt=2),
                              "no data": b"RIFF" + struct.pack("<I", 28) + b"WAVE" + b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, 22050, 22050, 1, 8), "length": wav()[:-1]}.items():
            with self.assertRaisesRegex(ValueError, message):
                check_wav(data)

    def test_sound_refs_choose_each_sides_voice_and_follow_effect_graphics(self):
        def unit(sounds, dying, projectile=-1):
            return {"sounds": sounds, "graphics": {"dying": dying}, "projectile_graphic": projectile}
        quiet = {"created": -1, "selection": -1, "attack": -1, "move": -1}
        catalog = {
            "factions": {"EMPIRE": {"index": 1, "units": {"1": unit(quiet | {"selection": 5}, 30, 40),
                                                          "2": unit(quiet, 31)}},
                         "REBEL": {"index": 3, "units": {"1": unit(quiet | {"selection": 5}, 30), "2": unit(quiet, 31)}}},
            "graphics": {"30": {"sound": 6, "deltas": []}, "31": {"sound": -1, "deltas": [{"graphic": 32}]},
                         "32": {"sound": 7, "deltas": []}, "40": {"sound": 8, "deltas": []}},
            "sounds": {"5": {"items": [{"file": "E.wav", "resource": 50, "probability": 100, "civ": 1},
                                       {"file": "R.wav", "resource": 51, "probability": 100, "civ": 3}]},
                       "6": {"items": [{"file": "D1.wav", "resource": 60, "probability": 70, "civ": -1},
                                       {"file": "D2.wav", "resource": 61, "probability": 30, "civ": -1}]},
                       "7": {"items": [{"file": "X.wav", "resource": 70, "probability": 100, "civ": -1}]},
                       "8": {"items": [{"file": "F.wav", "resource": 80, "probability": 100, "civ": -1}]}}}
        refs = sound_refs(catalog, pieces={"Trooper": (1, 1), "HQ": (2, 2)})
        self.assertEqual(refs["Trooper"]["select"], [[{"resource": 50, "file": "E.wav", "probability": 100}],
                                                      [{"resource": 51, "file": "R.wav", "probability": 100}]])
        self.assertEqual([i["file"] for i in refs["Trooper"]["death"][0]], ["D1.wav", "D2.wav"])
        self.assertEqual(refs["Trooper"]["fire"], [[{"resource": 80, "file": "F.wav", "probability": 100}], []])
        # A building's dying graphic is silent; its explosion layer carries the sound.
        self.assertEqual([[i["file"] for i in side] for side in refs["HQ"]["death"]], [["X.wav"], ["X.wav"]])
        self.assertEqual(set(refs["HQ"]), {"death"})
        with self.assertRaisesRegex(ValueError, "regenerate"):
            sound_refs({"factions": catalog["factions"], "graphics": {}}, pieces={"HQ": (2, 2)})

    def test_atlas_puts_every_hotspot_on_one_anchor(self):
        red, green, shadow = bytes((255, 0, 0, 255)), bytes((0, 255, 0, 255)), b"\0\0\0\x80"
        laid = atlas([({"width": 1, "height": 1, "hotspot": [0, 0]}, red),
                      ({"width": 2, "height": 1, "hotspot": [1, 0]}, green + shadow)], columns=2)
        self.assertEqual((laid["cell"], laid["anchor"], laid["width"], laid["height"]),
                         ([4, 3], [2, 1], 8, 3))
        pixel = lambda x, y: laid["rgba"][4 * (y * 8 + x):4 * (y * 8 + x) + 4]
        self.assertEqual((pixel(2, 1), pixel(4 + 1, 1), pixel(4 + 2, 1)), (red, green, shadow))
        self.assertEqual(pixel(0, 0), b"\0\0\0\0")

    def test_imports_player_sheets_and_manifest_without_touching_source(self):
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp, "copy")
            source.mkdir()
            Path(source, "GFX.DRS").write_bytes(build_drs(tables=[(b" pls", [(4, build_multi_slp(TEN))])]))
            Path(source, "PAL.DRS").write_bytes(build_drs(tables=[(b"anib", [(9, palette_text())])]))
            before = {p.name: (p.stat().st_mtime_ns, p.read_bytes()) for p in source.iterdir()}
            out = Path(temp, "content")
            ref = {"archive": "GFX.DRS", "id": 4}
            manifest = import_sprites(source, out, {"unit": {"move": [ref, {**ref, "faction": "REBEL"}]}},
                                      palette_ref=("PAL.DRS", 9))
            sides = manifest["sprites"]["unit"]["move"]["sides"]
            self.assertEqual([(s["cell"], s["anchor"], s["directions"], s["frames_per_direction"])
                              for s in sides], [([5, 3], [2, 1], 5, 2)] * 2)
            self.assertEqual([s["sheet"] for s in sides], ["sprites/unit_move_s0.png", "sprites/unit_move_s1.png"])
            self.assertEqual(sides[1]["source"]["faction"], "REBEL")
            self.assertEqual(json.loads((out / "manifest.json").read_text()), manifest)
            width, height, p1 = png_pixels((out / sides[0]["sheet"]).read_bytes())
            _, _, p2 = png_pixels((out / sides[1]["sheet"]).read_bytes())
            self.assertEqual((width, height), (10, 15))
            # Frame 1 (hotspot x=1) sits one pixel left of frame 0 so both hotspots meet at the anchor.
            self.assertEqual((p1(2, 1), p1(5 + 1, 1)), (bytes((7, 7, 248, 255)),) * 2)
            self.assertEqual((p1(3, 1), p2(3, 1)), (bytes((18, 18, 237, 255)), bytes((34, 34, 221, 255))))
            self.assertEqual({p.name: (p.stat().st_mtime_ns, p.read_bytes()) for p in source.iterdir()}, before)

    def test_imports_terrain_patterns_as_unpadded_tile_grids(self):
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp, "copy")
            source.mkdir()
            Path(source, "TER.DRS").write_bytes(build_drs(tables=[(b" pls", [(1, build_multi_slp(
                [tile(n) for n in (1, 2, 3, 4)]))])]))
            Path(source, "TER2.DRS").write_bytes(build_drs(tables=[(b" pls", [(2, build_multi_slp([tile(5)]))])]))
            Path(source, "PAL.DRS").write_bytes(build_drs(tables=[(b"anib", [(9, palette_text())])]))
            before = {p.name: (p.stat().st_mtime_ns, p.read_bytes()) for p in source.iterdir()}
            out = Path(temp, "content")
            manifest = import_sprites(source, out, {}, palette_ref=("PAL.DRS", 9),
                                      terrains={"ground": {"id": 1, "name": "A"}, "blocked": {"id": 2, "name": "B"}},
                                      terrain_archives=("TER.DRS", "TER2.DRS"))
            ground = manifest["terrain"]["ground"]
            self.assertEqual((ground["sheet"], ground["tile"], ground["pattern"]), ("terrain/ground.png", [5, 3], 2))
            self.assertEqual((ground["source"]["archive"], ground["source"]["slp"], ground["source"]["name"]),
                             ("TER.DRS", 1, "A"))
            self.assertEqual((manifest["terrain"]["blocked"]["source"]["archive"],
                              manifest["terrain"]["blocked"]["pattern"]), ("TER2.DRS", 1))
            width, height, pixel = png_pixels((out / "terrain/ground.png").read_bytes())
            self.assertEqual((width, height), (10, 6))
            # Frame f sits at column f % pattern, row f // pattern with no padding.
            self.assertEqual([pixel(x, y)[:3] for x, y in ((0, 0), (9, 0), (5, 2), (4, 3), (5, 5))],
                             [bytes((1, 1, 254)), bytes((2, 2, 253)), bytes((2, 2, 253)), bytes((3, 3, 252)),
                              bytes((4, 4, 251))])
            self.assertEqual({p.name: (p.stat().st_mtime_ns, p.read_bytes()) for p in source.iterdir()}, before)

    def test_terrain_rows_extend_their_edge_colours_over_transparent_pixels(self):
        # Nearest sampling on a diamond's edge can land on the transparent pixels just outside it.
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp, "copy")
            source.mkdir()
            Path(source, "TER.DRS").write_bytes(build_drs(tables=[(b" pls", [(1, build_multi_slp([diamond(1, 2)]))])]))
            Path(source, "PAL.DRS").write_bytes(build_drs(tables=[(b"anib", [(9, palette_text())])]))
            import_sprites(source, Path(temp, "content"), {}, palette_ref=("PAL.DRS", 9),
                           terrains={"ground": {"id": 1, "name": "A"}}, terrain_archives=("TER.DRS",))
            _, _, pixel = png_pixels(Path(temp, "content", "terrain", "ground.png").read_bytes())
            self.assertEqual([pixel(x, 0) for x in range(5)], [bytes((1, 1, 254, 255))] * 5)
            self.assertEqual([pixel(x, 1) for x in (0, 4)], [bytes((2, 2, 253, 255))] * 2)
            self.assertEqual(pixel(4, 2), bytes((1, 1, 254, 255)))

    def test_rejects_terrain_that_is_not_a_square_pattern_of_diamond_tiles(self):
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp, "copy")
            source.mkdir()
            Path(source, "PAL.DRS").write_bytes(build_drs(tables=[(b"anib", [(9, palette_text())])]))
            cases = {"3 frames": [tile(1)] * 3, "not one size": [tile(1), tile(1), tile(1), tile(1, 7, 4)],
                     "hotspot": [tile(1, hotspot=(1, 0))], "diamond": [tile(1, 5, 5)]}
            for message, frames in cases.items():
                Path(source, "TER.DRS").write_bytes(build_drs(tables=[(b" pls", [(1, build_multi_slp(frames))])]))
                with self.assertRaisesRegex(SlpError, message):
                    import_sprites(source, Path(temp, "content"), {}, palette_ref=("PAL.DRS", 9),
                                   terrains={"ground": {"id": 1, "name": "A"}}, terrain_archives=("TER.DRS",))
            with self.assertRaisesRegex(ValueError, "no SLP 7"):
                import_sprites(source, Path(temp, "content"), {}, palette_ref=("PAL.DRS", 9),
                               terrains={"ground": {"id": 7, "name": "A"}}, terrain_archives=("TER.DRS",))
            self.assertFalse(Path(temp, "content").exists())

    def test_terrain_refs_resolve_roles_by_dat_terrain_name(self):
        catalog = {"terrains": [{"id": 0, "name": "GRASS1", "slp": 15010}, {"id": 5, "name": "LEAVES", "slp": -1},
                                {"id": 42, "name": "ROCK1", "slp": 15021}]}
        self.assertEqual(terrain_refs(catalog, {"ground": "GRASS1", "blocked": "ROCK1"}),
                         {"ground": {"id": 15010, "name": "GRASS1", "terrain": 0},
                          "blocked": {"id": 15021, "name": "ROCK1", "terrain": 42}})
        with self.assertRaisesRegex(ValueError, "no SLP-backed terrain LEAVES"):
            terrain_refs(catalog, {"ground": "LEAVES"})
        with self.assertRaisesRegex(ValueError, "regenerate"):
            terrain_refs({}, {"ground": "GRASS1"})

    def test_rejects_unsplittable_facings_and_output_inside_source(self):
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp, "copy")
            source.mkdir()
            Path(source, "GFX.DRS").write_bytes(
                build_drs(tables=[(b" pls", [(4, build_multi_slp(TEN[:7]))])]))
            Path(source, "PAL.DRS").write_bytes(build_drs(tables=[(b"anib", [(9, palette_text())])]))
            out = Path(temp, "content")
            with self.assertRaisesRegex(SlpError, "7 frames do not split into 5 facings"):
                import_sprites(source, out, {"unit": {"move": [{"archive": "GFX.DRS", "id": 4}]}},
                               palette_ref=("PAL.DRS", 9))
            self.assertFalse(out.exists())
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(main(["--source", str(source), "--output", str(source / "content"),
                                       "--catalog", str(Path(temp, "catalog.json"))]), 2)
            self.assertEqual(sorted(p.name for p in source.iterdir()), ["GFX.DRS", "PAL.DRS"])

    def test_sprite_refs_resolve_unit_and_task_graphics_per_side(self):
        def unit(stand, work):
            return {"graphics": {"standing": stand, "walking": -1},
                    "task_graphics": [{"action": 3, "graphics": {"proceeding": 99}},
                                      {"action": 5, "graphics": {"proceeding": work}}]}
        catalog = {"factions": {"EMPIRE": {"units": {"1": unit(10, 20)}}, "REBEL": {"units": {"1": unit(11, 21)}}},
                   "graphics": {str(g): {"name": f"G{g}", "slp": 100 + g, "angles": 8, "frames": 10, "mirroring": 6}
                                for g in (10, 11, 20, 21, 99)}}
        poses = {"idle": {"unit": 1, "graphic": "standing"},
                 "gather": {"unit": 1, "task_action": 5, "graphic": "proceeding"}}
        refs = sprite_refs(catalog, poses=poses)["worker"]
        self.assertEqual([(r["layers"][0]["id"], r["faction"], r["layout"]) for r in refs["idle"]],
                         [(110, "EMPIRE", "facings"), (111, "REBEL", "facings")])
        self.assertEqual([r["layers"][0]["id"] for r in refs["gather"]], [120, 121])
        with self.assertRaisesRegex(ValueError, "no SLP-backed graphic"):
            sprite_refs(catalog, poses={"move": {"unit": 1, "graphic": "walking"}})
        with self.assertRaisesRegex(ValueError, "lacks unit 2"):
            sprite_refs(catalog, poses={"idle": {"unit": 2, "graphic": "standing"}})

    def test_compose_stacks_layers_at_their_offsets_and_cycles_shorter_layers(self):
        red, green, shadow = bytes((255, 0, 0, 255)), bytes((0, 255, 0, 255)), b"\0\0\0\x80"
        one = lambda rgba, hotspot=(0, 0): ({"width": len(rgba) // 4, "height": 1, "hotspot": list(hotspot)}, rgba)
        frames = compose([(0, 0, [one(shadow * 3, (1, 0))]),
                          (2, 0, [one(red), one(green)]),
                          (0, 0, [one(green, (0, 0)), one(red), one(green), one(red)])])
        self.assertEqual(len(frames), 4)
        first, rgba = frames[0]
        # The shadow starts one pixel left of the origin and the red layer two pixels right.
        self.assertEqual((first["width"], first["height"], first["hotspot"]), (4, 1, [1, 0]))
        pixel = lambda data, x: data[4 * x:4 * x + 4]
        self.assertEqual([pixel(rgba, x) for x in range(4)], [shadow, green, shadow, red])
        self.assertEqual([pixel(frames[n][1], 3) for n in range(4)], [red, green, red, green])
        # A half-transparent layer over an opaque one blends rather than replacing it.
        _, mixed = compose([(0, 0, [one(red)]), (0, 0, [one(shadow)])])[0]
        self.assertEqual(mixed, bytes((127, 0, 0, 255)))

    def test_graphic_ref_flattens_deltas_and_keeps_variant_and_facing_layouts(self):
        graphics = {
            "1": {"name": "BLDG", "slp": 0, "layer": 18, "angles": 1, "frames": 8, "frame_duration": 0.2,
                  "deltas": [{"graphic": 3, "x": 0, "y": 0, "angle": -1}, {"graphic": 2, "x": 0, "y": 0, "angle": -1},
                             {"graphic": 4, "x": -5, "y": 6, "angle": -1}, {"graphic": 9, "x": 0, "y": 0, "angle": -1}]},
            "2": {"name": "SHADOW", "slp": 20, "layer": 5, "angles": 1, "frames": 1},
            "3": {"name": "TOP", "slp": 30, "layer": 18, "angles": 1, "frames": 1},
            "4": {"name": "LIGHTS", "slp": -1, "deltas": [{"graphic": 5, "x": 1, "y": 1, "angle": -1}]},
            "5": {"name": "LIGHT", "slp": 50, "layer": 20, "angles": 1, "frames": 2, "frame_duration": 0.4},
            "9": {"name": "EMPTY", "slp": -1},
            "6": {"name": "UNIT", "slp": 60, "layer": 20, "angles": 8, "frames": 1, "mirroring": 6,
                  "frame_duration": 0.07},
            "7": {"name": "CNST", "slp": 70, "layer": 10, "angles": 3, "frames": 1, "frame_duration": 2.0},
            "8": {"name": "BAD", "slp": 0, "deltas": [{"graphic": 2, "x": 0, "y": 0, "angle": 3}]}}
        ref = graphic_ref(graphics, 1, "EMPIRE")
        # The main graphic's own SLP is a placeholder; layers are ordered shadow first.
        self.assertEqual([(l["id"], l["x"], l["y"]) for l in ref["layers"]], [(20, 0, 0), (30, 0, 0), (50, -4, 7)])
        self.assertEqual((ref["layout"], ref["frame_duration"], ref["playback"]), ("single", 0.2, "loop"))
        self.assertEqual(graphic_ref(graphics, 6, "EMPIRE")["layout"], "facings")
        site = graphic_ref(graphics, 7, "EMPIRE", "progress")
        self.assertEqual((site["layout"], site["playback"], site["layers"][0]["id"]), ("single", "progress", 70))
        with self.assertRaisesRegex(ValueError, "angle-specific"):
            graphic_ref(graphics, 8, "EMPIRE")
        with self.assertRaisesRegex(ValueError, "no SLP-backed"):
            graphic_ref(graphics, 9, "EMPIRE")

    def test_piece_and_object_refs_name_sprites_and_choose_playback(self):
        graphics = {str(g): {"name": f"G{g}", "slp": g, "angles": 1, "frames": 1} for g in (1, 2, 3, 4, 5)}
        building = lambda site: {"graphics": {"standing": 1, "dying": 2, "walking": -1, "attack": -1,
                                              "construction": site}}
        catalog = {"graphics": graphics,
                   "factions": {"EMPIRE": {"units": {"9": building(3)}}, "REBEL": {"units": {"9": building(4)}}},
                   "objects": {"66": {"name": "OBJ-BULLION", "graphics": {"standing": 5, "dying": -1}}}}
        refs = piece_refs(catalog, pieces={"Food Center": (9, 9)})
        self.assertEqual(sorted(refs["food_center"]), ["build", "dying", "idle"])
        self.assertEqual([r["layers"][0]["id"] for r in refs["food_center"]["build"]], [3, 4])
        self.assertEqual({pose: sides[0]["playback"] for pose, sides in refs["food_center"].items()},
                         {"idle": "loop", "dying": "once", "build": "progress"})
        catalog["factions"]["REBEL"]["units"]["9"] = building(-1)
        self.assertNotIn("build", piece_refs(catalog, pieces={"Food Center": (9, 9)})["food_center"])
        patch = object_refs(catalog, {"patch_nova": 66})["patch_nova"]["idle"]
        self.assertEqual([(r["faction"], r["playback"], r["layers"][0]["id"]) for r in patch],
                         [("OBJ-BULLION", "variant", 5)])
        with self.assertRaisesRegex(ValueError, "--objects"):
            object_refs(catalog, {"patch_food": 59})

    def test_imports_layered_graphics_as_one_row_with_timing(self):
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp, "copy")
            Path(source, "Game", "Data").mkdir(parents=True)
            # Layer 1 is found in the second searched archive; three variant frames.
            Path(source, "Game", "Data", "graphics_x1.drs").write_bytes(
                build_drs(tables=[(b" pls", [(1, build_multi_slp([tile(1, 1, 1)] * 3))])]))
            Path(source, "Game", "Data", "GRAPHICS.DRS").write_bytes(
                build_drs(tables=[(b" pls", [(2, build_multi_slp([tile(2, 1, 1)]))])]))
            Path(source, "PAL.DRS").write_bytes(build_drs(tables=[(b"anib", [(9, palette_text())])]))
            ref = {"graphic": "OBJ", "faction": "NATURE", "layout": "single", "frame_duration": 0.0,
                   "playback": "variant", "layers": [{"id": 1, "x": 0, "y": 0}, {"id": 2, "x": 2, "y": 0}]}
            manifest = import_sprites(source, Path(temp, "content"), {"patch_ore": {"idle": [ref]}},
                                      palette_ref=("PAL.DRS", 9))
            side = manifest["sprites"]["patch_ore"]["idle"]["sides"][0]
            self.assertEqual((side["directions"], side["frames_per_direction"], side["cell"], side["anchor"],
                              side["playback"], side["frame_duration"]), (1, 3, [5, 3], [1, 1], "variant", 0.0))
            self.assertEqual([(l["archive"], l["slp"]) for l in side["source"]["layers"]],
                             [("Game/Data/graphics_x1.drs", 1), ("Game/Data/GRAPHICS.DRS", 2)])
            _, _, pixel = png_pixels(Path(temp, "content", side["sheet"]).read_bytes())
            self.assertEqual([pixel(x, 1)[:3] for x in (1, 2, 3)], [bytes((1, 1, 254)), b"\0\0\0", bytes((2, 2, 253))])
            self.assertNotIn("columns", side)

    def test_atlas_cell_contains_the_hotspot_when_pixels_lie_to_one_side(self):
        pixel = b"\xff" * 4
        right = atlas([({"width": 1, "height": 1, "hotspot": [-5, 0]}, pixel)], 1)
        left = atlas([({"width": 1, "height": 1, "hotspot": [5, 0]}, pixel)], 1)
        self.assertEqual((right["cell"], right["anchor"]), ([8, 3], [1, 1]))
        self.assertEqual((left["cell"], left["anchor"]), ([7, 3], [6, 1]))

    def test_one_offset_layer_keeps_its_offset(self):
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp, "copy")
            source.mkdir()
            Path(source, "GFX.DRS").write_bytes(build_drs(tables=[(b" pls", [(4, build_multi_slp(TEN))])]))
            Path(source, "PAL.DRS").write_bytes(build_drs(tables=[(b"anib", [(9, palette_text())])]))

            def first_column(x):
                ref = {"layout": "facings", "layers": [{"id": 4, "x": x, "y": 0, "archive": "GFX.DRS"}]}
                side = import_sprites(source, Path(temp, f"out{x}"), {"unit": {"idle": [ref]}},
                                      palette_ref=("PAL.DRS", 9))["sprites"]["unit"]["idle"]["sides"][0]
                width, _, pixel = png_pixels(Path(temp, f"out{x}", side["sheet"]).read_bytes())
                return next(c for c in range(side["cell"][0]) if pixel(c, side["anchor"][1])[3]) - side["anchor"][0]

            self.assertEqual(first_column(3) - first_column(0), 3)

    def test_atlas_wraps_rows_that_would_be_too_wide(self):
        frame = ({"width": 3, "height": 1, "hotspot": [0, 0]}, b"\xff" * 12)
        laid = atlas([frame] * 5, 5, max_width=11)
        # Cells are 5 px wide with padding, so two fit in 11 px.
        self.assertEqual((laid["columns"], laid["width"], laid["height"]), (2, 10, 9))
        self.assertEqual(atlas([frame] * 5, 5)["columns"], 5)

    def test_imports_the_interface_panel_buttons_and_one_resolutions_rects(self):
        table = ("Item Name\tResolution Specific Rects\t\t\t\t\t\t\t\tNotes\r\n"
                 "\t2x3\t\t\t\t4x6\t\t\t\t\r\n"
                 "\tX\tY\tWidth\tHeight\tX\tY\tWidth\tHeight\t\r\n"
                 "Map View\t0\t0\t1\t1\t1\t4\t2\t1\t\r\n"
                 "Age Panel\t0\t0\t1\t1\t0\t4\t3\t2\t\r\n"
                 "\t\t\t\r\n"
                 "Item Name\tResolution Independent Rects\r\n"
                 "Chat Panel\t4\t20\t620\t20\r\n")
        self.assertEqual(parse_rects(table, "4x6"), {"Map View": [1, 4, 2, 1], "Age Panel": [0, 4, 3, 2]})
        self.assertEqual(parse_rects(table, "2x3")["Map View"], [0, 0, 1, 1])
        with self.assertRaisesRegex(ValueError, "no 9x9 column"):
            parse_rects(table, "9x9")
        with self.assertRaisesRegex(ValueError, "Age Panel: 4x6 rectangle"):
            parse_rects(table.replace("0\t4\t3\t2", "0\t4\tx\t2"), "4x6")
        with self.assertRaisesRegex(ValueError, "Map View: 4x6 rectangle"):
            parse_rects(table.replace("1\t4\t2\t1", "1\t4\t0\t1"), "4x6")
        with self.assertRaisesRegex(ValueError, "Map View: 4x6 rectangle .* inside the screen"):
            parse_rects(table.replace("1\t4\t2\t1", "3\t4\t2\t1"), "4x6")
        with tempfile.TemporaryDirectory() as temp:
            source = Path(temp, "copy")
            source.mkdir()
            buttons = build_multi_slp([tile(c, width=2, height=1) for c in (7, 9, 11)])
            Path(source, "X1.DRS").write_bytes(build_drs(tables=[(b" pls", [(5, build_multi_slp([tile(7, 4, 2)])),
                                                                            (6, buttons)])]))
            Path(source, "BASE.DRS").write_bytes(build_drs(tables=[
                (b"anib", [(7, table.encode("latin-1"))]),
                (b" pls", [(6, build_multi_slp([tile(13, 2, 1)]))])]))
            Path(source, "PAL.DRS").write_bytes(build_drs(tables=[(b"anib", [(9, palette_text())])]))
            before = {p.name: (p.stat().st_mtime_ns, p.read_bytes()) for p in source.iterdir()}
            out = Path(temp, "content")
            refs = {"resolution": "4x6", "panel": 5, "buttons": 6, "rects": 7}
            manifest = import_sprites(source, out, {}, palette_ref=("PAL.DRS", 9), interface=refs,
                                      interface_archives=("X1.DRS", "BASE.DRS"))
            entry = manifest["interface"]
            self.assertEqual((entry["resolution"], entry["rects"]["Map View"], entry["panel"]["size"]),
                             ([4, 6], [1, 4, 2, 1], [4, 2]))
            # The first archive holding an ID wins, as for sounds.
            self.assertEqual((entry["buttons"]["cell"], entry["buttons"]["frames"], entry["buttons"]["source"]["archive"],
                              entry["rects_source"]["archive"]), ([2, 1], 3, "X1.DRS", "BASE.DRS"))
            width, height, pixel = png_pixels((out / entry["buttons"]["sheet"]).read_bytes())
            self.assertEqual((width, height, pixel(2, 0), pixel(5, 0)), (6, 1, bytes((9, 9, 246, 255)),
                                                                          bytes((11, 11, 244, 255))))
            self.assertEqual(png_pixels((out / entry["panel"]["sheet"]).read_bytes())[:2], (4, 2))
            self.assertEqual(json.loads((out / "manifest.json").read_text()), manifest)
            self.assertEqual({p.name: (p.stat().st_mtime_ns, p.read_bytes()) for p in source.iterdir()}, before)
            with self.assertRaisesRegex(SlpError, "panel SLP 6 is not one frame 4 pixels wide"):
                import_sprites(source, Path(temp, "other"), {}, palette_ref=("PAL.DRS", 9),
                               interface={**refs, "panel": 6}, interface_archives=("X1.DRS", "BASE.DRS"))
            with self.assertRaisesRegex(ValueError, "interface: no slp 8"):
                import_sprites(source, Path(temp, "other"), {}, palette_ref=("PAL.DRS", 9),
                               interface={**refs, "buttons": 8}, interface_archives=("X1.DRS", "BASE.DRS"))
            self.assertFalse(Path(temp, "other").exists())

    def test_catalog_must_match_the_copied_dat(self):
        with tempfile.TemporaryDirectory() as temp:
            data = Path(temp, "Game", "Data")
            data.mkdir(parents=True)
            Path(data, "x.dat").write_bytes(b"dat")
            good = hashlib.sha256(b"dat").hexdigest()
            check_catalog(Path(temp), {"dat": "x.dat", "sha256": good})
            with self.assertRaisesRegex(ValueError, "does not match"):
                check_catalog(Path(temp), {"dat": "x.dat", "sha256": "0" * 64})
            with self.assertRaisesRegex(ValueError, "does not name"):
                check_catalog(Path(temp), {"dat": "../x.dat", "sha256": good})


if __name__ == "__main__":
    unittest.main()
