# Implementation validation matrix

**Date:** 2026-12-31. This matrix grades each subsystem against original-game evidence
([findings](original-game-findings.md)). A passing test does not count as evidence.

| Grade | Meaning |
|---|---|
| **VERIFIED** | Behaviour matches the original, shown by observation or by a value the engine is known to use |
| **PARTIALLY VERIFIED** | Some parts are backed by evidence; others are assumed |
| **UNVERIFIED** | Implemented, with no original evidence for the behaviour (DAT values may still be used) |
| **INCORRECT** | Evidence shows the remake differs from the original |
| **NOT IMPLEMENTED** | Absent, or present only as a placeholder |

**Re-graded 2026-12-31 with the GOG code** ([M37-EXE-005](../evidence-log.md#m37-exe-005),
[findings §4](original-game-findings.md#4-code-findings-from-the-gog-executable-m37-exe-005)).
The Steam exports held no game code ([M37-EXE-002](../evidence-log.md#m37-exe-002),
[M37-EXE-003](../evidence-log.md#m37-exe-003)). The DRM-free GOG executables do, and
their data is identical to the Steam copy ([M37-EXE-004](../evidence-log.md#m37-exe-004)).
"Code" below means that evidence.

## Subsystems

| # | Subsystem | Grade | Evidence for | Gaps and risks | Backlog |
|---|---|---|---|---|---|
| 1 | Simulation timing and game loop | **VERIFIED** (game-time rate) | Code: Slow/Normal/Fast = ×1.0/1.5/2.0, game time = real time × speed. Shelter timed at Slow (M8-OBS-002); Normal ≈ 1.49× observed | The original uses a variable step (clamped to 100 ms); the remake's fixed 0.1 s tick advances game time at the same rate and is a deliberate, deterministic design choice | C-04 (settled) |
| 2 | Unit movement and pathfinding | **PARTIALLY VERIFIED** | Code: DAT speed = tiles per game second, continuous movement (medium) — the remake's conversion matches, and diagonals already cost √2 | The E01 estimate (about 1.7 tiles/s) is not supported by the code; the remake's 1.2 tiles/s at Normal stands. The original collides shapes and resolves blocking by priority, while the remake reserves grid cells; the pathfinder type is unknown. The head-on deadlock (C-21) is remake-only | C-05, C-21 |
| 3 | Combat and damage | **PARTIALLY VERIFIED** | Code: the per-class sum of positive (attack − armour), minimum 1, base-armour fallback — equal to the remake's rule for the records used; reload as a countdown in game seconds | Missing: elevation ×1.25/×0.75, accuracy and miss scatter, splash, the shield pool, the Jedi/Sith defensive modes, float damage. Melee range → 1 cell and the attack frame remain assumptions | C-06, C-22 |
| 4a | Resource gathering | **PARTIALLY VERIFIED** (model differs) | Code: continuous gathering at work rate × task value × productivity; capacity 10; the deposit loses the un-multiplied amount. +10 per delivery and drop sites (E02, DAT) | The remake uses one fixed rate (13 ticks per unit) for every resource and 120 per deposit. The DAT work rates and deposit amounts are not read yet | C-07 |
| 4b | Starting economy | **PARTIALLY VERIFIED** (conflicting) | Photo: 200/200/250/100 (M37-UI-002). Code: engine baseline 200/200/100/100; four resource levels | The amounts per level are not traced; the photo and the code baseline disagree on Ore | C-08 |
| 5 | Buildings and construction | **PARTIALLY VERIFIED** | Code: builders 1 + 0.33(n − 1), equal to the remake's 3t/(n + 2); cost at placement (E03); the Shelter's single-builder time (M8-OBS-002); foundations at 1 HP gaining HP with progress, and the proportional cancel refund (medium), both corrected under C-23 | The refund's rounding is assumed; the Farm is not mapped | C-09 (settled), C-23 (done) |
| 6 | Unit training | **VERIFIED** (queue rules) | Code: payment at queue time and full refund on cancel, as the remake does; training in game seconds; queue limit 15, corrected under C-10 | A blocked exit retries every 5 s (not modelled); rally behaviour is assumed | C-10 (done) |
| 7 | Technology research | **NOT IMPLEMENTED** | — | Only a placeholder upgrade that is not an original technology; there are no ages or tech tree | C-11 |
| 8 | Civilisation mechanics | **NOT IMPLEMENTED** | The Empire and Rebel base records match | No civilisation bonuses, unique units or other civilisations | C-12 |
| 9 | Artificial intelligence | **NOT IMPLEMENTED** (as the original) | Code: the `.per` scripts are inside the data archives; grammar, 114 facts, 52 actions and 144 strategic numbers are named; every matching rule fires each pass | A fixed prototype opener; the rule-evaluation interval is unknown | C-13 |
| 10 | Map and scenario handling | **NOT IMPLEMENTED** (as the original) | Original terrain art. Code: 95 random-map commands; built-in maps in the archives | One fixed 32×32 fixture; no random-map scripts, scenarios or editor | C-14 |
| 11 | Victory and match end | **UNVERIFIED** | Code: five victory modes (standard, conquest, time limit, score, custom), a Monument/Holocron countdown, regicide and deathmatch | Command Center loss as the end condition and the 36,000-tick draw are decisions; the original's elimination rule is not traced | C-15 |
| 12 | Population | **VERIFIED** (training gate) | Code: training waits at the cap or when housing is short; resources are paid at queue time and population only reserved — as the remake does. DAT: Command Center and Shelter +5 each; the photo's cap of 5 (M37-POP-001) | Computer players' queues are cleared at the cap in the original (medium), while the remake's AI waits. The cap option (25–250) is not offered | C-02 |
| 13 | Visibility (fog, line of sight) | **NOT IMPLEMENTED** | Visibility options in S2 | — | C-16 |
| 14 | Rendering and animation | **PARTIALLY VERIFIED** | Original SLPs; the user confirmed the art, patches and draw order | Frame rates, the moment the attack animation plays, the remains duration and the construction-stage rule are assumed | C-17 |
| 15 | Interface | **PARTIALLY VERIFIED** | Original panel art and rectangles (M37-UI-001/002) | The attack and armour shown are a hypothesis; the in-play comparison with the original panel is pending | C-18 |
| 16 | Audio | **PARTIALLY VERIFIED** | Original WAVs, identified by the user by ear | Alert interval and trigger rules are assumed; music and ambient sound are approved but not built | C-19 |
| 17 | Saves and replays | Not applicable | Remake feature | Compatibility with original saves is out of scope | — |

## Documentation

| Item | Grade | Note |
|---|---|---|
| `docs/behavior-comparison.md` | **INCORRECT** (stale) | Describes Fiber/Stone and a generic depot from before Gate 33 (C-01) |

## Summary

- **VERIFIED:** timing (game-time rate and speed multipliers), the population training
  gate and the training queue (limit 15 since C-10). Individual facts are also verified:
  the +10 delivery, cost taken at placement, the builder rule, payment at queue time, and
  the original assets.
- **PARTIALLY VERIFIED:** movement, combat, gathering (model differs), starting economy
  (conflicting), construction (site HP and refunds corrected under C-23), rendering,
  interface, audio.
- **UNVERIFIED:** victory rules.
- **INCORRECT:** the stale comparison document. The training-queue limit (C-10) and
  construction-site hit points and refunds (C-23) were incorrect and are now corrected.
  The earlier movement-speed "possible discrepancy" is withdrawn: the code supports the
  remake's conversion. Movement also has a remake-only head-on deadlock (C-21).
- **NOT IMPLEMENTED:** research, civilisations, original AI, maps and scenarios,
  visibility. The code now documents the AI and map vocabularies needed to build them.
