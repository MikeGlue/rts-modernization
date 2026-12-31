# File-derived mechanics: first three baselines

These rules combine the bundled base-game manual and selected DAT
configuration from the inventoried Steam copy. They are **not** gameplay
measurements or proof of runtime parity. Page numbers are one-based PDF positions. See
[M3-DOC-001](../docs/evidence-log.md#m3-doc-001) for the hash, page-finding
commands, and verification limits.

| Mechanic | File-supported rule | Acceptance case for a future original implementation | Not established by these files |
|---|---|---|---|
| Straight movement (E01) | With a movable unit selected, right-click a destination to order it to move there (manual p. 24). Worker ID 118 has a configured DAT speed of approximately 0.8. | On an unobstructed test map, select an idle movable unit and issue a destination order. Verify that only the selected unit receives that order and that it progresses toward the target. | Observed speed and scale, arrival tolerance, obstacle routing, formation spacing, and orders on non-ground targets. |
| Resource gathering (E02) | With a worker selected, right-click a resource target to gather (manual pp. 8–9, 13). In the base DAT, [forage variant 120](../docs/evidence-log.md#m2-dat-003) has a berry-class gather task, a configured resource capacity of 10, and drop-site slots for Command Center and Food Processing Center. The task declares berries as input and Food as output. | Issue a gather command on a compatible berry node. Verify the configured forage capacity and that both named building types are eligible deposit targets. Do not assert automatic return or when the stockpile increments. | Effective capacity after modifiers, return conditions, priority among eligible buildings, gathering and delivery timing, and behavior after depletion. |
| Building placement (E03) | Select a worker, choose a building in its build commands, and choose a valid site (pp. 8–10, 12). An invalid site is not buildable (p. 8). Command Center ID 109 lists 275 Carbon and 100 Ore, and a creation-time field of 100. | With a worker, sufficient resources, and a valid site, issue a build order and verify the site enters construction. Repeat with an invalid site and check that nothing is placed. | Debit timing, collision/placement footprint rules, progress rate, builder scaling, and elapsed completion time. |

The [Worker and Command Center records](../docs/evidence-log.md#m2-dat-002)
were checked in both DATs. The [forage task](../docs/evidence-log.md#m2-dat-003)
was checked only in the base DAT. Do not generalize these findings to other
variants or treat them as measured behavior.
