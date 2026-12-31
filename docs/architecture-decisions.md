# Architecture decisions

The [engine and simulation boundary](#engine-decision) are approved for the
first slice. Distribution scope is not approved.

## Executable analysis: no-go for the first slice

**Updated 2026-12-31:** the user authorised executable analysis so that no original feature
is lost. The Steam executables appear to be DRM-wrapped ([M36-EXE-001](evidence-log.md#m36-exe-001), medium confidence),
so they will not be decompiled: removing the wrapper would bypass a technical protection.
Code analysis is allowed only on a copy that has no DRM, with any decompiler installed only
after the user approves it. It produces behaviour notes under ignored `local/`, never copied
code. The game is then written independently from those notes. The rest of this section
records the original first-slice decision.

The [header check](format-notes.md#bounded-signature-check) already identifies
both samples as x86 PE32. That is not evidence that Ghidra is installed,
compatible with the host, or necessary. Do not install or run it for this
slice. The provisional assumption is an original playable skirmish, not
exact legacy runtime fidelity; revisit the decision if that scope changes.
An import-only PE check would require no installation but would not answer
the behavior questions. Ghidra setup is not proportionate to these gaps
while the slice can use explicitly provisional rules.

Ranked by impact on the first three commands. Analysis difficulty is an
estimate based on behavioral scope, not examination of executable code.

| Priority | Unresolved question | Value and difficulty | Lower-risk alternative |
|---|---|---|---|
| 1 | On a normal forage order, what triggers the first delivery and when does the stockpile change? | High value for economy fidelity; high analysis cost because it spans worker state, movement and stockpile accounting. | [The DAT](evidence-log.md#m2-dat-003) establishes task and drop-site configuration but not the trigger. Specify the new game's trigger explicitly; [E02](experiments.md#five-experiments-in-priority-order) would test legacy behavior if runtime evidence becomes available. |
| 2 | Which event charges construction cost, and how long does one builder take? | Medium value; placement, progress and game speed make the timing hard to isolate statically. | Preserve the documented build order as a reference and use an explicit debit event and original timing. E03 would distinguish legacy alternatives. |
| 3 | What are the legacy movement units, route tie-breaks and formation offsets? | Low value for a tiny first map; exact fidelity would require tracing routing and movement together. | The manual establishes destination orders, and the DAT supplies a speed field. Specify and test an original grid rule instead of inferring a unit conversion. |

Other economy and placement edge cases, combat, technology and AI are
provisional for the slice; use structured records or observation first if
fidelity for any of them becomes required.

Revisit only if a later fidelity requirement makes question 1 necessary, and
neither structured data nor a controlled observation can answer it. Any
proposal must verify current tool requirements and obtain explicit approval
first. Confirm which executable corresponds to the target behavior; the
names alone do not prove the roles. Use static, read-only work on a separate
ignored copy, without executing the binary or attaching a debugger. Stop if
packing or DRM obstructs inspection; do not bypass it. Keep raw notes and
payloads private, do not send them to external services, and record only
behavior-level findings in Git. Static analysis would not substitute for
Gate 8 observations.

## Engine decision

**Approved 2026-12-30:** [Godot 4.8 stable](https://godotengine.org/download/archive/4.8-stable/),
standard editor, with GDScript and an orthographic 3D view using primitive
placeholders. The user replied “I approve.” to the recommendation and the
simulation boundary below. This covers creating the project, not downloading
or installing the editor. Release and support pages were checked on
2026-12-30. The [first slice](../specs/vertical-slice.md) needs one small
32 × 32 map and a 40-unit benchmark, not a large content pipeline. The camera
can use the specified angle directly; plain primitives avoid buying or
producing models for the first check. A 2D isometric tilemap is also viable,
but would need to reproduce the projection and handle picking and depth order
in 2D. Neither choice establishes performance.

| Consideration | Godot 4.8 | [Unity 6.3 LTS](https://unity.com/releases/unity-6/support) |
|---|---|---|
| Rendering | [Orthographic 3D camera](https://docs.godotengine.org/en/4.8/classes/class_camera3d.html) or [2D TileSets](https://docs.godotengine.org/en/4.8/tutorials/2d/using_tilesets.html). | [Orthographic camera](https://docs.unity.com/en-us/engine/6000.3/manual/cameras/overview) or [isometric tilemaps](https://docs.unity.com/en-us/engine/6000.3/manual/unity2d/tilemaps/isometric-tilemap/create-isometric-tilemap). |
| Language and coding tools | GDScript works with the standard editor, including [external editor support](https://docs.godotengine.org/en/4.8/tutorials/editor/external_editor.html). Godot C# would require the .NET editor and [additional prerequisites](https://docs.godotengine.org/en/4.8/tutorials/scripting/c_sharp/c_sharp_basics.html). | [C# scripting](https://docs.unity.com/en-us/engine/6000.3/manual/scripting) is a reason to choose Unity if C# is preferred. [Copilot documents C# suggestions](https://docs.github.com/en/copilot/how-tos/copilot-in-your-ide/copilot-for-common-tasks/get-ide-code-suggestions); we did not compare suggestion quality or test either workflow. No separate Unity AI package is needed. |
| Licensing | [MIT](https://godotengine.org/license/); preserve the required notices if redistributing the engine. | [Personal](https://unity.com/products/unity-personal) is free for eligible users under its revenue and funding terms. [Unity canceled the Runtime Fee](https://unity.com/blog/unity-is-canceling-the-runtime-fee). Confirm eligibility and terms before distribution. |
| Headless checks | The [command line](https://docs.godotengine.org/en/4.8/tutorials/editor/command_line_tutorial.html) supports `--headless` and `--script`. Use a small GDScript check with an explicit failure exit code; no test add-on for bootstrap. | The [Unity Test Framework](https://docs.unity.com/en-us/engine/6000.3/manual/programming-environment/test-framework-introduction) supports Edit and Play Mode tests and [command-line execution](https://docs.unity.com/en-us/engine/6000.3/manual/programming-environment/test-framework-introduction/reference-command-line). |

Both document Windows editor support ([Godot requirements](https://docs.godotengine.org/en/4.8/about/system_requirements.html),
[Unity requirements](https://docs.unity.com/en-us/engine/6000.3/manual/get-started/install-and-upgrade/getting-started-installing-unity/system-requirements)).
Neither was found on `PATH`; a portable installation or other path has not
been ruled out. No local engine, renderer, or editor integration was tested.

### Simulation boundary

```mermaid
flowchart LR
    Data["Original map and unit definitions"] --> Sim["Simulation: 10 Hz ticks, state and rules"]
    UI["Input and UI"] -->|Commands| Sim
    AI["Opponent controller"] -->|Commands| Sim
    Sim -->|Read-only state and events| View["Orthographic view and HUD"]
    Tests["Headless replay checks"] -->|Tick-indexed commands| Sim
```

The simulation owns grid occupancy, stable IDs, resources and rule updates.
Player and opponent commands enter the same validation path. Picking maps
view coordinates to commands; rendering can interpolate state but cannot
change simulation results. Use integer ticks and explicit seeded randomness
in the simulation rather than engine physics or frame delta. Keep camera
clamping and selection logic testable without a loaded scene. Headless rule
checks use the same rule code and original
definitions as the visual project, without loading its scenes. The bootstrap
must open a minimal scene and pass a smoke check. The replay compares
results for identical commands; the 40-unit run records a performance
baseline rather than claiming a capacity.

The [skirmish module](../game/skirmish.gd) now owns starting IDs, the tick
sequence and final result. Both input sources use its command interface.
The Godot scene renders returned state and signals; the headless replay
creates the same simulation without a scene.

**Editor prerequisite:** Use an existing standard Godot editor, or obtain
separate approval for the official Windows download. The
[Gate 13 record](status.md#execution-checkpoints) documents the subsequent
approval and verified portable install.
No .NET SDK, GUT, Blender, export templates, or Ghidra are needed for the
recommended bootstrap. Nothing was downloaded, installed or launched for
this comparison. Check suggested API usage against the versioned docs and
run it before accepting it. Revisit the engine choice only if measurements or
editor limitations prevent the first slice from meeting its requirements.
