# RTS Modernization

Milestone 1 starts with read-only reconnaissance of a privately owned Steam copy
of Star Wars: Galactic Battlegrounds Saga. The local copy has been inventoried
and selected file formats and DAT fields have been verified. See the
[evidence log](docs/evidence-log.md) for what is known; runtime behavior has
not been measured.

## Run the synthetic tests (Windows PowerShell)

From the repository root, using the verified Python 3.14 environment:

```powershell
python --version
python -B -m unittest discover -s .\tests -v
```

Inventory and binary data probes use only the standard library. The full
test suite also needs `jsonschema` for the synthetic schema tests. Symlink
tests may skip if Windows does not permit creating links.

## Inventory a local copy

In Steam, right-click the game and choose **Manage > Browse local files** to find
the installation. Once that path is confirmed, work from a separate local copy
under ignored `local\`, never the live Steam directory. Copy ordinary files only;
do not preserve or dereference links or junctions. Keep both trees stable while
copying and inventorying. Example commands after the copy is ready:

```powershell
$source = (Resolve-Path -LiteralPath '.\local\game-copy').Path
$output = Join-Path (Get-Location).Path 'local\inventory\run-001'
python -B .\tools\inventory.py --source "$source" --output "$output"
$LASTEXITCODE
```

The CLI rejects output inside the resolved source directory and does not
overwrite existing reports. Use a fresh run directory each time. It does not
execute, modify, or extract source files.

| Report | Contents |
|---|---|
| `inventory.csv`, `inventory.json` | Regular files sorted by source-relative path, byte size, lowercase final extension (empty if none), and SHA-256. Identical basenames remain separate. |
| `summary.json` | File and byte totals by extension, count of successfully hashed files, top-level entries, skipped entries, and any errors. |

Hashes are streamed in bounded chunks. Symlinks, Windows reparse points
(including junctions), and non-regular files are listed as skipped and never
intentionally followed. Use stable, trusted directories; this is not a
filesystem snapshot and does not defend against concurrent directory replacement.
An unreadable file with known metadata has a blank CSV hash or `null` JSON hash.
An unreadable directory is reported, but its unseen descendants cannot be listed.
Exit codes: `0` complete within those scan rules, `1` partial (reports written),
`2` invalid arguments or fatal error. Import CSV columns as text if opening in a
spreadsheet; paths are preserved literally.

## Keep game content out of Git

The [Git allowlist](.gitignore) ignores new files by default, including unknown
extensions and extensionless files. Add exact paths only for reviewed original
project files. Keep copies, binaries, archives, extracts, and raw reports in
`local\` and never force-add them. Ignore rules do not protect files that are
already tracked.

## Import original sprites, terrain and sounds for personal play (Windows PowerShell)

First build a catalog of the Empire and Rebel records and the terrain table with
[dat_catalog.py](tools/dat_catalog.py). It reads `Game\Data\<dat>` from your copy,
checks its SHA-256 and writes JSON under ignored `local\`. It refuses any output
inside the copy. Then
[import_content.py](tools/import_content.py) reads your separate copy of the
game and writes per-faction sprite sheets, the GRASS1 (open ground) and ROCK1
(blocked cells) terrain sheets, the original unit and building sounds (WAV files copied
unchanged from `SOUNDS.DRS` and `sounds_x1.drs`), the construction-complete, research-complete and under-attack
alerts chosen in `ALERT_SOUNDS` (from `INTERFAC.DRS`), the original 1024 × 768 bottom
panel and its right-hand buttons (`interface\panel.png`, `interface\buttons.png`, with the
layout rectangles from the "Resolution Specific Rects" table) and `manifest.json` into `game\content\`. That
folder is ignored and must never be committed or pushed. The game uses the
imported units, buildings, construction sites, resource patches, terrain, sounds and
bottom panel when they are present. Otherwise it shows the
placeholder models, ground and prototype HUD and is silent, which is how the tests run. A catalog
made before Gate 35 has no sound table, and one made before Gate 36 has no resource
objects; regenerate it with the first command below.

```powershell
$copy = '.\local\gog-copy\game-copy'
$dat = "$copy\Game\Data\genie_x1.dat"
$hash = (Get-FileHash $dat -Algorithm SHA256).Hash.ToLower()
python -B -m tools.dat_catalog --source $copy --dat genie_x1.dat --sha256 $hash --factions EMPIRE REBEL --units 118 120 123 124 579 259 109 70 87 101 68 562 584 323 50 307 282 469 475 --objects 615 217 102 66 --output .\local\gate33-catalog\genie_x1.json
python -B -m tools.import_content --source $copy --output .\game\content --catalog .\local\gate33-catalog\genie_x1.json
```

The source is a copy of the DRM-free GOG install (`C:\Program Files\GOG Galaxy\Games\Star Wars - Galactic Battlegrounds`),
made with `robocopy <install> .\local\gog-copy\game-copy /E /XD '!Downloads'` and inventoried into
`.\local\gog-copy\inventory`. Its data files and archives are byte-identical to the
earlier Steam copy (`.\local\recon-6pnibdtt\game-copy`), which still works; only the
executables differ (M37-EXE-004). Check `--sha256` against the inventory rather than
trusting the copy alone. The values mapped into the rules are listed in
[faction-mapping.md](specs/faction-mapping.md).

To return to the placeholders, delete `game\content\`. The private pack built
by `build_private.ps1` does not include imported content.

## Open and test the Godot bootstrap (Windows PowerShell)

Use the approved [Godot 4.8 Standard Windows editor](https://godotengine.org/download/archive/4.8-stable/).
Keep the portable editor outside tracked paths and keep its executable and
console companion together. No .NET SDK, export templates, or test add-on is
needed. See [project status](docs/status.md) for the verified editor build
and test results.

From the repository root, use the installed portable copy below, or adjust
`$godot` if you keep the editor elsewhere:

```powershell
$godot = (Resolve-Path -LiteralPath '.\local\tools\godot\4.8-standard\Godot_v4.8-stable_win64_console.exe').Path
$project = (Resolve-Path -LiteralPath '.\game').Path
& $godot --version
& $godot --path $project --editor
```

In the editor, press **F5**. The expected view is the original 32 × 32 test
map with a central obstacle, resource markers, and original worker and HQ
models on both sides. Select workers, then right-click open ground to move them. To
gather, right-click a resource patch instead. A worker carries resources
back to its HQ or the matching processing center before they appear in the
HUD. A selected worker can place a Food, Carbon, Ore or Nova Center, a
Shelter, a barracks or a workshop using the lower-left commands. The HQ and
each Shelter house 5 units; training waits when the population (shown as
units/cap) reaches the cap.
Select a finished production building to train units. Right-click an enemy
with infantry or vehicles selected to attack. A barracks can research
infantry damage once a workshop is complete. The opponent gathers, builds a
barracks, and attacks in groups. Destroy its HQ to win; protect yours to
avoid defeat. A simultaneous HQ loss or reaching the 36,000-tick limit (60 minutes at Slow) is a draw.
The result closes all orders. To reproduce the headless checks, use the
same `$godot` and `$project`:

```powershell
& $godot --headless --path $project --import 2>&1 | Tee-Object -Variable importOutput
if ($LASTEXITCODE -ne 0 -or $importOutput -match '^\s*(SCRIPT ERROR|ERROR):') {
    throw "Godot import reported an error (exit $LASTEXITCODE)."
}
$startup = & $godot --headless --path $project --quit-after 3 2>&1
$startup
if ($LASTEXITCODE -ne 0 -or $startup -match '^\s*(SCRIPT ERROR|ERROR):') {
    throw "Godot default startup reported an error (exit $LASTEXITCODE)."
}
$checks = [ordered]@{
    'smoke_test.gd' = 'Bootstrap smoke test passed.'
    'controls_test.gd' = 'Map, controls, production, attack and result HUD checks passed.'
    'movement_test.gd' = 'Movement checks and 40-unit benchmark passed.'
    'economy_test.gd' = 'Economy conservation, interruption, drop-off and snapshot checks passed.'
    'production_test.gd' = 'Construction, queue, spawn and cancellation checks passed.'
    'combat_test.gd' = 'Combat targeting, combat cleanup and research checks passed.'
    'skirmish_test.gd' = 'Seeded skirmish, defense and final result checks passed.'
    'presentation_test.gd' = 'Representative asset geometry, states and effects checks passed.'
    'save_test.gd' = 'Versioned skirmish save, deterministic continuation and settings checks passed.'
    'content_test.gd' = 'Content seam fallback, loading, facing and pose checks passed.'
}
foreach ($test in $checks.Keys) {
    $result = & $godot --headless --path $project --script "res://$test" 2>&1
    $result
    if ($LASTEXITCODE -ne 0 -or $result -match '^\s*(SCRIPT ERROR|ERROR):' -or
            $result -notcontains $checks[$test]) {
        throw "$test did not report success (exit $LASTEXITCODE)."
    }
}
```

The smoke test checks the loaded board and active orthographic camera. The
control check exercises map starts, camera limits, selection, ground orders,
gathering, placement, training and attacks by sending input to the loaded
scene. Train Worker, Cancel site, and Cancel last are pressed before a
simulation tick and released after it, like a mouse click spanning a HUD
refresh. The movement test covers routing, collisions, order replacement, replay and the
[40-infantry benchmark](docs/status.md#movement-baseline). The economy test
checks precise gather and deposit events, conservation, changed orders,
missing drop-offs, depletion and the economy snapshot.
The production test checks placement, costs, interruption, queue limits,
blocked spawns and refunds.
The combat test checks targeting, range, cooldowns, simultaneous hits,
destruction cleanup and the infantry upgrade.
The skirmish test runs the same seeded player input twice against the
rule-based opponent, compares every tick, and checks victory, defeat,
simultaneous destruction, timeout and defense priority.
The [presentation test](game/presentation_test.gd) checks the original
mesh budgets, team variants, simulation-driven poses and transient effects.
The [save test](game/save_test.gd) uses an isolated profile, restores an
active skirmish, compares each subsequent tick, and verifies a terminal
save, older-format input, rejected files, and persisted HUD text size.
For CI, provision that same approved Standard build on a Windows runner and
use the import and headless tests above. Run the Python tests separately;
neither job should need private game files.

For the [rendered asset QA](docs/art-direction.md#representative-set-qa), reuse
the same `$godot` and `$project`. This opens a window, measures an idle
fixture at both zoom limits, and saves game-viewport PNGs under ignored
`local\`. Leave the window visible during sampling. The reported intervals
are wall-clock render-loop measurements, not GPU timings or monitor FPS.

```powershell
$output = (New-Item -ItemType Directory -Force -Path '.\local\gate22-render').FullName
$render = & $godot --path $project --display-driver windows --rendering-method gl_compatibility `
    --resolution 1152x648 --disable-vsync --script res://presentation_test.gd -- --render $output 2>&1
$render
if ($LASTEXITCODE -ne 0 -or $render -match '^\s*(SCRIPT ERROR|ERROR):' -or
        $render -notcontains 'Representative asset geometry, states and effects checks passed.') {
    throw "Rendered asset QA failed (exit $LASTEXITCODE)."
}
```

The rendered draw-order check needs a window too. It uses synthetic sprites and
no game files.

```powershell
$order = & $godot --path $project --display-driver windows --rendering-method gl_compatibility `
    --script res://draw_order_test.gd 2>&1
$order
if ($LASTEXITCODE -ne 0 -or $order -notcontains 'Draw order checks passed.') {
    throw "Draw order check failed (exit $LASTEXITCODE)."
}
```

### Rendered-input checklist

These are manual checks, not headless test results. Run the project and
record the window size, what you verified, and any failures. For a private
build check, start from the package shortcut instead of the editor. Rerun
the shortcut to start a fresh match if needed.

- Confirm the grid and central obstacle are visible. Friendly and opposing
  workers should be distinguishable from the larger HQs.
- Pan with the arrow keys and by holding the pointer inside each screen
  edge. Verify the view moves in the expected direction, stops at the map
  bounds, and does not drift when the pointer leaves the window.
- Spin the wheel in both directions. The view should stop zooming at each
  limit without changing its angle.
- Click a friendly worker, then its HQ. Exactly one selection ring and a
  count of one should remain. Click an opposing worker or building: your selection
  clears, a ring marks it and the panel shows its hit points, attack, armour and
  range, but no commands, and right-click gives it no orders. Clicking a resource
  patch shows how much remains. Click empty ground to clear both.
- Drag a box around friendly workers, an HQ and opposing workers. Only the
  friendly workers should show rings. Repeat in the reverse direction and
  check that the drag outline clears even when released over a HUD panel.
- Right-click open ground with workers selected. They should navigate
  around blocked cells, keep their selection rings and stop in distinct
  cells. Right-clicking the central obstacle should report rejection.
- Right-click a patch with a worker selected. The worker should approach
  the patch, pause to gather, then return to the HQ. The HUD stockpile
  should increase only on delivery.
- With a worker selected, click **Food** (Place Food Center), then click a clear site.
  The worker should approach it and build. Send the builder elsewhere to
  pause work, then select a worker and right-click the unfinished site to
  resume. Select the site and click **Cancel site** to refund it before
  completion. Right-click or press **Esc** while choosing a site to leave
  placement mode without spending.
- Select several workers, place a site, or right-click an unfinished site. All of them
  should build, and the status line should show the builder count. Two builders finish
  a site in three quarters of the time; four builders finish it in half the time.
- With imported content, every unit, building, site and resource patch shows its
  original sprite. A new site rises through three construction stages, troops turn
  toward their target and play their attack, and dying units and destroyed buildings
  play their death, then disappear about 5 s later.
- Select the HQ and click **Train Worker**. Food drops by 20 on queueing,
  and the worker appears after 25 ticks if an adjacent cell is free.
- Start a skirmish and check that the opponent builds and sends infantry.
  Let it destroy your HQ or attack its HQ. Confirm the result appears and
  right-click no longer issues orders.

#### Keyboard, text size, and non-color cues

- Press **F1** or click **Controls** to open the key guide. Press **Tab**
  and **Shift+Tab** to move between visible buttons, watching for the
  focus outline. Use **Enter** to activate a focused button and **Esc**
  to return focus to the map. Arrows should pan only when the map has focus.
- Press **Home** to select and center the HQ, **M** for a zoomed-out map overview,
  and **F** to center the current selection. Use **W** to cycle and center
  friendly workers. Use **+/-** to zoom. Press **G** or click **Grid** to show
  or hide the map grid lines; they start hidden and the choice is remembered. Press
  **N** or click **Sound** to turn the original sounds off or on. Press **V** or click
  the speed button beside **Load** to cycle **Slow**, **Normal** (default) and **Fast**;
  the button shows the current speed. Pan the center reticle onto a unit
  and press **C** to select; aim at a destination and press **Space** to
  issue the contextual order without using the pointer.
- With a worker selected, try **D** (Food Center), **E** (Carbon Center),
  **O** (Ore Center), **X** (Nova Center), **H** (Shelter), **B** (Barracks) and **K**
  (Workshop); these keys are provisional until the Gate 37 interface. Hover over a button to read the cost. Aim at clear ground
  and use **Space** to confirm placement, or **Esc** to cancel. With a
  production building selected, **T** trains the labeled unit and **R**
  starts infantry research when the selected Barracks allows it.
- Read the progress, queue count, and waiting reason. Try adding and
  canceling queue entries. Confirm that accepted, unavailable and blocked
  orders produce different text, not just different colors.
- At **1152 × 648** and **800 × 480**, use **A+** to reach **150%**
  (four increments from default) and **A-** to return to **100%**.
  At maximum text size, verify the command buttons, focus outline and
  open guide fit. Check that the selected ring, printed HP, numeric
  progress and explicit status remain identifiable without color. The
  original worker and HQ team marks use one stripe versus two.

The scripted Windows-rendered controls check is separate from the manual
checklist. Use the same `$godot` and `$project` as above:

```powershell
$output = (New-Item -ItemType Directory -Force -Path '.\local\gate23-ui').FullName
$render = & $godot --path $project --display-driver windows --rendering-method gl_compatibility `
    --resolution 1152x648 --script res://controls_test.gd -- --render $output 2>&1
$render
if ($LASTEXITCODE -ne 0 -or $render -match '^\s*(SCRIPT ERROR|ERROR):' -or
        $render -notcontains 'Map, controls, production, attack and result HUD checks passed.') {
    throw "Rendered controls check failed (exit $LASTEXITCODE)."
}
```

### Save and resume a skirmish

**Save** replaces the single local slot; **Load** resumes the last valid
save. Load does not replace the live match if the slot is missing,
incompatible, or malformed. The match pauses while the load is checked.
The camera and selection reset on load. **A+** and **A-** persist your
HUD text size, **Grid** remembers whether grid lines are shown, **Sound**
remembers whether sound is on, and the speed button remembers the game speed,
independently
of match saves. These files live under Godot's
`user://` (normally `%APPDATA%\Godot\app_userdata\RTS Prototype` on Windows);
they are not project files and are not part of a build. No legacy game
files or source paths are stored in the save.

The [match store](game/match_store.gd) uses versioned JSON containing an
ordered history of accepted player commands and the last completed tick.
It replays the deterministic opponent and simulation against the existing
map and rules, then checks the result before displaying it. The first format
is bounded to this slice's 36,000 ticks, 4,096 accepted commands, and 2 MiB.
This is a fixed-slot prototype, not a save editor or a general interchange
format. A state checksum detects divergence; it is not authentication.

**Compatibility policy:** Format 1 requires the original map/rules digests,
simulation revision, tick, commands, and state check. A compatible format 0
fixture lacking the state check is replayed with the same command validation;
format 0 was not publicly shipped. Missing settings default to 100%; invalid
values report a fallback. New encodings require explicit migrations and
tests; simulation changes that affect replay must increment the simulation
revision. Config changes are refused unless a tested compatibility path
is deliberately added. Verify replay and checksums before upgrading Godot;
binary Variant encoding changes may require a new simulation revision.
Failure leaves both the previous file and the live match alone.

### Reproduce the performance baseline

The [performance harness](game/performance_test.gd) runs three route trials
each (16 infantry through a single gate on 32 × 32, and 80 infantry on
48 × 48), plus 12 full headless skirmishes on the 32 × 32 fixture. The
Windows render mode measures a separate scene with 46 moving or idle
mobile units, 20 selection rings, two HQs and six patches during three
seconds of wall-clock ticking after a 90-frame warmup. Route planning
occurs before the rendered measurement and is timed separately headlessly.

Run on an otherwise idle machine, with the window visible for the render
trial. Time gates are provisional on the reference machine: each planning
batch ≤400 ms, tick p95 ≤20 ms, rendered frame interval p95 ≤16.7 ms,
and static allocator peak ≤128 MiB for skirmish and rendered workloads.
`--profile-only` reports the CPU workload without enforcing timing
budgets; correctness checks remain active. See [measurements and limitations](docs/status.md#performance-and-stability-checks).

```powershell
$checks = @(
    @{ Args = @('--headless', '--path', $project, '--script', 'res://performance_test.gd') },
    @{ Args = @('--path', $project, '--display-driver', 'windows', '--rendering-method',
                'gl_compatibility', '--resolution', '1152x648', '--disable-vsync',
                '--script', 'res://performance_test.gd', '--', '--render') }
)
foreach ($check in $checks) {
    $argsForGodot = $check.Args
    $result = & $godot @argsForGodot 2>&1
    $result
    if ($LASTEXITCODE -ne 0 -or $result -match '^\s*(SCRIPT ERROR|ERROR):' -or
            $result -notcontains 'Performance and stability checks passed.') {
        throw "Performance check failed (exit $LASTEXITCODE)."
    }
}
```

### Build and play a private Windows pack

From the repository root in PowerShell 7, run:

```powershell
pwsh -NoProfile -File .\tools\build_private.ps1
```

The [build script](tools/build_private.ps1) prints the ignored build folder
under `local\`. Add `-Godot` with the full path to the approved console
executable if it is not at the default location. The resulting
`rts-prototype.pck` is a data pack, not a standalone executable; double-click
`Play RTS Prototype.lnk` in that folder to run it with the installed engine,
without opening the editor. The shortcut is local to this machine and output
location. No export templates or new tools are needed. The manifest records
the pack and source hashes, base commit, worktree state, dependencies,
controls and limits. A dirty-worktree build cannot be reproduced from the
commit alone; retain the exact source identified by the manifest. Two
same-source builds passed the packed skirmish check, but their bytes differed.
Check each build against its own manifest.

To run the [pack smoke test](tools/check_private_pack.gd), set `$build` to the
folder printed above and use the `$godot` from the bootstrap instructions:

```powershell
$checker = (Resolve-Path '.\tools\check_private_pack.gd').Path
Push-Location $build
try {
    $result = & $godot --headless --main-pack '.\rts-prototype.pck' --script $checker `
        --fixed-fps 60 --quit-after 5000 2>&1
    $result
    if ($LASTEXITCODE -ne 0 -or $result -match '^\s*(SCRIPT ERROR|ERROR):' -or
            $result -notcontains 'Packed idle skirmish: Defeat at tick 423; result HUD shown.') {
        throw "Packed skirmish smoke failed (exit $LASTEXITCODE)."
    }
}
finally {
    Pop-Location
}
```

This mounts only the pack, checks its configured main scene, and lets the
opponent finish a match. It does not replace the
[rendered-input checklist](#rendered-input-checklist). The package uses the
same local save slot and HUD settings as the development project. Do not
overwrite a save to test the package; restore the original HUD size after
checking text scaling. The pack, shortcut, manifest, and test evidence stay
local. The [release audit](docs/release-readiness.md) does not authorize
sharing or publication.

If the opponent ends a manual research trial before you can build both
prerequisites, launch the same pack at quarter speed:

```powershell
& $godot --main-pack (Join-Path $build 'rts-prototype.pck') --windowed --resolution 1152x648 --time-scale 0.25
```

Record the slower run as a command check, not a timing or normal-speed
playthrough result. Open the shortcut again to restore normal speed.

Start with the [handoff](docs/HANDOFF.md) and check [project status](docs/status.md)
for the current gate and next prompt. Record verified observations in the
[evidence log](docs/evidence-log.md) and summarize them in the
[reconnaissance notes](docs/reconnaissance.md).
