# Controlled gameplay experiments

These are procedures, not results. E01–E03 were run manually on 2026-12-30.
Results are in [M8-OBS-001](evidence-log.md#m8-obs-001) and the
[observed-mechanics spec](../specs/observed-mechanics.md). E04 and E05
have not been run. Start with **E01 straight movement**, **E02 first resource
delivery**, and **E03 one building**: they can support the first three
mechanic specifications without requiring file extraction or executable analysis.

## Shared setup and measurement

- Use a private, reproducible match or scenario with the same map, starting
  state, faction, difficulty, and game speed. Record the displayed edition/build
  if available. Restore the same starting save or recreate the documented
  state between trials; do not assume reload reproduces random behavior.
- Run three trials of each baseline. For a variation, change only the named
  variable and run three additional trials. Mark interruptions, hidden
  information, failed setup, and incomplete trials explicitly.
- Prefer a local recording showing the cursor, relevant HUD, and action.
  Record actual frame rate if known; otherwise use timestamps. For frame
  captures, use the same visible start/end markers and report a conservative
  interval uncertainty of up to two frames at a fixed frame rate. With manual
  timing, note its resolution and reaction-time limits. Report the individual
  values and their range; do not extrapolate to untested units or conditions.
- Keep raw observations in ignored `local/observations/` if placed in this
  workspace. Record only non-proprietary, minimal measurement summaries and
  evidence references in project documents.

## Five experiments in priority order

| Experiment | Prerequisites and initial state | Actions and capture | Measurement and limits |
|---|---|---|---|
| **E01: Move, detour, formation** | One idle unit and two unambiguous terrain landmarks on a clear route. Hold camera and zoom fixed. For variations use a comparable route with one obstacle, or a small group of identical idle units. | From the same start, issue one move order to the target. For a detour, note when and where the route diverts; for a group, record initial and settled arrangement and arrival order. | Measure first visible movement to first arrival at the marked destination; also record order-to-start when visible. Note failed/unreachable routes separately. Use screen positions only as a relative proxy for spacing at a fixed zoom, not as world units. |
| **E02: Gather and deliver one load** | One idle worker, one known node, one reachable drop-off and a visible starting stockpile. Stop all other income and spending. Record the approximate route and map conditions. | Order the worker to gather once. Capture first gathering, departure, arrival at drop-off, and the stockpile before and after the first delivery; stop the trial there. | Measure first gathering to departure and departure to stockpile change separately. Record the displayed resource delta rather than inferring the internal carry capacity. Note depletion, path interruptions, or unrelated HUD changes. |
| **E03: Place and complete a building** | One idle worker, a fixed build site, sufficient resources, unchanged speed, and no other spending or income. | Issue one build order from the same start. Capture before/after stockpile, acceptance or rejection of placement, first visible progress, and first visible completion. Optional variation: one blocked site with everything else fixed. | Record displayed cost delta and which visible event it coincides with. Measure first visible progress to completion separately from walk time. If worker input or a completion cue is unclear, record the ambiguity. |
| **E04: Combat timing, damage and target choice** | One identical attacker per trial, one comparable stationary target, visible health, and no unrelated damage or healing. Use a second comparable target only for the target-choice variation. | Issue one in-game attack order. Capture at least three visible hit events if the target survives; for the variation, let the unit choose a target without a direct target order and record initial positions. | Compare intervals between visible health changes and health deltas, not animation alone. Report the selected target and starting geometry, not an inferred priority algorithm. Mark rounded or hidden health values. |
| **E05: Prerequisite and opponent-opening observations** | Choose one technology with an observable availability indicator. Hold resources and other prerequisites steady. For the separate opponent subtrial, select an AI-controlled opponent and record difficulty/seed when available. | Capture the tech indicator before and after satisfying one visible prerequisite. In the separate opponent subtrial, do not interact with the opponent; log its visible events for three minutes from first player control at the recorded speed. | Record displayed availability transition and timestamp relative to the prerequisite completion. For the opponent, record sequence and timing of visible events only; hidden actions and decision rules remain unknown. Repeat each subtrial independently. |

## Results template

Copy this once per trial. Use `not visible` or `not measured` rather than
filling gaps from memory.

```text
Experiment (E01-E05) and trial / baseline or named variation:
Edition/build, mode, map or save, faction, speed, difficulty, seed if visible:
Units, starting state, route/site markers, starting HUD values:
Exact orders and any changed variable:
Observed events (timestamp or frame, visible cue, HUD values):
Computed elapsed time or resource/health delta and measurement uncertainty:
Interrupted/failed trial, hidden information, or other caveats:
Private clip/image reference and frame/time range (or manual notes reference):
```
