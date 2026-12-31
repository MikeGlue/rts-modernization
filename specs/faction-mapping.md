# Faction mapping (Gate 33)

**Status:** Applied to the prototype rules on 2026-12-31. The source is
`genie_x1.dat` in the user's separate local copy, read by
[dat_catalog.py](../tools/dat_catalog.py) ([M33-DAT-001](../docs/evidence-log.md#m33-dat-001)).
This document records which original records the prototype's roles use and how
values are converted. Resources, costs and times have come from the original since
Gate 33. Gate 36 adds hit points, speeds, ranges, reloads and attack/armour classes
(below), plus the four resource processing centres and a Nova deposit. The gather
rate and the infantry upgrade are still prototype placeholders.

## Sides

| Prototype side | Original faction | Icon set | Basis |
|---|---|---|---|
| Player (side 0) | Galactic Empire (`EMPIRE`) | 1 | Chosen by the user. |
| Opponent (side 1) | Rebel Alliance (`REBEL`) | 3 | Chosen by the user. |

Both factions have the same costs, creation times, hit points and speeds for
every mapped record (observed). Their graphics differ. Other fields, such as
attacks and armour, were not compared between the factions.

## Roles

| Prototype role | Original record (unit ID) | Notes |
|---|---|---|
| HQ | Command Center (109, `BLDG-MAIN1`) | Start only; not buildable in the prototype. |
| Food, Carbon, Ore and Nova Centers | Processing centres: Food 68, Carbon 562, Ore 584, Nova 323 | Each accepts only its resource (observed drop sites, below). Placeholder art. |
| Barracks | Troop Center (87, `BLDG-TRAINRANGE1`) | Trains Troopers (observed train location 87). |
| Workshop | Mech Factory (101, `BLDG-TRAINMOUNT1`) | Trains Strike Mechs (observed train location 101). |
| Worker | Worker (118, `UNIT-WORKERA2`) | Trained at the Command Center (train location 109). |
| Worker gather art | Forager job (120, `UNIT-WORKERA5`) | One gather pose for every resource (decision). |
| Infantry | Trooper: Empire 307, Rebel 282 | Train location 87. |
| Vehicle | Strike Mech: Empire 469, Rebel 475 | Train location 101. |
| Sounds | Each piece's created, selection, move (+65) and order (+63) sounds; weapon from the projectile graphic; death from the dying graphic | Worker orders use the job voice (`OBLA?-J`). Items are filtered by civilisation. See [M35-SND-001](../docs/evidence-log.md#m35-snd-001). |
| Shelter | Shelter (70) | Houses 5 (the Command Center also houses 5). Hotkey `H` provisional. See [M37-POP-001](../docs/evidence-log.md#m37-pop-001). |
| Not mapped yet | Farm (50), Farmer (259), Carbon, Ore and Nova jobs (123, 124, 579) | The jobs' drop sites are applied; their art and gather rates are not. |

## Resources

| Index | Original | Prototype before Gate 33 |
|---|---|---|
| 0 | Food | Food |
| 1 | Carbon | Fiber |
| 2 | Ore | Stone |
| 3 | Nova | (none) |

The map has one deposit of each resource. The Nova deposit at cell (2, 17), and its
mirror, is a **design placement** (decision); the original map placement is unverified.
The DAT starting resources are 0, so the starting stockpile of 200 Food, 200 Carbon,
100 Ore and 0 Nova is a **design value**, not an observation.

## Converted values

Times use **DAT seconds × 10 = ticks** at the prototype's 10 Hz clock.

| Role | Original cost | Original time | Prototype rule |
|---|---|---|---|
| Each processing centre | 100 Carbon | 30 s | 300 build ticks |
| Barracks | 160 Carbon | 50 s | 500 build ticks |
| Workshop | 180 Carbon + 25 Ore | 45 s | 450 build ticks |
| Worker | 50 Food | 25 s | 250 train ticks |
| Infantry | 25 Food + 35 Carbon | 16 s | 160 train ticks |
| Vehicle | 50 Food + 100 Carbon | 30 s | 300 train ticks |
| HQ | 275 Carbon + 100 Ore | 100 s | Not applied (start only) |

The values are in [rules.cfg](../game/rules.cfg). The infantry upgrade (20 Carbon,
30 ticks) is a placeholder, not an original technology.

### Combat and movement (applied in Gate 36)

| Field | Worker | Trooper | Strike Mech | Conversion |
|---|---|---|---|---|
| Hit points | 40 | 30 | 80 | Direct |
| Speed (tiles/s) | 0.8 | 0.55 | 1.5 | ticks per cell = 10 / speed (12.5, 18.2, 6.7) |
| Range (tiles) | 0 | 3 | 6 | Direct; melee range 0 becomes 1 cell (decision) |
| Reload (s) | 2.0 | 2.0 | 1.75 | seconds × 10 ticks, rounded up (20, 20, 18) |
| Attacks and armours | DAT class/amount pairs | | | Copied as `Vector2i(class, amount)` |
| Carry capacity | 10 | - | - | Already 10 in the prototype |

Buildings use their DAT hit points and armours: Command Center 2,500, Troop Center
1,500, Mech Factory 2,500, processing centres 1,000 and Shelter 800 (25 Carbon, 20 s).
Not mapped yet: Farm 480 (50 Carbon, 15 s).

**Damage rule (hypothesis, medium).** For each armour class on the target that the
attacker also has, add max(0, attack − armour); classes the target lacks are ignored
and the total is at least 1. This is the commonly described Genie rule; the SWGB
engine was not observed applying it. It gives Trooper→Trooper 7, Trooper→Mech 2,
Mech→Trooper 19, Mech→Mech 1, Worker→Worker 3, and 1 against buildings for both
soldiers. The prototype's infantry upgrade adds 1 to class 3; it is not mapped to an
original technology.

**Decisions (reversible defaults).** Workers attack only when ordered. The Command
Center does not shoot (its original attack may depend on garrisoned units). Siege
units come later. The skirmish ends in a draw at 36,000 ticks (60 minutes at Slow);
whether the original skirmish has a default limit is unverified.

### Drop sites (observed in Gate 36)

Each gather job's first task (group 1, capacity 10) names two drop sites, read from
`genie_x1.dat` with [probe_dat_records.py](../tools/probe_dat_records.py). The same
pair appears in all 9 copies of each job.

| Job (unit ID) | Drop sites | Prototype rule |
|---|---|---|
| Forager (120), Farmer (259) | Command Center 109, Food center 68 | HQ or Food Center |
| Carbon (123) | 109, Carbon center 562 | HQ or Carbon Center |
| Ore (124) | 109, Ore center 584 | HQ or Ore Center |
| Nova (579) | 109, Nova center 323 | HQ or Nova Center |
| Worker base (118) | none (−1, −1) | Not used for gathering |

So the Command Center accepts every resource, and each centre accepts one. Whether the
engine uses only these two fields was not observed.

### Alerts (Gate 36)

The DAT sound table (1,430 entries) has no alert sounds. Its generic entries are unit
create (1), `BUILD.wav` (2), select (3), move (4), command (5), garrison (10), ungarrison
(11) and building select (12). The interface archives hold 52 WAVs that the DAT does not
reference ([M36-SLICE-001](../docs/evidence-log.md#m36-slice-001)). The user identifies
them by listening.

| Alert | Trigger in the prototype | Original sound |
|---|---|---|
| Construction complete | Your building finishes | `INTERFAC.DRS` WAV 50330 (identified by the user by ear, 2026-12-31) |
| Research complete | Your research finishes | `INTERFAC.DRS` WAV 50324 (identified by the user by ear, 2026-12-31) |
| Under attack | An opponent hits your unit or building; at most once per 200 ticks | `INTERFAC.DRS` WAV 50316 (identified by the user by ear, 2026-12-31) |

The original alert interval, and whether an alert plays when the event is on screen, are
unverified.

## Hypotheses

- **Game speed (medium).** DAT times are seconds at the original's Slow speed. The
  user's Slow Shelter builds took 20.00–20.15 s against the DAT's 20 s, and Normal
  was about 1.49× faster ([M8-OBS-002](../docs/evidence-log.md#m8-obs-002)). The
  prototype's 10 ticks per real second therefore plays like Slow. One building type
  was timed; no unit training was timed.
- **Faction graphics (medium).** Task graphics have no SLP of their own. Each has
  siblings named `<name>-C1` … `-C8`, and the prototype picks `-C<icon set>`. This
  gave the expected droid for both factions and matched `GENIE.DAT`, but the engine
  rule was not observed.

- **Several builders (medium).** n adjacent builders finish a site in 3t/(n+2) of
  its DAT time t, as reported for the Genie engine in Age of Empires II
  ([M36-BLD-001](../docs/evidence-log.md#m36-bld-001)). Not timed in this game; two
  workers on a Slow Shelter should take about 15 s.
- **Original art (medium).** Construction graphics' three frames are stages in frame
  order; a layered graphic runs for its longest layer; Ore is OBJ-MINERAL (pink) and
  Nova OBJ-BULLION (green). The attack animation playing at the hit, and remains
  lasting 5 s, are assumptions ([M36-ART-001](../docs/evidence-log.md#m36-art-001)).
  The slice's Food patch is OBJ-FOODCRT (fruit tubs) and its Carbon patch is OBJ-CARBONA2
  (crystal rock). Both are original objects, chosen over the forage bush and the trees
  because they read as Star Wars ([M36-ART-002](../docs/evidence-log.md#m36-art-002)).
- **Displayed attack and armour (low).** The panel shows attack as the larger of the
  class 4 (melee) and class 3 (pierce) attack amounts, and armour as class 4/class 3,
  as Age of Empires II does. The DAT may hold separate displayed values; Gate 37
  should compare the panel with the original.

## Open questions

- Where should Nova appear on the map, and what is the original starting stockpile
  for a standard game? The DAT does not hold it.
