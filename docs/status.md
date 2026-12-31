# Project status

**Current work:** Milestone 5 local-only build verified.
**Passed gates:** Gates 0-7, 9 (no-go decision), 11 (first-slice specification),
12 (engine and architecture), 13 (bootstrap), 14 (map and controls), and
15 (movement and pathfinding), 16 (economy and workers), and
17 (construction and production), 18 (combat and research), 19
(opponent and skirmish results), 20 (documented behavior comparison), and
21 (art direction and import conventions), 22 (representative original assets),
23 (skirmish usability and accessibility), 24 (save/load and settings),
25 (performance and stability), 26 (optional-scope decision),
27 (release-readiness audit), 28 (private playable build), and 8 (observed
mechanics, passed 2026-12-31 from manual legacy trials).
**Current track:** The goal changed on 2026-12-30. The target is now a private game that
looks like Galactic Battlegrounds, with content loaded at runtime from the user's
installed copy; see the [roadmap](roadmap.md). The next gate is 30 (archive container).
Gate 8 passed with [three observed mechanics](../specs/observed-mechanics.md)
from user-run, stopwatch-timed E01–E03 trials ([M8-OBS-001](evidence-log.md#m8-obs-001)).
The earlier [file-derived rules](../specs/file-derived-mechanics.md) remain
separate, with [Worker and Command Center settings](evidence-log.md#m2-dat-002)
verified in both DATs and [forage configuration](evidence-log.md#m2-dat-003)
verified in the base DAT only.

The [End-to-End Copilot Prompt Playbook](<Galactic Battlegrounds_ End-to-End Copilot Prompts (Markdown).md>)
is the implementation roadmap, not evidence of completed work. It is local-only
in this workspace. Check off work only when it has supporting results; see the
[handoff](HANDOFF.md) for the milestone definitions.

## Milestone checklist

- **Foundation (Gates 0-1)**
  - [x] Set up the repository, inventory CLI, and synthetic tests. Verified the
    Git allowlist and requested and received the Steam installation path.
  - [x] Verify the local environment and document versions and prerequisites.
    No installations are needed for the next gate.
- **Milestone 1: Technical reconnaissance (Gates 2-5)**
  - [x] Inventory a separate Steam copy and cross-check CSV, JSON, and summary.
  - [x] Record a candidate shortlist with reasons for prioritizing each file
    and close Gate 2. Extensions alone are not evidence of formats.
  - [x] Check selected signatures and executable architecture; document
    verified results and unknowns. Executable imports were not checked.
  - [x] Review tool compatibility and run a limited parser experiment, then
    recommend the next investigation.
- **Milestones 2-3: Data recovery and gameplay specifications (Gates 6-11)**
  - [x] Catalog proven data sources and define and test original schemas.
  - [x] Prepare reproducible manual gameplay experiments.
  - [x] Document the first three file-supported command rules, with evidence
    and explicit runtime gaps.
  - [x] Verify runtime behavior with E01–E03 manual trials and
    [observed-mechanics specs](../specs/observed-mechanics.md).
  - [x] Record and independently verify the no-go for executable analysis.
  - [x] Specify and review the bounded first slice without implying parity.
- **Milestone 4: Vertical slice (Gates 12-19)**
  - [x] Approve the engine and architecture.
  - [x] Open the bootstrap project and pass the Godot smoke test headlessly.
  - [x] Verify the original map, camera and selection controls.
  - [x] Verify movement and measure the 40-infantry headless fixture.
  - [x] Verify gathering, delivery, depletion and the resource HUD.
  - [x] Verify construction, production and cancellations.
  - [x] Verify combat and the infantry research path.
  - [x] Build and test a complete skirmish with original placeholders.
- **Milestone 5: Modernization and release hygiene (Gates 20-28)**
  - [x] Compare documented behavior without claiming runtime parity.
  - [x] Define the original art direction and verify the representative asset set.
  - [x] Improve and test skirmish controls, panels, and accessibility cues.
  - [x] Verify versioned save/load and local settings.
  - [x] Measure and verify performance and stability on provisional fixtures.
  - [x] Record a separate decision and backlog for optional modes.
  - [x] Audit candidate source and dependency notices; record release blockers.
  - [x] Package and verify the [private skirmish build](#gate-28-hud-click-repair).
- **Milestone 6: Galactic Battlegrounds look on a modern engine (Gates 29-38; [roadmap](roadmap.md))**
  - [x] Record the goal change, runtime-loading architecture and boundaries (Gate 29).
  - [x] Verify the DRS archive layout and confirm it is not protected (Gate 30; [M30-DRS-001](evidence-log.md#m30-drs-001)).
  - [x] Decode the palette and SLP sprite frames into an ignored local cache (Gate 31; [M31-SLP-001](evidence-log.md#m31-slp-001)).
  - [x] Add a Godot asset-source seam and show one original animated unit (Gate 32; [M32-SEAM-001](evidence-log.md#m32-seam-001)).
  - [x] Map original factions, units, buildings and resources from the DAT (Gate 33; the user continued without reporting a problem; [M33-DAT-001](evidence-log.md#m33-dat-001)).
  - [x] Render original terrain (Gate 34; the user confirmed the grass looks right on 2026-12-31; [M34-TER-001](evidence-log.md#m34-ter-001)).
  - [x] Play original sounds (Gate 35; passed the user's listening check 2026-12-31; [M35-SND-001](evidence-log.md#m35-snd-001)).
  - [x] Play a one-faction skirmish with original content and reimagined rules (Gate 36; the user confirmed the art and sound 2026-12-31; [M36-ART-002](evidence-log.md#m36-art-002), [M36-DRAW-001](evidence-log.md#m36-draw-001)).
  - [ ] Rebuild the in-match interface in the original's structure, with local visual upgrades (Gate 37). Step 1 built (original bottom panel, resource numbers, right-hand buttons; [M37-UI-002](evidence-log.md#m37-ui-002)); awaiting the user's comparison. Next: command icons, minimap, object screen, sounds, other resolutions.
  - [ ] Build the original's menu screens and options (Gate 38).
- **Milestone 7: Every original feature (Gates 39-57; [inventory](../specs/original-feature-inventory.md))**
  - [ ] Catalog every technology and add the coverage tests (Gate 39).
  - [ ] Complete the economy (Gate 40).
  - [ ] Add all ages and technologies (Gate 41).
  - [ ] Add every land unit and the full combat model (Gate 42).
  - [ ] Add Jedi, Sith and Holocrons (Gate 43).
  - [ ] Add air units (Gate 44).
  - [ ] Add naval units and water (Gate 45).
  - [ ] Add every structure, including shields, power cores and monuments (Gate 46).
  - [ ] Make all eight civilisations playable (Gate 47).
  - [ ] Add every terrain, random map, locale and map size (Gate 48).
  - [ ] Add every game type, victory condition and setup option (Gate 49).
  - [ ] Add teams, diplomacy, tribute, chat, taunts and cheats (Gate 50).
  - [ ] Add computer opponents for every civilisation and difficulty (Gate 51).
  - [ ] Add statistics, recorded games, the history databank and music (Gate 52).
  - [ ] Add scenarios and triggers (Gate 53).
  - [ ] Add every original campaign (Gate 54).
  - [ ] Add the scenario and campaign editors (Gate 55).
  - [ ] Add multiplayer (Gate 56).
  - [ ] Check every inventory row and get the user's sign-off (Gate 57).

## Decision log

| Decision | State | Basis or follow-up |
|---|---|---|
| Work on an ignored copy; leave the Steam installation untouched. | Applied | [Inventory evidence](evidence-log.md#m1-inv-001) |
| Start with Python's standard library and an explicit Git allowlist for reviewed project files. | Applied | [Inventory CLI](../tools/inventory.py), [Git allowlist](../.gitignore); no reconnaissance tools installed |
| Derive mechanics from installed files, not user recordings. Use public repos to identify file layouts, then verify every claim against the private copy. | Applied | [Manual evidence](evidence-log.md#m3-doc-001), [DAT evidence](evidence-log.md#m2-dat-001). Documentation and data fields do not establish runtime parity. |
| Do not analyze executable code for the first slice. | No-go for provisional scope | [Decision, ranked gaps and revisit criteria](architecture-decisions.md#executable-analysis-no-go-for-the-first-slice). |
| Use Godot 4.8 standard, GDScript and orthographic 3D placeholders, with simulation separate from presentation. | Approved 2026-12-30 | [Engine decision and comparison](architecture-decisions.md#engine-decision). Editor download approval is separate. |
| Leave access lanes in move formations. | Applied, provisional | Compact goal assignment jammed in the 40-unit test; [movement notes](../specs/vertical-slice.md#movement-implementation-notes) document the spacing and limits. |
| Keep economy quantities in the original fixture and defer match restoration to Gate 24. | Applied, provisional | [Gathering notes](../specs/vertical-slice.md#gathering-implementation-notes) distinguish the economy snapshot from a full save and the prototype from legacy behavior. |
| Use 2 × 2 footprints and deterministic perimeter spawning for the original buildings. | Applied, provisional | [Production rules](../game/rules.cfg) and [implementation notes](../specs/vertical-slice.md#construction-and-production-implementation-notes). The barracks and workshop sizes fill a prototype design gap, not a legacy finding. |
| Apply all combat damage before removal; require the Workshop when research is ordered. | Applied, provisional | [Combat notes](../specs/vertical-slice.md#combat-and-research-implementation-notes) document no line-of-sight requirement, committed costs on destruction, and the upgrade timing. |
| Keep the opponent deterministic and give it the same legal order path as the player. | Applied, provisional | [Skirmish notes](../specs/vertical-slice.md#opponent-and-result-implementation-notes) document opening roles, defense priority and terminal rules. |
| Start with original stylized 3D assets in the existing renderer. | Provisional, reversible | [Art direction](art-direction.md) defines budgets and native Godot scenes for the first set, with optional Blender/glTF conventions but no new installation or architecture change. |
| Provide direct HQ/selection jumps and a zoomed-out map overview instead of a separate minimap. | Applied, reversible; to be superseded at Gate 37 by the original interface structure, which has a minimap | [Keyboard and mouse checks](../README.md#keyboard-text-size-and-non-color-cues). The overview reuses the map camera and does not change fog, rules or map content. |
| Resume the current slice via bounded deterministic replay instead of a second mutable simulation representation. | Applied, versioned | [Compatibility policy](../README.md#save-and-resume-a-skirmish). A single slot is validated against the same original map/rules and rebuilt off-screen; cross-revision replays are not promised. |
| Keep the next milestone single-player. | Recommended; optional scope unapproved | [Optional modes decision](optional-scope.md) records comparative costs, prerequisites, and a conditional backlog. No campaign, scripting, or networking implementation. |
| Package data only and reuse the approved local Godot engine. | Applied; private only | [Private build checks](#private-build-checks). No engine bundle, export templates, or public approval. |
| Change the goal to a private game with the Galactic Battlegrounds look: load original art, sound and data at runtime from the user's install; add local visual upgrades; reimagine gameplay; evolve the current prototype. | Approved by the user 2026-12-30 | [Roadmap](roadmap.md). The repository is permanently private and for personal use. Imported content goes to the ignored `game/content/` folder and is never committed or pushed. The original stylized look remains a fallback. |
| Replace four-direction grid steps with free, any-angle movement like the original. Do not add an interim 8-direction grid. | Approved by the user 2026-12-31; applied 2026-12-31 as the first Gate 36 step | [movement.gd](../game/movement.gd): an 8-direction cost search that never cuts a blocked corner, straightened into line-of-sight segments, travelled continuously. Each unit still owns one cell and claims the next before passing its cell's centre, so economy, combat and saves still work in cells. A stop halts where the unit stands. Old saves are rejected (simulation 2). Travel and gathering timings still need a retune. |
| Play the Galactic Empire against the Rebel Alliance, using `genie_x1.dat` (the expansion data). | Chosen by the user 2026-12-31 | [Faction mapping](../specs/faction-mapping.md). The base `GENIE.DAT` gives the same mapped values ([M33-DAT-001](evidence-log.md#m33-dat-001)). |
| Put converted original costs and times in `rules.cfg` (DAT seconds × 10 ticks). Keep hit points, combat, speed and the gather rate as placeholders until Gate 36. | Applied 2026-12-31; default chosen while the user was away, reversible | [rules.cfg](../game/rules.cfg). The × 10 conversion plays like the original's Slow speed; whether to add Normal speed is open. |
| Keep one generic Depot instead of the four processing centres; add Nova as a fourth resource with no deposit on the map yet. Start with 200 Food, 200 Carbon, 100 Ore and 0 Nova. | Applied 2026-12-31; default chosen while the user was away, reversible | [Faction mapping](../specs/faction-mapping.md). The starting stockpile is a design value; the DAT holds 0. Processing centres and Nova deposits wait for Gate 36. |
| Draw open ground with GRASS1 and blocked cells with ROCK1, keeping the placeholder boulders on top. No blending between terrains yet. | Applied 2026-12-31; the user confirmed the grass looks right | [M34-TER-001](evidence-log.md#m34-ter-001). Without imported terrain the placeholder ground remains. Manifest v2 gains an optional `terrain` section. |
| Hide the prototype grid lines by default. **G** or the **Grid** button toggles them in game, and the choice is kept in `user://settings.cfg` next to the text size. | User decision, 2026-12-31 | Saving one display setting now keeps the others in the file. |
| Play the original WAVs, copied unchanged from `SOUNDS.DRS` and `sounds_x1.drs`, for created, selection, move, order, weapon and death events. The worker's job voice serves gather, build and repair orders. A group order speaks with the first selected unit that accepted it. Weighted random choice; one request per piece, event and side every 120 ms. **N** or the **Sound** button turns sound on or off, remembered in `user://settings.cfg`. | Applied 2026-12-31 after the user said sounds must come from the original resources; defaults reversible | [M35-SND-001](evidence-log.md#m35-snd-001). Without imported content the game is silent. Event alerts come in Gate 36, interface and positional sound in Gate 37, and music and ambient sound are the user's choice at Gate 37. |
| Follow the original game's interface structure: the same in-match layout and the same menu screens and flow from launch. Use the original interface art and sounds, upgraded locally, rather than a new design. | User decision, 2026-12-31; applies to Gates 37–38 | The original's layout is not documented here yet. Before building, record what it contains from the interface art in the local copy and the user's view of the running game, keeping observations separate from assumptions. Modern conveniences (resizing, text size, key toggles) stay only where they fit inside that structure. |
| Make the look and feel of every interface as true to the original as possible, including the minimap: its position, shape, colours, markers and click-to-move behaviour. Upgrades are limited to sharper scaling for modern screens; they do not restyle, rearrange or replace original elements. | User decision, 2026-12-31; applies to Gates 37–38 | Fidelity is judged by the user side by side against the running original. Where an original detail cannot be recovered from local files, record it as a hypothesis and ask rather than invent a substitute. The map overview stays only as a development aid unless the user keeps it. |
| Use the Forager's animation as the worker's gather pose for every resource. Import per-faction sheets (content manifest v2). | Applied 2026-12-31, reversible | [import_content.py](../tools/import_content.py). The importer now requires a `--catalog` from `dat_catalog.py`; per-resource gather poses are deferred. |
| Allow executable analysis so that no original feature is lost. Do not decompile the Steam executables, whose code appears DRM-encrypted (medium confidence that the wrapper is SteamStub); analyse only a copy without DRM, write behaviour notes and never copy code. | User authorised 2026-12-31; DRM finding recorded the same day | [M36-EXE-001](evidence-log.md#m36-exe-001). Feature sources that need no protection removed: the DAT, 13,151 interface strings, the map and AI scripts, the manuals and side-by-side play. Whether to supply a DRM-free copy is the user's choice. |
| Use the original DAT values (hit points, attack, armour, range, reload, speed and gather rates) as the balance baseline; differences from the original need a recorded reason. | User decision 2026-12-31 | Supersedes the placeholder rows above for Gate 36. Values are converted, not copied byte for byte; the conversion rules go in [faction mapping](../specs/faction-mapping.md). |
| Offer three game speeds, Slow, Normal and Fast, defaulting to Normal. Speed changes only how often the simulation ticks, so replays and saves are unaffected. **V** or the speed button beside **Load** cycles them; the choice is kept in `user://settings.cfg`. | User decision 2026-12-31; applied the same day | Slow is the current clock (DAT seconds × 10 ticks). Normal = 1.5× and Fast = 2× Slow are **assumptions** (hypothesis, medium confidence) to confirm against the original's speed strings and timing. Sprite animation scales with speed; camera panning does not. |
| Replace the generic Depot with the four processing centres (Food, Carbon, Ore, Nova), each accepting only its resource, and add Nova deposits in Gate 36. | User decision 2026-12-31 | Supersedes the Depot row above once applied. DAT IDs are in [faction mapping](../specs/faction-mapping.md). |
| The any-angle movement play check passed. | User check 2026-12-31 | [M36-MOV-001](evidence-log.md#m36-mov-001). |
| Apply the original DAT combat values with no scaling: hit points, speed, range, reload and attack/armour class pairs, using the Genie damage rule (minimum 1). Workers attack only when ordered; the Command Center does not shoot; siege units come later. Melee range 0 becomes 1 cell, and the Strike Mech's 1.75 s reload rounds up to 18 ticks. The prototype infantry upgrade adds 1 to attack class 3. Old saves are rejected (simulation 3). | Applied 2026-12-31; defaults chosen while the user was away, reversible | [Faction mapping](../specs/faction-mapping.md), [rules.cfg](../game/rules.cfg). The damage rule and class meanings are hypotheses (medium). Soldiers do 1 damage to buildings, so the opponent needs about 46 game minutes (27,700 ticks) to destroy the HQ; its strength is revisited with the AI in later gates. |
| Raise the skirmish draw limit from 9,000 to 36,000 ticks (60 minutes at Slow). The route stress tests use a fixed pace of 3 ticks per cell so they keep measuring pathing load. | Applied 2026-12-31; default chosen while the user was away, reversible | Whether the original skirmish has a default time limit is unverified. The performance benchmark now ends each of its 12 matches identically at tick 18,364. |
| Replace the generic Depot with the four original processing centres (Food, Carbon, Ore, Nova), each accepting only its resource, and keep the HQ accepting all four. Add a Nova deposit at (2, 17) and its mirror. Provisional build keys D, E, O and X with short labels in a two-column grid; placeholder box art; original selection and destruction sounds. | Applied 2026-12-31; Nova placement, keys, labels and art are reversible defaults | Drop sites observed in all 9 copies of each gather job ([Faction mapping](../specs/faction-mapping.md#drop-sites-observed-in-gate-36)). The original Nova placement and the build hotkeys are unverified; the Gate 37 interface replaces the labels. |
| Raise construction-complete, research-complete and under-attack alerts for the player only. The under-attack alert plays at most once per 200 ticks (20 s at Slow). Alert sounds are original interface WAVs chosen by ID in the importer; the user identified 50330, 50324 and 50316 by ear. No WAV was guessed. | Applied 2026-12-31; defaults chosen while the user was away, reversible | [M36-SLICE-001](evidence-log.md#m36-slice-001), [Faction mapping](../specs/faction-mapping.md#alerts-gate-36). The original alert interval is unverified. |
| Let several workers build one site. Each adjacent builder adds work, so n builders take 3t/(n+2) of a site's DAT time t: one builder takes t, two take 0.75t, four take 0.5t. This is the Genie engine rule reported for Age of Empires II, unverified for this game. `SIMULATION` is 4, so earlier saves are rejected. Also fixed: right-clicking a site never played the order voice. | Applied 2026-12-31; formula is a medium-confidence hypothesis | [M36-BLD-001](evidence-log.md#m36-bld-001), [Faction mapping](../specs/faction-mapping.md#hypotheses). |
| Clicking an opposing unit or building inspects it: a ring and a panel with hit points, attack, melee/pierce armour and range, and no commands. It is kept apart from the player's selection, so no order can reach it. Displayed attack is the larger of the melee (class 4) and pierce (class 3) values including upgrades; armour is the class 4/class 3 pair; range shows 0 for melee. Clicking a resource patch shows its resource and the amount remaining. Box selection still takes only friendly units. The display values come from a separate `combat.details()`, so the save checksum schema is unchanged. | Applied 2026-12-31; the panel layout is a placeholder until Gate 37 | User report that the original shows enemy information. The class 4/3 display rule comes from Age of Empires II and is unverified here ([Faction mapping](../specs/faction-mapping.md#hypotheses)). Whether the original plays a sound when an enemy is selected is unverified; the remake stays silent. |
| Implement every original gameplay feature: all civilisations, units, buildings, technologies, maps, game modes, campaigns, editors and multiplayer. Track each one in the original feature inventory, with a source, a gate and a check; nothing leaves scope without a user decision. | User decision 2026-12-31; roadmap expanded the same day | [Original feature inventory](../specs/original-feature-inventory.md), roadmap Gates 39–57. Supersedes the deferral in [optional scope](optional-scope.md). |
| Download a recommended image upscaler to sharpen the original art locally; no restyling. | User approval 2026-12-31; downloaded and sampled, not integrated | Real-ESRGAN ncnn-vulkan v0.2.5.0 (`realesrgan-ncnn-vulkan-20220424-windows.zip`, 45,474,481 bytes, SHA-256 `ABC02804E17982A3BE33675E4D471E91EA374E65B70167ABC09E31ACB412802D`) from the xinntao/Real-ESRGAN GitHub release, extracted to ignored `local\tools\realesrgan\`. Also on the user's request: xBRZ 1.9 source by Zenju (`xBRZ_1.9.zip`, 28,213 bytes, SHA-256 `B2DFF73B3ABD24A18A7CDE78D5FF5ED8F0922296DCE6ED734DCE2264CD0A0FC9`) from sourceforge.net/projects/xbrz. It was compiled with the installed MSVC Build Tools into a local raw-RGBA driver in ignored `local\tools\xbrz\`. Five samples, each through x4plus, anime and xBRZ ×4, in ignored `local\upscale-sample\`. The art goes into the game only after the user compares the samples and agrees. |
| Start both sides with the original's resources: Food 200, Carbon 200, Ore 250, Nova 100 (`map.cfg`). The population cap of 5 comes from the Command Center (see the population row). | User decision 2026-12-31; supersedes the 200/200/100/0 design start | [M37-UI-002](evidence-log.md#m37-ui-002) (one photo of a match start; whether it is the standard start for every map and setting is unverified). Saves are tied to the `map.cfg` hash, so saves made before this change are rejected. |
| Population cap (backlog C-02): the Command Center and each completed Shelter add 5 (DAT). A unit starts training only with a free place; a started unit finishes; queueing and payment stay allowed. Add the Shelter (25 Carbon, 20 s, 800 HP), hotkey **H** (provisional), a three-row two-column build grid, units/cap in the panel, and an AI Shelter at (27, 17) when its headroom is 2 or less. | Applied 2026-12-31 under the approved backlog | [M37-POP-001](evidence-log.md#m37-pop-001). Timing semantics at the cap follow AoE II (medium). Earlier saves are rejected. |
| Play the original music and ambient sounds. | User decision 2026-12-31 | Sources to be identified in the original archives and recorded as evidence before import. |
| Follow Clone Campaigns (`battlegrounds_x1.exe` 1.1, `genie_x1.dat`, `_x1` archives first) rather than the original 1.10 game (`Battlegrounds.exe`, `GENIE.DAT`). | User decision 2026-12-31; confirms the existing setup | [M37-EXE-003](evidence-log.md#m37-exe-003) (version resources); backlog C-20. |
| Ghidra validation audit: grade every subsystem against original-game evidence in `docs/validation/`. Corrections wait for the user's approval. Before implementing a mechanic, consult the findings; when evidence is missing, file a play check or a Ghidra request (G-1 to G-8). | Audit 2026-12-31; no game code changed | [M37-EXE-002](evidence-log.md#m37-exe-002) and [M37-EXE-003](evidence-log.md#m37-exe-003): both exports cover only the DRM loader, so they validated nothing. [Validation matrix](validation/implementation-validation-matrix.md), [correction backlog](validation/correction-backlog.md). |
| Use the DRM-free GOG copy (`local\gog-copy\game-copy`) as the single source for content and code analysis; re-validate the existing work against its code rather than rebuild; pause the backlog until the revised items are approved. | User decision 2026-12-31; the revised backlog was approved the same day | [M37-EXE-004](evidence-log.md#m37-exe-004) (identical data, readable code), [M37-EXE-005](evidence-log.md#m37-exe-005) (findings G-1 to G-8). |
| Gate 37 step 1: draw the original 1024 × 768 bottom panel (SLP 51121) scaled by the smaller of the width and height ratios and centred at the bottom; wider windows leave the panel's sides open. Clicks and wheel scrolling on it never reach the world. Resource numbers sit right-aligned in the measured boxes (Carbon, Food, Nova, Ore, population); population shows the unit count only, because there is no cap rule yet. The age slot reads "Tech Level 1". Menu opens the prototype Navigation box as a stand-in until Gate 38; Objectives, Chat, Diplomacy and Tech Tree show their original art, dimmed and disabled. The prototype Brief, Navigation, Commands and Help boxes stay over the view for now. Without imported interface content the prototype HUD is unchanged. | Applied 2026-12-31; defaults chosen in autopilot, reversible | [M37-UI-002](evidence-log.md#m37-ui-002). The photo suggests the original starts at Carbon 200, Food 200, Nova 100, Ore 250 with a cap of 5. |

## Local environment verification (2026-12-30)

| Check | Command or observation | Result |
|---|---|---|
| VS Code | `code --version` | 1.151.1 (x64), build `5333c1dd678257d8b3d71cbd683e0923ad2d3d0d` |
| Integrated terminal | Opened **New Terminal** in the project window | The `pwsh` prompt opened at the repository root. The command checks below ran in the Copilot session's separate PowerShell runner, not in the integrated terminal. |
| PowerShell | `$PSVersionTable.PSVersion`; `pwsh -NoLogo -NoProfile -Command '$PSVersionTable.PSVersion.ToString()'` | PowerShell Core 7.7.1 in the runner and on `PATH` |
| Windows PowerShell | `powershell -NoLogo -NoProfile -Command '$PSVersionTable.PSVersion.ToString()'` | 5.1.26100.10248 |
| Git | `git --version`; `git rev-parse --show-toplevel` | 2.53.0.windows.1; resolved the correct repository root |
| Python | `python --version` | 3.14.4 |
| Windows Python launcher | `py -0p`; `py -3.14 --version`; file version from `Get-Item` on the launcher found by `Get-Command py` | `py.exe` file version 3.14.4; listed Python 3.14 as default and launched 3.14.4 |
| VS Code Copilot | Observed the Chat and Agents Window controls; ran `code --list-extensions --show-versions` | This agent session can run local commands and edit workspace files. The editor reported inline suggestions disabled. The CLI listed `ms-azuretools.vscode-azure-github-copilot@1.0.256` but no separate `GitHub.copilot` or `GitHub.copilot-chat` entries. |
| GitHub Copilot CLI | `Get-Command copilot -CommandType Application -All`; ran `--version` on the installed standalone executable, not the VS Code shim | 1.0.127; sign-in, model access, and cloud features were not tested |
| Inventory CLI | `python -B .\tools\inventory.py --help`; `python -B -m unittest discover -s .\tests -v` | Help exited successfully; all 7 synthetic tests passed. The real game was not rescanned. |

**Missing prerequisites:** None for Gate 2. `code-insiders` was not on `PATH`
and is not required. The reconnaissance and engine tools suggested in the
[handoff](HANDOFF.md) were not checked in this audit and are not needed for the
candidate shortlist. Nothing was installed or updated.

**Before installation:** `Get-Command` found no `godot`, `godot4`,
`Godot_v4`, `Unity` or `UnityHub` application on `PATH`. `Test-Path` found
neither `C:\Program Files\Unity Hub\Unity Hub.exe` nor
`C:\Program Files\Unity\Hub\Editor`. A portable copy or another installation
path was not ruled out.

**Approved Godot installation (2026-12-30):** Windows x86-64 Standard
`4.8.stable.official.6b1d9928d` is available under ignored
`local\tools\godot\4.8-standard\`, without a PATH change or extra packages.
The [official release archive](https://github.com/godotengine/godot-builds/releases/tag/4.8-stable)
listed the Windows ZIP's SHA-256 as
`a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001`.
Both that digest and the official `SHA512-SUMS.txt` entry matched before extraction.

## Evidence links

- [Synthetic tests](../tests/test_inventory.py): `python -B -m unittest discover -s .\tests -v`
  passed 7 tests. Eight representative paths were checked with `git check-ignore`;
  a dry-run add listed only intended project files. No game files are tracked.
- [M1-INV-001](evidence-log.md#m1-inv-001): 3,050 files hashed, totaling 831,032,357
  bytes, across 36 extension groups. No skips or errors. The
  [summary](../local/recon-6pnibdtt/inventory/summary.json) is local-only and will
  not be present in a Git clone.
- [Reconnaissance notes](reconnaissance.md) and [format notes](format-notes.md)
  separate inventory facts from unverified interpretations.
- [M33-DAT-001](evidence-log.md#m33-dat-001): Empire and Rebel records catalogued from
  `genie_x1.dat` and `GENIE.DAT`; mapped values are in
  [faction-mapping.md](../specs/faction-mapping.md).
- [M34-TER-001](evidence-log.md#m34-ter-001): terrain table, the 10 × 10 frame
  pattern and the rendered terrain checks.
- [M35-SND-001](evidence-log.md#m35-snd-001): sound table, per-piece sound fields and
  the unchanged WAV copies.

## Execution checkpoints

| Prompt | State | Gate and evidence | Independent verification |
|---|---|---|---|
| 02 | passed | Gate 2: saved reports cross-checked, candidates recorded, Git boundary verified; see [M1-INV-002](evidence-log.md#m1-inv-002). | Read-only reviewer independently matched the reports and all eight candidate paths/sizes, checked the separate roots and read-only input mode, and verified the Git boundary. Source preservation relies on the original operation's metadata checks and read-only mode, not a separate historical snapshot. |
| 03 | passed | Gate 3: eight selected headers checked and their hashes matched; three new tests passed. See [M1-FMT-001](evidence-log.md#m1-fmt-001). | Read-only reviewer reproduced all eight rankings, independently checked PE metadata and provenance in the saved reports, and passed all three tests. Reproduction notes now include a sample hash check; the probe uses unbuffered reads. |
| 04 | passed | Gate 4: public upstream documentation and source reviewed for three tool candidates/exclusions; see [tool compatibility](tool-compatibility.md). No local compatibility claim. | Read-only reviewer confirmed support boundaries and the proof-of-concept path; independently confirmed and incorporated the Iconv requirement and an upstream license conflict. |
| 05 | passed | Gate 5: one copied RIFF/WAVE sample parsed with `wave` and checked against independent RIFF fields, inventory SHA-256, and unchanged file metadata; see [M1-PCM-001](evidence-log.md#m1-pcm-001). Proceed to catalog and behavioral observation; no game-table parser is validated. | Read-only reviewer reproduced metadata and exact chunk bounds and verified provenance and copy boundaries independently. Hash reproduction added. |
| 06 | passed | Gate 6: [catalog](data-catalog.md) separates found metadata from gaps; original schemas require per-fact provenance. `python -B -m unittest discover -s .\tests -p test_evidence_schema.py -v` passed four tests with the existing `jsonschema` 4.26.0. No gameplay values recovered. | Read-only reviewer independently verified nine candidate paths and the evidence trail and passed all four synthetic tests offline. |
| 07 | passed | Gate 7: [five manual experiments and a trial template](experiments.md), prioritized for three initial mechanics. No measurements claimed. | Read-only reviewer confirmed controls, repetitions, timing uncertainty, coverage, and the absence of fabricated measurements. E05 now specifies an AI opponent and fixed observation window. |
| 08 | passed | Gate 8: [observed mechanics](../specs/observed-mechanics.md) for movement, gather/delivery and construction, from user-run manual-stopwatch trials ([M8-OBS-001](evidence-log.md#m8-obs-001)). Each mechanic has input/output rules, unobserved edge cases, and acceptance bands equal to the observed range ±0.5 s, rounded outward. Raw values are in ignored `local/observations/`. The behavior applies to one setup and does not establish parity. | Two read-only reviews failed the draft. Defects: a wrong range including an excluded trial, an invented movement-start bound, bands narrower than the uncertainty, an unsupported distance, and an overstated cause. After all were fixed, a third reviewer traced every number to the raw notes, checked every band and the ignore rules, and passed the gate. |
| 09 | passed | Gate 9: [no-go decision and alternatives](architecture-decisions.md#executable-analysis-no-go-for-the-first-slice). This risk decision does not require Gate 8 to pass. | A read-only reviewer confirmed the decision, ranked target question and safety boundaries against Prompt 09 and the recorded x86 PE32 evidence. No installation was recommended, so Ghidra requirements did not need checking. Clarified the provisional scope and tightened the revisit restrictions. |
| 10 | skipped | Analysis is unnecessary for the provisional first slice. No installation or analysis approved or performed; Gate 10 is not passed. | Gate 9 reviewer confirmed the conditional skip is justified and distinct from a pass. |
| 11 | passed | Gate 11: [first-slice specification](../specs/vertical-slice.md) links file evidence to commands, marks runtime rules provisional and defines measurable acceptance cases. This is specification evidence only; it does not unblock Gate 8 or establish parity for Gate 20. | A read-only reviewer found missing movement speeds and layout details while confirming scope, traceability and classification. Added both and verified mirrored starts, free footprints, routes, a plausible static opening tick budget and local evidence links. No game simulation was run. |
| 12 | passed | Gate 12: the user approved [Godot 4.8 Standard and the simulation boundary](architecture-decisions.md#engine-decision) on 2026-12-30. Editor installation was separately approved at Gate 13. | Read-only reviewer confirmed the approval scope, official-source comparison and documented simulation/presentation boundary against the gate. |
| 13 | passed | Gate 13: after explicit user approval, the portable editor was verified and installed. The [project](../game/project.godot) opened in the headless editor; headless default startup and the [scene smoke test](../game/smoke_test.gd) both exited 0. See the [local-only runtime log](../local/tools/godot/4.8-standard/gate13-validation.log) and [commands](../README.md#open-and-test-the-godot-bootstrap-windows-powershell). Import and smoke also passed from a source-only copy without caches. | Read-only reviewer independently matched the editor ZIP digest, checked the runtime transcript and reviewed the source and Git boundary. Rendered controls and performance were not covered. |
| 14 | passed | Gate 14: the [first-slice map](../game/map.cfg), camera, click and drag selection are implemented. A user screenshot of the embedded preview (1152 × 648, 2026-12-30) confirms the grid, obstacle, both sides' placeholders and startup HUD. After the [rendered-input checklist](../README.md#rendered-input-checklist), the user reported that all four control areas work. | A read-only reviewer checked the source, checklist and [local headless log](../local/tools/godot/4.8-standard/gate14-validation.log). The primary then reran import, default startup, bootstrap smoke and [control tests](../game/controls_test.gd) after Godot saved the project; all exited 0. The user's interaction results are aggregate, not a separately measured frame rate or pointer-exit trial. |
| 15 | passed | Gate 15: deterministic click-to-move, collision, group orders and [measured baseline](#movement-baseline) verified. | Read-only reviewer passed every criterion and reran smoke, controls and movement. All 40 units again crossed and stopped at tick 168. Congested lanes, large-replay equality and rendered smoothness were not established. |
| 16 | passed | Gate 16: collection, carrying, delivery, depletion and the resource HUD verified; see [economy checks](#economy-checks). | Read-only reviewer passed every criterion and reran economy and controls without errors. Full match saves, rendered QA, and an AI-driven economy were not verified. |
| 17 | passed | Gate 17: construction, queueing, spawn and cancellations verified; see [production checks](#production-checks). | Read-only reviewer passed both suites and found a Workshop/Vehicle cost mismatch. The primary restored the exact spec costs, added separate cost and timing assertions and scene interruption/cancel tests, and reran both suites successfully. |
| 18 | passed | Gate 18: combat, death cleanup and infantry research verified; see [combat checks](#combat-checks). | The read-only reviewer found a vehicle range/cooldown mismatch, then reran combat and controls and passed the corrected implementation against the exact roadmap excerpt. The primary also matched all six dynamic cost/timing rows and three unit combat rows to the spec. |
| 19 | passed | Gate 19: a reproducible full skirmish, defense and terminal outcomes verified; see [skirmish checks](#skirmish-checks). | Read-only reviewer reran skirmish and controls and confirmed all opening, replay, defense, ownership and result criteria. The primary also exercised the blocked opening afterward. |
| 20 | passed | Gate 20: [behavior comparison](behavior-comparison.md) covers the implemented mechanics, test scenarios and prioritized follow-ups without asserting runtime parity. Verified all 27 local links and referenced headings. | Read-only reviewer confirmed source fidelity, classifications, playable regression cases, bounded prioritization and no unmeasured runtime claims. No engine tests needed for the documentation-only change. |
| 21 | passed | Gate 21: [art direction](art-direction.md) compares styles and records projection, scale, budgets, states, lighting, import and rendered QA. The existing engine/renderer approval covers the reversible native assets. | Read-only reviewer confirmed every criterion and the official Godot axes, lighting and glTF conventions; no new installation or architectural approval required. |
| 22 | passed | Gate 22: [native assets and provenance](art-direction.md#native-asset-provenance-and-import), [asset tests](../game/presentation_test.gd) and [rendered measurements](#representative-asset-checks). | Read-only reviewer passed every criterion against code, import/test logs and viewport captures. No independent rerun or live-load performance measurement. |
| 23 | passed | Gate 23: [controls, feedback, overview and text scaling](#skirmish-usability-checks); [manual keyboard/mouse checklist](../README.md#keyboard-text-size-and-non-color-cues) authored, not run by a person. | Read-only reviewer reran headless controls and confirmed the scripted Windows evidence. The primary strengthened the map overview and focus traversal after review; both final controls runs passed. |
| 24 | passed | Gate 24: [save reconstruction, malformed-input handling, and durable settings](#skirmish-persistence-checks). | Read-only reviewer passed every criterion against code and primary logs; no independent runtime rerun. The primary also verified round-trip cancel/resume of a construction site and documented the engine encoding caveat. |
| 25 | passed | Gate 25: [before/after performance, stability and caveats](#performance-and-stability-checks). | Read-only reviewer reran headless performance, movement, skirmish and save checks; matched traces, counts, table figures and thresholds. Inspected but did not rerun the Windows render logs. |
| 26 | passed | Gate 26: [scope decision and phased backlog](optional-scope.md), including data-only scenarios and lockstep versus authoritative networking. | Read-only reviewer passed every criterion and checked local links and absence of optional-mode code. No tests needed for the documentation-only change. |
| 27 | passed | Gate 27: [release-readiness audit and clean-source checklist](release-readiness.md). Local current/history checks reported no alerts; public distribution remains blocked. | Read-only reviewer spot-checked Git, allowlist, asset types and data and passed all criteria. No independent rerun of the credential-pattern scan or legal clearance. |
| 28 | passed | Gate 28: the [repaired private pack](#gate-28-hud-click-repair) launches and completes a skirmish. Automated checks passed; the original smoke and repaired-pack manual retests cover all 15 checklist items. | Independent read-only reviewer verified both pack hashes, all 39 final source hashes, the 45-entry pack directory and hashes, the shortcut and Git exclusion. Reviewed all receipts and passed each criterion; did not rerun or re-observe gameplay. |

### Movement baseline

- [Movement tests](../game/movement_test.gd) verify that four clear worker
  cells take 16 ticks, that workers stop and take stable obstacle detours,
  and that unreachable orders preserve existing routes. Separate tests
  exercise formation slots, crossing and replacement orders, and identical
  replay states with reversed spawn order. The [scene test](../game/controls_test.gd)
  submits actual right-click input and checks movement of only the selected
  worker, updated picking and ring position, and feedback on rejection.
- The [guarded commands](../README.md#open-and-test-the-godot-bootstrap-windows-powershell)
  ran headless import, default launch, bootstrap smoke, controls and three
  fresh benchmark processes, all with exit 0 and no Godot errors. The
  [local transcript](../local/tools/godot/4.8-standard/gate15-validation.log)
  records Windows 11 Pro x64, Core Ultra 9 288V (8 cores, 8 threads), 31.6 GiB
  reported RAM, and Godot Standard `4.8.stable.official.6b1d9928d`. An
  allowlisted source-only copy also passed import, controls and movement
  checks without existing caches or private inputs; the copy was removed.
- Benchmark: 32 × 32 fixture, 20 infantry per side, two opposite-side move
  orders, 3 ticks per cell. The benchmark rotates the opposing start 180°
  instead of mirroring it horizontally like the playable fixture. The groups
  approach on opposite sides of the obstacle; this is not a shared-lane
  stress test. All 40 accepted, crossed, and stopped by tick 168
  in all three runs. No shared cells or sampled positions. Combined planning
  took 51.43–55.65 ms; mean simulation tick was 0.936–0.966 ms and the
  highest measured tick was 10.378 ms. These are observed samples from the
  editor console build, excluding rendering and test assertions. They do
  not establish rendered FPS, peak capacity or a worst-case bound.

### Economy checks

- [Economy tests](../game/economy_test.gd) verify one unit gathered per five
  adjacent ticks, a 10-unit capacity, and two deposits (10 then 2) from a
  12-Food patch. Stockpiles only change at a friendly adjacent drop-off, and
  remaining plus carried plus delivered stays constant on every tested tick.
  Separate scenarios verify a missing or blocked drop-off, waiting and
  retrying, partial-load interruption and resource switching, and equal
  distances resolved by building ID.
- The detached snapshot survives a JSON encode/decode with the selected
  patch, load type and quantity, partial progress, task and remaining
  quantities. Saving and reloading the entire match is not implemented.
  [Fixture data](../game/map.cfg) is original provisional balance only.
- The [scene test](../game/controls_test.gd) verifies stockpiles of 60 Food,
  60 Fiber and 40 Stone per side and six 120-unit patches. A right-click
  through the active camera triggers a gather, and the first delivery raises
  the displayed Food to 70. This is a headless integration check, not a
  manual rendered QA run or an observation of the original game.
- The [guarded commands](../README.md#open-and-test-the-godot-bootstrap-windows-powershell)
  passed import, default launch, smoke, controls, movement (40/40 across
  in 168 ticks) and economy on the final prototype. The
  [local transcript](../local/tools/godot/4.8-standard/gate16-validation.log)
  is ignored; the Git dry-run lists only the original source and UID files.
  A temporary allowlisted source-only copy also passed import, economy and
  controls without existing caches, and was removed.

### Production checks

- [Production tests](../game/production_test.gd) reject blocked, occupied,
  reserved, out-of-bounds and unaffordable placements. They verify the
  30-Fiber depot debit, 39 unfinished ticks, interruption and resumption
  to completion at 40 adjacent ticks, as well as a one-time cancellation
  refund and reuse of the freed footprint.
- HQ training accepts two orders, rejects over-capacity and unaffordable
  orders, charges 20 Food per acceptance, refunds an unspawned order,
  and spawns a worker at 25 ticks. A blocked queue waits until an adjacent
  cell clears,   without additional spending. Barracks, workshop, infantry and vehicle
  have separate exact debit and completion-tick checks.
- The [scene test](../game/controls_test.gd) uses a 1152 × 648 headless
  viewport and sends mouse clicks to the actual **Place Depot** and
  **Train Worker** buttons and the map. It verifies move interruption and
  reassignment, a queue cancellation/refund, completion and the new worker
  placeholder. No rendered interaction or legacy trial is claimed.
- The [guarded commands](../README.md#open-and-test-the-godot-bootstrap-windows-powershell)
  passed import, default launch, smoke, controls, movement (40/40 across
  in 168 ticks), economy and production. See the ignored
  [local transcript](../local/tools/godot/4.8-standard/gate17-validation.log).
  Git dry-run includes the original rules, sources and script UIDs only.
  A temporary source-only copy passed import, controls and production; it
  did not have existing Godot caches and was removed afterward.

### Combat checks

- [Combat tests](../game/combat_test.gd) verify enemy-only military orders,
  flat armor (5 − 2 = 3 and a one-point minimum), exact 10-tick infantry
  cadence, Manhattan range to the nearest building cell, and simultaneous
  lethal attacks including idle retaliation. They verify that death frees
  both occupied and reserved movement cells, clears pursuit and worker
  state, and removes destroyed buildings and their production queues.
- **R1 follow-up:** Vehicle range/cadence initially disagreed with the slice.
  Corrected the data to three cells and 15 ticks, added a behavioral test
  for approach to three cells and the 15-tick interval, and adjusted the
  building-distance fixture to distinguish footprint range from anchor
  range. Combat and controls passed again after the correction.
- Research requires a completed friendly Workshop, costs 20 Fiber,
  runs beside the barracks' unit queue, and completes on tick 30, not 29.
  The tests verify +1 damage for a surviving infantry unit, side
  isolation, and rejection of duplicate research without spending.
  [Combat rules](../game/rules.cfg) are original provisional values.
- The [scene test](../game/controls_test.gd) clicks an unobstructed enemy,
  observes an attack order and verifies target removal. The placeholder
  hit effect is presentation only. No rendered QA or original behavior
  match is asserted.
- The [guarded commands](../README.md#open-and-test-the-godot-bootstrap-windows-powershell)
  passed import, default launch, smoke, controls, movement (40/40 across in
  168 ticks), economy, production and combat. The
  [local transcript](../local/tools/godot/4.8-standard/gate18-validation.log)
  and caches remain ignored. A temporary allowlisted source-only copy
  passed import, controls and combat and was removed.

### Skirmish checks

- The [skirmish test](../game/skirmish_test.gd) runs two copies of the
  original scenario with seed 719 selecting the same non-combat player
  command. They match sorted movement, economy, production and combat
  state tick by tick. The deterministic opponent completed its barracks
  at tick **54**, delivered its first Fiber at **63**, trained three
  infantry at **159**, and ordered their attack at **160**. The player
  lost at tick **305** in both runs. No measured legacy behavior or
  difficulty claim follows from this.
- A separate fixture puts an enemy within five cells of the opposing HQ;
  three idle infantry defend instead of advancing. Controlled scenarios
  verify victory, simultaneous HQ destruction, and a draw at 9,000 ticks,
  with final state and orders frozen. They use deliberately reduced HQ HP
  for same-tick cases; the full opponent opening uses the normal 100 HP.
- **R1 follow-up:** Net Fiber was not a reliable delivery detector because
  the opponent spends the same resource. The opening test now observes
  the actual deposit event. It also checks the Fiber, barracks and Stone
  assignments and reports the measured ticks.
- **Measured failure case:** A unit occupying the fixed site prevents the
  opponent from placing a barracks; none existed at tick 60. After the unit
  was moved off, the existing retry rule reserved the site at tick 71.
  There is no alternative-site strategy. The scenario reran successfully
  without altering the opponent.
- The [scene test](../game/controls_test.gd) uses a controlled opponent-off
  fixture to verify input and a visible Victory result after destroying the
  opposing HQ. The [guarded commands](../README.md#open-and-test-the-godot-bootstrap-windows-powershell)
  passed import, default launch, smoke, controls, movement, economy,
  production, combat and skirmish. See the [ignored local transcript](../local/tools/godot/4.8-standard/gate19-validation.log).
  Import, controls and skirmish also passed from a temporary source-only copy
  with no existing caches; the copy was removed.

### Representative asset checks

- [Original worker, HQ, terrain and pulse sources](../game/art/), plus the
  combat line, use Godot primitives with vertex palettes and native scenes.
  The map, hit bounds, fixed ticks and rules retain their existing owners.
  No new tools, renderer, imported assets or game files.
- The [guarded validation transcript](../local/gate22-render/validation.log)
  records headless editor import, default launch, all eight Godot checks,
  and clean import and presentation from an allowlisted source-only copy.
  R1 fixed two missing cylinder arguments, worker wheels extending below
  the floor, and the smoke check for the replaced board mesh.
- Workers use 248/272 idle or 260/284 loaded triangles by side; HQ uses
  184/196. Both use two opaque surfaces. Ground uses two triangles per
  cell, and blocked rock plus its underlying ground uses 46 per blocked cell.
  Worker routing/harvest and HQ production drive cues; move, delivery and
  impact cues were checked for creation and expiration.
- The [render command](../README.md#open-and-test-the-godot-bootstrap-windows-powershell)
  ran on Windows 11 Pro, Intel Core Ultra 9 288V and Arc 140V, driver
  32.0.101.9261, Godot 4.8 Compatibility/OpenGL 3.3, 1152 × 648, VSync off.
  Each zoom used 60 warmup frames and 240 wall-clock intervals with six
  workers, two HQs, six patches and one selection ring in an idle 32 × 32
  fixture. Both registered 26 visible draw calls and 6,270 visible
  primitives. At 0.75×, mean/p95/max were 1.392/1.913/2.723 ms; at 2×,
  1.329/1.832/2.571 ms. An earlier iteration showed a 20.156 ms outlier.
  Neither run is a GPU timer, monitor FPS, or live-play capacity claim.
- Inspected the local [0.75×](../local/gate22-render/zoom-0.75.png),
  [2×](../local/gate22-render/zoom-2.00.png), and
  [effect](../local/gate22-render/effects.png) viewport captures for terrain
  height, team marks, worker/HQ silhouettes, selection and move/impact
  feedback. The hit in the capture is a controlled signal, not a match
  combat trial. The tiny worker marks at minimum zoom and overlap between
  the old HUD and distant HQ at maximum zoom motivate Gate 23 readability
  work. Pose and delivery checks are scripted; the optional Blender/glTF path
  was not exercised.

### Skirmish usability checks

- The [native HUD](../game/field_hud.gd) presents stock counts, selected
  unit/building HP, action feedback, queue count, construction/training
  progress, resource wait states and costs in button tooltips. Visible
  keys, a reticle, and focus/selection outlines provide alternatives to
  mouse-only or color-only cues. No simulation or combat rules changed.
- The [controls test](../game/controls_test.gd) passed headlessly and in
  the Windows Compatibility renderer with scripted scene input.
  It exercises mouse movement, gathering, construction, train/cancel,
  attack and victory, plus keyboard targeting, map overview, HQ jump,
  worker cycling, keyboard placement mode, Tab/Shift+Tab and Enter.
  A drag released over the command panel clears without issuing a command.
- Inspected the local [queue](../local/gate23-ui/queue.png) and
  [focused 150% HUD](../local/gate23-ui/keyboard-and-text-150.png) captures
  at 1152 × 648 and 800 × 480, respectively. R1 fixed a guide clipped at
  maximum text size and verified that it no longer overlaps other panels.
  The [validation log](../local/gate23-ui/validation.log) also records
  headless presentation and deterministic skirmish regressions.
- The [manual checklist](../README.md#keyboard-text-size-and-non-color-cues)
  remains available for a human smoke. Native project-manager capture showed
  a blank surface, so it was not possible to drive the physical-window
  checklist through that route. No human, screen-reader, tooltip-hover or
  input-latency measurement is claimed by this gate.

### Skirmish persistence checks

- The [match store](../game/match_store.gd) saves player commands and the
  completed tick in a bounded versioned record. It replays into a
  separate skirmish against the original prototype map and rules before
  swapping scenes. Missing, mismatched and malformed slots show a load
  error and leave the live match intact. A temporary sibling file is
  used for writes. HUD text size persists in a separate settings file.
- The [save test](../game/save_test.gd) restored an active fixture at tick
  12 with construction, routing and training in progress. It matched every
  subsequent tick through the result at 305, restored that terminal result,
  and also exercised canceled and resumed construction. It rejected
  invalid JSON, missing orders, invalid arguments, an impossible command,
  unknown format, mismatched rules/state and an oversized file. The
  documented version 0 fixture and default/saved/invalid setting cases passed.
- [Guarded validation](../local/gate24-save/validation.log): editor
  import, all nine headless checks and Windows-rendered controls passed.
  Tests used a synthetic slot and profile, not the user's saved data.
  Runtime saves use `user://`; generated evidence remains in ignored `local\`.
  The [compatibility policy](../README.md#save-and-resume-a-skirmish)
  documents the bounded first-slice format, reset camera/selection and
  data/simulation compatibility. This does not claim replay portability
  across engine or game revisions.

### Performance and stability checks

- [Reproduction commands](../README.md#reproduce-the-performance-baseline).
  Provisional budgets on the reference machine: each planning batch ≤400 ms,
  tick p95 ≤20 ms (10 Hz simulation), rendered frame interval p95 ≤16.7 ms,
  and skirmish/render static memory peak ≤128 MiB. The repeated-match test
  also checks for less than 8 MiB start-to-end static allocator growth.
  Windows 11 Pro; Intel Core Ultra 9 288V (8 logical processors), Arc 140V,
  driver 32.0.101.9261; Godot 4.8 Standard Compatibility/OpenGL 3.3.
- The [unoptimized profile](../local/gate25-performance/baseline.log)
  assigned 96% of the median 80-infantry initial planning time to BFS
  (about 200 of 208 ms). Replan BFS also accounted for most time inside
  movement ticks. The [movement fix](../game/movement.gd) removes repeated
  terrain checks for unit-specific BFS without changing traversal order,
  legal neighbors, path tie-breaks, or reservations.

| Headless workload | Before | After |
|---|---|---|
| 16 infantry, 32 × 32, one-cell gate, three trials | Median plan 18.999 ms; tick p95 range 3.657–4.727 ms | Median plan 13.683 ms; tick p95 2.598–2.966 ms |
| 80 infantry, 48 × 48, two lanes, three trials | Median plan 208.207 ms; tick p95 7.648–9.416 ms | Median plan 149.144 ms; tick p95 6.012–6.558 ms |
| 12 full 32 × 32 skirmishes, 3,660 ticks | Tick p95 0.994 ms; 46.21 MiB static peak | Tick p95 0.809 ms; 46.21 MiB static peak |

- In the [final profile](../local/gate25-performance/optimized.log),
  both route workloads retained their position traces, tick counts (137 and
  213), and search counts. All moves were accepted and finished without
  shared cells or sampled positions. The 12 skirmishes each reached the
  expected result at tick 305; static allocator start/end were 46.12/46.16 MiB.
  The one-cell test is one-directional; two opposing groups through one
  shared gate and long-session leak behavior remain unverified.
- In the [Windows rendered trial](../local/gate25-performance/render-after.log)
  at 1152 × 648 with VSync off, 46 mobile actors, 20 rings, two HQs and six
  patches ran 30 ticks over three measured seconds after 90 warmup frames.
  1,458 intervals: mean 2.058 ms, p95 2.861 ms, max 12.201 ms; 85 draw calls,
  14,046 primitives, 60.06 MiB peak static memory. The
  [before run](../local/gate25-performance/render-before.log) had p95
  2.631 ms, so no frame-time improvement is claimed. Planning is outside
  the render sample; these are engine allocator bytes and wall-clock
  intervals, not process RSS, VRAM, GPU timings, display FPS, or limits on
  live unit counts.
- [Regression transcript](../local/gate25-performance/regressions.log):
  guarded editor import and movement, skirmish and save checks passed.

### Private build checks

This section records the **superseded first pack**. For play, use the
[verified repaired pack](#gate-28-hud-click-repair).

- **Original output and dependencies:** [Original build folder](../local/private-build-5448814f8440498baa647325d643c61c/)
  (ignored). From the root, `pwsh -NoProfile -File .\tools\build_private.ps1`
  stages reviewed `game\` source in a fresh folder, does a guarded Godot
  import and `--export-pack`, and removes the stage. Open
  [Play RTS Prototype.lnk](../local/private-build-5448814f8440498baa647325d643c61c/Play%20RTS%20Prototype.lnk)
  in place. It uses the approved Godot 4.8 Standard Windows x64 executable
  (`4.8.stable.official.6b1d9928d`) with `--main-pack`, Compatibility rendering,
  and a 1152 × 648 window. No loose source or exported standalone executable,
  runtime add-on, installation, or export template is needed.
- **Provenance and repeat export:** The [manifest](../local/private-build-5448814f8440498baa647325d643c61c/manifest.json)
  records base `HEAD` `1aa6f6b9aa2b4e315d645f496752283cfca77c34`, a dirty
  worktree, 39 exact staged source hashes, dependencies, tested OS, controls,
  known issues and the build command. The pack is 99,956 bytes, SHA-256
  `6fb311a05c10400e6b05d4700691d4c2f02165976e3788d4485ea85e06e86c10`.
  The [pack audit](../local/private-build-5448814f8440498baa647325d643c61c/pack-verification.log)
  found exactly 45 expected runtime entries, including the two original
  configs with matching hashes, and no test, legacy, or private input files.
  The repeat export from the same source hashes had the same paths and
  skirmish result, but differed in five generated scene entries. The command
  is repeatable; the pack is not guaranteed byte-identical.
- **Automated regression:** `python -B -m unittest discover -s .\tests -v`
  passed all 20 tests. A clean copy of the allowlisted sources passed the
  guarded import and default startup, all nine headless gameplay checks and
  the performance harness. Windows-rendered presentation, controls and
  performance modes also passed, with frame interval p95 2.460 ms and
  allocator peak 60.06 MiB on the [rendered fixture](../local/private-build-5448814f8440498baa647325d643c61c/source-tests/performance-render.log).
  See the [commands](../README.md#open-and-test-the-godot-bootstrap-windows-powershell)
  and [receipts](../local/private-build-5448814f8440498baa647325d643c61c/source-tests/).
- **Pack startup and completion:** From the output folder, `--headless
  --main-pack .\rts-prototype.pck --quit-after 3` exited successfully. The
  [external smoke script](../tools/check_private_pack.gd) used the pack's
  configured main scene and no development assets. In both
  [headless](../local/private-build-5448814f8440498baa647325d643c61c/pack-skirmish.log)
  and [Windows-rendered](../local/private-build-5448814f8440498baa647325d643c61c/pack-render.log)
  runs the idle player lost at tick 305 and the HUD showed **Defeat** and
  **Orders are closed**. The [opening](../local/private-build-5448814f8440498baa647325d643c61c/opening.png)
  and [result](../local/private-build-5448814f8440498baa647325d643c61c/result.png)
  images are scripted viewport captures, not manual evidence.
- **Manual smoke (2026-12-30):** The user ran the private shortcut and
  responded to all 15 [checklist items](../README.md#rendered-input-checklist);
  see the [itemized receipt](../local/private-build-5448814f8440498baa647325d643c61c/manual-smoke.txt).
  The visible launch passed in a maximized window, resolving the earlier
  black desktop-capture uncertainty. A fresh-match movement retest passed,
  and right-click orders closed after HQ loss as intended. The HQ selection
  retest passed, as did text scaling at both 1152 × 648 and 800 × 480.
- **R1 follow-up:** Mouse **Train Worker**, **Cancel site**, and **Cancel
  last** did nothing on the user's fresh-match retests. Keyboard training
  worked, and a queue was visible in a separate check. The HQ fell
  before the research prerequisites could be met, and blocked-site and
  insufficient-resource feedback were not separately confirmed. This
  receipt belongs to the original pack hash above.

### Gate 28 HUD click repair

- **Reproduced:** The [controls test](../game/controls_test.gd) sends mouse
  down, advances one 100 ms simulation tick, and sends mouse up. The
  [original pack](../local/gate28-click-regression/original-pack-clicks.log)
  did not train or refund for any of the three clicks. The
  [targeted probe](../local/gate28-click-regression/boundary.log) showed
  the button was briefly hidden, the release was still inside its bounds,
  the match was active, and no pressed signal was emitted.
- **Fix:** [Bootstrap HUD updates](../game/bootstrap.gd) now apply each
  button's final visibility directly. A tick no longer hides and re-shows
  commands that stay available, so Godot keeps the pending mouse input.
  Construction, training, refunds and simulation timing are unchanged.
- **Repaired pack:** [Build folder](../local/private-build-2d682a5c775043e3b52761580ac1f67d/),
  [shortcut](../local/private-build-2d682a5c775043e3b52761580ac1f67d/Play%20RTS%20Prototype.lnk),
  and [manifest](../local/private-build-2d682a5c775043e3b52761580ac1f67d/manifest.json).
  Built with `pwsh -NoProfile -File .\tools\build_private.ps1`. The PCK hash
  is `9e53b161cb8f0270bc7fddb23a614a046c53c1fe14399eb4f658391be45bc1f3`.
  The [verification](../local/private-build-2d682a5c775043e3b52761580ac1f67d/pack-verification.log)
  matched all 39 source hashes and 45 audited resource paths; the only
  changed authored runtime source was the bootstrap script.
- **Reverification:** Clean-source import, startup, all 20 Python tests,
  10 headless Godot suites, and 3 Windows-rendered suites passed. Running
  `--main-pack .\rts-prototype.pck --script <absolute controls_test.gd>` against
  the repaired pack passed the three timed clicks with both
  [headless](../local/private-build-2d682a5c775043e3b52761580ac1f67d/pack-controls.log)
  and [Windows](../local/private-build-2d682a5c775043e3b52761580ac1f67d/pack-controls-render.log)
  display modes. The [rendered pack smoke](../local/private-build-2d682a5c775043e3b52761580ac1f67d/pack-render.log)
  reached Defeat at tick 305.
- **Manual retest:** The [repaired-pack receipt](../local/private-build-2d682a5c775043e3b52761580ac1f67d/manual-smoke.txt)
  records successful mouse training and site/queue cancellation, distinct
  order feedback, a readable cost tooltip, and HUD/focus at both window
  sizes. The user completed infantry damage research at quarter speed and
  separately confirmed the normal-speed match result. Earlier successful
  checks outside the repair remain in the original receipt; they are not
  claimed as new human observations.
- **Independent review:** Passed the full gate on the exact repaired pack.
  The read-only reviewer rehashed both packs and the final authored source,
  independently parsed and checked the packed directory, and confirmed the
  shortcut target, ignore rules, and empty staged diff. Test and play
  results were reviewed from the receipts, not independently rerun.

### R1 blocker and R3 checkpoint

- **Resolved 2026-12-31:** Gate 8 passed after the user ran E01–E03
  manually; see [M8-OBS-001](evidence-log.md#m8-obs-001). The original
  blocker text below is kept for history.
- **Failed criterion (historical):** Gate 8 needs three mechanics with traceable observations
  and testable acceptance criteria. The local observation intake path does not
  exist; repeating inventory or schema tests cannot supply this evidence. To
  reopen Gate 8, supply or capture private [E01-E03 trials](experiments.md#five-experiments-in-priority-order)
  showing movement start/arrival, the first delivery and stockpile change, and
  placement/progress/completion with the conditions and timings recorded.
- **File-only result:** The [manual check](evidence-log.md#m3-doc-001) supports
  three player-facing command rules. The
  [DAT prefix check](evidence-log.md#m2-dat-001) confirmed a raw-DEFLATE header
  and independently documented header counts in both DAT files. The
  [record check](evidence-log.md#m2-dat-002) then verified selected Worker
  (118) and Command Center (109) settings in each file. The
  [base forage check](evidence-log.md#m2-dat-003) links the berry target class
  to the forage variant and identifies two configured drop-site slots and a
  capacity of 10. Observed movement speed, the first delivery trigger and
  elapsed construction time remain unknown.
- **Safety and dependencies:** No legacy-game execution,
  copied manual prose or exported payload. The
  public repositories were used as format references, not as evidence of
  this installation's game values.
- **Verified changes:** [Reconnaissance](reconnaissance.md),
  [format notes](format-notes.md), [tool compatibility](tool-compatibility.md),
  [evidence log](evidence-log.md), [data catalog](data-catalog.md), and
  [experiment plan](experiments.md) updated or added. The new
  [header probe](../tools/probe_headers.py) and [schema files](data-catalog.md#proposed-interchange-schemas)
  passed three header tests and four synthetic schema tests respectively. The
  earlier real-game inventory was reused, not regenerated.
  `git ls-files --stage` and `git diff --cached --name-only` showed no game
  files tracked or staged; private output remains ignored.
- **Record probe validation:** `python -B -m unittest discover -s .\tests -p test_probe_dat_records.py -v`
  passed six synthetic tests. Default mode still returns matching selected
  fields for seven copies of each record in the base DAT and nine in the
  expansion-named DAT. The [hash-verified forage command](evidence-log.md#m2-dat-003)
  matched the separate offset check; `--forage` on the expansion DAT exited
  with code 2 before scanning records. Source sizes and write times were
  unchanged. `git check-ignore -v` and `git add -n -- .` confirmed all game
  files and the private inventory remain outside Git.
- **Combined regression check:** `python -B -m unittest discover -s .\tests -v`
  passed all 20 tests. Static slice fixture checks validated the starting
  geometry, routes and evidence links. The 600-tick AI opening target is an
  acceptance criterion, not a measured result.
- **Bootstrap checkpoint:** The Godot project contains no recovered game
  content and does not depend on the private inventory. The exact Git
  allowlist includes the original sources and generated script UID
  sidecars, not caches, executables or private inputs. The
  [runtime log](../local/tools/godot/4.8-standard/gate13-validation.log)
  records `--headless --path <game> --import`, `--script res://smoke_test.gd`
  with `Bootstrap smoke test passed.`, and default `--quit-after 3` startup.

## Post-Gate 8 tuning

- **Decision (user-approved):** The user chose to tune gathering speed and build times
  toward the [observed mechanics](../specs/observed-mechanics.md). All buildings are
  scaled by one factor. Movement is unchanged because observed tile distances are
  user estimates.
- **Changes:**
  - In [map.cfg](../game/map.cfg), `gather_ticks_per_unit` 5 → 13.
  - In [rules.cfg](../game/rules.cfg), build ticks: Depot 40 → 135, Barracks 50 → 169,
    Workshop 60 → 203 (×3.375).
  - Costs, capacity, training and combat are unchanged.
- **Rationale (hypothesis, medium–low confidence):**
  - 135 ticks matches the 13.34–13.74 s Normal-speed shelter build.
  - 13 ticks per unit fills a load of 10 in about 13 s. That is the observed ~20.6 s cycle
    minus an estimated ~4 s walk each way.
  - The Depot is the nearest prototype analog, not a legacy equivalent.
- **Test updates:**
  - The production, combat and scene-controls tests now read build and gather durations
    from the configs instead of hard-coding 40/50/60 ticks or fixed tick budgets.
  - The performance stability check now requires all 12 matches to end identically in a
    loss before the tick limit, instead of at pinned tick 305.
  - The [pack checker](../tools/check_private_pack.gd) now expects the idle Defeat at
    tick 423. Its frame budget was raised (4800 frames; README `--quit-after 5000`).
- **Verification:**
  - Import, all nine headless suites, the rendered controls check, and headless and
    rendered performance all passed with their exact markers and no error lines.
  - The checker passed against the project source.
  - `python -B -m unittest discover -s .\tests` passed 21 tests.
  - The seed-719 AI opening is Fiber 143, barracks 173, three infantry 278, attack 279,
    all still under the 600-tick target. The unopposed loss moved from tick 305 to 423.
- **Consequences:**
  - Saves made before tuning are refused under the existing
    [compatibility policy](../README.md#save-and-resume-a-skirmish), because the
    map/rules digests changed. The simulation revision was not bumped; no code
    semantics changed.
  - The [verified private build](#gate-28-hud-click-repair) predates this tuning and
    still contains the old configs.
- **Tuned private pack (2026-12-30):** `tools\build_private.ps1` built
  `local\private-build-d78fe82230344fd5861c7dc154d6c2d4\rts-prototype.pck`
  (SHA-256 `9a128d5c…0fa0`). Its packed `map.cfg` (`9f92f9e0…4baa`) and `rules.cfg`
  (`d557539a…25d7`) match the tuned source. The pack checker passed with
  `Packed idle skirmish: Defeat at tick 423; result HUD shown.`, exit 0 and no error lines.
  The manual pacing check was user-reported in the tuned pack:
  - **First delivery:** Food rose by 10 after a wait that felt about right.
  - **Depot:** 30 Fiber was taken at placement, and the build time felt about right.
  - **Overall pacing:** felt good over a few minutes of gathering, building and training.
  - **Load:** a pre-tuning save was refused with a message, and the match continued.
  - **Problems:** no crash, freeze or glitch was seen.

  These are subjective, untimed impressions, not new measurements of the legacy game.

## Next prompt

**Resume point (paused 2026-12-31, user out of credits): HD art integration, part done.**
- Done and tested: [asset_source.gd](../game/art/asset_source.gd) now loads an optional
  sharpened copy from `game/content/hd/<same sheet path>` if it is an exact integer
  multiple (2× or more) of the original. It reports the original size through
  `set_size_override`, generates mipmaps and adds `"scale"` to the sprite, terrain and
  interface entries. Otherwise it falls back to the original. The user argument
  `--original-art` turns it off. [piece.gd](../game/art/piece.gd),
  [fabrication.gd](../game/art/fabrication.gd) and
  [original_panel.gd](../game/hud/original_panel.gd) switch to linear mipmapped filtering
  only when scale > 1. With no `hd/` folder, behaviour is unchanged: the content,
  presentation and smoke suites pass.
- Not yet done:
  1. Write `tools/upscale_content.gd`. Allowlist it in `.gitignore`. Read
     `game/content/manifest.json`, upscale each frame cell separately to avoid bleed
     between frames, and write ×4 sheets plus a provenance JSON to `game/content/hd/`.
     Use xBRZ (`local/tools/xbrz/xbrz_cli.exe 4 w h in.rgba out.rgba`) for worker,
     infantry and vehicle. Use Real-ESRGAN for everything else:
     `local/tools/realesrgan/bin/realesrgan-ncnn-vulkan.exe -n realesrgan-x4plus -s 4 -t 128 -f png -i dir -o dir`.
     `-t 128` is required on this GPU. Upscale terrain and the panel as whole sheets and
     the buttons frame by frame.
  2. Add content tests: a wrong-size HD sheet is ignored, and a 4× sheet loads with
     scale 4 at the original size.
  3. Check screenshots: confirm Sprite3D, AtlasTexture regions and `draw_texture_rect`
     honour the size override. If they don't, pass the scale explicitly.
  4. Get a rubber-duck review. Add a decision row and README regeneration commands.
     Ask the user to check it in play.
- Then continue the approved backlog: C-21, C-07, the C-08 play check, C-17, C-19, and
  the C-04/05/06/09 regression tests.

**Gate 30 result:** All ten DRS archives follow the public layout with a 60-byte
copyright field. No encryption or compression was found at the container level. The
first 512 bytes of each entry match SLP, WAV, JASC palette or BMP signatures, or are
printable text. Entry contents are not yet decoded
([M30-DRS-001](evidence-log.md#m30-drs-001)). The indexes are in ignored
`local/gate30-drs/`.

**Gate 31 result:** [decode_slp.py](../tools/decode_slp.py) decodes all 112,416 SLP
frames in the six graphics, interface and terrain archives with no structural failures
([M31-SLP-001](evidence-log.md#m31-slp-001)). The user confirmed that the sample renders
(a building, a unit and terrain tiles) have the game's colours and shapes. Independent
review findings (test coverage, player-fill shade checks, 256-entry palettes) were fixed.
Sample renders are in ignored `local/gate31-slp/render/`.

**Gate 32 result (user confirmed 2026-12-31):** [import_content.py](../tools/import_content.py)
writes original worker sprite sheets into ignored `game/content/`.
[asset_source.gd](../game/art/asset_source.gd) loads them, and workers then draw as the
original droid with the stand, walk and action animations. Without content, the
placeholder models remain. The worker SLPs (2371, 2383, 2359) come from `GENIE.DAT`
graphic records named `UNIT-WORKERA1-*`. Their roles and facing order are medium-confidence
inferences ([M32-SEAM-001](evidence-log.md#m32-seam-001)).

**User check:** In play (F5), the workers look and animate right, face the way they walk,
and are about the right size against the tiles. The user noticed that units never move
diagonally: [movement.gd](../game/movement.gd) searches four directions only. They asked
for diagonal movement, which is a rule change that will shift the tuned travel times.

**Gate 33 result (user continued 2026-12-31):** [dat_catalog.py](../tools/dat_catalog.py)
catalogues 19 Empire and Rebel records and 141 graphics from the private copy
([M33-DAT-001](evidence-log.md#m33-dat-001)). The rules now use the original costs and
creation times (seconds × 10 ticks) and four resources: Food, Carbon, Ore and Nova. The
start stockpile is 200/200/100/0. Each side's workers use their own faction's sprites.
Defaults chosen while the user was away (all reversible): converted original values,
one generic Depot, Nova with no deposit yet, and the Forager animation as the gather pose.
Hit points, combat, speeds and gather rates are still placeholders. Hypothesis (medium
confidence, one building type): × 10 plays like the original's Slow speed, because the
user's Slow Shelter trial matched the DAT's 20 s. All 45 Python tests and 11 Godot suites
pass; re-import is byte-identical. Old saves are rejected because the rules changed.

**User check:** In play (F5), Empire workers (yours) and Rebel workers (opponent) look
different, and the HUD shows Food, Carbon, Ore and Nova with the new costs.

The user said "continue" without reporting a problem, so Gate 33 is treated as done.

**Gate 34 result (user confirmed 2026-12-31):** The catalog now includes the DAT terrain table
(53 terrains in `genie_x1.dat`). The importer writes GRASS1 and ROCK1 from `TERRAIN.DRS`
as unpadded 10 × 10 tile sheets. The game draws them on the 32 × 32 map with the same
camera. Each cell picks the frame that keeps the original pattern seamless
([M34-TER-001](evidence-log.md#m34-ter-001)). The boulders still mark the blocked area.
Without imported content, the placeholder ground remains. All 50 Python tests and 11
Godot suites pass.

**User check:** The user said the grass looks great, and asked for the grid lines to be
hidden by default with an in-game toggle. **G** or the **Grid** button now shows or hides
them, and the choice is remembered. Known differences: the camera is steeper than the
original (cells look about 14% taller), and there is no blending between terrains.

**Gate 35 result (passed; the user confirmed on 2026-12-31 that everything sounds good):** The catalog reads the DAT sound
table (1430 sounds) and each piece's sound fields. The importer copies 80 original WAVs
unchanged from `SOUNDS.DRS` and `sounds_x1.drs` into ignored `game/content/sound/` and
checks each one is plain PCM ([M35-SND-001](evidence-log.md#m35-snd-001)). In play, your
units speak when created, selected, moved and given orders. Weapons fire, and units and
buildings sound their deaths on both sides. **N** or the **Sound** button turns sound on or
off, and the choice is remembered. Without imported content the game is silent. All 54
Python tests and 11 Godot suites pass.

**Gate 36 progress (step 1 of the slice, 2026-12-31):** Units now move freely at any angle,
as the user decided. A move across open ground is one straight line, a detour around a wall
is shortened to straight legs, and no route squeezes between two diagonally touching blocks.
Units that stop halt where they stand. The movement checks, the 40- and 80-unit route
benchmarks (planning 290–318 ms against a 400 ms budget; 95th-percentile tick 7–15 ms
against 20 ms) and all 11 Godot suites pass. Old saves are rejected because replays now
move differently. The independent review found units on crossing diagonals passing through
each other; that is fixed with two new regression tests, along with a head-on livelock it
exposed ([M36-MOV-001](evidence-log.md#m36-mov-001)).

**User check:** In play (F5), send workers and troops to points at odd angles and around the
boulders: they should walk straight lines and turn to face the way they walk.

**Gate 36 progress (step 2, 2026-12-31):** The user chose the original DAT values as the
balance baseline, three game speeds, and processing centres with Nova now, and passed the
movement play check. Slow, Normal and Fast speeds are in: **V** or the speed button beside
**Load** cycles them, the button shows the current speed, and the choice is remembered.
Normal (the default) runs 1.5× and Fast 2× the Slow clock; these multipliers are assumed.

**Gate 36 progress (step 3, 2026-12-31):** The original DAT combat values, the four
processing centres and the Nova deposits are in. Each centre takes only its own resource,
and the HQ takes all four. Construction-complete, research-complete and under-attack alerts
are wired for the player. The DAT names no alert sounds, so 52 unnamed interface WAVs were
extracted to `local\gate36-alerts\` with a listening page, `listen.html`
([M36-SLICE-001](evidence-log.md#m36-slice-001)). The alerts stay silent until the user
names the three IDs. All 55 Python tests and 11 Godot suites pass. The user identified
construction complete as WAV 50330, research complete as WAV 50324 and under attack as
WAV 50316; all three are imported. Several workers can now build one site, each adding
work by the rule in [M36-BLD-001](evidence-log.md#m36-bld-001); right-clicking a site
now plays the order voice. Clicking an enemy unit or building shows its hit points,
attack, armour and range without giving any commands; clicking a resource shows what
remains.

**User check:** Play a skirmish (F5). You should hear the construction-complete,
research-complete and under-attack alerts. Then select two workers and build a Slow
Shelter in the original: if it takes about 15 s instead of 20 s, the builder rule matches.

**Gate 36 progress (step 4, 2026-12-31):** Every unit, building, construction site and
resource patch in the slice now draws its original sprite for both factions
([M36-ART-001](evidence-log.md#m36-art-001)). The catalog reads each building's
construction graphic and the four NATURE resource objects (`--objects 59 348 102 66`).
The importer stacks layered graphics: shadows, lights, the Strike Mech's walking legs and
the crater under an explosion. Units walk, attack, face their target and play their
death; buildings show three construction stages as work progresses, their lights, and
their destruction. The dead body or rubble stays about 5 s after its animation ends.
Each resource patch shows one of the original's look variants. Without imported content,
the HQ and worker keep the placeholder models and everything else keeps its box. All 63
Python tests and 11 Godot suites pass. The independent review's three findings are
fixed, each with a test that fails without the fix: a strike kept its facing, offsets
are kept on single-layer graphics, and sprite cells always contain their anchor.

**User check:** Play a skirmish (F5) and compare with the original: the Trooper, Strike
Mech, HQ, the four centres, Troop Center and Workshop for both sides; sites rising in
three stages; resource patches (orange bushes = Food, trees = Carbon, pink rocks = Ore,
green crystals = Nova); units firing and dying; buildings exploding. Report anything that
looks wrong, sits in the wrong place, or animates at the wrong speed.

**Gate 37 groundwork (read-only, 2026-12-31; Gate 36 stays open):** The interface
archives hold the original in-match interface: bottom panels at 800, 1024 and 1280 widths
in eight variants, a table of element rectangles for each resolution, per-variant
technology, building and unit icon sets, command icons and cursors
([M37-UI-001](evidence-log.md#m37-ui-001)). The panel holds a 4 × 4 command grid, the
object panel, a resource bar, a diamond minimap with normal, combat and resource modes,
and the menu, chat, diplomacy, objectives and tech-tree buttons. The variant-to-civilisation
mapping is unverified. Contact sheets are in ignored `local\gate37-interface\index.html`.
No game code has changed.

**Gate 36 feedback (2026-12-31):** The user confirmed the alerts, several builders,
enemy inspection and all art except Food and Carbon, and reported that the selection
sound now "sounds weird".
- **Food and Carbon:** the shipped campaign scenarios show that the bushes and trees were
  the original's own art ([M36-ART-002](evidence-log.md#m36-art-002)). Food is now the
  original fruit tubs (OBJ-FOODCRT, 615) and Carbon the crystal rock (OBJ-CARBONA2, 217):
  `--objects 615 217 102 66`.
- **Sound:** the cause is not confirmed, because nobody can listen headless. Two defects
  that fit the report were found and fixed, each with a check that fails without the fix:
  - Repeated selections stacked copies of the same voice.
  - Bursts of combat sounds, now heard from every unit, took over the selection voice and
    cut it off.

  Selection, order, move and training acknowledgements now share one voice, and a new
  one replaces the last. Combat, death and alert sounds use eight other voices: an idle
  one first, never the acknowledgement voice.

All 63 Python tests and 11 Godot suites pass, and an independent review found no bugs.

**Gate 36 passed (2026-12-31):** The user confirmed the fruit tubs, the crystal rocks and
the selection sound. They also reported that units walking in front of a building or
resource disappeared behind it. Sprites were sorted by their bounding box, which for a
tall building reaches toward the camera; they now sort by their feet
([M36-DRAW-001](evidence-log.md#m36-draw-001)). A new rendered check,
[draw_order_test.gd](../game/draw_order_test.gd), failed before the fix and passes after.
The headless performance suite misses its wall-clock budget on this machine with or
without the fix (identical routes and traces, slower timings), so it is load, not a
regression.

**Gate 37 step 1 (2026-12-31):** The user sent a photo of the original's in-match screen
(Empire). Its bottom panel is SLP 51121 ([M37-UI-002](evidence-log.md#m37-ui-002)). The
importer now also writes `interface/panel.png`, `interface/buttons.png` and an `interface`
manifest entry with the 24 rectangles from bina 50006. The new
[original_panel.gd](../game/hud/original_panel.gd) draws the panel and shows the resource
numbers, the age text, the five right-hand buttons and the action status. The command box
sits just above it. Checks added: rejected malformed or off-screen layouts, scaling and
placement, slot order, and that clicks and wheel scrolling on the panel do not reach the
world (each check fails without its fix). An independent review found two bugs, wheel
scrolling through the panel and off-screen rectangles being accepted; both are fixed. All
64 Python tests and 10 Godot suites pass; the performance suite still misses its movement
timing budget under load, as before this step.

**Next action:** The user re-imports (README, original content), plays a skirmish (F5) and
compares the bottom panel with the original: art, number positions, the buttons, and how it
looks at their window size. Both sides now start with the
original's resources (Food 200, Carbon 200, Ore 250, Nova 100). After that come the command icons, the minimap,
the object screen and interface sounds.

**User answers (2026-12-31):** Units now show in front of buildings and resources in play
(the draw-order fix is confirmed). Downloading a recommended image upscaler is approved;
its output stays local and only sharpens the original art, with no restyling. Play the
original music and ambient sounds.

**Ghidra audit (2026-12-31):** Both exports were made from the encrypted Steam executables
(`battlegrounds_x1.exe` and `Battlegrounds.exe`), so neither contains game code
([M37-EXE-002](evidence-log.md#m37-exe-002), [M37-EXE-003](evidence-log.md#m37-exe-003)). The subsystem grades
and the proposed corrections are in [docs/validation/](validation/implementation-validation-matrix.md).
Waiting on the user: approval of the findings and backlog, and whether to supply a
DRM-free (GOG) edition for code analysis. The Steam DRM will not be unwrapped. Without a
DRM-free copy, validation continues from the DAT, the archives, play checks and
documented engine behaviour.

**Backlog progress (2026-12-31):** The user approved every finding and backlog item.
Done: C-01 (stale comparison marked superseded), C-03 (copy-only procedure) and C-02,
the population cap ([M37-POP-001](evidence-log.md#m37-pop-001)): the Command Center and
each Shelter house 5, training waits at the cap, and the Shelter can be built (**H**,
provisional). The panel shows units/cap. Earlier saves are refused. A review found that
the AI could abandon an unfinished Shelter; this is fixed and tested. Testing also exposed
a remake-only movement deadlock, recorded as C-21. To check in play: the start shows 3/5, training
waits at 5/5 with "Waiting: build more Shelters", and a finished Shelter raises the cap
to 10.

**GOG re-validation (2026-12-31):** The user bought the DRM-free GOG edition. Its data is
byte-identical to Steam; only the three executables differ, and they hold readable code
([M37-EXE-004](evidence-log.md#m37-exe-004)). The GOG copy in `local\gog-copy\` is now
the single source; re-importing from it produced identical content. The code answered
G-1 to G-8 ([M37-EXE-005](evidence-log.md#m37-exe-005)), and the
[matrix](validation/implementation-validation-matrix.md) and
[backlog](validation/correction-backlog.md#gog-re-validation-summary-2026-12-31) are
regraded. Timing and the builder rule are verified; the queue limit (2 against 15) and
construction-site HP and refunds (C-23) are incorrect; gathering needs the DAT work rates
(C-07). The user approved the revised items in this order: C-10, C-23, C-21, C-07,
C-08 (play check), C-17, C-19, C-22 later.

**Approved corrections (2026-12-31):**
- **C-10:** the training queue holds 15 units per building (`rules.cfg`), and a 16th is
  refused without charge.
- **C-23:** a construction site starts at 1 HP and gains the rest with progress, keeping
  any damage taken meanwhile. Cancelling refunds the unbuilt share of each resource,
  rounded down.
- Saves from earlier revisions are refused (simulation revision 5).
- Mutation checks turned both tests red; a review found no issues.
- To check in play: an enemy site under construction dies quickly, and cancelling a
  half-built site returns about half its cost.

The tuned private pack (`local\private-build-d78fe82230344fd5861c7dc154d6c2d4`) remains
usable. Optional legacy timing trials (movement over a known distance; training time)
are deferred, because gameplay will be reimagined.
Prompt 10 remains skipped. Public distribution is not authorized.
