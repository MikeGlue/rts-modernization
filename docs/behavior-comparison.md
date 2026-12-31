# Prototype and documented legacy behavior

> **Superseded (2026-12-31, backlog C-01).** This page describes the prototype up to
> Gate 19, before the Gate 33 faction mapping replaced Fiber/Stone and the generic
> depot. The current, evidence-graded comparison is the
> [implementation validation matrix](validation/implementation-validation-matrix.md).
> The text below is kept as history and is not maintained.

This comparison covers the original skirmish through Gate 19. The legacy
reference is the [bundled base-game manual](evidence-log.md#m3-doc-001)
and [locally verified DAT fields](evidence-log.md#m2-dat-002), not gameplay
observation. Gate 8 remains blocked: no legacy trial data was supplied.
The [first-slice specification](../specs/vertical-slice.md) and its tests
describe the prototype only.

- **Documented input match** means the prototype performs an instruction
  found in the manual. It does not imply matching simulation or timing.
- **Intentional prototype choice** is a design decision. Rejection
  feedback and access lanes are intended to improve usability; no user
  comparison against the legacy game has established an improvement.
- **Known scope gap** means something supported by the legacy documentation
  or configuration has no corresponding feature in this slice.
- **Unresolved** means the inspected source cannot establish the relevant
  behavior. There are **no verified exact runtime matches**.

## Traceability matrix

| Mechanic | Legacy evidence | Prototype evidence | Comparison |
|---|---|---|---|
| Camera and selection | The documented commands require selecting a unit or worker. No camera, box-selection, or occlusion behavior was verified. | [Gate 14](status.md#execution-checkpoints) confirmed pan, zoom, click and drag in the embedded preview; [scene tests](../game/controls_test.gd) exercise projected selection and limits. | Selection is a documented prerequisite. The orthographic angle, zoom limits and friendly-only drag filter are intentional choices; legacy camera and selection details are unresolved. |
| Ground move | Manual p. 24 describes right-clicking a destination with a selected movable unit. Worker 118 has speed ≈0.8 in DAT units. [E01 baseline](../specs/file-derived-mechanics.md). | [Movement tests](../game/movement_test.gd) verify one cell per four ticks and a 16-tick unobstructed four-cell route; the scene test verifies that unselected workers keep their orders. | Documented input match. No mapping between DAT speed and prototype ticks; movement timing is unresolved. |
| Detours, group moves and collision | No legacy routing, layout, tie-break or congestion behavior was measured. | [Movement notes](../specs/vertical-slice.md#movement-implementation-notes) and [baseline](status.md#movement-baseline) cover four-neighbor routes, distinct slots, occupied/reserved cells and a limited 40-unit crossing. | Intentional choices. Spaced slots and explicit rejected-order feedback are usability changes within this project; they do not establish legacy routing equivalence. |
| Gather orders, capacity and resources | Manual pp. 8–9, 13 describe right-click gathering. [Base-DAT forage variant 120](evidence-log.md#m2-dat-003) links berries to Food, has configured capacity 10, and names Command Center and Food Processing Center drop-off slots. | [Economy tests](../game/economy_test.gd) verify a cap of 10 and Food/Fiber/Stone in the original fixture. [Scene input](../game/controls_test.gd) verifies a resource target triggers gathering. | Documented input match and a numerical reference for cap 10, not verified effective capacity. A general depot replaces the Food Processing Center; Carbon and Ore are not modeled as legacy resources. |
| Delivery, depletion and interruption | No evidence establishes the first-return trigger, priority, credit timing or behavior after depletion; the configured drop-site slots are not execution rules. | [Economy checks](status.md#economy-checks): a 12-Food fixture delivers 10 then 2 only on arrival; blocked drop-offs and interruptions preserve cargo. | Intentional prototype rules; timing, priority and interruption comparisons unresolved. |
| Placement, progress and cancellation | Manual pp. 8–10, 12 describe worker build commands and valid/invalid sites. [Command Center 109](evidence-log.md#m2-dat-002) has 275 Carbon + 100 Ore and creation-time field 100. | [Production tests](../game/production_test.gd) verify clear-site placement, 30 Fiber debited once, depot completion at its configured build time (135 adjacent ticks; 40 before the [post-Gate 8 tuning](status.md#post-gate-8-tuning)), interruption/resume, and cancellation/refund. HQ is start-only. | Documented placement-input match; debit timing, scaling and cancellation are unresolved. Building or replacing the legacy-style command center is out of scope. The depot duration is not derived from that record. |
| Training, queues and spawns | Worker 118 has a creation cost including 50 Food and a creation-time field of 25; legacy queue and spawn behavior were not observed. | [Production checks](status.md#production-checks): 20 Food, 25 **prototype ticks**, two queue entries and deterministic perimeter spawning. | Intentional cost difference and independent time basis. The number 25 is not evidence that durations match; legacy queue and spawn rules are unresolved. |
| Combat and infantry research | No verified attack cadence, visible damage or technology-prerequisite observation; [E04 and E05](experiments.md#five-experiments-in-priority-order) are procedures only. | [Combat checks](status.md#combat-checks) verify flat armor, integer cadence, simultaneous hits, and a 30-tick infantry upgrade with a completed Workshop prerequisite. | Intentional provisional rules. No comparative claim about legacy damage, line of sight, attack priority, or technology. |
| Opponent and match results | No legacy AI opening, victory or defeat observation was recorded. | [Skirmish checks](status.md#skirmish-checks) report the deterministic opening, loss at tick 423 (305 before the [post-Gate 8 tuning](status.md#post-gate-8-tuning)), and controlled win, loss, same-tick draw and timeout cases. | Intentional prototype policy; comparative aggressiveness, difficulty and victory rules are unresolved. |

Save/load, polished graphics, campaigns and multiplayer are outside this
comparison of implemented mechanics. Their omission does not establish a
legacy feature or a measured discrepancy.

## Repeatable regression scenarios

Use the [guarded Godot commands](../README.md#open-and-test-the-godot-bootstrap-windows-powershell):
headless scripts must exit 0, emit their success marker and emit no engine
errors. The expected values below are **prototype** expectations. The
linked legacy experiments are defined but not executed.

| Scenario | Repeatable prototype check | Legacy comparison, if observations become available |
|---|---|---|
| Move, detour and group | Run [movement tests](../game/movement_test.gd): a single worker traverses four clear cells in 16 ticks; the fixture with a wall takes the fixed shortest detour, preserves rejected orders and stops units in distinct cells. | [E01](experiments.md#five-experiments-in-priority-order): capture start and arrival at fixed landmarks, then obstacle and formation trials. Do not equate screen distance with world distance. |
| First deposit and depletion | Run [economy tests](../game/economy_test.gd) with the 12-Food patch. Verify credits of 10 and 2, only on delivery. Repeat with no reachable friendly drop-off and verify zero credit and retained cargo. | E02: record first gathering, departure, arrival and stockpile delta in three trials before considering a timing or credit change. |
| One construction and one queue | Run [production tests](../game/production_test.gd): start with 60 Fiber, place the depot, verify 30 debited, incomplete one tick before its configured build time (135 after tuning) and complete on that tick. Recheck HQ worker training at tick 25, including blocked spawn and refunds. | E03: record the visible cost and progress/completion events. Training would need a separate observed queue trial; a DAT creation field cannot substitute. |
| Combat and research | Run [combat tests](../game/combat_test.gd): 5 damage versus 2 armor gives 3 damage, minimum damage is 1, same-tick lethal exchange removes both, and research completes at 30 ticks only after its prerequisite. | E04/E05: record visible health deltas, intervals and a technology's availability change; do not infer hidden choices. |
| Whole match and controls | Run [skirmish tests](../game/skirmish_test.gd) twice with seed 719. Confirm identical state at every tick and player defeat at tick 423. Use [rendered checks](../README.md#rendered-input-checklist) separately for user-facing feedback. | E05: document only visible opponent events in a fixed three-minute window at the same difficulty and speed between trials. |

## Prioritized follow-up

1. **High — diagnose economy timing only after E02 evidence.** The first
   credit changes training and construction pacing. Keep the 10/2
   prototype regression and do not rebalance from DAT capacity alone.
2. **High — measure responsiveness and path blockage.** E01 can inform
   legacy comparison if available. Independently extend prototype testing
   at Gate 25 to cover shared lanes and rendered command latency; the
   current opposite-lane headless benchmark does not establish either.
3. **Medium — verify construction and training before changing costs or
   clocks.** If E03 and a later queue trial are collected, separate walk
   time, build ticks, debit and spawn timing. Keep the original three-resource
   design and start-only HQ unless the slice scope is explicitly revisited.
4. **Later — test only the combat or opponent discrepancies visible in
   E04/E05.** Preserve the tested upgrade and AI until there is evidence
   of a player-facing problem. Do not reverse engineer or rewrite the
   opponent to chase parity.

Legacy-dependent items are blocked under the file-only decision. The
prototype regression and performance work can continue without claiming
legacy parity. No comparative defect is confirmed; the backlog reserves
fixes for problems the measurements actually establish.

**Post-Gate 8 update:** E01–E03 were later observed ([M8-OBS-001](evidence-log.md#m8-obs-001),
[M8-OBS-002](evidence-log.md#m8-obs-002)). With user approval, the prototype's build
times and gather rate were tuned toward those observations; movement and costs were
not changed. See [post-Gate 8 tuning](status.md#post-gate-8-tuning).
