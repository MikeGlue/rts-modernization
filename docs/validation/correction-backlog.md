# Correction backlog

**Date:** 2026-12-31. **Status:** the original items were approved by the user and worked
in priority order (done: C-01, C-02, C-03; C-20 decided). After the GOG re-validation,
the items below were revised with code evidence
([M37-EXE-005](../evidence-log.md#m37-exe-005)), and C-22 and C-23 are new. The user
approved the revised and new items on 2026-12-31. Done since then: C-10 and C-23. Each item
follows from the [validation matrix](implementation-validation-matrix.md). "Evidence"
lists what exists now; items without evidence need an investigation first (see the
[Ghidra requests](#ghidra-investigation-requests) or the play checks).

## GOG re-validation summary (2026-12-31)

| Item | Change from the code | Proposed action |
|---|---|---|
| C-04 Speed multipliers | Settled: ×1.0/1.5/2.0 match the remake | Close; add the presentation test |
| C-05 Movement speed | The speed unit supports the remake; the E01 estimate is withdrawn | Close the speed change; keep routing as designed |
| C-06 Damage formula | Core formula confirmed | Close; lock the values with regression tests |
| C-07 Gather rates | The model is continuous work-rate gathering, not fixed ticks | Read the DAT work rates, then rebuild gathering on the formula |
| C-08 Starting resources | Engine baseline 200/200/100/100 conflicts with the photo | Play check of a new Standard game; keep the photo value until then |
| C-09 Builders | Settled: the remake's rule matches | Close |
| C-10 Queue limit | **Incorrect:** 15, not 2 | Change to 15 |
| C-21 Deadlock | The original resolves blocking by priority | Fix with an asymmetric yield |
| C-22 Combat extras (new) | Elevation, accuracy, splash, shields | Later, when the relevant units or terrain exist |
| C-23 Construction sites (new) | **Incorrect:** foundations start at 1 HP; cancelling refunds the unfinished share | Correct both |

Suggested order: C-10, C-23, C-21, C-07, C-08 (play check), then C-17 and C-19,
C-22 later.

## Items

### C-01: Stale behaviour comparison (documentation)

- **File:** `docs/behavior-comparison.md`.
- **Evidence:** the Gate 33 faction mapping replaced Fiber/Stone and the generic depot.
- **Current:** the document describes the pre-Gate 33 prototype.
- **Expected:** it reflects the current rules, or it is retired in favour of this
  matrix.
- **Confidence:** high. **Correction:** mark the document superseded and link it here.
- **Tests:** none (documentation).

### C-02: Population cap missing (done)

- **Done:** [M37-POP-001](../evidence-log.md#m37-pop-001). The DAT gives the Command
  Center and Shelter +5 each. Training waits at the cap; the Shelter is mapped, built by
  the AI and shown as units/cap. Tests cover the cap, a waiting queue, resuming after a
  Shelter, a destroyed Shelter, a started unit finishing, and the AI building a Shelter
  and resuming an abandoned one. Saves are rebuilt by replay, so the cap is restored;
  earlier saves are refused because the rules changed.
- **File:** `production.gd` (training), `skirmish.gd`, `map.cfg`, `rules.cfg`.
- **Evidence:** the photo shows a cap of 5 at the start (M37-UI-002). S1–S4 say Shelters
  raise the limit and that the game limit is 25–250.
- **Current:** training is never limited by population.
- **Expected:** training is refused at the cap, and a Shelter raises it.
- **Confidence:** medium for the start cap of 5 (one match; the Command Center's
  contribution is unknown). The Shelter increment needs the DAT field.
- **Correction:** read the Command Center and Shelter population fields from the DAT,
  then add a cap check to training and map the Shelter.
- **Tests:** training is refused at the cap and resumes after a Shelter finishes; a
  destroyed Shelter lowers the cap; saves keep the cap.

### C-03: Process: copy-only analysis

- **Evidence:** Ghidra imported the installed executables rather than the `local\` copies,
  both for `battlegrounds_x1.exe` (M37-EXE-002) and for `Battlegrounds.exe` (M37-EXE-003).
- **Expected:** later imports use the copy. **Correction:** documentation only.
  **Tests:** none.
- **GOG update:** the GOG exports were also imported from the installed path
  (M37-EXE-004); the MD5s match the copy, so the findings stand. Future imports use
  `local\gog-copy\game-copy`.

### C-04: Speed multipliers

- **File:** `bootstrap.gd:35`.
- **Evidence:** Normal ≈ 1.49× (1.37–1.61); Fast was not observed.
- **Current:** Normal ×1.5, Fast ×2.0.
- **Expected:** unknown for Fast. **Confidence:** medium for Normal, none for Fast.
- **Correction:** time a Shelter at Fast (a play check) or find the multipliers in code
  (G-1).
- **Tests:** a presentation test asserting the tick rate for each speed.
- **GOG update (settled):** the code multiplies real time by 1.0, 1.5 or 2.0, and the
  update step is clamped to 100 ms (M37-EXE-005, high). The remake already matches.
  **Correction:** none; add the presentation test.

### C-05: Movement speed and routing

- **File:** `movement.gd`, the speed conversion in `production_data.gd`.
- **Evidence:** E01 suggests about 1.7 tiles/s at Normal; the remake gives 1.2. The
  distance was estimated.
- **Expected:** arrival within 5.5–6.6 s for the E01 route.
- **Confidence:** low (unmeasured distance). **Correction:** measure a route of known
  length (count tiles in the scenario editor) before changing the conversion. Routing
  stays as designed until G-2.
- **Tests:** a movement test that a unit crosses N tiles in the measured time.
- **GOG update:** the code moves units by speed × game seconds in tile units (medium),
  which is the remake's conversion; the E01 estimate is withdrawn. Collision uses
  shapes and priority-based yielding; the pathfinder is not in the export.
  **Correction:** no speed change. Routing stays as designed; the yield idea is used
  for C-21. **Tests:** a movement test that a Normal-speed unit covers its DAT speed ×
  1.5 tiles per second.

### C-06: Damage formula

- **File:** `production_data.gd:39`, `combat.gd`.
- **Evidence:** none for SWGB.
- **Current:** Σ max(0, attack − armour) over shared classes, minimum 1.
- **Expected:** unknown. **Confidence:** medium hypothesis.
- **Correction:** confirm with G-3 or with a play check (count Trooper-on-Trooper hits
  to kill).
- **Tests:** the existing combat values become regression tests once confirmed.
- **GOG update:** the code sums positive (attack − armour) per shared class, applies
  multipliers, floors the result at 1 and uses base armour for a class the target lacks
  (M37-EXE-005). This matches the remake for the records in use. The routine is not in the
  decompiled export; it was read from a disassembly and re-checked (high). **Correction:** none to the formula; the extras are C-22.

### C-07: Gather rates and deposit sizes

- **File:** `economy.gd`, `map.cfg` (`gather_ticks_per_unit=13`, `patch_capacity=120`).
- **Evidence:** the E02 cycle (20.6–22.8 s at about 5 tiles); there are DAT work-rate
  and object-resource fields not yet read.
- **Current:** one rate for every resource and 120 per deposit.
- **Expected:** per-job work rates and per-object amounts from the DAT.
- **Confidence:** medium that the DAT holds them.
- **Correction:** extend `probe_dat_records.py` to read them; record an evidence entry;
  then map them.
- **Tests:** an economy test for each resource's cycle; deposit depletion at the DAT
  amount.
- **GOG update:** gathering is continuous: each game second adds work rate × task work
  value × productivity; the carry capacity is 10; the deposit loses the un-multiplied
  amount; the gatherer returns when full or when no deposit of the same type remains
  (M37-EXE-005, high for the model). Rates differ only through DAT values.
  **Correction:** (1) extend `tools/dat_catalog.py` to read the unit work rate and the
  task work values, with an evidence entry; (2) replace the fixed
  `gather_ticks_per_unit` with the formula. **Tests:** a synthetic DAT test for the new
  fields; an economy test that a gatherer's rate equals the DAT-derived rate.

### C-08: Starting resources setting

- **File:** `map.cfg`.
- **Evidence:** one photo. **Expected:** the value for the "Standard" start option.
- **Confidence:** low. **Correction:** check a new Standard game or the code (G-6).
- **Tests:** existing controls expectations.
- **GOG update (conflict):** the engine's baseline is 200/200/100/100 (medium); four
  start levels exist, but their amounts were not traced. The photo shows Ore 250.
  **Correction:** keep 200/200/250/100 until a play check of a new random-map game at
  the default setting (or G-9) settles it.

### C-09: Multi-builder rate and other buildings

- **File:** `production.gd:8–10`.
- **Evidence:** AoE II reports only (M36-BLD-001); not observed in SWGB.
- **Expected:** two builders on a Slow Shelter take about 15 s if the rule holds.
- **Confidence:** medium. **Correction:** time it (a play check) or use G-5.
- **Tests:** the existing production test for 1/2/3 builders, with times from the
  evidence.
- **GOG update (settled):** the code adds 0.33 of a builder's work for each extra
  builder, so n builders work at 1 + 0.33(n − 1) — equal to 3t/(n + 2) (high).
  **Correction:** none. Construction-site details are C-23.

### C-10: Training queue limit

- **File:** `rules.cfg:7` (`queue_limit=2`).
- **Evidence:** none. **Expected:** the original queue size.
- **Confidence:** none (AoE II uses 15, which is not evidence for SWGB).
- **Correction:** check in play by queuing until the queue refuses.
- **Tests:** a production test at the limit.
- **GOG update (incorrect):** the train handler refuses more than 15 units per building
  (high, spot-checked). Payment at queue time and a full refund on cancel already match.
  **Correction:** set `queue_limit=15` and check that the panel shows the count.
  **Tests:** a production test that the 15th unit queues and the 16th is refused.
- **Done (2026-12-31):** `queue_limit=15`; `production_test` `_queue_limit_matches_original`
  accepts 15 and refuses the 16th without charge (it fails with a limit of 2).

### C-11 to C-16: Missing systems

The matrix lists these as NOT IMPLEMENTED. They are planned roadmap gates, not
corrections. Each needs evidence gathered before it is built:

- **C-11 Research:** the DAT tech records and the tech-tree PDF.
- **C-12 Civilisations:** the DAT civilisation and tech-tree effects.
- **C-13 AI:** the `.per` scripts in the archives.
- **C-14 Maps:** the RMS scripts and the scenario format.
- **C-15 Victory:** S2 strings and play checks of Standard and Conquest.
- **C-16 Visibility:** the DAT line-of-sight values.

Regression tests are defined when each gate is planned.

### C-17 to C-19: Presentation assumptions

- **C-17 Animation:** frame rates from the SLP/DAT graphic records (the frame duration
  field); remains duration measured in play.
- **C-18 Panel values:** compare the displayed attack and armour with the original
  (pending the user's in-play comparison).
- **C-19 Audio:** time the original under-attack repeat; build music and ambient sound
  (approved).

**Tests:** presentation and content checks for each item once its evidence is
recorded.

### C-20: Target edition (decided: Clone Campaigns)

- **Evidence:** M37-EXE-003. `Battlegrounds.exe` is the original game (1.10) and
  `battlegrounds_x1.exe` is Clone Campaigns (1.1).
- **Current:** the remake follows Clone Campaigns. `rules.cfg:4` comes from
  `genie_x1.dat`, and `import_content.py` searches the `_x1` archives first.
- **Expected:** unknown; this is the user's choice. Options: keep Clone Campaigns, switch to the original game (`GENIE.DAT` and the
  base archives), or offer both.
- **Confidence:** high for the identification; the target is a decision, not a finding.
- **Decision (2026-12-31, user):** keep Clone Campaigns. No correction is needed;
  the content check stays as listed for later.
- **Correction:** none.
- **Tests:** a content check that `rules.cfg` matches the chosen DAT.

### C-21: Head-on goal-swap deadlock (found during C-02)

- **File:** `movement.gd` (`_yields`, `_reroute`).
- **Evidence:** remake behaviour only, found while testing C-02 (M37-POP-001). After
  forcing a Barracks rebuild, the AI's builder (worker 7) stood on (26,16) heading for
  (26,17) while its Ore gatherer (worker 8) stood on (26,17) heading for (26,16). Both
  froze: worker 8 has the higher ID so it must reroute, but its goal is occupied, so it
  is marked stuck; worker 7 then has no way round either.
- **Current:** two units whose goals are each other's cells wait forever.
- **Expected:** they pass each other (the original's exact behaviour is unknown, but
  units do not freeze permanently in play).
- **Confidence:** high that the deadlock exists in the remake; how the original resolves
  it is unverified.
- **Correction:** when the blocker is head-on and the goal is the blocker's cell, choose
  the nearest free cell next to the goal, or let the two units swap cells.
- **Tests:** a movement test with two units ordered into each other's cells; both
  arrive or settle next to their goals within a bound.
- **GOG update:** the original resolves blocking by priority, and a group member gives
  up after more than 10 blocked attempts (medium). **Correction:** make yielding
  asymmetric — the lower-priority unit steps aside to a free neighbour — and give up
  after a bounded number of attempts.

### C-22: Combat details (new, from the GOG code)

- **File:** `combat.gd`.
- **Evidence:** M37-EXE-005: elevation ×1.25 uphill-from-above / ×0.75; an accuracy
  roll with miss scatter; splash with no falloff that can hit friendly units; a shield
  pool that absorbs first but always costs at least 1 HP; Jedi/Sith deflection.
- **Current:** none of these. **Confidence:** medium (read from a disassembly; some conditions read once).
- **Correction:** add each when the units or terrain that use it exist (elevation needs
  height maps; shields and Jedi need those units). **Tests:** one combat test for each.

### C-23: Construction-site hit points and cancel refund (new)

- **File:** `combat.gd` (`_observe_building`), `production.gd` (`cancel_site`).
- **Evidence:** M37-EXE-005: a foundation starts at 1 HP and gains HP with progress
  (high); cancelling refunds cost × the unfinished share (medium).
- **Current:** a site has full HP at placement; cancelling refunds the full cost.
- **Correction:** start at 1 HP and add HP with progress; refund in proportion.
- **Tests:** a site's HP at 0%, 50% and 100%; a refund at 0% and 50%.
- **Done (2026-12-31):**
  - Built HP = 1 + (max HP − 1) × work ÷ total work, rounded down. Each step adds only
    the growth, so damage persists. The HQ starts complete.
  - The refund is cost × unbuilt work ÷ total work, rounded down per resource. The
    rounding is an assumption.
  - Simulation revision 5 refuses older saves.
  - Tests: `combat_test` `_construction_site_hp` (0%, about 50%, damage kept, 100%) and
    `production_test` `_partial_cancel_refund`. The existing tests cover the full refund
    at 0%. Both new tests fail with the old behaviour.

## Ghidra investigation requests

G-1 to G-8 were answered from the GOG exports (M37-EXE-005; see the Status column).
G-9 to G-13 are new. Each asks for **behaviour**, not code. G-12 needs functions
created in Ghidra; ask before any new tool.

| ID | Question | Where to look | Settles | Status |
|---|---|---|---|---|
| G-1 | Simulation tick length and game-speed multipliers | The main loop's timer calls and the speed setting | C-04 | Answered |
| G-2 | Movement step per tick, the speed unit, and the pathfinder type | References to the unit speed field; the path request function | C-05 | Partial: the pathfinder is not in the export |
| G-3 | The damage calculation (classes, minimum, bonuses, accuracy) | References to the attack/armour arrays | C-06, C-22 | Answered (from disassembly) |
| G-4 | The gather work rate and the carry/drop logic | References to the task work-rate field | C-07 | Answered for the model; values are DAT data |
| G-5 | The construction progress per builder | References to the building's creation time during construction | C-09, C-23 | Answered |
| G-6 | Starting resources for each start option, and the population cap | The start-option strings; the population resource | C-02, C-08 | Partial: baseline only (see G-9, G-10) |
| G-7 | The training queue limit | The train-command handler | C-10 | Answered |
| G-8 | The AI script interpreter's built-in facts and actions | The `.per` keyword strings | C-13 | Answered |
| G-9 | The starting amounts for each resource level (four levels) | Uses of the start-resource option at match setup | C-08 | Open |
| G-10 | The default population cap in a new game | The game-settings defaults | C-02 | Open |
| G-11 | How often the AI evaluates its rules | The AI update routine | C-13 | Open |
| G-12 | The pathfinder type and its limits | The path request routines (functions must be created in Ghidra first) | C-05, C-21 | Open |
| G-13 | Which DAT fields hold the unit work rate and the task work values | The DAT reader; cross-check with `tools/dat_catalog.py` | C-07 | Open |
## Ongoing integration (Phase 5 process)

1. Before implementing a mechanic, check the [findings](original-game-findings.md) and
   this backlog for evidence.
2. If evidence is missing, write a play check or a Ghidra request (G-n). Mark the rule
   as a hypothesis until the evidence arrives.
3. Implement inside the existing module. Record each value's source in `rules.cfg` or
   the specs.
4. Add a regression test that uses the evidence value, not the implementation's.
5. Update the matrix grade and the evidence log in the same change.
