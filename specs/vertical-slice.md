# First playable skirmish

**Status:** Provisional design for an original RTS, not an engine choice or a
claim of legacy parity. The goal is to finish a solo match against one computer
opponent using original placeholders. All rules are **provisional**; none is
classified as faithful to observation or a deliberate change to observed
behavior because [Gate 8](../docs/status.md#execution-checkpoints) has no trials.
**File-informed** identifies a cue from the
[file-derived baselines](file-derived-mechanics.md), not a runtime finding.
The prototype timing and state transitions below are design choices, not
inferences about the original game.

## Match fixture

- **Provisional:** One 32 × 32 grid map, with a central obstacle, paths around
  it and three mirrored resource patches per side. Both sides use one
  roster: worker, infantry and vehicle; headquarters (HQ), depot, barracks and
  workshop. Each starts with one HQ, three workers and 200 Food, 200 Carbon,
  100 Ore and 0 Nova (Gate 33; Food, Fiber and Stone before). Each starting patch contains 120 of its resource. No hidden map
  information in this slice.
- **Provisional:** Use a 10 Hz simulation clock, independent of presentation,
  with stable entity IDs and a fixed test seed for replays. In a separate
  benchmark fixture, spawn 20 infantry per side in free cells and issue both
  groups move orders across the map. This measures a baseline, not a capacity
  claim or a pass threshold.
- **Acceptance:** Assert the 32 × 32 bounds, exact starts and stockpiles,
  three mirrored patches per side with 120 units each, and a route between
  the two starting areas.
  Replay a fixed command stream twice and compare sorted entity state,
  resources, active orders and the match outcome.

Coordinates are zero-based `(x, y)`, with `(0, 0)` at the top left. The central
obstacle blocks `x=14..17, y=11..20` inclusive. All unlisted cells are open
ground. Mirror the player footprint cells and starting units by `x -> 31 - x`.

| Fixture | Player cells | Opponent cells |
|---|---|---|
| HQ upper-left corner | `(4, 14)` | `(26, 14)` |
| Workers | `(6, 13)`, `(6, 15)`, `(6, 17)` | `(25, 13)`, `(25, 15)`, `(25, 17)` |
| Food, Fiber, Stone patch, respectively | `(4, 10)`, `(8, 13)`, `(4, 20)` | `(27, 10)`, `(23, 13)`, `(27, 20)` |

## Controls and rules

Left click selects one friendly unit or building. Drag selection collects
mobile units only. Right click issues a ground move order, a resource gather
order to selected workers, or an enemy attack order to selected military
units. Other selected units keep their current orders on gather or attack.
Use a selected worker's build panel followed by a ground placement click.
Use a selected building's panel for queue, research and cancel commands; a
selected unfinished site exposes cancel.

| Area | Rule and classification | Acceptance case |
|---|---|---|
| Camera and selection | **Provisional.** Fixed 45° yaw and 35.264° downward tilt; keyboard and screen-edge pan; scroll zoom, bounded to 0.75×–2× with camera focus kept on the map. Drag replaces selection; empty ground clears it. Selected entities have a visible marker. | Manual: pan with a key and at the screen edge in the corresponding direction. Confirm both zoom limits and an unchanged camera angle. Drag across two friendly mobile units and an enemy: only friendly units show markers. Click HQ, then empty ground: show the HQ marker, then none. Automated: assert focus, zoom bounds and selected IDs. |
| Movement | **Provisional; file-informed input.** Right click on ground orders selected mobile units. Use four-neighbor grid paths with stable tie-breaks. Assign distinct reachable cells near the target for group orders. Stop on arrival. A unit that cannot reach an assigned destination keeps its previous order. | On an empty lane, a worker moving four cells takes exactly 16 movement ticks and stops. Add an obstacle and verify the detour; enclose the target and verify the previous order is preserved. Two selected units finish on different cells; unselected units receive no order. |
| Gathering | **Provisional; file-informed input and capacity.** Right click a compatible patch with a worker to gather. Carry at most 10 of one resource. Gather one unit per 13 simulation ticks when adjacent (tuned from the [observed ~20.6 s delivery cycle](observed-mechanics.md); see Evidence). When full or when the patch runs out, deliver to the reachable friendly HQ or depot with the shortest route, resolving ties by entity ID. Credit only on arrival adjacent to the chosen building, then resume if resources remain. Retain the load and wait if no building is reachable. A replacement order does not discard the load; unload it before gathering a different resource. | On a patch with 12 Food, the first trip credits 10 and the second 2, both only at the deposit event. Repeat with no reachable drop site and with a replacement move order: no credit or resource loss. At every tick, remaining patch + carried + credited equals starting quantity when no other spending or income occurs. |
| Construction | **Provisional; file-informed input.** Place a building through a worker's build command. Accept only if every footprint cell is in bounds and clear of obstacles, units, buildings and reserved sites, and the player can afford it. Debit once on acceptance and reserve the footprint. A single adjacent assigned worker advances progress; interruption pauses it until an assigned worker returns. Cancel an unfinished site to release its footprint and refund its cost. | With 60 Fiber, place the 2 × 2 depot and verify one debit of 30 Fiber. After 134 adjacent build ticks it is unfinished; it completes at 135 (the configured build time). An occupied cell or insufficient funds rejects the order without a debit. Interrupt, resume and cancel in separate tests. |
| Production | **Provisional.** HQ trains workers, barracks trains infantry and workshop builds vehicles. Queue up to two units per building; debit on queue acceptance. On completion, spawn on the first adjacent free ground cell in a fixed order; a blocked queue waits for room. Cancel an unspawned order to refund the cost. | Queue a worker at the HQ and verify one spawn at 25 ticks with 20 Food debited. Queue two, then try a third: the third fails without spending. Surround the HQ: the trained unit waits without spawning inside an occupied tile or charging again. |
| Combat and research | **Provisional.** Military units accept attack orders against enemies, and retaliate against enemies in range when idle. Use Manhattan range, integer damage after flat armor (minimum one), and cooldowns in ticks. Resolve all valid hits for a tick before removing defeated units and invalidating their orders. The barracks offers one repeat-proof infantry damage upgrade for 20 Fiber; require a completed workshop and exclude it from the unit queue. Credit the upgrade after 30 ticks, including to surviving infantry. | A 5-damage attack against armor 2 removes 3 HP; armor 5 still loses 1 HP. Verify cooldowns and resolve a same-tick lethal exchange as two deaths. Reject research without a workshop or sufficient funds. After completion, infantry damage increases by one and a second research order cannot spend again. |
| Opponent and result | **Provisional.** AI uses the same legal orders and economy. The three starting workers open on Fiber, barracks construction at `(23, 16)` (then Food), and Stone, respectively. The AI spends only on the barracks and infantry. Idle infantry defend against enemies within five cells of the HQ before advancing in groups of at least three to attack the player's HQ. Break equal choices by stable ID. The starting HQ is not buildable or replaceable. Destroy the opposing HQ to win; lose if yours is destroyed first. Both HQs lost in one tick or 9,000 ticks without a result is a draw. The result is final and orders stop. | On the fixed map with no interference, record a Fiber delivery, a completed barracks, three trained AI infantry and an attack order before tick 600. With an enemy within five cells of the AI HQ, verify that idle AI infantry defend before advancing. Verify win, loss, same-tick draw and timeout in seeded scenarios. Replay a complete match and compare result tick and outcome. |

### Movement implementation notes

The central obstacle, HQ footprints, and resource patches block traversal.
Breadth-first search visits north, east, south, then west; orders and ticks
process IDs in ascending order. Group slots favor leaving a clear cell
between arrivals, with tighter slots as a fallback. This deliberately
trades compactness for access lanes. Each moving worker owns its current
cell and reserves its next one until arrival; other units cannot swap
through it. A replacement order finishes any cell entry in progress.
If a later unit blocks a valid route, it is replanned or waits; this small
slice does not guarantee progress in arbitrary congested chokepoints.
Reissuing a reachable order can clear a jam. Visual interpolation and
picking use the displayed position; neither determines legal cell entry.

### Gathering implementation notes

Worker capacity, gather cadence, starting inventories and initial patch sizes
come from [the prototype map fixture](../game/map.cfg), not the legacy game.
The movement tick commits cell arrivals before the economy tick checks
adjacency, so an arrival can count as the first adjacent gather tick.
Delivery chooses the fewest traversable steps to a friendly drop-off edge,
breaking ties by building ID. Starting HQs and completed depots receive deliveries.
Depleted patches remain visible and block traversal but reject new gather
orders. Ground orders interrupt only the workers whose orders were accepted.
Workers retain cargo when interrupted or waiting for a delivery route.

The economy exposes a detached, JSON-compatible snapshot of stockpiles,
remaining patch quantities, and worker tasks, cargo and partial gather
progress. This covers the economy payload, not a complete save: movement
state, reloading the match and compatibility rules are deferred to Gate 24.

### Construction and production implementation notes

The [prototype production rules](../game/rules.cfg) define costs, timings
and footprints; the depot, barracks and workshop all occupy 2 × 2 cells.
Placement temporarily reserves the footprint before checking funds and
rolls the reservation back if funds are insufficient. An accepted site
debits once. It advances only with its assigned worker idle and adjacent;
accepted move or gather orders take that worker off the site. Right-click a
friendly unfinished site with a worker selected to assign or reassign work.
Canceling a site refunds its configured materials and frees its footprint.

Each building trains one unit at a time. A finished queue entry tries the
footprint perimeter clockwise from the north edge's west end and waits if
every cell is blocked. Queuing debits once; canceling an unspawned entry
refunds it.

### Combat and research implementation notes

Only infantry and vehicles attack. An ordered unit approaches until it is in
Manhattan range; idle military fires on the nearest enemy in range, using
entity ID to break ties. Buildings and workers can be targeted but do not
shoot. Range does not require line of sight; the placeholder hit effect does
not drive damage. Completed and unfinished buildings both have the
configured HP. All valid hits are accumulated and applied before any
defeated entities are removed. A destroyed worker loses its cargo and
releases occupied and reserved cells. A destroyed building frees its
footprint and loses pending production or research without a refund;
destruction is distinct from a player cancellation.

The barracks upgrade spends 20 Fiber and takes 30 ticks alongside the unit
queue. A complete friendly workshop is required when the order is accepted.
Completion increases infantry damage by one for the entire side, including
surviving infantry. The prerequisite is checked on acceptance, not again
at completion. All rules are original provisional values in
[the rules fixture](../game/rules.cfg).

### Opponent and result implementation notes

The [skirmish](../game/skirmish.gd) owns initial entity IDs, the fixed tick
order (opponent decisions, movement, economy, production, combat, result)
and accepts the same legal commands from the player and opponent.
The three opposing workers start on Fiber, barracks and Stone; the builder
switches to Food on completion. The opponent queues one infantry at a time
and sends groups of at least three. A nearby threat takes priority over
advance orders for idle infantry. It does not replace lost workers;
destroying its builder can disrupt the opening.

Losses of both HQs are evaluated after the complete combat tick. A terminal
result freezes simulation and rejects further orders. The opponent does
not use randomness. Headless replay seed 719 determines a non-combat player
command, not opponent logic. The [measured skirmish](../docs/status.md#skirmish-checks)
is not evidence of original-game AI or balance.

## Starting balance fixtures

These are **provisional** prototype-only values. Keep them in original data
definitions rather than embedding them in input or rendering code.

> **Superseded in Gate 33:** costs and build or training times now come from the
> original data, with Fiber renamed Carbon, Stone renamed Ore and Nova added. See
> [faction-mapping.md](faction-mapping.md). The cost table below records the earlier
> prototype values; the HP and combat table is still current. The skirmish
> acceptance bound moved from tick 600 to tick 1,500.

| Definition | Cost | Size or spawn time |
|---|---|---|
| HQ | Starting building only | 2 × 2 |
| Depot | 30 Fiber | 2 × 2, 135 build ticks |
| Barracks | 40 Fiber | 2 × 2, 169 build ticks |
| Workshop | 50 Fiber + 30 Stone | 2 × 2, 203 build ticks |
| Worker | 20 Food | 25 ticks |
| Infantry | 20 Food + 10 Fiber | 35 ticks |
| Vehicle | 30 Fiber + 20 Stone | 50 ticks |

| Unit | HP | Armor | Damage | Range (cells) | Cooldown (ticks) | Ticks per cell |
|---|---:|---:|---:|---:|---:|---:|
| Worker | 15 | 0 | - | - | - | 4 |
| Infantry | 30 | 1 | 5 | 2 | 10 | 3 |
| Vehicle | 55 | 2 | 8 | 3 | 15 | 5 |

Use 100 HP for the HQ and 50 HP for other buildings, zero building armor, and
no building attacks. Distance to a building is the minimum distance to any
cell in its footprint. One research order can run alongside infantry
production. The worker's 20 Food cost and 25-tick training
time are original test values, not mapped from the legacy cost or duration.

Build times and the gather rate were tuned after Gate 8. Before tuning they were Depot 40,
Barracks 50, Workshop 60 and one unit per five ticks.
- **Build times:** the Depot is set to 135 ticks (13.5 s at 10 Hz), the centre of the
  [observed Normal-speed Prefab Shelter build](observed-mechanics.md) (13.34–13.74 s).
  Barracks and Workshop keep their original ratios (×3.375). The Depot is the prototype's
  nearest analog to that building, not a legacy equivalent.
- **Gather rate:** 13 ticks per unit fills a 10-unit load in about 13 s. That is the observed
  ~20.6 s delivery cycle minus an estimated ~4 s walk each way. The walk split is a
  medium–low confidence estimate.
- **Movement:** ticks per cell are unchanged because observed tile distances are user
  estimates.

## Evidence and exclusions

| Requirement | Evidence or decision | Limit |
|---|---|---|
| Destination order (E01) | [Bundled manual](../docs/evidence-log.md#m3-doc-001) documents the input. [Worker DAT](../docs/evidence-log.md#m2-dat-002) has a speed field. | No conversion from DAT speed to cells or ticks. Routing and selection semantics are provisional. |
| Gather order, capacity and deposit (E02) | [Manual](../docs/evidence-log.md#m3-doc-001) and [base forage configuration](../docs/evidence-log.md#m2-dat-003) back the gather input, carry-capacity setting and two building roles. [M8-OBS-001](../docs/evidence-log.md#m8-obs-001) observed +10 per delivery, credit only on return, and a ~20.6 s cycle at Normal. | The three-resource economy, delivery priority and walk/gather split are original decisions. The 13-tick gather rate is tuned from the observed cycle, not a measured per-unit rate. |
| Build order and costs (E03) | [Manual](../docs/evidence-log.md#m3-doc-001) supports valid-site building orders; [DAT](../docs/evidence-log.md#m2-dat-002) shows cost and time fields. [M8-OBS-001](../docs/evidence-log.md#m8-obs-001) and [M8-OBS-002](../docs/evidence-log.md#m8-obs-002) observed debit at placement and shelter build times. | Prototype costs, footprints and cancellation are original. Build ticks are scaled from one observed building; other buildings are not measured. |
| Camera, selection, queue semantics, combat (E04), research and AI (E05), result | Provisional first-slice design. | No legacy fidelity claim or measured performance. |

Out of scope: campaigns, multiplayer, multiple factions or maps, fog of war,
advanced formations, multiple builders on one site, advanced AI, exact legacy
balance, and all original-game code, art, sound, maps and archives. Save/load
and polished visuals are later milestones. No installation, engine project,
platform commitment or distribution is authorized by this specification.
