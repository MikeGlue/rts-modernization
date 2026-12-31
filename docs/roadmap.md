# Roadmap: Galactic Battlegrounds look on a modern engine

**Decided 2026-12-30 by the user.** This roadmap replaces the goal of a generic
original RTS. It is a plan, not evidence of completed work. Each gate is checked off
in [status.md](status.md) only when it has supporting results.

## Goal

Build a private game that looks like Star Wars: Galactic Battlegrounds Saga and runs
on a modern engine:

- the original factions, units, buildings, terrain and sounds;
- reimagined gameplay, with the existing Godot prototype as the base;
- local visual upgrades.

## Approach

| Decision | Choice | Consequence |
|---|---|---|
| Source of the look | Import art, sound and unit data from the user's own installed copy into an ignored folder inside the Godot project (`game/content/`). A repeatable import script rebuilds it on any of the user's machines. | Git tracks only engine code, tools and tests. The content is never committed or pushed, even to the private GitHub repo. The game works wherever the user's copy is installed and imported. |
| Visual upgrades | Local-only enhancements derived from those files: upscaling, lighting and effects. The assistant performs them. | Outputs stay under ignored `local/`. Any new tool (for example an upscaler) needs explicit approval before download or install. |
| Gameplay fidelity | Reimagined: same look and factions, with rebalanced rules where useful. | Observed and DAT values ([observed mechanics](../specs/observed-mechanics.md)) are inputs, not targets for parity. |
| Prototype | Evolve the existing Godot 4.8 prototype. | Keep the deterministic simulation, tests, save/load and controls. Replace placeholder resources, units and art. |
| Distribution | Permanently private and for personal use only (user, 2026-12-30). The repository will never be made public. | Private builds may include imported content because they stay on the user's machines. Nothing is shared or published. |

## Boundaries that still apply

- **Read-only access:** read the Steam install or its separate copy read-only; never modify it.
- **No circumvention:** do not bypass DRM, encryption or other technical protections.
  If an archive turns out to be protected, stop and escalate.
- **Content location:** keep decoded frames, palettes, sounds and upgraded assets in
  ignored folders (`game/content/` for imported content, `local/` for raw evidence).
- **Builds stay local:** private builds may include imported content, but they stay on
  the user's machines.
- **Executable analysis only without DRM:** the user authorised it on 2026-12-31 so
  that no feature is lost. The Steam executables appear to be DRM-wrapped
  ([M36-EXE-001](evidence-log.md#m36-exe-001), medium confidence), so they are not
  decompiled. A copy
  without DRM may be analysed, after the user approves the tool install. The analysis
  produces behaviour notes; executable code is never copied
  ([decision](architecture-decisions.md#executable-analysis-no-go-for-the-first-slice)).
- **Evidence discipline:** keep observations, hypotheses and confidence separate. No
  format counts as verified until a probe and synthetic tests confirm it against this
  installation.

## Gates

No original gameplay feature may be lost (user, 2026-12-31). Every feature has a row in
the [inventory](../specs/original-feature-inventory.md), which names the gate below that implements it.

Numbering continues from Gate 28. A gate checks its features against the systems that
exist when it runs; an effect on a system that a later gate adds (for example a technology
that upgrades air units) is checked by that later gate. Each gate needs runnable evidence and an independent
read-only review before it passes.

| Gate | Outcome | Main evidence | Approval needed |
|---|---|---|---|
| 29 | Record the goal change, the runtime-loading architecture and the boundaries. | This roadmap, [status](status.md) and a decision log entry. | Done by this decision. |
| 30 | **Archive container.** Verify the DRS header and table layout in the local copy, and confirm the archives are not encrypted or protected. | Standard-library read-only probe, synthetic tests, an evidence entry, and an index of file IDs and types written to `local/`. | None. Stop if protection is found. |
| 31 | **Palette and sprite decode.** Decode the palette and SLP frames for a few units and buildings. Include the player-colour and shadow handling. | Decoder with synthetic tests. Sample frames go to ignored `local/gate31-slp/`; the runtime import into `game/content/` is Gate 32. The user confirms visually that they match the game. | None. |
| 32 | **Godot loading seam.** Add an asset-source module that reads imported content from `game/content/`. Display one animated original unit in the prototype, with a placeholder fallback when no content is found. | Headless tests with synthetic fixtures; rendered check with real content (local only). | None (import-to-`game/content/` decided 2026-12-30). |
| 33 | **Original data mapping.** Map factions, units, buildings and resources from the DAT into the prototype's rules. This replaces Food/Fiber/Stone with the original resource set and costs before reimagined rebalancing. | [dat_catalog.py](../tools/dat_catalog.py) with synthetic tests, [faction mapping](../specs/faction-mapping.md) and [M33-DAT-001](evidence-log.md#m33-dat-001). | Decided 2026-12-31: Empire (player) vs Rebel (opponent) from `genie_x1.dat`. |
| 34 | **Terrain and map.** Render original terrain tiles on the prototype map, keeping the current orthographic isometric camera. | Rendered check against the user's view of the game. [M34-TER-001](evidence-log.md#m34-ter-001). | Defaults chosen 2026-12-31: GRASS1 ground, ROCK1 under the kept boulders, no terrain blending. |
| 35 | **Sound.** Play original unit, building and interface sounds from the install. | Passed the user's listening check on 2026-12-31. [M35-SND-001](evidence-log.md#m35-snd-001). | Defaults chosen 2026-12-31: unit and building sounds only; interface sounds deferred to Gates 36–37, positional sound to Gate 37. |
| 36 | **One-faction playable slice.** A skirmish with one faction's original art, units, buildings and sounds, using reimagined rules. Units move freely at any angle, like the original, instead of in four-direction grid steps (user decision, 2026-12-31). Adds the original event sounds that the slice's rules trigger, such as construction complete, research complete and under-attack alerts. | All suites, a performance check and a user play session. | Rules and balance direction. |
| 37 | **Original in-match interface and local visual upgrades.** Rebuild the in-match interface in the original's structure (user decision, 2026-12-31) from the original interface art, scaled for modern screens, with the look and feel as true to the original as possible, including its minimap (user decision, 2026-12-31). Upscaled sprites, lighting and effects, using original files as the source. The interface uses the original interface sounds (button clicks, errors), and sound gets distance-based volume. Original music and ambient sound are offered here for the user to decide. | Side-by-side local captures and the user's judgement. | Each tool download or install. |
| 38 | **Front end.** The original's menu screens and flow from launch (user decision, 2026-12-31): its title and main menu, skirmish setup, options and save and load screens, in the same structure and as close to the original look and feel as possible. Settings the original lacks (text size, grid lines) join its options screen. These use the original menu art, fonts where the format allows, and interface sounds. The settings that are now only key toggles (**G**, **N**, **A+**/**A-**) also appear here. | A user walkthrough from launch to a match and back, with the rendered and headless UI checks. | Which original screens the first pass covers, and whether to keep the direct-to-match launch for development. |
| 39 | **Full data catalog and coverage tests.** Read the DAT technology and age tables and each civilisation's tech tree. Confirm which units are scenario-only. Add coverage tests that fail when any DAT ID or gameplay interface string is not assigned to an inventory row. | Catalog with synthetic tests; coverage report in `status.md`. | None. |
| 40 | **Complete economy.** All four resources and their sources (foraging, hunting, herding, animal nurseries, farms and reseeding, Nova; fishing comes in Gate 45), processing centres, population and shelters, trade and cargo units. | Inventory rows F-ECO and the economy suites. | Rules and balance direction. |
| 41 | **Ages and technologies.** All four tech levels, every technology and upgrade line, and the per-civilisation tech trees. | Rows F-TEC; a test per technology effect. | None. |
| 42 | **Land units and combat.** Every land unit family, the full attack and armour model, stances, formations, patrol, guard, follow, waypoints and garrisoning. | Rows F-UNI-01–04, 06, 12, 13. | None. |
| 43 | **Jedi, Sith and Holocrons.** Jedi and Sith ranks, conversion, carrying Holocrons. | Row F-UNI-05. | None. |
| 44 | **Air units.** Fighters, bombers, transports and cruisers, airbase, anti-air units and turrets. | Row F-UNI-07. | None. |
| 45 | **Naval units and water.** Shipyards, every ship class, transports, fishing and water movement. | Row F-UNI-08. | None. |
| 46 | **Structures.** Walls, gates, barriers, turrets, fortresses, shield generators, power cores, monuments and every remaining building, including scenario set pieces. | Rows F-BLD and F-ECO-09. | None. |
| 47 | **All eight civilisations.** Each civilisation's art set, unique units, bonuses, team bonus and voices. | Rows F-CIV. | None. |
| 48 | **Terrain and every map.** All terrain types with blending, elevation and cliffs; Nature and animals; every random map, Star Wars locale and map size; custom scripts and seeds. | Rows F-MAP and F-UNI-10; every script generates a playable map. | Whether terrain blending must match the original exactly. |
| 49 | **Game setup and every game mode.** Every game type and victory condition (the Scenario type is checked at Gate 53), starting resources, tech level, population limits, speeds, visibility and the other setup options. | Rows F-MOD-01, 02, 04, 06; a win and loss test per mode. | None. |
| 50 | **Teams, diplomacy and communication.** Teams, alliances, Allied Victory, tribute, chat, taunts, flares and cheat codes. | Rows F-MOD-05, 07, F-ECO-07, F-UI-04. | None. |
| 51 | **Computer opponents.** AI for all eight civilisations, every difficulty, map and game mode. | Rows F-AI; AI-versus-AI matches on every map. | Whether to reuse the original AI scripts' behaviour or write new AI. |
| 52 | **Records and information.** Score and statistics screens, timeline, achievements, recorded games and playback, history databank, music and streamed sounds. | Rows F-UI-03, 05–08. | None. |
| 53 | **Scenarios.** The scenario format with triggers, conditions and effects; heroes and set pieces; playing the original standalone scenarios. | Rows F-CAM-03, 04, F-UNI-11. | How original scenario files are imported (read-only). |
| 54 | **Campaigns.** Every original campaign with its briefings, narration, media and progression. | Rows F-CAM-01, 02; each mission can be won and lost. | None. |
| 55 | **Scenario and campaign editors.** | Rows F-CAM-05, 06. | None. |
| 56 | **Multiplayer.** Network games with lobby, chat and restoring a multiplayer game, comparing lockstep with an authoritative host as in [optional scope](optional-scope.md). | Row F-NET-01; two-client tests. | Transport and hosting choices. |
| 57 | **Fidelity sweep.** Every inventory row is checked; the user plays the original side by side to find anything missed. Optional code-level checks if the user supplies a DRM-free copy. | A 100 % covered [inventory](../specs/original-feature-inventory.md) and the user's sign-off. | The user's final sign-off. |

## Recommendation for Gate 32

Use a Python standard-library import tool to convert original files into Godot-ready
files (PNG frames, WAV and JSON data) in the ignored `game/content/` folder:

- **Format work stays in tested Python.** The decoding is built and tested in the same
  tooling as the existing probes.
- **Content is usable in the editor.** Godot imports the files normally and the editor
  shows them.
- **Upgrades fit the pipeline.** Visual upgrades (Gate 37) can replace or augment the
  imported frames.
- **The game runs without content.** It falls back to placeholders when `game/content/`
  is empty, so the tests run without the game installed.

## Superseded

- [Art direction](art-direction.md): the original stylized placeholder set stays as a
  fallback when no game content is found. It is no longer the target look.
- [Vertical slice](../specs/vertical-slice.md): its resources, units and balance are
  placeholders that Gates 33 and 36 will replace. Its tested simulation rules remain the
  base.
