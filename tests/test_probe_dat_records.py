import struct
import unittest
import zlib

from tools.probe_dat_records import (
    decode_dat,
    probe_forage,
    probe_observed,
    probe_records,
    read_gather_task,
    read_worker_action,
)


def example_record(unit_id, kind, name, *, speed=1.25, copy_id=None):
    record = bytearray(400)
    struct.pack_into("<BHH", record, 0, kind, len(name), unit_id)
    struct.pack_into("<h", record, 75, 4)
    record[149] = 2
    position = 166
    record[position:position + len(name)] = name
    position += len(name)
    struct.pack_into("<HhBhhf", record, position, 0, -1, 0,
                     unit_id if copy_id is None else copy_id, unit_id, speed)
    combat = position + 70
    struct.pack_into("<hh", record, combat, 0, 1)
    struct.pack_into("<h", record, combat + 8, 2)
    struct.pack_into("<10h", record, combat + 74, 3, 21, 1, 2, 5, 0, -1, 0, 0, 37)
    return record


class DatProbeTests(unittest.TestCase):
    def test_reads_fields_with_variable_length_lists_and_rejects_near_match(self):
        wrong = example_record(118, 70, b"UNIT-FIXTURE\0", copy_id=0)
        worker = example_record(118, 70, b"UNIT-FIXTURE\0")
        center = example_record(109, 80, b"BLDG-FIXTURE\0", speed=0.0)
        data = b"VER 5.9\0" + wrong + worker + center
        worker_result, center_result = probe_records(data)
        self.assertEqual(worker_result["decoded_offsets"], [408])
        self.assertEqual(worker_result["resource_capacity"], 4)
        self.assertEqual(worker_result["speed"], 1.25)
        self.assertEqual(center_result["creation_time"], 37)
        self.assertEqual(center_result["cost_slots"], [
            {"resource_id": 3, "amount": 21, "enabled": True},
            {"resource_id": 2, "amount": 5, "enabled": False},
            {"resource_id": -1, "amount": 0, "enabled": False},
        ])

    def test_does_not_invent_a_consensus_when_records_differ(self):
        first = example_record(118, 70, b"UNIT-FIXTURE\0")
        second = example_record(118, 70, b"UNIT-FIXTURE\0", speed=0.5)
        with self.assertRaisesRegex(ValueError, "records disagree"):
            probe_records(first + second)

    def test_requires_complete_raw_stream_and_expected_marker(self):
        valid = b"VER 5.9\0" + bytes(30)
        packed = zlib.compress(valid, wbits=-15)
        self.assertEqual(decode_dat(packed), valid)
        for invalid in (packed[:-1], packed + b"\0", zlib.compress(bytes(38), wbits=-15)):
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                decode_dat(invalid)

    def test_reads_worker_action_slots_without_requiring_costs(self):
        record = example_record(118, 70, b"UNIT-FIXTURE\0")
        # A variable name and damage entries move the action block.
        action = 166 + len(b"UNIT-FIXTURE\0") + 50
        struct.pack_into("<hhB", record, action + 10, 11, 12, 3)
        self.assertEqual(read_worker_action(record[:action + 15], 0, 118, b"UNIT-"), {
            "task_group": 3, "resource_capacity": 4, "drop_site_slots": (11, 12),
        })

    def test_observed_mode_reads_shelter_cost_and_both_carbon_variants(self):
        shelter = example_record(70, 80, b"BLDG-FIXTURE\0", speed=0.0)
        action = 166 + len(b"UNIT-FIXTURE\0") + 50
        gatherers = []
        for unit_id, group in ((123, 1), (218, 2)):
            record = example_record(unit_id, 70, b"UNIT-FIXTURE\0")
            struct.pack_into("<hhB", record, action + 10, 109, 562, group)
            gatherers.append(record)
        result = probe_observed(b"VER 5.9\0" + shelter + b"".join(gatherers))
        self.assertEqual(result["prefab_shelter"]["creation_time"], 37)
        self.assertEqual(result["prefab_shelter"]["cost_slots"][0],
                         {"resource_id": 3, "amount": 21, "enabled": True})
        self.assertEqual([g["drop_site_slots"] for g in result["carbon_gatherers"]],
                         [(109, 562), (109, 562)])
        self.assertEqual([g["task_group"] for g in result["carbon_gatherers"]], [1, 2])
        with self.assertRaisesRegex(ValueError, "Carbon gatherer"):
            probe_observed(b"VER 5.9\0" + shelter + gatherers[0])

    def test_walks_unit_headers_and_selects_only_matching_class_target(self):
        ignored = bytearray(59)
        struct.pack_into("<3h", ignored, 5, 5, 7, -1)
        gather = bytearray(59)
        struct.pack_into("<h", gather, 2, 4)
        struct.pack_into("<7h", gather, 5, 5, 27, -1, -1, 16, 190, 0)
        table = struct.pack("<IBH", 3, 1, 1) + ignored + b"\0\1\2\0" + ignored + gather
        result = read_gather_task(table, 0, len(table), 2, 27)
        self.assertEqual(result, {
            "decoded_offset": len(table) - 59, "task_id": 4, "action_type": 5,
            "target_class": 27, "resource_in": 16, "resource_out": 0, "resource_multiplier": 190,
        })
        with self.assertRaisesRegex(ValueError, "overrun"):
            read_gather_task(table, 0, len(table) - 1, 2, 27)
        with self.assertRaisesRegex(ValueError, "does not end"):
            read_gather_task(table + b"\0", 0, len(table) + 1, 2, 27)

    def test_forage_rejects_the_expansion_layout_before_scanning_records(self):
        prefix = struct.pack("<8sH16xHH", b"VER 5.9\0", 9, 33, 53)
        with self.assertRaisesRegex(ValueError, "requires the verified base-game DAT layout"):
            probe_forage(prefix)


if __name__ == "__main__":
    unittest.main()
