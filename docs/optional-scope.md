# Optional modes decision

**Superseded in scope on 2026-12-31:** the user requires every original feature, so
campaigns, scenarios, the editors and multiplayer are now required, in Gates 53–56 of the
[roadmap](roadmap.md). The technical tradeoffs below still guide those gates. The
order still holds: the single-player skirmish comes first.

**Recommendation:** Keep the next milestone single-player. First complete
the private skirmish build, resolve its release blockers, and collect playtest
evidence. Do not implement campaigns, scenario scripting, or multiplayer
until the user separately approves a scoped milestone.

## Tradeoffs

| Candidate | Cost and architectural impact | Testing and distribution |
|---|---|---|
| Data-only scenarios | Smallest follow-on. Parameterize the starting fixture and objectives before adding any executable scripting. Keep the simulation authoritative; define a versioned schema and a small set of objective events. | Test invalid data, objective order, saves against the same scenario, and normal skirmish compatibility. Author new maps and objectives. No legacy map conversion or copied campaign layout. |
| Scripted scenarios and campaigns | Larger, ongoing content effort. Needs bounded triggers and condition ordering, mission transitions, progression, failure/retry UX and save compatibility. Build a constrained data interpreter only if the schema cannot express tested objectives. | Each mission needs success, failure and resume cases plus progression tests. New stories, audio, art and any user submissions need independent provenance and distribution review. Avoid general-purpose script loading until explicitly designed and approved. |
| Deterministic lockstep | Lower bandwidth and leverages existing tick-indexed commands. Requires synchronized rules, input delay, a deterministic start, stable iteration and RNG ownership, and an agreement protocol for pause, disconnect and desynchronization. | Test across supported builds and machines, reordered/delayed input, reconnect and replay equality. Lockstep peers know simulation state; it is not a robust way to hide information. Session identity, connections and distribution still need review. |
| Authoritative server | Highest initial and ongoing cost. Retains tick rules on a trusted host but adds client snapshots, command ownership, latency handling and reconnection. Clients can interpolate snapshots without exact replay; any predicted commands need reconciliation against the authoritative tick. | Add compatibility, latency and bandwidth tests, server load and recovery checks, and operating and privacy requirements. No hosting or collection of player information is approved. |

[Skirmish replay tests](../game/skirmish_test.gd) demonstrate repeatable outcomes
on the local setup. The [save format](../README.md#save-and-resume-a-skirmish)
depends on the same simulation revision and original prototype data. Neither
is evidence of cross-platform determinism, netcode readiness, server
capacity, or permission to distribute content.

## Phased backlog

1. **Finish the skirmish first.** Package and validate the private build.
   Use observed usability and performance problems to prioritize improvements.
   Do not add a scenario format, scripting engine, campaign menu or network
   dependencies in this milestone.
2. **If single-player expansion is approved**, ship one original data-only
   scenario internally. Require deterministic pass/fail objectives and a
   save/reload smoke. Only then decide whether scripting is necessary; a
   campaign needs an individually approved story, art and testing budget.
3. **If multiplayer is approved**, compare a private two-client lockstep
   experiment with an authoritative host using measured command delay,
   replay divergence and reconnection. Lockstep is the lower-cost experiment
   for trusted peers; prefer an authoritative server if adversarial play or
   information hiding becomes a real requirement. Do not commit to a
   transport, cloud service, or public infrastructure before the comparison.
4. **Before wider distribution**, review all asset and dependency rights,
   user-created content and privacy obligations, and any hosting cost.
   Obtain separate approval for packaging or publishing optional modes.
