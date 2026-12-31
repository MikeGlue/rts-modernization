# Art direction and asset standards

> **Superseded as the target look (2026-12-30).** The goal is now the original Galactic
> Battlegrounds look, loaded at runtime from the user's installed copy; see the
> [roadmap](roadmap.md). This placeholder set remains the fallback when no game content
> is found.

## Direction: Field survey yard

Build an original tabletop-scale industrial outpost: squat utility machines,
stacked sheet-metal structures, visible bolted joints and small signal lamps
against muted scrub terrain. Large silhouettes must do the work at minimum
zoom. Use broad planes and intentional highlights before adding surface
detail. A worker reads as a low wheeled carrier with a tool mast and cargo
tray; infantry and vehicles retain a different silhouette. HQ has a broad
plinth, an asymmetric roof gantry and a small signal beacon. Avoid borrowed
logos, iconic shapes, fonts, sound or texture references.

| Candidate | Production and performance tradeoff | Decision |
|---|---|---|
| Stylized low-poly 3D | A few reusable shapes and colors; can author and animate the first set directly in Godot. Fewer material changes and smaller geometry budgets, but strong silhouettes and visible team accents take deliberate composition. | **Provisional.** Best fit for one author and a fixed RTS camera. |
| More realistic 3D | Offers finer distance detail, but requires higher-detail meshes, material maps, lighting and more iterations. Small on-screen units lose much of that detail, while GPU and content costs rise. | Defer unless rendered quality and measured frame times justify it. |

This is a presentation choice within the already
[approved Godot 4.8/GDScript architecture](architecture-decisions.md#engine-decision).
Keep the [Compatibility renderer](../game/project.godot), current input and
simulation. Change asset scenes or restore flat placeholders without changing
grid occupancy, targeting, movement or balance. No new architecture approval
or installation is needed for the representative set; Blender is an optional
future authoring tool. Ask separately before installing anything or changing
renderer or asset architecture.

## Scale, readability and lighting

- Keep the orthographic camera at **45° yaw**, **35.264° downward tilt** and
  **0.75×–2×** zoom, based on a camera size of **32** at 1×. One ground cell
  is one Godot unit on X/Z, the floor is
  Y=0, and the representative map remains 32 × 32. In Blender author at
  metric scale, 1 m per cell, with applied transforms and no scene-level
  import scale override.
- Worker visual hull fits a **0.85 × 0.85-cell** base, stands at most
  **1.05 cells** tall and pivots at the floor center. HQ sits within its
  **2 × 2** footprint, centered at the floor, under **1.9 cells** tall.
  Leave space between the visual hull and neighboring footprints so units
  can be distinguished at a glance. Baseline hit boxes remain explicit in
  the Godot scene and independent of decorative geometry.
- Use tile types for open dry ground, open tough scrub, and blocked rock.
  Separate walkability with height and silhouette, not color alone.
  The authored tile appearance never determines whether its cell is passable.
  Reserve the brightest colors for order cues and the selection ring. Use
  teal and copper team panels plus different badge shapes or stripe counts;
  neutral resources and terrain must not reuse those signals.
- Use a single directional key with soft contrast and global ambient fill
  in Godot. No per-asset lights, animated shadows or post effects in the
  first set. Check the worker and HQ against both ground colors at both zoom
  limits; avoid pure-white surfaces and black crushed silhouettes.

## Provisional budgets and animation

| Asset | LOD0 per instance | Lower-detail target if profiling warrants it |
|---|---|---|
| Worker | Up to 550 triangles, at most two opaque surfaces; no dedicated texture. | ≤275 triangles; merge small trim into the body and keep the mast, cargo and team badge. |
| HQ | Up to 1,800 triangles, at most three opaque surfaces; no dedicated texture. | ≤900 triangles; retain roof break, beacon shape and footprint. |
| Open / blocked terrain | Up to 12 triangles per open cell and 80 per blocked cell; share a terrain material or palette. Batch the static grid instead of drawing a separate scene for every open cell. | Remove cosmetic trim first; keep the obstacle silhouette. |
| Effects | Small reusable meshes; keep transparent layers to at most one per cue and no per-effect light or physics. | Drop extra geometry or animation before removing order/impact feedback. |

Use solid materials first. If textures are needed later, start with one
shared **512 × 512** color atlas and at most one shared **512 × 512** packed
material map. Use mipmaps for textures on 3D surfaces. No unique normals,
4K maps, or PBR baking required. Keep LOD0 for the 32 × 32 representative
set; do not author extra levels just to meet a count. An LOD can be justified
later by measured screen size or rendering cost. These are asset budgets,
not FPS targets or measured capacity.

Worker states: `idle` (subtle lamp movement), `move` (moving chassis details
only), `gather` (mast/tool motion), `carry` (visible cargo), and `deliver`
(brief unload cue). Start with idle/move and one gather/carry cue if available
from the simulation. HQ states: `site` (low foundation), `complete`
(beacon ready), and `active` (short production cue). Create reusable
`fx_move_pulse`, `fx_hit`, and `fx_deliver` visual cues; keep durations short
and driven by order/deposit/hit events. Clips must not move the simulation
origin or use animation callbacks for game rules.

## Authoring and import

- Use lowercase `snake_case` names: for example `unit_worker.tscn`,
  `building_hq.tscn`, `terrain_ground.tscn`, and `fx_move_pulse.tscn`.
  Name mesh parts for their role (`hull`, `mast`, `team_badge`) and clips
  for their state. The first assets can be built from original native Godot
  scenes under `game\art\`; they need no DCC tool or binary dependency.
- If using Blender later, the floor is Z-up there and oriented models face
  **-Y** (Godot asset forward **+Z**). Set the floor pivot, apply transforms,
  triangulate before export, reset the default pose, and export selected
  meshes and named clips as **glTF 2.0 `.glb`**, without cameras or lights.
  Use the exported glTF rather than relying on Godot's direct `.blend`
  import, which requires an installed Blender.
- Import into Godot at unit scale. Inspect real dimensions, forward axis,
  pivot, material slots and clip names. Instance the model in an original
  `.tscn` wrapper for team tints, owned materials, selection feedback and
  visual cues. Keep picking/collision rules in their existing owner; do
  not trust glTF geometry to define them. Keep generated `.godot` caches
  and raw exports ignored. Allowlist only exact reviewed asset and required
  sidecar paths, with origin/license recorded for each asset family.
- Official references: [Godot available 3D formats](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html)
  and [model export considerations](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/model_export_considerations.html).
  They establish format and axis conventions, not measured project quality.

## Representative-set QA

### Native asset provenance and import

| Asset family | Source and convention |
|---|---|
| Worker and HQ | [Worker scene](../game/art/unit_worker.tscn) and [HQ scene](../game/art/building_hq.tscn); original primitive geometry in [fabrication.gd](../game/art/fabrication.gd). One opaque body surface and one articulated detail surface. The worker's cargo changes the body mesh, not the footprint. HQ is complete at match start; constructible sites still use the prototype's low foundation. |
| Dry ground, scrub and blocked rock | [Terrain scene](../game/art/terrain_ground.tscn); original vertex palettes and two static batches. The map fixture still defines which cells can be crossed. |
| Move, impact and delivery | [Pulse scene](../game/art/fx_pulse.tscn) and an original unlit combat line; event-driven and self-expiring. A palette, radius and lifetime distinguish cues without separate animated copies of the mesh. |

These are project-authored sources using Godot primitives, with no imported
models, images, fonts, or sounds and no third-party art licenses to track.
The engine's own license remains separate. No art export step or external
authoring tool is required for these scenes. Godot loads `.tscn` and
`.gd` files at unit scale; keep the accompanying script UIDs in Git and
leave generated import caches and rendered captures out.

### Visual QA checklist

1. Import from a source-only copy; reject errors or missing materials. Check
   worker/HQ size and origin, all tile types and effect lifetime.
2. In a rendered 1152 × 648 skirmish, examine both zoom limits. Confirm
   team marks, facing, resource separation and selection rings; inspect
   HQ site/completed state and worker idle/move state against the terrain.
3. Trigger a move, a delivery and a hit; none should obscure readable
   selection or HUD. Run the existing picking and deterministic skirmish
   regressions; the new assets must not alter their rules.
4. Use the [render command](../README.md#open-and-test-the-godot-bootstrap-windows-powershell)
   and record machine, renderer, resolution, settings, scene population,
   sampling interval, rendered frame time and visible geometry before
   adding more assets. A headless tick benchmark cannot establish rendered
   performance. If the scene fails readability or the budget, simplify the
   asset or revert its wrapper before expanding the set.
