# Observed mechanics: E01–E03 runtime baselines

These rules come from user-run, manually timed trials in the legacy game
([M8-OBS-001](../docs/evidence-log.md#m8-obs-001)). They describe **visible
behavior under one recorded setup**. They do not cover other units, maps,
speeds or editions. They complement the
[file-derived baselines](file-derived-mechanics.md); they do not replace them.

**Common conditions:** Random Map, Shoreline, Small, Rebel Alliance, Normal
speed, one Easy AI opponent, standard resources, edition/build not visible.
Timing used a manual stopwatch read cumulatively from the order click; the
E02 continuous-cycle timing is the exception and started at a stockpile
increase. Each time includes reaction delay at both presses, so treat an
interval as **±0.5 s** unless stated otherwise. Acceptance bands are the
observed range widened by 0.5 s on each side and rounded outward to 0.1 s.
Distances are user estimates in tiles, not measured world units.

## M1: Straight movement (E01)

- **Input:** One idle Worker, a right-click on a fixed landmark (the base of
  a single tree) about 10 tiles away along a clear, straight route, with the
  camera and zoom fixed.
- **Output:** The worker arrived and stopped **6.00, 6.01 and 6.0 s** after
  the order (trials 3–5). In excluded trial 1, the user described the start
  of movement as "almost instant"; this was not timed.
- **Excluded:** The user suspects that trials 1 and 2 (6.81 and 5.42 s)
  clicked different target points, so they are not baseline values. The
  trials do not establish that the target point caused the difference.
- **Missing observation:** a timed order-to-first-movement interval, which
  needs a recording.
- **Edge cases not observed:** obstacles and detours, groups or formations,
  unreachable targets, other unit types, and orders issued while moving.
- **Acceptance tests (re-observation or comparison):**
  1. Under the common conditions, three repeated orders to the same fixed
     landmark arrive **5.5–6.6 s** after the order.
  2. An original implementation claiming parity for this route length must
     produce an arrival time within the same band; otherwise the difference
     must be documented.

## M2: Gather and deliver (E02)

- **Input:** One Worker gathering carbon from a tree about 5 tiles from the
  Command Center, with no other income or spending.
- **Output:**
  - The displayed carbon stockpile rose by **+10 per delivery** in all
    observed deliveries, including excluded trials.
  - In clean trials from an empty start (trials 4 and 6), the worker started
    chopping 1.31 and 1.27 s after the order. The walking distance to the tree
    was not recorded.
  - In continuous, untouched gathering, deliveries were **22.78, 20.61 and
    20.56 s** apart. The tree differed from the timed trials but was at a
    similar distance from the Command Center.
  - The time from walking away to the stockpile increase was 4.30 and
    4.00 s (trials 4 and 6). Low confidence: the moment chopping ended was
    hard to see.
- **Excluded:** Trials 1–3 and 5 had a different starting distance, an
  uncounted extra delivery, or a worker that started with a partial load.
  Chopping duration alone (A→B) varied from 5.1 to 16.4 s. Because the end of
  chopping is hard to see, these values are not used.
- **Data comparison:** The +10 delivery **matches** the resource capacity of
  10 configured for both carbon-gatherer variants (123 and 218) in both DATs
  ([M8-DAT-004](../docs/evidence-log.md#m8-dat-004)). Their drop-site slots
  are the Command Center and Carbon Processing Center. This is a match
  between configuration and display, not a proof of the runtime rule.
- **Edge cases not observed:** depletion, a closer or farther drop-off,
  other resource types, multiple workers, and gather upgrades.
- **Acceptance tests:**
  1. Under the common conditions, every delivery to the stockpile adds
     exactly **+10 carbon**.
  2. The stockpile increases only when the worker returns to the drop-off,
     not while it is chopping.
  3. In continuous gathering about 5 tiles from the drop-off, the time from
     one delivery to the next is **20.0–23.3 s**.


## M3: Place and complete a building (E03)

- **Input:** One idle Worker, Prefab Shelter (hover cost **25 carbon**), and a
  valid, clear, flat site about 5 tiles away. All other workers were idle.
- **Output:**
  - In all three trials, placement was accepted.
  - The stockpile dropped by **exactly 25 carbon as soon as the placement
    click was made** (A = 0 s), before the worker arrived.
  - The worker reached the site and began building after **2.30, 2.35 and
    2.46 s**.
  - Construction took **13.34, 13.46 and 13.74 s** from the start of building
    to completion. Completion meant the finished model was visible and the
    worker stopped.
  - The stockpile went 320 → 295 → 270 → 245.
- **Data comparison:** Prefab Shelter (ID 70) has an enabled cost of 25 Carbon
  and a creation-time field of 20 in both DATs
  ([M8-DAT-004](../docs/evidence-log.md#m8-dat-004)). The cost matches the
  observed deduction. At **Slow** speed, construction took **20.00, 20.11 and
  20.15 s**, matching that field
  ([M8-OBS-002](../docs/evidence-log.md#m8-obs-002)). That was a separate
  match with the same settings, and each build cost 25 carbon at placement.
- **Edge cases not observed:** invalid or blocked sites, insufficient
  resources, cancellation and refund, multiple builders, and other buildings.
- **Acceptance tests:**
  1. Placing a Prefab Shelter with at least 25 carbon deducts exactly 25
     carbon at placement, not when construction starts or completes.
  2. With one builder, completion follows the start of construction by
     **12.8–14.3 s**.
  3. Walk time is not included in the construction time. A site about 5
     tiles away is reached **1.8–3.0 s** after placement.
  4. At Slow speed with one builder, completion follows the start of
     construction by **19.5–20.7 s**.

## Hypotheses (not established)

- **H-speed:** The DAT records a Worker speed of about 0.8, but the unit is
  not established. If it were tiles per Slow-speed second, then at Normal
  speed (×1.37–1.61) the E01 arrival band of 5.5–6.6 s would imply a route of
  about 6.0–8.5 tiles. The user estimated about 10, but described tile
  counts as rough guesses. Neither the distance nor movement at Slow speed
  was measured.
- **H-build-time (supported for one building):**
  - At Slow, Prefab Shelter construction matched the creation-time field of 20
    seconds.
  - Normal was faster by a factor of 1.49. Accounting for timing uncertainty,
    the factor is 1.37–1.61.
  - Whether that scaling applies to other buildings, to training or to
    movement is untested.
- **H-partial-load:** The time to fill a load depends on the carry level at
  the start rather than being a fixed timer. This is suggested by trial 5, but
  no controlled test was run.
