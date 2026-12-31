# Original-game findings

**Started:** 2026-12-31. This register lists the original-game evidence available for
validating the remake, what the Ghidra exports really contain, and what is still not
established. Sections 1–3 describe the Steam exports (DRM loader only); section 4 holds
the findings from the DRM-free GOG executable. Detailed records stay in the [evidence log](../evidence-log.md); this
document indexes and grades them. No decompiled code is reproduced here, and none should
be.

## 1. Ghidra export (inspected 2026-12-31, [M37-EXE-002](../evidence-log.md#m37-exe-002) and [M37-EXE-003](../evidence-log.md#m37-exe-003))

### Inventory

Everything is under ignored `local\ghidra-analysis\` (`.gitignore:118`). The project now
holds two programs: the Clone Campaigns executable (first export) and the base-game
executable (second export, added 2026-12-31 14:24).

| File | Size | Format | Content |
|---|---|---|---|
| `output\battlegrounds_x1.exe.c` | 767,878 B, 21,274 lines | Ghidra "Export C" pseudocode | 9 functions, one switch fragment and global data declarations |
| `output\battlegrounds_x1.exe.h` | 29,689 B | Ghidra data-type header | Ghidra's basic typedefs and Windows/PE types: PE and resource headers, version info, `WNDCLASSA`, `MSG`, palettes, fonts, mixer, `WSAData`, `hostent`, IME, `IUnknown` |
| `output\Battlegrounds.exe.c` | 767,875 B, 21,273 lines | Ghidra "Export C" pseudocode | The same 9 functions and switch fragment, 0x3000 lower in memory |
| `output\Battlegrounds.exe.h` | 29,614 B | Ghidra data-type header | The same 215 type names as the x1 header, in a different order |
| `GalacticBattlegroundsAnalysis.gpr`, `.rep\` | Ghidra databases | Ghidra project | The two analysed programs (`idata\00\00000000`, `00000001`); nothing else was exported |

### What was analysed

- **Observation:** the project's program metadata names the input as the installed
  `...\steamapps\common\STAR WARS - Galactic Battlegrounds Saga\Game\battlegrounds_x1.exe`,
  MD5 `ba97eae775c4e217dfd40c660ea03724`, SHA-256
  `bbc13b1fa05cafe824ab023e5ab4409c01ced576a071eb0e4eb93da4be748e28`. That is
  byte-identical to the reconnaissance copy.
- **Observation:** that executable is the DRM-wrapped build
  ([M36-EXE-001](../evidence-log.md#m36-exe-001)). Its section table, re-read for this
  audit:

  | Section | Virtual range | Raw bytes | Entropy (bits/byte) |
  |---|---|---|---|
  | `.text` | 0x401000–0x647d75 | 2,387,968 | **8.00** (encrypted) |
  | `THIS_COD` | 0x648000–0x6539b9 | 49,152 | 5.89 |
  | `.rdata` | 0x654000–0x6886aa | 217,088 | 5.31 |
  | `.data` | 0x689000–0x7a3a2c | 102,400 | 4.95 |
  | `THIS_DAT` | 0x7a4000–0x7a40bc | 4,096 | 0 (zero-filled) |
  | `Inf32Dat` | 0x7a5000–0x7afd90 | 45,056 | 0 (zero-filled) |
  | `.rsrc` | 0x7b0000–0x7b0ef8 | 4,096 | 4.41 |
  | `.bind` | 0x7b1000–0x813610 | 402,960 | **8.00**; holds the entry point 0x7b12f0 |

### What the export contains

- **Observation:** the 9 decompiled functions (and one switch fragment) are at 0x651780–0x6535f3 (`THIS_COD`) and
  0x7b12f0–0x7b24b0 (`.bind`, including `entry`). **None is in `.text`.**
- **Observation:** the file has 1,558 `halt_baddata`, bad-instruction or warning
  markers. It has no string literal other than its own include line, and no calls to
  named imports. One `THIS_COD` body runs to about 17,700 lines of mostly undecodable
  instructions.
- **Observation:** the header's Windows types come from the intact import table. They
  cover windowing, GDI and palettes, fonts, the audio mixer, Winsock, IME and COM.
- **Interpretation (high confidence):** Ghidra could disassemble only the DRM loader and
  one unencrypted auxiliary section. The game code in `.text` was still encrypted when
  Ghidra read it. **The export therefore contains no gameplay code, data structures or
  behaviour.**
- **Interpretation (low confidence):** the purpose of `THIS_COD`, `THIS_DAT` and
  `Inf32Dat` is unknown. Their names suggest a support or protection library rather
  than game rules.

### Second export: the base-game executable

- **Observation:** the second program's metadata names the input as the installed
  `...\Game\Battlegrounds.exe`, MD5 `686baca614b664760a065a070f0d2bf1`, SHA-256
  `6d500750133aadbab20bb12d6279aa9abbdf3c7b0592b7fc1189b72c88e9899a`. That is
  byte-identical to the reconnaissance copy's `Game\Battlegrounds.exe` (3,208,720 B).
- **Observation:** it has the same section layout, 0x3000 lower in memory than the x1
  executable from `THIS_COD` on:

  | Section | Virtual range | Raw bytes | Entropy (bits/byte) |
  |---|---|---|---|
  | `.text` | 0x401000–0x644015 | 2,375,680 | **8.00** (encrypted) |
  | `THIS_COD` | 0x645000–0x6509b9 | 49,152 | 5.89 |
  | `.rdata` | 0x651000–0x686da2 | 221,184 | 5.44 |
  | `.data` | 0x687000–0x7a136c | 102,400 | 4.88 |
  | `THIS_DAT` | 0x7a2000–0x7a20bc | 4,096 | 0 (zero-filled) |
  | `Inf32Dat` | 0x7a3000–0x7add90 | 45,056 | 0 (zero-filled) |
  | `.rsrc` | 0x7ae000–0x7aeeb0 | 4,096 | 4.24 |
  | `.bind` | 0x7af000–0x811610 | 402,960 | **8.00**; holds the entry point 0x7af2f0 |

- **Observation:** the `.c` file defines the same 9 functions (0x64e780–0x6501e0 in
  `THIS_COD`; `entry` and 0x7af2f5–0x7b04b0 in `.bind`), with 1,558 bad-data or warning
  markers and no string literals. With addresses masked, it differs from the x1 export
  by 3 bytes. The header declares the same 215 type names.
- **Interpretation (high confidence):** the base-game executable carries the same DRM
  wrapper, and Ghidra again saw only the loader. **The second export adds no gameplay
  code, data structures or behaviour**, and no subsystem's grade changes. It confirms
  that both shipped game executables are wrapped. The version resources identify them:
  `Battlegrounds.exe` is "Star Wars Galactic Battlegrounds" 1.10 (the original game) and
  `battlegrounds_x1.exe` is "Star Wars Galactic Battlegrounds: Clone Campaigns" 1.1 (the
  expansion). The remake follows the expansion: `rules.cfg:4` comes from `genie_x1.dat`,
  and `import_content.py:25-66` searches the `_x1` archives first, falling back to the
  base archives. The other executables in the install
  (`swgbg.exe` and `CloneCampaigns.exe`, 159,744 B each; `player.exe`, the installers)
  are launchers or tools, not the game.

### Usability

| Artifact | Usable for gameplay validation? | Reason |
|---|---|---|
| `.c` pseudocode (both) | **No** | Covers only the DRM loader and `THIS_COD`, and is mostly bad data |
| `.h` types (both) | **No** (metadata only) | Confirms which platform APIs the game imports; contains no game types |
| Ghidra project | **Not yet** | Both programs are encrypted inputs, so re-running the analysis gives the same result |

**Missing exports:** a function list with addresses and sizes, imports and exports,
defined strings, cross-references, and `.text` pseudocode. For the current input they
would be empty or meaningless.

### What would make Ghidra useful

Ghidra can read the game code only from an executable whose `.text` is not encrypted.
Removing or unwrapping the Steam DRM is not an option for this audit, because the task
forbids bypassing restrictions on copyrighted code. The permitted routes are:

1. **A DRM-free edition.** GOG sells one (M36-EXE-001). **Done:** the user bought it,
   and its exports hold the game code ([M37-EXE-004](../evidence-log.md#m37-exe-004),
   [section 4](#4-code-findings-from-the-gog-executable-m37-exe-005)).
2. **Without readable code,** keep validating from permitted sources: the DAT data, the
   archives' tables and strings, the export's import metadata, the user's timed play
   checks, and independently documented behaviour of the Genie engine. Rules that only
   code could settle stay marked as hypotheses.

**Copy-only procedure (backlog C-03).** Both earlier imports read the installed Steam
files. For every later import:

1. Copy the executable and its folder into a new `local\` folder, for example
   `local\ghidra-input\gog\`.
2. Record the copy's SHA-256 against the inventory before importing.
3. Import from the copy, then check that the program's metadata names the copy's path
   and hash.
4. Keep the Ghidra project and every export under `local\ghidra-analysis\`.

Useful exports are a
function list, strings with cross-references, and targeted pseudocode for named
questions (see [Ghidra investigation requests](correction-backlog.md#ghidra-investigation-requests)).
Record findings as behaviour (rules, constants, formulas) with addresses as references.
Keep pseudocode under `local\`.

## 2. Original-game evidence already held

These sources predate Ghidra and remain the basis of every validated value.

| ID | Source | What it establishes | Confidence |
|---|---|---|---|
| [M33-DAT-001](../evidence-log.md#m33-dat-001) | `genie_x1.dat` catalog | Costs, creation times, hit points, speeds, ranges, reloads, attack/armour class pairs and train locations for the mapped Empire and Rebel records | High as **data values**; how the engine uses them was not observed |
| [Drop sites](../../specs/faction-mapping.md#drop-sites-observed-in-gate-36) | DAT task records | Each gather job drops at the Command Center or at its own processing centre; capacity 10 | High as data |
| [M8-DAT-004](../evidence-log.md#m8-dat-004) | Both DATs | Shelter costs 25 Carbon with a time field of 20; carbon gatherers carry 10 | High as data |
| [M8-OBS-001](../evidence-log.md#m8-obs-001) | Trials timed by the user at Normal | E01: a worker reaches a point about 10 tiles away in 6.0 s. E02: +10 per delivery, with a 20.6–22.8 s cycle at about 5 tiles. E03: the Shelter cost is taken at placement and building takes 13.3–13.7 s | Medium (manual stopwatch, estimated distances) |
| [M8-OBS-002](../evidence-log.md#m8-obs-002) | Trials timed by the user at Slow | A Shelter builds in 20.0–20.15 s, equal to its DAT time; Normal is about 1.49× Slow | Medium-high, for one building |
| [M3-DOC-001](../evidence-log.md#m3-doc-001) | Manual | Command and feature names; few numeric rules | Medium |
| [M34-TER-001](../evidence-log.md#m34-ter-001), [M36-ART-001](../evidence-log.md#m36-art-001), [M36-ART-002](../evidence-log.md#m36-art-002), [M36-DRAW-001](../evidence-log.md#m36-draw-001) | Original SLPs and the user's visual checks | Terrain, unit, building, site and patch art; draw order | High that the art is original; animation timing partly assumed |
| [M35-SND-001](../evidence-log.md#m35-snd-001) and the [alerts](../../specs/faction-mapping.md#alerts-gate-36) | Original WAVs and the user's listening | Unit sounds; alerts 50330, 50324 and 50316 identified by ear | High that the sounds are the right ones; trigger rules partly assumed |
| [M37-UI-001](../evidence-log.md#m37-ui-001), [M37-UI-002](../evidence-log.md#m37-ui-002) | Interface archives and the user's photo | Bottom panel, layout rectangles and buttons. One match started with 200/200/250/100 and showed a population cap of 5 | High for the art; low that this stockpile is the standard start |
| [M36-EXE-001](../evidence-log.md#m36-exe-001), [M36-FEAT-001](../evidence-log.md#m36-feat-001) | PE sections and the `language*.dll` strings | Feature names (victory conditions, options); the DRM wrapper | High for the strings |
| [Original feature inventory](../../specs/original-feature-inventory.md) | Sources S1–S6 combined | The features to implement | High that they exist; their rules are mostly unknown |

## 3. Not established by any source

The remake uses each of the following, but **no original-game evidence** supports it.
Items settled by the GOG code are moved to [section 4](#4-code-findings-from-the-gog-executable-m37-exe-005);
what remains open is:

- The pathfinder type, and the exact rule for two units blocking each other (the code
  gives only a medium-confidence outline).
- Gather work rates per resource **as numbers**. The code gives the formula; the DAT
  fields holding the rates are not read yet.
- The starting stockpile for each resource-level option, and the default population
  cap. The code shows an engine baseline of 200/200/100/100 (medium), which differs from
  the photo's 200/200/250/100; neither is proven to be "Standard".
- Spawn placement and rally behaviour (the code shows only a 5 s retry when the exit is
  blocked).
- Victory elimination rules. The code shows five victory modes, but not when a player
  counts as defeated.
- The attack and armour values shown in the unit panel.
- Alert intervals, how long remains stay, and which animation frame releases an attack.
- Line of sight and fog of war.
- How often the AI evaluates its rules.

## 4. Code findings from the GOG executable ([M37-EXE-005](../evidence-log.md#m37-exe-005))

Source: the GOG `battlegrounds_x1.exe` (Clone Campaigns 1.1), whose data is identical to
the Steam copy ([M37-EXE-004](../evidence-log.md#m37-exe-004)). The detailed notes, with
function and constant addresses, stay in ignored `local\ghidra-analysis\notes\`
(`g1-g2-timing-movement.md`, `g3-combat.md`, `g4-g7-economy.md`, `g8-ai-maps.md`).
Several routines were missing from the decompile and were decoded from raw bytes; those
findings say so in the notes. Everything below is behaviour described in our own words.

| Request | Finding | Confidence |
|---|---|---|
| G-1 Speed | Slow, Normal and Fast are ×1.0, ×1.5 and ×2.0 (default 1.5). The menu offers only these three | High |
| G-1 Timestep | The world update is variable: it reads `timeGetTime`, clamps real elapsed time to 100 ms, and multiplies by the speed to advance game time. Updates appear to run at most every 50 ms | High (step); medium (50 ms) |
| G-2 Speed unit | Units move continuously at DAT speed × game seconds, so DAT speed is tiles per game second | Medium |
| G-2 Collision | Units collide as shapes (boxes and circles), not by owning grid cells. When two units block each other, a priority comparison picks one to yield; formation members give up after more than 10 blocked attempts | Medium |
| G-2 Pathfinder | Not determinable from the export (key functions are missing) | Low |
| G-3 Damage | For every attack class: (attack − armour) × terrain factor (never below 1.0) × attacker multiplier; only positive terms are summed (a missing attack list returns 0); the total has a minimum of 1 when the attacker has any attack. A class the target lacks is compared with its base armour (1000 in every record read, so it contributes nothing). Damage and hit points are floats; a unit dies when HP falls **below 1.0** | High |
| G-3 Elevation | ×1.25 when the attacker is higher, ×0.75 when lower | Medium (the higher-ground test was read once) |
| G-3 Accuracy | A roll against the accuracy percentage. Melee and projectile-less attacks roll at impact; ranged units roll when firing, and a miss scatters the aim point by up to ±0.5 × distance × dispersion, hitting whatever is there | High |
| G-3 Splash | Full damage within the blast radius (less each target's size), no falloff; gated by blast levels; ranged splash can hit friendly units | Medium (owner filtering medium; ally rule medium-low) |
| G-3 Reload | A per-unit countdown in game seconds, set to the reload time after each attack | High |
| G-3 SWGB extras | A second pool absorbs damage before hit points (probably shields), but every hit still removes at least 1 HP. Two defensive modes (likely Jedi and Sith): one deflects attacks from the front at 0.66×, one counter-attacks melee attackers | High (shield arithmetic); medium (mode conditions and meaning) |

**G-3 method.** The damage routine and several combat helpers are not in the decompiled export. They were found through object method tables and read from a disassembly of the GOG copy made with the already-installed MSVC `dumpbin`; the core formula was re-checked a second time against the bytes. No disassembly is kept in tracked files.
| G-4 Gathering | Continuous: carried += game seconds × the unit's work rate × the task's work value × a per-player productivity attribute. The deposit loses only the un-multiplied amount. The gatherer stops at capacity (10 for the Worker) or when the deposit is empty and no deposit of the same type is found. Rates differ by resource only through DAT data | High (formula); medium (return trip) |
| G-5 Construction | n builders build at 1 + 0.33(n − 1) times one builder's rate, which equals the remake's 3t/(n + 2). Foundations start at 1 HP and gain HP in proportion to progress. Cancelling refunds the unfinished share of the cost | High (refund medium) |
| G-6 Population | Separate values for headroom, current population and cap, plus reservations for queued and training units. Training waits at the cap or when housing is short; for computer players the queue is cleared and refunded instead. The cap option runs 25–250 in steps of 25 | High (cap check); medium (computer rule, range) |
| G-6 Starting resources | Engine baseline 200 food, 200 carbon, 100 ore, 100 nova; scenario-editor default 200/200/200/100. There are four resource levels (Standard, Low, Medium, High); their amounts are not traced | Medium (values); amounts per level undetermined |
| G-7 Queue | At most **15** units per building. Resources are paid at queue time (a batch shrinks to what is affordable), population only reserved; cancelling refunds in full. Training time is in game seconds scaled by the building's work rate; the two easiest AI levels train at 0.75× and 0.5×. A blocked exit retries every 5 s | High |
| G-8 AI | `.per` scripts are inside `GAMEDATA.DRS`/`gamedata_x1.drs` (ids 60001–60056; "RandomGame" is the default), with a loose `ai\` file taking priority. Grammar: `defrule`, `defconst`, `load`, `load-random`, conditional loading. 114 facts, 52 actions and 144 strategic numbers are named. Every matching rule fires on each pass | High; the pass interval is unknown |
| G-8 Maps | 95 random-map commands in setup, land, cliff, terrain, object, connection and elevation sections; built-in maps are archive entries 54201–55019, each including `random_map.def` | High |
| G-8 Victory | Standard, conquest, time limit, score and custom modes; a Monument/Holocron countdown; regicide and deathmatch game types | High (that they exist) |
