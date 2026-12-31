# Existing implementation audit

**Date:** 2026-12-31 (audit only; no source code was changed). This audit records what
the remake implements now, the decisions behind it, and where those decisions lack
original-game evidence. The verdict for each subsystem is in the
[validation matrix](implementation-validation-matrix.md).

## Repository state

| Item | Value |
|---|---|
| Commit | `1aa6f6b` (the only commit; nothing since has been committed, by the user's choice) |
| Working tree | `docs/HANDOFF.md` modified (the user's edits). Untracked: `.github/`, `.gitignore`, `README.md`, `docs/`, `game/`, `specs/`, `tests/`, `tools/` |
| Ignored | `local/` (evidence, tools, the Ghidra project) and `game/content/` (imported original assets) |
| Engine | Godot 4.8, GDScript; tools in standard-library Python 3 |
| Progress | Gates 0–36 passed; Gate 37 step 1 (original bottom panel) done ([status](../status.md)) |

## Architecture

There is one deterministic simulation and a separate presentation layer.

- **Simulation**, ticked at a fixed 10 Hz (`bootstrap.gd:32`). `skirmish.gd` owns the
  match and advances these in order each tick: the opponent script, `movement`,
  `economy`, `production`, `combat`, then the victory check (`skirmish.gd:83`). Every
  order goes through `skirmish.gd` and is recorded for replay and saves.
- **Speed** changes only how often the simulation ticks: Slow ×1.0, Normal ×1.5,
  Fast ×2.0 (`bootstrap.gd:33–35`).
- **Rules data** live in `game/rules.cfg` (values from the DAT) and `game/map.cfg`
  (the fixed map), loaded by `production_data.gd` and `map_data.gd`.
- **Persistence:** `match_store.gd` saves an order log plus checksums. A save is bound
  to the SHA-256 of `map.cfg` and to a simulation version (4).
- **Presentation:** `bootstrap.gd` (scene, input, camera, selection), `art/`
  (original SLP sprites and fallbacks), `audio/sound_board.gd` (original WAVs),
  `hud/original_panel.gd` (original bottom panel), `field_hud.gd` and
  `view_controls.gd`.
- **Content pipeline:** `tools/import_content.py` reads the user's DRS/SLP/WAV/DAT files
  into ignored `game/content/`. `asset_source.gd` loads them, and the game runs with
  fallbacks when they are absent.

This architecture is sound and is kept. Every correction in the
[backlog](correction-backlog.md) fits within an existing module.

## Subsystems as implemented

| Subsystem | Files | Current behaviour | Basis |
|---|---|---|---|
| Timing and loop | `bootstrap.gd`, `skirmish.gd` | 10 ticks per second at Slow; DAT seconds × 10 = ticks | One Shelter timing (M8-OBS-002); the multipliers are assumed |
| Movement | `movement.gd` | Dijkstra over 8 directions without corner-cutting; paths straightened into lines; each unit owns one cell and claims the next; ticks per cell = 10 / DAT speed | Speeds from the DAT; the routing model was designed for the remake |
| Combat | `combat.gd`, `production_data.gd` | DAT hit points, range, reload and class pairs. Damage = Σ max(0, attack − armour) over the classes both sides list, minimum 1. Melee range 0 → 1 cell. Workers attack only when ordered. The Command Center does not shoot | Data from the DAT; the formula is a hypothesis taken from AoE II |
| Economy | `economy.gd`, `map.cfg` | Four resources. Carry 10. One gather rate (13 ticks per unit) for every resource. 120 per deposit. Drop at the Command Center or the matching centre. Start 200/200/250/100 | Capacity and drop sites from the DAT; rate tuned to E02; deposit size assumed; start from one photo |
| Construction | `production.gd` | DAT costs and times; cost taken at placement; n builders work at 3t/(n+2); cancel and refund | Cost timing observed (E03); multi-builder rule from AoE II |
| Training | `production.gd` | DAT costs and times; queue limit 2 | Values from the DAT; queue limit invented |
| Research | `production.gd`, `rules.cfg` | One placeholder "infantry upgrade" (+1 pierce attack, 20 Carbon, 30 ticks) | Not an original technology |
| Civilisations | `rules.cfg`, `faction-mapping.md` | Empire versus Rebel with identical, mapped records; no civilisation bonuses or unique units | The DAT's Empire and Rebel values match; the other civilisations are absent |
| AI | `skirmish.gd:202` | Fixed script: gather two resources, build a Troop Center, train infantry, defend the base, attack once it has 3 | A prototype opener, not the original `.per` AI |
| Map and scenario | `map.cfg`, `map_data.gd` | One fixed 32×32 map, one deposit of each resource per side, one obstacle; win or lose when a Command Center falls; draw at 36,000 ticks | Fixture designed for the remake |
| Population | — | No cap | The photo shows a cap of 5 (M37-UI-002) |
| Visibility | — | No fog of war or line of sight | — |
| Rendering and animation | `bootstrap.gd`, `art/` | Original SLP sprites and terrain; sorted by foot position; animation frame order and the 5 s remains are assumptions | The user confirmed the art and draw order |
| Interface | `hud/original_panel.gd`, `field_hud.gd` | Original bottom panel, resource read-out, selection details including enemies | Original art and layout; the attack and armour shown are a hypothesis |
| Audio | `audio/sound_board.gd` | Original unit sounds and the three alerts identified by ear; the under-attack alert at most once per 200 ticks | The user's listening; the interval is a decision |
| Saves and replays | `match_store.gd` | Order-log saves with checksums | Remake feature; no original comparison needed |

## Assumptions made without original-game evidence

Each is already labelled as a hypothesis or decision in the code or the specs; this list
gathers them.

1. The 10 Hz clock equals Slow, and Normal and Fast are ×1.5 and ×2.0
   (`bootstrap.gd:35`).
2. The damage formula (`production_data.gd` `damage()`) and the panel's attack and
   armour (`combat.gd:100–127`).
3. The multi-builder rate (`production.gd:8–10`).
4. The movement model and the DAT speed unit (`movement.gd`).
5. One gather rate for all resources and 120 per deposit (`map.cfg`).
6. Training queue limit 2 (`rules.cfg:7`).
7. Melee range 0 → 1 cell; workers attack only when ordered; the Command Center does
   not shoot (`faction-mapping.md`, Decisions).
8. The match ends when a Command Center falls; draw at 36,000 ticks
   (`skirmish.gd:9–10`).
9. Alert interval of 200 ticks; remains last 5 s (`bootstrap.gd:38–42`).
10. The infantry upgrade (`rules.cfg:117`).
11. The opponent script (`skirmish.gd:202`).

## Automated tests

- **Python:** 64 `unittest` tests for the tools (inventory, DRS/SLP/DAT readers,
  importer). They use synthetic files.
- **Godot:** 11 headless suites run by `local\scratch\run.ps1`: smoke, movement,
  economy, production, combat, skirmish, controls, save, presentation, content and
  performance. `draw_order_test.gd` runs on its own. All pass. Performance is
  sometimes flaky under load (known).
- **Scope:** the tests prove the remake behaves as **specified**, including the
  configured DAT values. Apart from the E03 cost timing and the +10 delivery, they do
  not prove the original behaves the same way. Several tests encode hypotheses: the
  damage results, 3t/(n+2) and the queue limit. When evidence arrives, those tests will
  change with the rule.

## Documentation found to be stale

- `docs/behavior-comparison.md` predates Gate 33. It still lists the prototype's
  Fiber/Stone resources and a generic depot. It must not be read as current; see
  backlog item **C-01**.
