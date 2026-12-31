# Evidence log

Keep raw artifacts and generated reports private under `local/`. Use the entry
template only after performing a check.

## M1-INV-001

- **Date (UTC):** 2026-12-30.
- **Question:** What regular files are present in a separate copy of the
  supplied Steam installation? Exact build not independently verified.
- **Tool:** [Inventory CLI](../tools/inventory.py), Python 3.14.4.
- **Reproduction:** From the repository root, with the same private copy
  available, use a fresh output directory:
  ```powershell
  python -B .\tools\inventory.py --source '.\local\recon-6pnibdtt\game-copy' --output '.\local\recon-6pnibdtt\inventory-rerun'
  ```
- **Observed:** 3,050 regular files, all hashed; 831,032,357 bytes in 36
  extension groups; no skips or errors. The CSV and JSON rows agreed, and
  file counts and byte totals matched the copy plan and summary.
- **Limitations:** Paths, sizes, extensions, and SHA-256 values describe this
  copy. They do not establish file formats, parser compatibility, or behavior.
- **Private artifacts:** [CSV](../local/recon-6pnibdtt/inventory/inventory.csv),
  [JSON](../local/recon-6pnibdtt/inventory/inventory.json), and
  [summary](../local/recon-6pnibdtt/inventory/summary.json). These are not tracked.

## M1-INV-002

- **Date (UTC):** 2026-12-30.
- **Check:** Read the saved reports only. Python 3.14.4 matched every CSV row
  to its JSON row, checked unique paths and SHA-256 field shape, and recomputed
  the 3,050-file and 831,032,357-byte totals by extension. The summary matched;
  no errors or skips were reported. The report directory resolved outside
  the separate copy and remained under ignored `local/`.
- **Source unchanged:** Reused the prior copy/run evidence in
  [M1-INV-001](#m1-inv-001). This review opened no game file contents and did
  not rescan or write to the source.
- **Git:** `git ls-files --stage` listed only the handoff; `git diff --cached --name-only`
  was empty and `git check-ignore -v` confirmed the private copy and reports
  were excluded.
- **Outcome:** The [priority samples](reconnaissance.md#priority-samples-from-the-inventory)
  are observed paths and sizes with explicitly provisional interpretations.

## M1-FMT-001

- **Date (UTC):** 2026-12-30.
- **Tool:** Python 3.14.4, [bounded header probe](../tools/probe_headers.py).
  Substitute any exact source-relative sample from the
  [results](format-notes.md#bounded-signature-check) in this command:
  ```powershell
  python -B -m tools.probe_headers --source '.\local\recon-6pnibdtt\game-copy' 'Game/Battlegrounds.exe' 'Game/Sound/Terrain/ETERA-B1.wav'
  python -B -m unittest discover -s .\tests -p test_probe_headers.py -v
  $row = Get-Content '.\local\recon-6pnibdtt\inventory\inventory.json' -Raw | ConvertFrom-Json | Where-Object relative_path -eq 'Game/Battlegrounds.exe'
  (Get-FileHash '.\local\recon-6pnibdtt\game-copy\Game\Battlegrounds.exe' -Algorithm SHA256).Hash -ieq $row.sha256
  ```
- **Observed:** Three confirmed headers (two x86 PE32, one RIFF/WAVE), one
  probable SLP-like header, four unknowns. Three synthetic tests passed. Python
  `hashlib.file_digest` independently matched the eight selected files to their
  SHA-256 entries in the [private inventory](../local/recon-6pnibdtt/inventory/inventory.json).
- **Limits:** The probe uses at most 64 prefix bytes and a 26-byte PE header
  read per file. It does not interpret payloads, imports, or protection
  mechanisms. No dependencies were installed.

## M1-PCM-001

- **Date (UTC):** 2026-12-30.
- **Question:** Can the standard library read metadata for the copied
  `Game/Sound/Terrain/ETERA-B1.wav` without decoding audio?
- **Observed:** Python 3.14.4 `wave.getparams()` reported mono, 22,050 Hz,
  16 bits/sample, 80,869 frames, and no compression. Independently walking
  the RIFF chunks found PCM tag 1, 44,100 bytes/s and two-byte block alignment;
  the 161,738 declared data bytes fit the envelope and give exactly 80,869
  frames. The file's size and modification time stayed unchanged, and the
  SHA-256 matched the [inventory](../local/recon-6pnibdtt/inventory/inventory.json).
- **Reproduce on this specific sample:** The identified `fmt ` and `data`
  chunk headers are at offsets 12 and 36 respectively.
  ```powershell
  @'
  import struct, wave
  path = r"local\recon-6pnibdtt\game-copy\Game\Sound\Terrain\ETERA-B1.wav"
  with open(path, "rb", buffering=0) as source, wave.open(source, "rb") as reader:
      params = reader.getparams()
  with open(path, "rb", buffering=0) as source:
      riff, extent, form = struct.unpack("<4sI4s", source.read(12))
      fmt, fmt_size = struct.unpack("<4sI", source.read(8))
      tag, channels, hz, byte_rate, align, bits = struct.unpack("<HHIIHH", source.read(16))
      data, data_size = struct.unpack("<4sI", source.read(8))
      assert (riff, form, fmt, fmt_size, tag, data) == (b"RIFF", b"WAVE", b"fmt ", 16, 1, b"data")
      assert 44 + data_size == extent + 8 == source.seek(0, 2)
      assert align * 8 == channels * bits and byte_rate == hz * align and data_size % align == 0
      assert (channels, bits // 8, hz, data_size // align, "NONE") == params[:5]
  print(params)
  '@ | python -B -
  $row = Get-Content '.\local\recon-6pnibdtt\inventory\inventory.json' -Raw | ConvertFrom-Json | Where-Object relative_path -eq 'Game/Sound/Terrain/ETERA-B1.wav'
  (Get-FileHash '.\local\recon-6pnibdtt\game-copy\Game\Sound\Terrain\ETERA-B1.wav' -Algorithm SHA256).Hash -ieq $row.sha256
  ```
- **Limits and decision:** Metadata for one audio sample only; no decoded
  audio, payload output, data-table recovery, or third-party compatibility.
  Record the data gaps and prioritize controlled gameplay measurements
  rather than installing a game-specific parser just for this proof.

## M3-INTAKE-001

- **Date (UTC):** 2026-12-30.
- **Check:** The request contained no gameplay observations.
  `Test-Path -LiteralPath '.\local\observations' -PathType Container` was false;
  inspecting the project specifications found only the new schema files and
  their directory placeholder.
- **Result:** No supplied example traces movement, resource delivery, or
  construction. Audio metadata and inventory evidence cannot replace those
  observations. This entry is evidence of an intake check, not gameplay.
- **Disposition:** The user confirmed that no recordings or notes are
  available and chose a file-only investigation. This observation-based gate
  is not passed. See [M3-DOC-001](#m3-doc-001) for the alternate evidence.

## M3-DOC-001

- **Date (UTC):** 2026-12-30.
- **Source:** `Manual.pdf`, private Steam copy. The inventory SHA-256 is
  `5bade2e219d6e9b8c86cfec28bd27b11cbdb2881714706696ee8aae7edcf4881`.
  The base manual, expansion manual, and tech-tree PDF have no extractable text
  layer in the available PDF readers. Only the base manual was used for rules.
- **Method:** Render selected pages in memory with Windows PDF APIs and match
  English Windows OCR results. The [matcher](../tools/find_manual_evidence.ps1)
  emits page numbers and labels, not page text or images. Run from the project
  root in Windows PowerShell:
  ```powershell
  $checks = @{
      Move = '(?:to move|move (a|the|your) units?).{0,240}select.{0,190}right.click.{0,90}(?:where|the location|the spot|the ground|the destination)'
      Gather = 'select.{0,90}worker.{0,130}right.click.{0,100}(?:resource|food|carbon|ore|nova|berry|tree)'
      Forage = 'right.click.{0,110}(?:berries|berry|bush|forag)'
      Build = 'worker.{0,150}(?:click|select).{0,60}build.{0,250}(?:where|location|site|place)'
      SiteInvalid = '(?:red|block|obstruct).{0,100}(?:cannot|can.t).{0,90}build|(?:cannot|can.t).{0,90}build.{0,100}(?:red|block|obstruct)'
      Storage = '(?:resource|food|carbon|ore|nova).{0,100}(?:stockpile|command center|processing center)|(?:processing cent|command cent).{0,240}(?:bring|deliver|return|deposit|drop|carry|collect)'
  }
  .\tools\find_manual_evidence.ps1 -Pdf '.\local\recon-6pnibdtt\game-copy\Manual.pdf' -Pages 8,9,10,12,13,24,25 -Patterns $checks
  ```
- **Result:** Movement at physical PDF p. 24, gathering at pp. 8–9 and 13
  (foraging at p. 9), building command sequence at pp. 9–10 and 12, invalid
  construction site at p. 8. Storage context was located near the resource
  discussion; no reliable action-level rule for first delivery was established.
  [Derived rules and acceptance cases](../specs/file-derived-mechanics.md) are
  paraphrased, not extracted prose.
- **Limit:** OCR matches and manual descriptions corroborate player-facing
  instructions, not engine execution, undocumented edge cases, or timings.

## M2-DAT-001

- **Date (UTC):** 2026-12-30.
- **Reference:** The pinned [openage DAT reader](https://github.com/SFTtech/openage/blob/af7221561d5dcf419f1aae50df3dbaee0aa1d774/openage/convert/service/read/gamedata.py)
  and [genieutils decompressor](https://github.com/Tapsa/genieutils/blob/e7fcf4b6bd9cbdf0a6eb71442a43c9a0b4fd150c/src/file/Compressor.cpp)
  both use raw DEFLATE. The [openage layout](https://github.com/SFTtech/openage/blob/af7221561d5dcf419f1aae50df3dbaee0aa1d774/openage/convert/value_object/read/media/datfile/empiresdat.py)
  and [genieutils DAT ordering](https://github.com/Tapsa/genieutils/blob/e7fcf4b6bd9cbdf0a6eb71442a43c9a0b4fd150c/src/dat/DatFile.cpp)
  agree on offsets 8, 26, and 28 for the three counts below. The sources differ
  on interpretations of intervening fields; those fields are not reported.
- **Result:** Both copied DAT files matched their existing inventory SHA-256.
  On each, Python 3.14.4 successfully decoded the first 30 bytes in memory
  from at most 4,096 compressed bytes. No unpacked data was written.

  | Source-relative sample | Header marker | Declared civilization records | Declared terrain restrictions | Declared used terrain types |
  |---|---|---:|---:|---:|
  | `Game/Data/GENIE.DAT` | `VER 5.9` | 7 | 30 | 51 |
  | `Game/Data/genie_x1.dat` | `VER 5.9` | 9 | 33 | 53 |

- **Reproduce:** From the project root in PowerShell:
  ```powershell
  @'
  import struct, zlib
  from pathlib import Path
  root = Path(r"local\recon-6pnibdtt\game-copy\Game\Data")
  for name in ("GENIE.DAT", "genie_x1.dat"):
      with (root / name).open("rb", buffering=0) as source:
          prefix = zlib.decompressobj(wbits=-15).decompress(source.read(4096), 30)
      version, *counts = struct.unpack("<8sH16xHH", prefix)
      print(name, version.rstrip(b"\0").decode("ascii"), counts)
  '@ | python -B -
  ```
- **Limit:** These are declared counts, not validation of the full stream,
  actual record contents, selectable factions, or engine behavior. The
  two files sharing a marker does not establish interchangeability.

## M2-DAT-002

- **Date (UTC):** 2026-12-30.
- **Sources:** Copied `Game/Data/GENIE.DAT` and `Game/Data/genie_x1.dat`.
  Their SHA-256 values matched the [private inventory](../local/recon-6pnibdtt/inventory/inventory.json)
  independently. The [openage SWGB name lookup](https://github.com/SFTtech/openage/blob/af7221561d5dcf419f1aae50df3dbaee0aa1d774/openage/convert/value_object/conversion/swgb/internal_nyan_names.py)
  identifies ID 118 as Worker and ID 109 as Command Center.
- **Method:** The [probe](../tools/probe_dat_records.py) checks the source
  hash and complete raw-DEFLATE stream in memory, then verifies each target
  using record type, primary ID, the name block, and both trailing IDs.
  Layout evidence comes from the
  [openage unit reader](https://github.com/SFTtech/openage/blob/af7221561d5dcf419f1aae50df3dbaee0aa1d774/openage/convert/value_object/read/media/datfile/unit.py)
  and the pinned genieutils
  [Unit](https://github.com/Tapsa/genieutils/blob/e7fcf4b6bd9cbdf0a6eb71442a43c9a0b4fd150c/src/dat/Unit.cpp),
  [movement](https://github.com/Tapsa/genieutils/blob/e7fcf4b6bd9cbdf0a6eb71442a43c9a0b4fd150c/src/dat/unit/DeadFish.cpp),
  [action](https://github.com/Tapsa/genieutils/blob/e7fcf4b6bd9cbdf0a6eb71442a43c9a0b4fd150c/src/dat/unit/Bird.cpp),
  [combat](https://github.com/Tapsa/genieutils/blob/e7fcf4b6bd9cbdf0a6eb71442a43c9a0b4fd150c/src/dat/unit/Type50.cpp),
  [cost](https://github.com/Tapsa/genieutils/blob/e7fcf4b6bd9cbdf0a6eb71442a43c9a0b4fd150c/src/dat/unit/Creatable.cpp)
  and [queue time](https://github.com/Tapsa/genieutils/blob/e7fcf4b6bd9cbdf0a6eb71442a43c9a0b4fd150c/src/dat/unit/TrainLocation.cpp)
  definitions. For resource labels, the
  [openage SWGB converter](https://github.com/SFTtech/openage/blob/af7221561d5dcf419f1aae50df3dbaee0aa1d774/openage/convert/processor/conversion/swgbcc/ability_subprocessor.py)
  maps resource IDs 0/1/2 to Food/Carbon/Ore.
- **Observed:** Seven corroborated copies of each target in the base DAT and
  nine of each in the expansion-named DAT all agreed on the selected fields.
  First decoded record offsets were 1,338,704 / 1,335,215 (base Worker /
  Command Center) and 1,859,807 / 1,856,310 (expansion-named Worker / Command
  Center). The capacity field is at record offset 75, group boundaries
  account for variable-length lists. A separate fixed-offset read matched
  the probe at Worker / Command Center cost offsets 334 / 344 in the base
  file and 338 / 344 in the expansion-named file. Reusing the base Worker
  offset in the expansion-named file failed the cross-check.

  | Record | Verified fields in both samples |
  |---|---|
  | Worker (118) | Speed field approximately 0.8 (DAT units); resource capacity 10; creation cost includes 50 Food; creation time field 25. |
  | Command Center (109) | Enabled creation costs: 275 Carbon and 100 Ore. Creation time field: 100. |

- **Reproduce:** The probe reports the full expected hash, all matching
  decoded offsets, the selected raw cost slots and time/speed fields to stdout.
  It does not write output files or emit other unit records.
  ```powershell
  $run = '.\local\recon-6pnibdtt'
  $inventory = Get-Content -LiteralPath "$run\inventory\inventory.json" -Raw | ConvertFrom-Json
  foreach ($name in 'GENIE.DAT', 'genie_x1.dat') {
      $row = $inventory | Where-Object relative_path -eq "Game/Data/$name"
      python -B -m tools.probe_dat_records --source "$run\game-copy\Game\Data\$name" --sha256 $row.sha256
      if ($LASTEXITCODE -ne 0) { throw "Probe failed for $name" }
  }
  python -B -m unittest discover -s .\tests -p test_probe_dat_records.py -v
  ```
- **Limits:** These are static settings for two IDs, not observed movement,
  actual carrying limits after upgrades or task changes, construction time at a
  particular game speed, debit timing, or runtime parity. The probe does not
  validate the full DAT record graph or map the repeated records to specific
  civilizations. The `creation_time` field is documented in seconds by
  openage; the values do not demonstrate elapsed wall-clock seconds.

## M2-DAT-003

- **Date (UTC):** 2026-12-30.
- **Source:** Copied base-game `Game/Data/GENIE.DAT`, SHA-256 verified against
  the [private inventory](../local/recon-6pnibdtt/inventory/inventory.json).
  The probe uses Python 3.14.4. The expansion DAT has different header
  counts and is rejected before the base-specific offsets are read.
- **Structure:** The [genieutils unit header](https://github.com/Tapsa/genieutils/blob/e7fcf4b6bd9cbdf0a6eb71442a43c9a0b4fd150c/src/dat/UnitHeader.cpp)
  and [task definitions](https://github.com/Tapsa/genieutils/blob/e7fcf4b6bd9cbdf0a6eb71442a43c9a0b4fd150c/src/dat/UnitCommand.cpp)
  agree with the [openage unit reader](https://github.com/SFTtech/openage/blob/af7221561d5dcf419f1aae50df3dbaee0aa1d774/openage/convert/value_object/read/media/datfile/unit.py).
  Walking 1,459 indexed unit headers from decoded offset 1,121,946 ended
  exactly at the civilization list at 1,288,240. The
  [genieutils action definition](https://github.com/Tapsa/genieutils/blob/e7fcf4b6bd9cbdf0a6eb71442a43c9a0b4fd150c/src/dat/unit/Bird.cpp)
  identifies two serialized drop-site slots and a task-group byte.
- **Observed:** Worker ID 118 and forage variant ID 120 share task group 1.
  All seven corroborated copies of each record agree. Both have a
  resource-capacity field of 10; the base Worker record has unset drop-site slots
  (`-1`, `-1`), whereas the forage variant has slots `109` (Command Center)
  and `68` (Food Processing Center). The
  [openage SWGB name lookup](https://github.com/SFTtech/openage/blob/af7221561d5dcf419f1aae50df3dbaee0aa1d774/openage/convert/value_object/conversion/swgb/internal_nyan_names.py)
  identifies the two buildings and Berry Bush ID 59. Its locally read unit
  class is 27.
- **Task link:** Unit-header index 120, task ID 0, decoded offset 1,137,059,
  has action 5 (`GATHER`), target class 27 with no exact-unit restriction,
  resource in 16 (berries), resource out 0 (Food), and multiplier resource
  ID 190 (food gathering productivity in the
  [openage lookup](https://github.com/SFTtech/openage/blob/af7221561d5dcf419f1aae50df3dbaee0aa1d774/openage/convert/value_object/read/media/datfile/lookup_dicts.py)).
  ID 190 is a resource reference, not a rate or literal multiplier value.
- **Reproduce:**
  ```powershell
  $run = '.\local\recon-6pnibdtt'
  $row = Get-Content -LiteralPath "$run\inventory\inventory.json" -Raw | ConvertFrom-Json | Where-Object relative_path -eq 'Game/Data/GENIE.DAT'
  python -B -m tools.probe_dat_records --source "$run\game-copy\Game\Data\GENIE.DAT" --sha256 $row.sha256 --forage
  python -B -m unittest discover -s .\tests -p test_probe_dat_records.py -v
  ```
- **Limits:** Capacity and drop-site IDs belong to the unit variant, not
  the task itself. The data does not establish when the engine starts a
  delivery, which eligible building it prefers, effective limits after
  modifiers, or when the stockpile is credited.

## M8-OBS-001

- **Evidence ID and date (UTC):** M8-OBS-001, 2026-12-31. Trials ran on
  the evening of 2026-12-30, local time.
- **Question:** What visible movement, gather/delivery and construction
  behavior does the legacy game show under one controlled setup (E01–E03)?
- **Source context:** The user's legitimate Steam installation, played by the
  user. Random Map, Shoreline, Small, Rebel Alliance, Normal speed, one Easy
  AI opponent, standard resources, population 75. Edition/build was not
  visible. No files were read or modified, and no tools ran against the
  game.
- **Path and SHA-256:** Not applicable; these are runtime observations.
- **Tool:** The user's manual stopwatch, read cumulatively from the order
  click. The exception is E02 continuous-cycle timing, which started at a
  stockpile increase. There is no recording.
- **Reproduction:** Follow [experiments E01–E03](experiments.md#five-experiments-in-priority-order)
  using the setup above and the method notes in the spec.
- **Observed result:** All values are user-reported.
  - **E01:** Arrival at a fixed tree about 10 tiles away took 6.00, 6.01 and
    6.0 s. Two earlier trials were excluded because the target point was
    suspected to differ.
  - **E02:** Every delivery added +10 carbon. Continuous deliveries were
    22.78, 20.61 and 20.56 s apart. The return leg in clean trials took 4.30
    and 4.00 s. Four trials were excluded for a partial load, a different
    start, or an uncounted delivery.
  - **E03:** For a Prefab Shelter, 25 carbon was deducted at placement in 3
    of 3 trials. Walk time was 2.30–2.46 s, and construction took 13.34,
    13.46 and 13.74 s.
- **Interpretation and confidence:**
  - **High:** the +10 delivery and the timing of the 25-carbon deduction.
    These are discrete HUD changes.
  - **Medium:** E01 arrival and E03 build durations. Values were consistent
    but timed manually, ±0.5 s.
  - **Low:** chop-phase and return-leg splits, because the end of chopping
    was hard to see.
  - The +10 delivery is consistent with the capacity of 10 in
    [M2-DAT-003](#m2-dat-003), but that was the forage variant, not carbon.
- **Limitations:** The results cover one setup, a single observer, manual
  timing and estimated distances. The game-speed multiplier is unknown, and
  E01 order-to-start was not timed. The tight E01 range is below the
  stopwatch's real precision. Further limits and the excluded trials are in
  the [observed-mechanics spec](../specs/observed-mechanics.md).
- **Private artifact and next check:** User-reported values are transcribed
  in ignored `local/observations/gate8-trials.md`. The DAT cross-check is
  done in [M8-DAT-004](#m8-dat-004). A recording would tighten timing.

## M8-DAT-004

- **Evidence ID and date (UTC):** M8-DAT-004, 2026-12-31.
- **Question:** Do the DAT records for the Prefab Shelter and the carbon
  gatherer agree with [M8-OBS-001](#m8-obs-001)?
- **Source context:** The base `Game/Data/GENIE.DAT` and the expansion-named
  `Game/Data/genie_x1.dat` from the separate copy. Both SHA-256 hashes matched
  the private inventory, and both files had the same size and write time
  after the probe.
- **ID source:** The [openage SWGB name lookup](https://github.com/SFTtech/openage/blob/af7221561d5dcf419f1aae50df3dbaee0aa1d774/openage/convert/value_object/conversion/swgb/internal_nyan_names.py)
  maps 70 to Prefab Shelter, 123 and 218 to Extract Carbon, and 562 to
  Carbon Processing Center. Resource IDs follow [M2-DAT-002](#m2-dat-002):
  1 is Carbon.
- **Tool:** `tools/probe_dat_records.py --observed`, Python 3.14.4. A
  synthetic test covers this mode.
- **Reproduce:**
  ```powershell
  $run = '.\local\recon-6pnibdtt'
  $row = Get-Content -LiteralPath "$run\inventory\inventory.json" -Raw | ConvertFrom-Json | Where-Object relative_path -eq 'Game/Data/GENIE.DAT'
  python -B -m tools.probe_dat_records --source "$run\game-copy\Game\Data\GENIE.DAT" --sha256 $row.sha256 --observed
  ```
  Repeat with `Game/Data/genie_x1.dat`.
- **Observed result:** The records were corroborated in 7 copies in the base
  DAT and 9 in the expansion DAT, and the two DATs agree.
  - **Prefab Shelter (70):** enabled cost of 25 of resource 1 (Carbon);
    creation-time field 20.
  - **Carbon variants 123 and 218:** resource capacity 10; drop-site slots
    109 (Command Center) and 562 (Carbon Processing Center); task groups 1
    and 2.
  - A direct scan found no gather tasks stored on 123 or 218 themselves.
- **Interpretation and confidence:**
  - **High:** the shelter cost matches the observed 25-carbon deduction.
  - **High:** the carbon capacity matches the observed +10 per delivery.
  - **Hypothesis, since tested:** the creation-time field is 1.40–1.56 times
    the observed construction band of 12.8–14.3 s. [M8-OBS-002](#m8-obs-002)
    later measured about 20 s at Slow, which supports this for this building.
- **Limitations:** The probe reads configured fields. It does not show
  modifiers, the units of the time field, the game-speed multiplier, or where
  the carbon gather task is defined.
- **Next check:** The speed test is done in [M8-OBS-002](#m8-obs-002).

## M8-OBS-002

- **Evidence ID and date (UTC):** M8-OBS-002, 2026-12-31. The trial ran on
  the evening of 2026-12-30, local time.
- **Question:** Does Prefab Shelter construction time scale with game speed,
  and does Slow match the creation-time field of 20 in
  [M8-DAT-004](#m8-dat-004)?
- **Source context:** A new match with the same settings as
  [M8-OBS-001](#m8-obs-001), except that game speed was **Slow**. It ran on
  the user's legitimate installation and was played by the user. Starting
  carbon was 200.
- **Tool:** The user's manual stopwatch, read cumulatively from the
  placement click. There is no recording.
- **Observed result:**
  - The three builds took **20.00, 20.11 and 20.15 s** from the start of
    building to completion.
  - Each placement deducted 25 carbon immediately: 200 → 175 → 150 → 125.
  - The walk to the site took 4.45, 4.51 and 4.85 s. The distance was not
    estimated.
- **Interpretation and confidence:**
  - **Medium:** at Slow, construction matches the creation-time field in
    seconds.
  - **Medium:** Normal is 1.49 times as fast as Slow for this building, or
    1.37–1.61 with timing uncertainty.
- **Limitations:**
  - The trials covered one building type and a single observer, timed by
    hand.
  - Normal and Slow were measured in separate matches.
  - Slow has not been tested for movement, gathering or training.
- **Private artifact:** User-reported values are in ignored
  `local/observations/gate8-trials.md`.

## M30-DRS-001

- **Evidence ID and date (UTC):** M30-DRS-001, 2026-12-31.
- **Question:** Do the ten DRS archives in the separate copy follow the public
  DRS container layout, and are their entries stored in plain, unencrypted form?
- **Source context:** The ten `Game/Data/*.drs` archives in
  `local\recon-6pnibdtt\game-copy`. All ten SHA-256 values matched the
  [private inventory](../local/recon-6pnibdtt/inventory/inventory.csv). The Steam
  install was not touched, and no executable was read or run.
- **Format reference:** openage `doc/media/drs-files.md`. That document says SWGB
  "appears" to use a 60-byte copyright field. It is a reference, not proof.
- **Tool:** [probe_drs.py](../tools/probe_drs.py), Python 3.14.4, standard library
  only. It accepts a layout only if:
  - the version is numeric;
  - every table is in bounds and has a printable extension;
  - the first-file offset follows the info tables;
  - every entry is in bounds and no two entries overlap.

  It then classifies the first 512 bytes of each entry and snapshots the source
  before and after the run.
- **Reproduction:**

  ```powershell
  $run = '.\local\recon-6pnibdtt'
  $names = 'GAMEDATA.DRS','gamedata_x1.drs','GRAPHICS.DRS','graphics_x1.drs','INTERFAC.DRS','interfac_x1.drs','SOUNDS.DRS','sounds_x1.drs','TERRAIN.DRS','terrain_x1.drs' | ForEach-Object { "Game/Data/$_" }
  python -B -m tools.probe_drs --source "$run\game-copy" --output .\local\gate30-drs @names
  python -B -m unittest discover -s .\tests -p test_probe_drs.py -v
  ```

- **Observed result:**
  - All ten archives parsed with a 60-byte copyright field, version `1.00` and
    file type `swbg`. The 40-byte layout was rejected in all ten, because its
    version field was not numeric.
  - In every archive, the entries and headers account for every byte (0
    unaccounted bytes). There were no duplicate IDs and no unrecognized entries.
  - Every `slp` entry begins with an SLP version marker, and every `wav` entry
    is RIFF/WAVE. That is 4,873 SLP and 3,685 WAV entries.
  - The `bina` tables hold 342 entries:
    - 300 that are more than 97% printable text;
    - 34 JASC-PAL palettes;
    - 8 BMP images (`BM`), all in INTERFAC.DRS.

    | Archive | Tables (entries) |
    |---|---|
    | GAMEDATA.DRS / gamedata_x1.drs | bina 97 / 105 (all text) |
    | GRAPHICS.DRS / graphics_x1.drs | slp 3,243 / 1,357 |
    | INTERFAC.DRS | bina 125, slp 191, wav 50 |
    | interfac_x1.drs | bina 15, slp 42, wav 2 |
    | SOUNDS.DRS / sounds_x1.drs | wav 2,372 / 1,261 |
    | TERRAIN.DRS / terrain_x1.drs | slp 38 / 2 |

- **Interpretation and confidence:**
  - **High:** the container layout is the openage DRS layout with a 60-byte
    copyright field.
  - **High:** the archives are not encrypted or compressed at the container
    level. No protection was found.
  - **Medium:** the `slp` entries are SLP sprites and the JASC files are usable
    palettes. Only signatures were checked; no frame was decoded (Gate 31).
- **Limitations:**
  - The text in `bina` entries was not interpreted.
  - The meaning of the IDs (which unit or sound each one is) is not mapped.
  - The x1 archives were indexed, but how they override the base archives is not
    verified.
- **Private artifact:** Per-archive indexes and `summary.json` are in ignored
  `local/gate30-drs/`.

## M31-SLP-001

- **Evidence ID and date (UTC):** M31-SLP-001, 2026-12-31.
- **Question:** Do the SLP entries and the JASC palette 50500 decode under the
  public openage SLP 2.0N description into images that look like the game?
- **Source context:** The six DRS archives that contain SLP entries, in the
  separate copy (GRAPHICS, INTERFAC, TERRAIN and their `_x1` archives). The
  archives are the same ones verified in [M30-DRS-001](#m30-drs-001).
- **Format reference:** openage `doc/media/slp-files.md`. It lists SWGB as using
  SLP `2.0N` and palette 50500 in `interfac.drs` for in-game art. These are
  references, not proof.
- **Tool:** [decode_slp.py](../tools/decode_slp.py), Python 3.14.4, standard
  library only. It is strict about structure:
  - every visible row must produce exactly `width - left - right` pixels and end
    with `0x0F`;
  - reads past the entry, unknown commands, and extended commands `0x8E`–`0xFE`
    are errors.

  Player colour uses `16 × player + shade` (player 1 = blue). Shadows render as
  semi-transparent black, and outline pixels render as transparent.
- **Reproduction:**

  ```powershell
  $a = '--source', '.\local\recon-6pnibdtt\game-copy'
  python -B -m tools.decode_slp @a --output .\local\gate31-slp\all sweep Game/Data/GRAPHICS.DRS Game/Data/graphics_x1.drs Game/Data/INTERFAC.DRS Game/Data/interfac_x1.drs Game/Data/TERRAIN.DRS Game/Data/terrain_x1.drs
  python -B -m tools.decode_slp @a --output .\local\gate31-slp\render render --archive Game/Data/GRAPHICS.DRS --id 6
  python -B -m tools.decode_slp @a --output .\local\gate31-slp\render render --archive Game/Data/GRAPHICS.DRS --id 1112
  python -B -m tools.decode_slp @a --output .\local\gate31-slp\render render --archive Game/Data/TERRAIN.DRS --id 15000 --frames 0,1,2,3,4,5,6,7,8,9
  python -B -m unittest discover -s .\tests -p test_decode_slp.py -v
  ```

- **Observed result:**
  - All 4,873 SLP entries have version `2.0N`. Across them, all 112,416 frames
    decoded with **zero structural failures** (exit 0, about 33 s):

    | Archive | Entries | Frames |
    |---|---|---|
    | GRAPHICS.DRS | 3,243 | 68,936 |
    | graphics_x1.drs | 1,357 | 31,107 |
    | INTERFAC.DRS | 191 | 4,166 |
    | interfac_x1.drs | 42 | 4,645 |
    | TERRAIN.DRS | 38 | 3,362 |
    | terrain_x1.drs | 2 | 200 |

  - No unknown or unsupported command was seen, and no lesser draw or skip had a
    zero count. The decoder treats a player-colour shade above 15 as an error, for
    both player draw and player fill. The largest shade seen was 7, which matches
    openage's 0–7 range for SWGB.
  - Terrain entries use only lesser and greater draws. Unit and building
    graphics also use player colour, fill, shadow, and both outline types
    (`0x4E`–`0x7E`).
  - Palette 50500 parsed as JASC-PAL `0100` with 256 entries; the decoder requires
    exactly 256.
  - The assistant viewed three renders, which looked coherent:
    - GRAPHICS 6 is one frame of a large structure with blue player trim.
    - GRAPHICS 1112 is a droid-like unit: 50 frames read as 5 facings × 10
      animation frames.
    - TERRAIN 15000 frames are grass diamond tiles.
- **Interpretation and confidence:**
  - **High:** the SLP 2.0N structure and command set are read correctly for
    every frame. Any misreading of counts or commands would break the exact
    row-width check across 112,416 frames.
  - **High:** palette 50500 and the player-colour mapping give the game's real
    colours for the sampled sprites. On 2026-12-31 the user compared the three
    sample sheets with the game and reported that colours, shapes and animation
    looked right. They did not identify the building or the unit.
- **Limitations:**
  - It is not known which game object each ID belongs to. The facing and
    animation layout of 1112 is inferred visually.
  - Shadow, outline and shield-outline rendering are approximations of the
    game's behaviour.
  - The other 29 palettes were not tried.
- **Private artifact:** `local/gate31-slp/all/sweep.json` holds the per-entry
  catalog. The PNG renders are in `local/gate31-slp/render/`.

## M32-SEAM-001

- **Evidence ID and date (UTC):** M32-SEAM-001, 2026-12-31.
- **Question:** Which SLPs draw a worker, how are their facings stored, and can
  the prototype show them through a content seam with a placeholder fallback?
- **Source context:** The decompressed `GENIE.DAT` and `GRAPHICS.DRS` in the
  separate copy. The decoder is the one verified in [M31-SLP-001](#m31-slp-001).
- **Tool:** [import_content.py](../tools/import_content.py) (Python 3.14.4,
  standard library), [asset_source.gd](../game/art/asset_source.gd) and
  [piece.gd](../game/art/piece.gd) (Godot 4.8). The DAT search was a one-off
  script using `decode_dat` from
  [probe_dat_records.py](../tools/probe_dat_records.py).
- **Reproduction:**

  ```powershell
  python -B -m tools.import_content --source .\local\recon-6pnibdtt\game-copy --output .\game\content
  python -B -m unittest discover -s .\tests -p test_import_content.py -v
  & $godot --headless --path .\game --script res://content_test.gd
  ```

- **Observed result:**
  - In the decompressed DAT, a graphic name such as `UNIT-WORKERA1-W-C1` is
    followed 25 bytes later by a file name such as `OMDBAAW-C1`. A little-endian
    int32 25 bytes after that is a valid `GRAPHICS.DRS` SLP ID. Examples:
    - `UNIT-WORKERA1-C1` (`OMDBAAF`) → 2371: 40 frames.
    - `UNIT-WORKERA1-W-C1` (`OMDBAAW`) → 2383: 40 frames.
    - `UNIT-WORKERA1-A-C1` (`OMDBAAA`) → 2359: 60 frames.
    - `UNIT-WORKERA1-D-C1` (`OMDBAAD`) → 2365: 50 frames.

    The same pattern holds for `UNIT-WORKERA2`…`A11` (for example A11 → 2533–2563).
  - The assistant viewed 2371, 2383 and 2359. All three show the same
    bipedal droid with blue player trim. 2383 reads as a walk cycle and 2371 as
    standing.
  - In 2383, the frame at the start of each eighth (0, 8, 16, 24, 32) faces, in
    order: the viewer, down-left, left (feet point left), up-left, and away
    from the viewer.
  - The importer wrote 6 sheets (3 poses × players 1 and 2) and a manifest into
    the ignored `game/content/`. `git check-ignore` matched `/game/content/`.
  - The game loaded them. In a rendered local run (Compatibility renderer), the
    three player workers drew as the original droid sprites standing on their
    tiles. After a gather order, they walked toward the resource with changing
    facings. The HQ kept its placeholder model.
  - With no content, `content_test.gd` confirmed the placeholder models stay in
    use. All 11 headless suites passed with real content present.
- **Interpretation and confidence:**
  - **High:** the seam loads original sprites when content is present and keeps
    the placeholders when it is absent or malformed (synthetic tests).
  - **Medium:** the graphic-record offsets (file name at +25, SLP ID at +50). They
    gave valid, coherent SLPs for every A1–A11 record checked, but the record
    layout has not been parsed.
  - **Medium:** 2371, 2383 and 2359 are one worker's stand, walk and action
    graphics. The suffix meanings (none = stand, W = walk, A = action, D = die)
    are inferred from the frames. Which faction uses A1, and which unit is
    the in-game Worker, is Gate 33.
  - **User check (2026-12-31):** in play, the user reported that the workers look
    and animate right, face the way they walk, and are about the right size.
  - **Medium:** the stored facings run south, south-west, west, north-west and
    north, with the east side mirrored. This is based on one viewed strip and
    the openage description.
- **Limitations:**
  - The pixel scale assumes one 97-pixel original tile spans one cell diagonal.
  - Sprites are drawn as camera-facing billboards under the prototype's 35.26°
    camera, not the original 2:1 view.
  - Carrying reuses the walk sheet, the action sheet stands in for gathering,
    and the HQ is still a placeholder.
  - Imported content is not included in the private pack.
- **Private artifact:** `game/content/` (imported sheets and manifest),
  `local/gate32-worker/` (candidate renders and the facing strip) and
  `local/gate32-render/` (rendered screenshots).

## M33-DAT-001

- **Evidence ID and date (UTC):** M33-DAT-001, 2026-12-31.
- **Question:** Which DAT records give the Empire and Rebel worker, buildings and
  military units, their costs, times and graphics, and does the importer pick the
  right per-faction sprites?
- **Source context:** Decompressed `Game/Data/genie_x1.dat` (SHA-256
  `9d2917c6c67e9df7af656459486f8e102406ad4a7299e7d0a85daac75c9c4b7d`) and
  `Game/Data/GENIE.DAT` (`2a2b21ab1ae860f0385d6115b29f34fa0338df92d7ebe3fab71780311754a2d9`)
  in the separate copy. Both report `VER 5.9`.
- **Tool:** [dat_catalog.py](../tools/dat_catalog.py) and
  [import_content.py](../tools/import_content.py) (Python 3.14.4, standard library).
  Field offsets were taken from the public genieutils layout and checked against
  the private files.
- **Reproduction:**

  ```powershell
  python -B -m tools.dat_catalog --source <copy> --dat genie_x1.dat --sha256 <hash> --factions EMPIRE REBEL --units 118 120 123 124 579 259 109 70 87 101 68 562 584 323 50 307 282 469 475 --output .\local\gate33-catalog\genie_x1.json
  python -B -m tools.import_content --source <copy> --output .\game\content --catalog .\local\gate33-catalog\genie_x1.json
  python -B -m unittest discover -s .\tests -p test_dat_catalog.py -v
  ```

- **Observed result:**
  - The faction count (u16 at offset 8) repeats just before the first faction
    header (`NATURE`). Every faction header has the same resource count and unit
    count. EMPIRE has icon set 1 and REBEL has icon set 3.
  - The graphic table is a count followed by pointers. In `genie_x1.dat` there are
    10,611 pointers (10,566 present). In `GENIE.DAT` there are 7,315, all present.
    In the base DAT a false count (5,499 at offset 140871) lies inside the real
    pointer array and walks the same records. The locator merges candidates that
    share a first record and keeps the longest walk.
  - Train locations: Worker 118 → 109 (Command Center), Trooper 307/282 → 87
    (Troop Center), Strike Mech 469/475 → 101 (Mech Factory), buildings → 118.
  - Empire and Rebel have identical costs, times, hit points and speeds for all
    19 records (values in [faction-mapping.md](../specs/faction-mapping.md)).
  - Worker 118 has build and garrison-style tasks but no gather task. The job
    units 120 (Forager), 123 (Carbon), 124 (Ore), 579 (Nova) and 259 (Farmer)
    carry the gather tasks and graphics.
  - Task graphics have SLP −1 and siblings named `<name>-C1` … `-C8`. For example,
    the Forager's proceeding graphic resolves to `A5-J-C1` (SLP 2473) for the Empire
    and `A5-J-C3` (2475) for the Rebels.
  - Base vs expansion: the 19 records match in cost, time, hit points, speed and
    graphics. All 24 resolved task graphics give the same name and SLP. Differences:
    graphic IDs are renumbered, worker attacks gain a class-14 entry, Trooper
    attack class 3 rises from 5 to 7, and the Rebel Forager's third cost slot
    `(4, 1)` has flag 4096 in `GENIE.DAT` but 0 in `genie_x1.dat`.
  - Importer: worker idle, move, gather (Forager) and carry sheets for each side.
    The assistant viewed them: the Empire worker is a blue humanoid droid and the
    Rebel worker a red astromech-style droid. Re-importing gave byte-identical files.
  - With the converted values in [rules.cfg](../game/rules.cfg), all 11 Godot
    suites pass. The unopposed AI delivers Carbon at tick 143, completes its
    Troop Center at 504, has three Troopers at 1185, attacks at 1186 and wins at 1331.
- **Interpretation and confidence:**
  - **High:** the mapped costs, times, train locations and graphic names. They
    parse consistently in two DAT versions, and the train locations form the
    expected production chain.
  - **Medium:** choosing `-C<icon set>` for faction-neutral task graphics. It gives
    the right droid for both sides, but the engine rule was not observed.
  - **Medium:** DAT times are seconds at Slow speed, so the × 10 conversion plays
    like Slow. The user's Slow Shelter builds took 20.00–20.15 s against 20 s in the
    DAT, and Normal was about 1.49× faster ([M8-OBS-002](#m8-obs-002)). Only one
    building type was timed.
  - **Unknown:** the meaning of cost flag 4096. The catalog keeps raw `cost_slots`
    and counts only slots with flag 1 as costs.
- **Limitations:**
  - Hit points, combat, speed and the gather rate are not applied yet.
  - The starting stockpile (200/200/100/0) is a design value; the DAT has 0.
  - One generic Depot stands in for four processing centres.
  - The Forager's animation is used for gathering every resource.
- **Private artifact:** `local/gate33-catalog/genie_x1.json`,
  `local/gate33-catalog/genie_base.json` and the imported sheets in `game/content/`.

## M34-TER-001

- **Evidence ID and date (UTC):** M34-TER-001, 2026-12-31.
- **Question:** Where does the DAT list terrains and their SLPs, how do a terrain
  SLP's frames tile, and do the original tiles render seamlessly on the prototype map?
- **Source context:** Decompressed `genie_x1.dat` and `GENIE.DAT` (hashes in
  [M33-DAT-001](#m33-dat-001)) and `Game/Data/TERRAIN.DRS` (SHA-256
  `adc05fdc6d6b387eb7c66e6ae47ec62ef9b450d5b34d265e8f19e12c7d3c16c7`) in the separate copy.
- **Tool:** [dat_catalog.py](../tools/dat_catalog.py) `read_terrains`,
  [import_content.py](../tools/import_content.py), the Godot
  [fabrication.gd](../game/art/fabrication.gd) terrain mesh, and the local probes
  `local/gate34-terrain/adjacency.py` and `render.gd`.
- **Reproduction:**

  ```powershell
  python -B -m tools.dat_catalog --source <copy> --dat genie_x1.dat --sha256 <hash> --factions EMPIRE REBEL --units <Gate 33 list> --output .\local\gate33-catalog\genie_x1.json
  python -B -m tools.import_content --source <copy> --output .\game\content --catalog .\local\gate33-catalog\genie_x1.json
  python -B .\local\gate34-terrain\adjacency.py <copy> 15010 15021 --overlap
  ```

- **Observed result:**
  - Terrain table: 53 consecutive 468-byte records in `genie_x1.dat` (from offset
    1474782 of the decompressed data) and 51 in `GENIE.DAT`. Each starts with two
    flag bytes (1, 0 in every record), then a 17-byte name, a 17-byte SLP name and an
    int32 SLP ID. IDs 0–50 have the same names and SLPs in both files; the expansion
    adds 51 LAVA (15040) and 52 ROCK4 (15041), whose art is in `terrain_x1.drs`.
    Thirteen entries have SLP −1 (for example 5 LEAVES and 13 TIMBERE). GRASS1 is ID 0
    (SLP 15010) and ROCK1 is ID 42 (15021).
  - Every frame of the terrain SLPs is 97 × 49 with hotspot (0, 0). Most have 100
    frames; 15003 and 15006–15008 have 36, and 15004–15005 have 9.
  - The opaque pixels of a GRASS1 frame are exactly the diamond through pixel centres
    (48, 0), (96, 24), (48, 48) and (0, 24). No pixel inside it is transparent and none
    outside it is opaque.
  - Adjacency: with a frame's neighbour placed 48 px right and 24 px down (or 48 left
    and 24 down), the two diamonds overlap on 25 opaque pixels. For every one of the
    100 frames in GRASS1 and ROCK1, the frame whose overlapping pixels match best is
    `f + 10` down-right and `f - 1` down-left, wrapping within 10 × 10 (90 direct and
    10 wrapped cases each). A weaker variant, comparing pixels just across the edge
    rather than the overlap, still favoured these offsets (ROCK1 82 and 86 of 100,
    GRASS1 49 and 64).
  - In the game, cell (x, y) uses frame `(x mod 10) × 10 + (−y mod 10)`, with UVs on
    the diamond's pixel centres and nearest filtering. The assistant viewed renders
    at the default zoom and at 4×: the grass shows no visible tile pattern or seam.
  - Nearest sampling on a diamond's edge sometimes lands on the transparent pixel just
    outside it. Without the importer's row clamp, one 4× render had 1,078 near-black
    edge pixels; with it, none (all other pixels were identical).
  - The dark lines seen in the first render are the prototype's own cell grid
    (`bootstrap.gd` `_add_grid`), not the terrain.
- **Interpretation and confidence:**
  - **High:** the terrain table layout and the GRASS1 and ROCK1 SLPs. The table
    parses consistently in two DAT versions, and the SLP IDs match the archives.
  - **High:** the 10 × 10 wrapping frame pattern for GRASS1 and ROCK1. Every frame
    agrees on the overlapping pixels.
  - **Medium:** that the other 100-frame terrains follow the same pattern. The earlier
    probe found the same offsets for DIRT1 and SAND; the 36- and 9-frame sets were not tested.
  - **Unknown:** the meaning of the second flag byte and the other 420 bytes of each
    record (blending, colours, sounds and so on in the public layouts; not verified).
- **Limitations:**
  - The camera pitch is about 35.3°, not the original 2:1 projection (about 30°), so
    a cell is about 14% taller on screen than in the original. The roadmap keeps the
    current camera.
  - No terrain blending between GRASS1 and ROCK1. ROCK1 is covered by the placeholder
    boulders, which still show the blocked area.
  - The prototype grid lines are now hidden by default; **G** toggles them (user decision, 2026-12-31).
- **Private artifact:** `local/gate34-terrain/` (probe, renders and a candidate
  sheet) and `game/content/terrain/`.

## M35-SND-001

- **Evidence ID and date (UTC):** M35-SND-001, 2026-12-31.
- **Question:** Where does the DAT list sounds and which sounds belong to each prototype
  piece? Can the original WAVs be copied unchanged and played in Godot?
- **Source context:** Decompressed `genie_x1.dat` and `GENIE.DAT` (hashes in
  [M33-DAT-001](#m33-dat-001)); `Game/Data/SOUNDS.DRS` (SHA-256
  `fe04dcdee1090268655a1dc22f97a738ad545207fe74749dd6c4d37439873d5d`) and
  `Game/Data/sounds_x1.drs` (SHA-256
  `5a49fb9951647260b1748b757f4ef92669e4e8e60a77b8b42e49f85570580bf9`) in the separate copy.
- **Tool:** [dat_catalog.py](../tools/dat_catalog.py) `read_sounds` and the per-unit sound
  fields, [import_content.py](../tools/import_content.py) `sound_refs` and `check_wav`,
  [asset_source.gd](../game/art/asset_source.gd) `sound` and
  [sound_board.gd](../game/audio/sound_board.gd), with Godot 4.8 `AudioStreamWAV.load_from_buffer`.
- **Reproduction:** the catalog and import commands in [README.md](../README.md), then
  play (F5) with sound on.
- **Observed result:**
  - Sound table: a uint16 count (1430 in `genie_x1.dat`) at decompressed offset 35816,
    then sound records with consecutive IDs from 0. Each record has a 10-byte header
    (int16 ID, an int16 not used here, an int16 item count, an int32 not used here) and
    37-byte items: a 27-byte file name, an int32 DRS resource ID, an int16 probability
    (0–100), an int16 civilisation and an int16 not used here. Exactly one offset in the
    data parses as a full chain. `GENIE.DAT` (base game) parses the same way with 973 sounds.
  - Unit records: sound IDs at +39 (created) and +150 + 5 × damage-graphic count
    (selection). The trailer has two more at +63 and +65. A graphic record has a sound
    ID at +70.
  - Values for the mapped pieces (all items civilisation −1 unless noted):
    - Worker 118: created `OBAAE-C`, selection `OBAAE-S`, +65 `OBAAE-M`, +63 `OBLAE-J`.
      Rebel items with civilisation 3: `OBAAR-*` and `OBLAR-J`.
    - Trooper 307 / 282 and Strike Mech 469 / 475: created `TRECE-C` / `TRECR-C`,
      `M1TRE-C` / `M1TRR-C`, and so on. Selection and +63 list several `SGL_*` voices.
    - The projectile unit 363 (type 60) stands on graphic 5354 `PROJ-LASSMLRED`, whose
      sound is `PLASA-M`.
    - Dying graphics carry the death sounds, some through deltas (for example
      `XEXPL_MED`). The worker's death sound lists one item per civilisation.
    - Attack, work, gather and carry graphics have sound −1, as do the trailing fields
      of the task records.
  - Selected for the 7 pieces and both sides: 80 WAV resources. 78 come from `SOUNDS.DRS`
    and 2 only from `sounds_x1.drs`. The 12 IDs in both archives are byte-identical.
  - All 3,633 WAV entries in both archives pass `check_wav`: RIFF length equal to file
    length, PCM format 1, mono, 16-bit, at 11,025, 22,050 or 44,100 Hz.
  - The 80 copies in `game/content/sound/` match the SHA-256 of their archive bytes.
    A second import is byte-identical.
  - Godot decodes every listed item. For example, Infantry order has 10 Empire and
    7 Rebel voices, and HQ death is 1.66 s.
- **Interpretation and confidence:**
  - **High:** the sound table layout and the created, selection and graphic sound
    fields. The table parses as one strict chain in two DAT versions, and every
    referenced resource exists in the archives as a valid WAV.
  - **Medium:** that the trailer +65 field is the move acknowledgement and +63 the attack
    acknowledgement. The names end in `-M` and `_A*`. For workers, +63 is a job voice
    (`OBLA?-J`), which the game plays for gather, build and repair orders.
  - **Medium:** that an item's civilisation is the faction index (Empire 1, Rebel 3).
    Only these two factions were checked.
  - **Hypothesis:** that probabilities are relative weights between items. The game picks
    one item in proportion to its probability and does not leave silences.
- **Limitations:**
  - Interface sounds (button clicks, construction complete, alerts) and the ambient and
    music tracks are not used yet.
  - Every request for one piece, event and side within 120 ms is dropped. The original's
    rules for overlap and volume are not known.
  - Sounds are not positional; they play at full volume wherever the piece is.
- **Private artifact:** `local/gate35-sound/` (parsed table) and `game/content/sound/`.

## M36-MOV-001

- **Evidence ID and date (UTC):** M36-MOV-001, 2026-12-31.
- **Question:** Does the any-angle movement rewrite keep units apart and settle every
  order, and does it fit the performance budgets?
- **Source context:** the original implementation only. No game files were read. That the
  original moves units at any angle is the user's observation from play, not evidence.
- **Tool:** [movement.gd](../game/movement.gd), [movement_test.gd](../game/movement_test.gd),
  [performance_test.gd](../game/performance_test.gd) and the other Godot suites, run headless
  with Godot 4.8.
- **Reproduction:** the Godot test commands in [README.md](../README.md).
- **Observed result:**
  - **Routes:** open-ground moves at odd angles run on one straight line. A detour around a
    wall is shortened to straight legs, shorter than 9 cells against the 10-cell
    four-direction detour. No route passes between two diagonally touching blocks.
  - **Corner crossings:** the first version claimed only the diagonal cell. Two units on
    crossing diagonals came 0.05 cells apart, and a unit squeezed between two buildings
    placed after its route was planned. The independent review found this. A diagonal step
    now needs both side cells free and holds them until the corner is crossed. The units
    now keep at least 0.5 cells apart, and the unit walks around the buildings.
  - **Head-on livelock:** the corner rule exposed a livelock. Two units circled a pillar
    head-on every 20 ticks for the whole 600-tick limit. When two units meet head-on, the
    lower id now waits and the other reroutes. If that unit has no way round, the waiting
    unit reroutes instead.
  - **40-unit benchmark (32 × 32):** all 40 units cross and stop in 137 ticks with no
    shared cell or position.
  - **Performance (three runs):** 80 units on 48 × 48 plan in 299–364 ms (budget 400 ms),
    with a 95th-percentile tick of 12–15 ms (budget 20 ms). The movement traces are
    deterministic: the same hash in every run.
  - All 11 Godot suites pass. Saves now carry simulation version 2, so saves from the
    four-direction version are rejected.
- **Interpretation and confidence:**
  - **High:** these properties hold for the tested scenarios.
  - **Medium:** that no other deadlock exists. Cycles of three or more units blocking each
    other are not tested; they would wait rather than overlap.
  - **Hypothesis:** that this feels like the original. Unit size, separation and turning
    are not measured against the original; that needs the user's play check.
- **Limitations:**
  - Units are points that own one cell, not circles with a radius.
  - The worst single tick (55–68 ms max) exceeds the 20 ms 95th-percentile budget; it is
    a rare reroute spike.
- **Private artifact:** none; the results are the test output.

## M36-EXE-001

- **Evidence ID and date (UTC):** M36-EXE-001, 2026-12-31.
- **Question:** Can the Steam executables be decompiled to find features that the data
  files and manuals do not list, and which other sources list every feature?
- **Source context:** the separate copy under `local/recon-6pnibdtt/game-copy`. The user
  authorised executable analysis on 2026-12-31 to make sure no feature is lost. Nothing was
  run, unpacked, patched or disassembled.
- **Tool:** Python standard-library scripts, kept in ignored `local/gate36-feature-audit/`:
  - a read of the PE section table, with the byte entropy of each section;
  - `LoadLibraryEx` with the data-file and image-resource flags, which maps resources
    without running code, then `LoadStringW` for every string ID;
  - the [manual matcher](../tools/find_manual_evidence.ps1) over every page, which reports
    page numbers and labels only.
- **Observed result:**
  - `Game/Battlegrounds.exe` and `Game/battlegrounds_x1.exe` each end in a 402,960-byte
    `.bind` section that holds the entry point. Their `.text` code sections have an entropy
    of 8.00 bits per byte, while `.rdata` is 5.3–5.4 and `THIS_COD` is 5.89. `player.exe` is
    UPX-packed and also has a `.bind` section. The launcher `swgbg.exe` has no `.bind`
    section.
  - `language.dll` holds 11,114 strings and `language_x1.dll` 2,037. Spot checks found
    interface labels for victory conditions, King of the Hill, Monuments, Holocrons, tribute,
    formations, triggers, Allied Victory, Full Tech Tree, Reveal Map, Lock Teams, Record
    Game, Allow Cheats and Score.
  - The manual matcher found labels for ages, air units, anti-air, Jedi, bounty hunters,
    shields, power cores, Holocrons, Monuments, trade, tribute, diplomacy, formations,
    stances, garrisoning, statistics, recorded games, the scenario and campaign editors and
    multiplayer.
  - GOG sells a DRM-free edition of the Saga (gog.com product page, read 2026-12-31).
- **Interpretation (hypothesis):** a `.bind` section holding the entry point, with an
  encrypted-looking code section, matches Steam's SteamStub DRM wrapper. Decompiling the
  game code would need that DRM removed, which the project's boundaries forbid. The
  interface strings, the DAT, the map and AI scripts and the manuals do not need any
  protection removed, and together they name the game's features.
- **Confidence:** high that the code section is not plain code (entropy 8.00). Medium that
  the wrapper is SteamStub specifically: no marker string was found.
- **Follow-up:** list the features from these sources in the original feature inventory.
  Analyse executable code only from a copy without DRM, such as the GOG edition, if the user
  supplies one.

## M36-FEAT-001

- **Evidence ID and date (UTC):** M36-FEAT-001, 2026-12-31.
- **Question:** Which original features must the roadmap cover so that none is lost?
- **Source context:** the separate copy, read-only. Outputs are in ignored
  `local/gate36-feature-audit/`.
- **Tool:** [dat_catalog.py](../tools/dat_catalog.py) functions called from a local script;
  the DRS indexes of Gate 30; the language-string read and manual matcher of
  [M36-EXE-001](#m36-exe-001).
- **Observed result:**
  - The DAT has nine faction headers: Nature and eight civilisations. Each civilisation
    block holds 949 unit records. Grouped by training-building ID, units come from 11
    buildings, and about 110 building types have costs.
  - The interface strings name 31 standard random maps, 22 Star Wars locales, six map
    sizes, seven game types, eight victory conditions and the setup options. They also name
    Holocron Nova generation, animal nurseries, stealth and detectors, power-core efficiency,
    idle-worker, alert-beacon and gather-point commands.
  - The game folder holds 8 campaign files, 66 history texts, 62 taunts, and the campaign
    and scenario sound sets.
- **Interpretation (hypothesis):** displayed building names are inferred from DAT internal
  names. Records whose names start with `L` look scenario-only. The DAT technology table is
  not read yet, so the technology count is unknown.
- **Confidence:** high for the counts above; medium for the inferred names and roles.
- **Follow-up:** the [original feature inventory](../specs/original-feature-inventory.md)
  lists every feature with its gate. An independent review added the nursery, Holocron
  Nova, stealth, power-core and command rows, and the check contract. Gate 39 adds the
  technology catalog and the coverage tests.

## M36-SLICE-001

- **Evidence ID and date (UTC):** M36-SLICE-001, 2026-12-31.
- **Question:** Which original sounds are the construction-complete, research-complete and
  under-attack alerts?
- **Source context:** the separate copy, read-only. Extracts are in ignored
  `local/gate36-alerts/`.
- **Tool:** Python standard-library scripts using [probe_drs.py](../tools/probe_drs.py),
  [dat_catalog.py](../tools/dat_catalog.py) and
  [probe_dat_records.py](../tools/probe_dat_records.py).
- **Observed result:**
  - The `genie_x1.dat` sound table has 1,430 entries. None is named as an alert. The
    generic entries are 1 `UNIT-CREATE`, 2 `BUILD.wav` (resource 5046), 3 `UNIT-SELECT`,
    4 `UNIT-MOVE`, 5 `UNIT-COMMAND`, 10 and 11 garrison and ungarrison, and 12
    `BLDG-SELECT`.
  - `Game/Data/INTERFAC.DRS` holds 50 WAVs that no DAT sound references: IDs
    50300–50318, 50320–50322, 50324, 50325, 50327–50338 and 50354–50367. They are mono,
    22,050 Hz, 0.19–2.32 s long. `interfac_x1.drs` holds two more, 53249 and 53250
    (11,025 Hz, 0.59 s). None has name metadata.
  - In the executables, the IDs do not appear as immediate values except 50307 and 50308,
    which are in `THIS_COD` or `.bind`. The `.text` code is encrypted
    ([M36-EXE-001](#m36-exe-001)), so the code that plays them was not read. No DRM was
    removed.
  - A community reference to `interfac.drs` (HeavenGames) does not name these sound IDs.
- **Interpretation (hypothesis):** the three alerts are among these 52 WAVs. Age of Empires
  II mappings would only be hypotheses for this game.
- **Confidence:** high for the counts and formats; low for any specific ID.
- **User identification (2026-12-31):** construction complete is `INTERFAC.DRS` WAV 50330
  (1.02 s; SHA-256 `a54fb6fd…1218`) and research complete is WAV 50324 (1.37 s; SHA-256
  `19f8a2ed…9120`) and under attack is WAV 50316 (1.32 s; SHA-256 `b2bcee21…f41f`), all
  chosen by ear. Medium confidence: by listening, not
  read from code.
- **Follow-up:** none; the mapping is in
  [Faction mapping](../specs/faction-mapping.md#alerts-gate-36).

## M36-BLD-001

- **Evidence ID and date (UTC):** M36-BLD-001, 2026-12-31.
- **Question:** How fast do several workers build one site?
- **Source context:** community descriptions of the Genie engine in Age of Empires II
  (Reddit r/aoe2, AoEZone). Nothing was read from this game.
- **Tool:** none; the user's question and secondary sources.
- **Observed result:** those sources state that n builders take 3t/(n+2) of the
  single-builder time t, so each extra builder helps less. The original Age of Empires
  divided by n.
- **Interpretation (hypothesis):** Galactic Battlegrounds uses the same engine and
  probably the same rule. The prototype adds n + 2 thirds of a tick per tick and
  finishes at 3t.
- **Confidence:** medium; not observed in this game.
- **Follow-up:** time two workers on a Slow Shelter in the original (DAT 20 s; expected
  about 15 s).

## M36-ART-001

- **Evidence ID and date (UTC):** M36-ART-001, 2026-12-31.
- **Question:** Which graphics draw the slice's units, buildings, sites and resources,
  and how are they put together?
- **Source context:** the private copy's `genie_x1.dat` (graphics table, the `EMPIRE`,
  `REBEL` and `NATURE` faction records) and the SLPs in `graphics_x1.drs` and
  `GRAPHICS.DRS`.
- **Tool:** [dat_catalog.py](../tools/dat_catalog.py) and
  [import_content.py](../tools/import_content.py); preview render in ignored
  `local\scratch\art_preview.png`.
- **Observed result:**
  - Unit graphics have mirroring 6, eight angles and five stored facings. Buildings,
    construction (CNST) graphics, resources and explosions have mirroring 0; their
    "angles" are stages or variants.
  - Many graphics are composites of deltas. The Rebel Strike Mech's walk (6463) is a
    one-frame body (SLP 2851) plus six-frame legs (SLP 2852). Its death (4984) is a
    crater plus a 48-frame explosion.
  - Each building names a construction graphic: CNST2 for the centres, CNST3 for the
    Troop Center, CNST4 for the HQ and Workshop. Each is one three-frame SLP. Buildings
    die as explosions of 30 to 48 frames.
  - The resource objects (OBJ-FORAGEA, OBJ-TIMBERA, OBJ-MINERAL, OBJ-BULLION) have 6,
    12, 10 and 10 frames; the frames are different looks, not animation.
  - The preview showed shadows under, lights over, and the player colour on each side.
- **Interpretation (hypotheses):** The three CNST frames are construction stages in
  frame order. A composite runs for its longest layer, and shorter layers repeat. The
  main graphic's frame duration is the playback speed. OBJ-MINERAL (pink) is Ore and
  OBJ-BULLION (green) is Nova, from their DAT names and the resource each stores.
  The attack animation plays once when the hit lands, and remains stay 5 s.
- **Confidence:** high for the record contents; medium for the stage order, the
  composite timing and the Ore/Nova assignment; low for the attack timing and how long
  remains stay.
- **Follow-up:** the user compares the slice with the original in play (Gate 36 close).

## M36-ART-002

- **Evidence ID and date (UTC):** M36-ART-002, 2026-12-31.
- **Question:** The user reported that the slice's Food and Carbon patches look like
  Age of Empires berry bushes and trees. Which resource objects does the original place,
  and is the slice's art the original's?
- **Source context:** the eight shipped campaign files in the private copy's
  `Game\Campaign` (`1CAM1.cp1`, `1CAM2.cp1`, `XCAM1`–`XCAM5.CPX`, `XCAM8.CPX`; 56
  embedded scenarios), `genie_x1.dat`, `GRAPHICS.DRS` and `graphics_x1.drs`, read-only.
  `Game\Random` holds no random-map scripts and `Game\Scenario` holds no scenarios.
- **Tool:** a scratch Python scan. Each campaign has a count at byte 260 and 520-byte
  entries (size, offset, name). Each scenario's body after its header is raw DEFLATE. The
  scan counts records shaped like a placed object (x, y, z floats within the map, an
  instance ID, the object ID, state 0–2, rotation 0–12, frame 0–30, garrison −1) whose
  object ID is a candidate resource. Renders are in ignored `local\gate36-resources\`.
- **Observed result:**
  - Placements over all 56 scenarios: TIMBERC 79,950; TIMBERG 79,599; TIMBERA 65,158;
    TIMBERB 15,661; TIMBERD 13,521; CARBONA2 (217) 12,316; TIMBERF 4,742; TIMBERE 1,592;
    CARBONB 1,431; MINERAL 1,326; BULLION 1,259; VEGETABLE (59) 413; CARBONC 373;
    CARBONA (1117) 311; FOODCRT (615) 170; VEGETABLEB 65; VEGETABLEC 28.
  - Most scenarios use one forest family each. The carbon crystal rock CARBONA2 replaces
    forests in many Clone Campaigns and Episode 1 scenarios; the fruit-tub object FOODCRT
    appears with it.
  - The slice's previous art (SLP 2244, orange-fruit bushes; SLP 2297, broadleaf trees)
    is the original's, unmodified: neither SLP is overridden in `graphics_x1.drs`.
  - FOODCRT is class 27, the same as the forage bush, and stores Food; CARBONA2 is class
    31, the same as the trees, and stores Carbon. FOODCRT's graphic (8956, SLP 4334) is in
    `graphics_x1.drs`; CARBONA2 draws SLP 2233.
- **Interpretation (hypotheses):** The bushes and trees are faithful but resemble Age of
  Empires. The decision is to show the original's distinctively Star Wars sources: fruit
  tubs (FOODCRT) for Food and crystal rocks (CARBONA2) for Carbon. Real forests are
  per-terrain tree families and belong to the map work. The scan's record shape is
  inferred, but the counts are consistent with the scenarios' themes.
- **Confidence:** high for the archive contents and the class and resource fields;
  medium for the counts.
- **Follow-up:** the user confirmed the fruit tubs and crystal rocks on 2026-12-31.
  Gate 48 (terrain and every map) places forests by terrain and the other food sources
  (forage bushes and animals).

## M36-DRAW-001

- **Evidence ID and date (UTC):** M36-DRAW-001, 2026-12-31.
- **Question:** The user reported that a unit walking in front of a building or resource
  disappears behind it. Why, and what order should sprites draw in?
- **Source context:** the user's play report; the slice's own renderer (Godot 4.8,
  Compatibility). No original files were read.
- **Tool:** [draw_order_test.gd](../game/draw_order_test.gd), run with a window. It renders
  a synthetic tall red building whose art reaches 70 px below its anchor, a green unit
  just in front of it and one just behind, and reads the pixels above each unit's feet.
- **Observed result:** before the fix the unit in front was hidden ("A unit in front of
  the building was drawn behind it."); the unit behind was hidden, as expected. With
  `sorting_use_aabb_center = false` on each piece sprite both checks pass, three runs out
  of three.
- **Interpretation (hypotheses):** Sprites are camera-facing, alpha-blended quads that do
  not write depth, so draw order alone decides overlaps. Godot sorts them by a point on
  their bounding box (for an orthographic camera, a support point, per a reviewer reading
  the 4.8 source), and a tall sprite's box reaches up toward the camera, so it was drawn
  after units in front of its base. Sorting by the node origin, where the art's anchor
  (the feet or footprint centre) sits, gives a painter's order by ground position. That
  the original draws in this order is inferred from the user's report, not measured.
- **Confidence:** high for the cause and the fix in the synthetic scene; medium for real
  scenes until the user plays.
- **Follow-up:** sprites whose anchors are at exactly the same depth still have no
  guaranteed order, and elevated terrain is untested; revisit if the user sees either.

## M37-UI-001

- **Evidence ID and date (UTC):** M37-UI-001, 2026-12-31.
- **Question:** What does the original in-match interface contain, and where is its
  art and layout stored?
- **Source context:** the private copy's `INTERFAC.DRS` (125 bina, 191 SLP, 50 WAV
  entries) and `interfac_x1.drs` (15 bina, 42 SLP, 2 WAV), read-only.
- **Tool:** [decode_slp.py](../tools/decode_slp.py) helpers from the scratch script
  `local\scratch\g37_survey.py`. Contact sheets (palette 50500, first 40 frames) and
  an index are in ignored `local\gate37-interface\` (`index.html`, `index.json`); the
  bina entries are copied out unchanged under `bina\`.
- **Observed result:**
  - All 233 SLPs decode. The 140 bina entries sniff as 98 text, 34 JASC palettes and
    8 BMPs.
  - Most text entries are screen definitions. Each names background SLPs, a palette
    (`pal1 50501`), a cursor file (`mcursors 51000`), bevel, text and focus colours.
  - Text entry 50006 (and 53290 in `interfac_x1.drs`) is a table titled "Resolution
    Specific Rects". It gives x, y, width and height at 800×600, 1024×768 and
    1280×1024 for: the toolbox (top bar, 30 px), the main viewport, the inventory
    (resource) panel, the map view (minimap), the age panel, the object panel, the
    action buttons (41 × 41 px), the objectives, tech tree, chat, diplomacy and menu
    buttons, the flare, idle-worker, score, popup-help and advanced buttons, the
    normal, combat and resource map buttons, and a minimap terrain toggle. Another
    section sets the chat, instructions, pause, time, countdown, rollover-help and
    message panels.
  - SLPs 51101–51106 (800 × 170), 51121–51126 (1024 × 200) and 51141–51146
    (1280 × 250) are bottom panels. `interfac_x1.drs` adds 51107–51108, 51127–51128
    (1024 × 331, with an empty top area) and 51147–51148. Each panel shows a 4 × 4
    command grid on the left, four round map/mode buttons and an age slot, the object
    panel, a five-icon resource bar, a diamond minimap and a column of buttons on the
    right. The variants differ in colour and trim (for example red and blue, or gold).
  - 36 × 36 icon sets, one SLP per variant: 50690–50695 (149 frames; technologies),
    50705–50710 (83; buildings), 50734–50739 (180; units), and in `interfac_x1.drs`
    53241–53248 (114), 53251–53258 (281) and 53261–53268 (157). Some frames read
    "CUT" or "NOT USED".
  - SLP 50721 (69 frames) holds command icons (stop, delete, garrison, formations and
    others). SLP 51000 holds 19 cursors.
- **Interpretation (hypotheses):** The six base and two expansion panel and icon variants
  are one per civilisation (6 + 2 = 8). Which variant belongs to which civilisation is
  unknown. The x1 icon sets supersede the base ones for all eight. The rects table drives
  the layout, scaled from the nearest listed resolution. The four round buttons on the
  panel are the map modes or diplomacy stances.
- **Confidence:** high for the archive contents and the table text; medium for the panel
  and icon roles; low for the civilisation mapping and for how the original scales above
  1280 × 1024.
- **Follow-up:** the user's screenshots or description of the running game's in-match
  layout (Empire player) confirm the panel, its variant, and the minimap modes before
  building starts. The DAT icon fields map units and buildings to icon frames.

## M37-UI-002

- **Evidence ID and date (UTC):** M37-UI-002, 2026-12-31.
- **Question:** Which panel variant does the Empire use, and how are the resource
  numbers and right-hand buttons laid out on it?
- **Source context:** the user's phone photo of the running original at a match start
  (Empire), kept in ignored `local\gate37-reference\` (`original-empire-ingame-full.jpg`,
  SHA-256 `1a039810…089e09`; cropped `original-empire-ingame.jpg`, `cdef8177…7f8f34`).
  Private copy's `Game/Data/INTERFAC.DRS`: SLP 51121 (`c9503b95…8c7461`), SLP 50754
  (`0a363064…8983c1`), bina 50006 (`a7a82ffc…56e9b7`).
- **Tool:** [import_content.py](../tools/import_content.py) (`interface_entry`,
  `parse_rects`, `strip`); scratch Godot crops `local\scratch\crop*.gd` and
  `measure.gd` (deleted afterwards).
- **Observed result:**
  - The photo's bottom strip (`strip_photo.png`) matches SLP 51121 (`strip_panel.png`)
    in trim, colour and layout: grey frame, red object screen, blue minimap.
  - At 1024 × 768 the 50006 table lists 24 rectangles, all on the screen. The panel
    takes y 568–768. The menu, objectives, chat, diplomacy and tech-tree buttons are
    50 × 19 at x 959 (y 617, 644, 669, 696, 722). The inventory panel is (600, 570,
    424, 20) and the object panel (190, 568, 375, 200).
  - SLP 50754 has 12 frames of 50 × 19. Frames 0/1 show the menu icon, 2/3 chat, 4/5
    tech tree, 6/7 diplomacy and 8/9 objectives, each as normal and pressed. Frames
    10/11 are unidentified.
  - The photo shows five numbers, right-aligned in boxes that start at x ≈ 636, 714,
    793, 871 and 949, each about 51 × 17 px at y ≈ 576: Carbon 200, Food 200, Nova
    100, Ore 250 and population "4/5", under icons in that order. The age slot reads
    "Tech Level 1".
- **Interpretation (hypotheses):** 51121 is the Empire's panel. The slot order follows
  Age of Empires II's Wood, Food, Gold, Stone order, mapped to Carbon, Food, Nova, Ore.
  The original starts with 200/200/100/250 and a population cap of 5.
- **Confidence:** high for the panel match, the rects and the button frames 0–9; medium
  for the number-box positions (measured on a phone photo) and the slot order; low for
  the starting stockpile and cap, which one photo cannot confirm as the standard start.
- **Reproduction:** run the importer (`README.md`, original content), then render
  `local\scratch\capture_panel.gd` at 1024 × 768. Captures `capture-1024.png`
  (`04e646da…f88cba1`) and `capture-1600x900.png` (`32843ec2…b3bd0999`) are beside
  the photo.
- **Follow-up:** the user compares the panel in play. The icon grid, minimap, object
  screen content and the 800/1280 variants come in later Gate 37 steps.

## M37-POP-001

- **Evidence ID and date (UTC):** M37-POP-001, 2026-12-31.
- **Question:** Where do the population cap and the Shelter's contribution come from,
  and what does the remake apply (backlog C-02)?
- **Source context:** the Gate 33 catalogue of `genie_x1.dat`
  (ignored `local\gate33-catalog\genie_x1.json`), Rebel civilisation, and the user's
  start-of-game photo (M37-UI-002).
- **Tool:** read-only lookup of the catalogue's resource-storage fields.
- **Observed result:**
  - The Command Center (109) and the Shelter (70) each have resource storage 4
    (population headroom) = +5. Every trained unit uses one place.
  - Shelter 70: cost 25 Carbon, train time 20 s, 800 HP, armours (21,0), (11,0), (4,1),
    (3,7), footprint 2×2.
  - The photo shows a cap of 5 at the start, which matches one Command Center.
- **Interpretation:**
  - The cap is the sum over a side's completed housing buildings: Command Center +5,
    each Shelter +5 (high confidence, DAT plus one screenshot).
  - **Hypothesis (medium, Genie/AoE II behaviour, not timed in SWGB):** a unit starts
    training only while there is a free place, a unit already training finishes even if
    the cap drops, and queueing and payment are still allowed at the cap.
- **Applied:** `rules.cfg` gives `[HQ] housing=5` and a new `[Shelter]`;
  `production.gd` counts living units plus started training and holds the queue at the
  cap. The HUD shows units/cap and "Waiting: build more Shelters". The opponent builds a
  Shelter at `opponent_shelter` (27, 17) when its headroom is 2 or less and returns its
  builder to an unfinished Shelter. Shelter art and sounds are imported from unit 70. The
  `H` hotkey is provisional (the original key is unchecked).
- **Side effects:** the rules and map hashes changed, so earlier saves are refused. The
  25-Carbon Shelter delays the AI's third Trooper from about tick 1,300 to 1,665 (Carbon
  income is the bottleneck), so the skirmish opening bound is now 2,000 ticks until C-07.
- **Found during testing (not fixed):** two units whose goals are each other's cells
  freeze head-on, because the higher ID cannot reroute to an occupied goal (backlog
  C-21).
- **Confidence:** high for the values; medium for the timing semantics.
- **Reproduction:** look up units 70 and 109 in the catalogue; `production_test`
  `_population_cap`; `skirmish_test` Shelter checks.
- **Follow-up:** play checks: the start shows 3/5 (rising with training), training waits
  at 5/5, and a finished Shelter raises the cap to 10.

## M37-EXE-005

- **Evidence ID and date (UTC):** M37-EXE-005, 2026-12-31.
- **Question:** What do the GOG Clone Campaigns executable's code and constants say
  about the open Ghidra requests G-1 to G-8?
- **Source context:** ignored `local\ghidra-analysis\output_gog\battlegrounds_x1.exe.c`
  and `.h` (see M37-EXE-004), and the executable in `local\gog-copy\game-copy\Game\` for
  constants and for routines missing from the decompile.
- **Tool:** targeted text searches of the export; Python standard library to read
  constants (file offset = address − 0x400000) and method-table pointers. Routines
  missing from the decompile (the damage routine and several combat helpers) were read
  from a disassembly made with the already-installed MSVC `dumpbin /disasm`; the core
  damage formula was re-checked against the bytes on request. Four focused investigations wrote notes to ignored
  `local\ghidra-analysis\notes\`. Spot checks by a second reader:
  - the queue routine `FUN_00557270` refuses when the queued count exceeds 14 and
    clamps a batch to 15;
  - single-precision constants read from the executable: 0.33 at 0x66409C (builders),
    0.75 at 0x657EC8 and 0.5 at 0x6545A8 (AI training), 25.0 at 0x6657E8 (minimum
    cap), 1.2 at 0x663528, 0.1 at 0x6545BC.
- **Observed result:** summarised per request in
  [original-game-findings.md §4](validation/original-game-findings.md#4-code-findings-from-the-gog-executable-m37-exe-005),
  with function and constant addresses in the local notes. In brief:
  - speeds ×1.0/1.5/2.0;
  - a variable timestep clamped to 100 ms;
  - DAT speed in tiles per game second;
  - the damage formula with a minimum of 1 after multipliers, elevation ×1.25/×0.75,
    accuracy, scatter and splash;
  - continuous gathering (work rate × task value × productivity);
  - builders 1 + 0.33(n − 1);
  - foundations at 1 HP;
  - queue of 15, paid at queue time;
  - population headroom, current and cap with reservations;
  - an engine baseline start of 200/200/100/100;
  - AI scripts inside the data archives, with 114 facts, 52 actions and 144 strategic
    numbers;
  - 95 random-map commands and five victory modes.
- **Interpretation:** the original confirms several remake rules: the speed multipliers,
  the builder rule, the shared-class damage sum with a minimum of 1, payment at queue
  time, the full refund on cancel, and training waiting at the cap. It contradicts the
  queue limit (2 against 15) and the gather model (fixed ticks against continuous work
  rates). It also shows mechanics the remake lacks: elevation, accuracy, splash,
  shields, death below 1 HP, foundations at 1 HP, and proportional refunds.
- **Confidence:** per finding, as stated in the findings table. Findings read only from the
  disassembly are graded down where they were read once; the pathfinder is unknown.
- **Reproduction:** read the local notes; each claim cites its function or constant
  address in the export or the executable.
- **Follow-up:**
  - the backlog items revised under "GOG re-validation summary" in the correction backlog;
  - read the DAT work-rate fields (C-07);
  - trace the starting amounts for each resource level (C-08).

## M37-EXE-004

- **Evidence ID and date (UTC):** M37-EXE-004, 2026-12-31.
- **Question:** Is the DRM-free GOG release the same game as the Steam copy, and do its
  Ghidra exports contain readable game code?
- **Source context:**
  - the user's GOG install, `C:\Program Files\GOG Galaxy\Games\Star Wars - Galactic
    Battlegrounds`, copied read-only to ignored `local\gog-copy\game-copy` with
    robocopy (the `!Downloads` installer was excluded);
  - the inventory `local\gog-copy\inventory` (3,038 files, 0 errors);
  - the Ghidra exports in `local\ghidra-analysis\output_gog\` and the project
    `GOG_GalacticBattlegroundsAnalysis.rep`.
- **Tool:** `tools/inventory.py`; Python standard library for the inventory comparison
  with the Steam copy (`local\recon-6pnibdtt\inventory`), the PE section table and
  entropy, and Ghidra project metadata; a catalogue and import from the GOG copy into
  scratch folders, compared by SHA-256 with the current ones.
- **Observed result:**
  - 3,024 relative paths have identical SHA-256 in both copies. They include
    `genie_x1.dat` (`9d2917c6…`), `GENIE.DAT`, every `.drs` archive and both language
    DLLs.
  - Only three shared files differ: `Battlegrounds.exe` (GOG SHA-256 `666cbc3e…`),
    `battlegrounds_x1.exe` (`30fac6f4…`) and `player.exe`. The version resources are
    unchanged (1.10 and Clone Campaigns 1.1).
  - Steam-only files: the ddraw wrapper and its shaders, Steam and install scripts, and
    a save. GOG-only files: Galaxy, uninstaller and icon files.
  - The GOG executables have no `.bind` section. Their `.text` entropy is 6.53 for x1
    (entry 0x636601, linked 2002-05-30) and 6.52 for the base game (entry 0x632881,
    linked 2001-11-27), against 8.00 in Steam's.
  - The exports define about 6,100 functions each (about 1,500 named, all library or
    API), with 4,601 string labels in the x1 export. `CloneCampaigns.exe` (about 940
    functions) is the launcher; it has the same size as the root `swgbg.exe`.
  - The Ghidra metadata records that the programs were imported from the installed GOG
    path, not from a copy. The recorded MD5s (x1 `974f4d44…`, base `6ad18113…`) match
    the files in `local\gog-copy`.
  - The catalogue and import from the GOG copy equal the current
    `local\gate33-catalog\genie_x1.json` and the 170 files in `game\content`.
- **Interpretation:**
  - GOG and Steam ship the same game data. The GOG executables are the same versions
    without the DRM wrapper, so their code can serve as evidence for the Steam
    release's behaviour (high confidence that the data is identical; medium that the
    code is otherwise identical, since the Steam code cannot be read to compare).
  - Every earlier DAT, archive and play-check finding still holds.
  - The installed-path import breaks the C-03 copy-only procedure but changed nothing,
    since Ghidra only reads its input. Later imports should use the copy.
- **Decision (2026-12-31, user):** use the GOG copy as the single source for content
  and code, and re-validate rather than rebuild the backlog.
- **Confidence:** high.
- **Reproduction:** the robocopy and inventory commands in the README; compare the two
  `inventory.csv` files by `relative_path` and `sha256`.
- **Follow-up:** behaviour findings from the x1 export (G-1 to G-8).

## M37-EXE-003

- **Evidence ID and date (UTC):** M37-EXE-003, 2026-12-31.
- **Question:** Does the second Ghidra export, of the base-game executable, contain game
  logic?
- **Source context:** ignored `local\ghidra-analysis\`: `output\Battlegrounds.exe.c`
  (767,875 B, 21,273 lines), `output\Battlegrounds.exe.h` (29,614 B), and the project's
  second program (`idata\00\00000001`). Its metadata names the input as the installed
  Steam `Game\Battlegrounds.exe`, MD5 `686baca6…0d2bf1`, SHA-256 `6d500750…e9899a`,
  identical to the reconnaissance copy.
- **Tool:** the same read-only checks as M37-EXE-002 (section table and entropy; searches
  for functions, markers and strings), plus a comparison with the x1 export: type-name
  sets of the two headers, and the two `.c` files with hex addresses masked.
- **Observed result:**
  - `.text` (0x401000–0x644015) and `.bind` (0x7af000–0x811610, entry 0x7af2f0) have
    entropy 8.00. The other sections match the x1 executable's, 0x3000 lower.
  - The `.c` file defines the same 9 functions (`THIS_COD` 0x64e780–0x6501e0; `.bind`),
    with 1,558 bad-data or warning markers and no string literals. With addresses
    masked it differs from the x1 export by 3 bytes. Both headers declare the same 215
    type names.
  - The executables' version resources: `Battlegrounds.exe` is "Star Wars Galactic
    Battlegrounds" 1.10; `battlegrounds_x1.exe` is "Star Wars Galactic Battlegrounds:
    Clone Campaigns" 1.1. The `_x1` suffix also marks the expansion's data files
    (`genie_x1.dat`, `graphics_x1.drs`, `sounds_x1.drs`, `interfac_x1.drs`,
    `language_x1.dll` and others).
- **Interpretation:** the base-game executable has the same DRM wrapper, and Ghidra saw
  only the loader. The second export adds no gameplay evidence; no grade changes.
  `Battlegrounds.exe` is the original 2001 game and `battlegrounds_x1.exe` the Clone
  Campaigns expansion, as the user suggested. The remake's data comes from
  `genie_x1.dat`, so it follows the expansion's rules and values (high confidence, from
  the version resources).
- **Confidence:** high.
- **Reproduction:** as M37-EXE-002, on `Game\Battlegrounds.exe`.
- **Follow-up:** as M37-EXE-002.

## M37-EXE-002

- **Evidence ID and date (UTC):** M37-EXE-002, 2026-12-31.
- **Question:** Does the user's Ghidra export contain game logic that can validate the
  remake?
- **Source context:** ignored `local\ghidra-analysis\`:
  - `output\battlegrounds_x1.exe.c` (767,878 B, 21,274 lines);
  - `output\battlegrounds_x1.exe.h` (29,689 B);
  - the project `GalacticBattlegroundsAnalysis.gpr/.rep`.

  The project's program metadata names the input as the installed Steam
  `Game\battlegrounds_x1.exe`, MD5 `ba97eae7…03724`, SHA-256 `bbc13b1f…4be748e28`. That is
  identical to the reconnaissance copy, so it is the DRM-wrapped build (M36-EXE-001).
- **Tool:** read-only text searches of the export; a standard-library Python read of the
  PE section table and per-section byte entropy (inline, not kept).
- **Observed result:**
  - `.text` (0x401000–0x647d75) and `.bind` (0x7b1000–0x813610, which holds the entry
    point 0x7b12f0) both have entropy 8.00. `THIS_COD` has 5.89, `.rdata` 5.31 and
    `.data` 4.95; `THIS_DAT` and `Inf32Dat` are zero-filled.
  - The `.c` file has 9 functions plus one switch fragment, all in `THIS_COD` (0x651780–0x6535f3) or
    `.bind` (0x7b12f0–0x7b24b0); none is in `.text`. It has 1,558 bad-data or warning
    markers, no string literals and no named import calls.
  - The `.h` file holds only Ghidra base types and Windows/PE types from the import
    table: windowing, GDI, palette, fonts, mixer, Winsock, IME and COM.
- **Interpretation:** Ghidra analysed the encrypted executable, so only the DRM loader and
  one auxiliary section were decoded. The export contains no gameplay code, and no
  subsystem's validation grade changed. A readable `.text` needs a DRM-free edition, such
  as GOG's. Unwrapping the Steam DRM is excluded, because the task forbids bypassing
  restrictions on copyrighted code.
- **Confidence:** high.
- **Reproduction:** read the section table of the copy's `battlegrounds_x1.exe`; search
  the `.c` file for `FUN_00` addresses and for `halt_baddata`.
- **Follow-up:** [validation documents](validation/original-game-findings.md). If the
  user obtains a DRM-free edition, re-run Ghidra on a copy under `local\` and answer the
  investigation requests G-1 to G-8. Otherwise answer them from permitted sources where
  possible.

## Entry template

- Evidence ID and date (UTC):
- Question or hypothesis:
- Source context (edition/build if independently known; otherwise unknown):
- Source-relative path and SHA-256 (or not applicable):
- Tool and version:
- Reproduction steps (with private machine paths omitted):
- Observed result:
- Interpretation and confidence:
- Limitations or alternative explanations:
- Private artifact reference and next check:
