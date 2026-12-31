# Data catalog

This catalog separates measured fields from inventory leads. It does not publish
original game records, extracted assets, or assumed values. Confidence is per
sample and field, not per extension.

| Category | Observed candidate path or source | Parser or next check | Confidence, evidence, and gap |
|---|---|---|---|
| Units, buildings, factions/civilizations, technologies, resource costs | `Game/Data/GENIE.DAT`, `Game/Data/genie_x1.dat` | [DAT record probe](evidence-log.md#m2-dat-002) and [base forage-task probe](evidence-log.md#m2-dat-003) | Both copies agree on selected fields for IDs 118 and 109. The base DAT additionally establishes the forage variant's task, capacity, and drop-site IDs. Civilization rosters, technologies, and runtime rules remain unverified. |
| Maps and scenarios | `Game/Campaign/XCAM1.CPX`, `Game/Campaign/1CAM1.cp1` | Identify container layout before considering any parser | Names are observed in the private inventory; CPX header unverified. No map, scenario, or trigger fields recovered. |
| AI scripts and decisions | `Game/AI/ai.txt` | Check role separately from any observed opponent behavior | Path only; contents not read, scripting language and AI logic unknown. |
| Graphics references | `Game/Campaign/Media/1backgrd1.slp`, `Game/Data/GRAPHICS.DRS` | Verify frame/container variant before interpreting references | SLP-like header is probable ([header check](evidence-log.md#m1-fmt-001)); archive and graphic-to-entity mapping are unknown. |
| Audio references and acoustic metadata | `Game/Sound/Terrain/ETERA-B1.wav`, `Game/Data/SOUNDS.DRS` | Python `wave` metadata verified against independent RIFF reads for the single WAVE | [M1-PCM-001](evidence-log.md#m1-pcm-001) supports PCM tag, channel count, sample rate, bit depth, frame count, byte rate, block alignment and declared data length for that file. No archive parsing or sound-to-entity mapping. |

Inventory identities (relative path, size, extension and SHA-256) all come from
[M1-INV-001](evidence-log.md#m1-inv-001). Header-only values carry provenance from
[M1-FMT-001](evidence-log.md#m1-fmt-001) and
[M2-DAT-001](evidence-log.md#m2-dat-001). Record fields come from
[M2-DAT-002](evidence-log.md#m2-dat-002) and
[M2-DAT-003](evidence-log.md#m2-dat-003). The
[file-derived rules](../specs/file-derived-mechanics.md) document commands,
not observed or measured gameplay.
See [tool compatibility](tool-compatibility.md) for the limits of outside tools.

## Proposed interchange schemas

- [Evidence record](../specs/evidence-record.schema.json) is a small,
  engine-neutral record with named scalar facts. Do not populate unknown
  facts. Keep original game notes and private artifacts outside the schema
  sources; use evidence identifiers as references.
- [Per-fact provenance](../specs/provenance.schema.json) distinguishes
  file metadata, gameplay observations, and synthetic examples. A file fact
  requires its SHA-256; a gameplay fact requires a locator (for example
  experiment, trial and frame range). Schema validation checks structure,
  not whether an observation is true or whether an identifier exists.

The [synthetic schema tests](../tests/test_evidence_schema.py) use the
already-available `jsonschema` validator; there is no new runtime dependency
or requirement to install it for basic inventory. Run the focused check with
`python -B -m unittest discover -s .\tests -p test_evidence_schema.py -v`.
