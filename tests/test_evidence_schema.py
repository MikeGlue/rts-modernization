import json
from pathlib import Path
import unittest

try:
    from jsonschema import Draft202012Validator
    from referencing import Registry, Resource
except ModuleNotFoundError as exc:
    if exc.name != "jsonschema":
        raise
    raise unittest.SkipTest("optional jsonschema validator is not available") from exc


class EvidenceSchemaTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        specs = Path(__file__).resolve().parents[1] / "specs"
        provenance, record = (
            json.loads((specs / name).read_text(encoding="utf-8"))
            for name in ("provenance.schema.json", "evidence-record.schema.json")
        )
        for schema in (provenance, record):
            Draft202012Validator.check_schema(schema)
        registry = Registry().with_resource(provenance["$id"], Resource.from_contents(provenance))
        cls.validator = Draft202012Validator(record, registry=registry)

    def setUp(self):
        self.fact = {
            "value": 500,
            "unit": "milliseconds",
            "provenance": {"kind": "synthetic", "evidence_id": "SYN-001", "locator": "fixture"},
        }
        self.record = {"subject": "synthetic-example", "facts": {"elapsed_time": self.fact}}

    def test_synthetic_fact_validates(self):
        self.validator.validate(self.record)

    def test_each_fact_requires_its_own_provenance(self):
        self.record["facts"]["other_time"] = {"value": 50}
        self.assertFalse(self.validator.is_valid(self.record))

    def test_file_provenance_requires_a_complete_sha256(self):
        provenance = self.fact["provenance"]
        provenance["kind"] = "file_metadata"
        self.assertFalse(self.validator.is_valid(self.record))
        provenance["source_sha256"] = "a" * 63
        self.assertFalse(self.validator.is_valid(self.record))
        provenance["source_sha256"] += "a"
        self.validator.validate(self.record)
        provenance["source_sha256"] += "\n"
        self.assertFalse(self.validator.is_valid(self.record))

    def test_gameplay_provenance_requires_a_locator(self):
        self.fact["provenance"]["kind"] = "gameplay_observation"
        del self.fact["provenance"]["locator"]
        self.assertFalse(self.validator.is_valid(self.record))
