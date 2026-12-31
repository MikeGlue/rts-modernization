# Galactic Battlegrounds Modernization: GitHub Copilot Handoff

## 1. Purpose and status

This document is a self-contained handoff for starting a hobby project in VS Code with GitHub Copilot. The goal is to study a legitimately installed Steam copy of **Star Wars: Galactic Battlegrounds Saga**, reconstruct the gameplay and technical behavior where feasible, and build a modern, improved RTS with updated graphics. The user does **not** have original source code but **does** have the complete Steam installation, including executable and game files.

**Status:** Planning only. No installation inventory has been collected, no binaries have been inspected, no file formats have been verified against this specific installation, and no code or new game has been written. Do not report hypotheses as findings.

**User context:** Mike Glue, an experienced Microsoft Dynamics 365 Business Central developer, uses VS Code, GitHub and AI coding workflows. This is a personal hobby and exploration of AI-driven reverse engineering, not a committed commercial release. A Windows PC with VS Code/GitHub is a likely working environment but has not been explicitly confirmed for this project.

## 2. Goals and boundaries

### Goals
1. Inspect the installed game's file structure without modifying it.
2. Identify executables, libraries, data archives, scenarios, scripts, assets and formats.
3. Determine what can be recovered from structured data versus what needs observation or binary analysis.
4. Use AI agents to document mechanics and help implement a modern engine version.
5. Preserve the feel of a classic isometric RTS while considering better visuals, UI, performance and quality-of-life features.
6. Make the analysis process repeatable and evidence-based.

### Not yet decided

> **Update 2026-12-30:** The user decided the goal: a **private** game that looks
> like Galactic Battlegrounds on a modern engine (Godot). It loads art, sound and data
> at runtime from the user's own installed copy, adds local visual upgrades, and uses
> reimagined gameplay built on the existing prototype. That settles fidelity, visual
> direction and private use below. See [roadmap.md](roadmap.md). All guardrails still apply.

- Target platforms (Windows-only, Linux, consoles, browser, etc.).
- Desired fidelity (near-identical gameplay versus original spiritual successor).
- Visual direction (2D/isometric, 3D with isometric camera, other).
- Final engine (Godot 4 is the provisional recommendation; Unity is an alternative).
- Whether the eventual game will be private, shared or distributed.
- Whether multiplayer and campaigns are in scope.

### Guardrails
- Work on a **copy** of the Steam installation; do not modify the installed game.
- Do not commit game binaries, extracted proprietary assets, Steam files, copyrighted music, or decompiled code to a public repository.
- Ownership of a game copy does not automatically grant redistribution rights. Copyright, contractual and anti-circumvention questions, including Canadian law, need separate review before any distribution. Do not assume private research creates a blanket exemption.
- Keep an evidence log with file paths, hashes, observations, confidence levels and reproduction steps.
- Prefer behavioral specifications and original implementations over copying proprietary code.
- Do not bypass DRM or technical protections as part of the initial workflow. Escalate any such issue for separate legal and technical review.

## 3. Technical understanding from the discussion

- Galactic Battlegrounds is associated with the **Genie engine / Age of Empires II technology lineage**. This suggests looking at community documentation and tools before heavy executable analysis. Actual compatibility must be tested.
- Candidate game formats to look for include `.exe`, `.dll`, `.dat`, `.drs`, `.slp`, `.scx`, `.wav`, `.mp3`, and other formats. These are **possibilities, not verified contents** of Mike's installation.
- Potential external projects to evaluate: **openage** and **genieutils**. Their suitability for Galactic Battlegrounds is unverified. Review current repositories, licenses, supported versions and formats before use.
- Ghidra can analyze native executables and produce C-like decompilation; output is imperfect and not original source.
- A Ghidra MCP integration may allow an agent to query functions, strings and cross-references; select and validate a maintained integration rather than assuming one is already installed.
- Reimplementing game behavior from observation and documented specifications may be more efficient than recovering every internal algorithm.

## 4. Proposed toolchain (not yet installed or validated)

| Function | Proposed tools | Notes |
|---|---|---|
| Main workspace and agent | VS Code, GitHub Copilot, Git, GitHub | Start here. |
| Inventory and format analysis | Python 3, standard library, optionally HxD | Avoid third-party dependencies initially. |
| Binary inspection | Detect It Easy, Ghidra, x64dbg | Introduce only as needed. Debugger suitability depends on architecture. |
| Runtime file activity | Microsoft Sysinternals Process Monitor | Optional, use on trusted installation. |
| Video analysis | FFmpeg | Optional for reproducible observations. |
| New engine | Godot 4 | Provisional choice; validate after reconnaissance. |
| 3D asset pipeline | Blender, optionally Meshy | Later phase; respect asset rights. |
| Tests and CI | GUT for Godot, GitHub Actions | Later phase. |
| Audio | Godot built-in audio, optionally FMOD | Later phase. |

## 5. Architecture and AI workflow

Prefer **one primary Copilot coding agent** supported by reusable instructions and narrowly scoped workflows, rather than a swarm of autonomous agents.

Suggested responsibilities:
- `game-binary-analysis`: safe file inventory, signatures, dependency review, Ghidra-assisted findings.
- `game-mechanics-reconstruction`: experiments, evidence tables, data schemas, gameplay specifications.
- `game-engine-implementation`: original Godot code, test harnesses, performance validation.

Two concurrent workstreams:
1. **Original-game analysis:** inventory, format research, data extraction experiments, gameplay observations, binary analysis only where necessary.
2. **Modern implementation:** engine prototype, simulation, UI, graphics, testing, and iterative comparison to observed behavior.

Use an evidence pipeline: **observation/source -> hypothesis -> reproducible test -> specification -> implementation -> automated test**. Mark unknowns explicitly. Never have the agent claim it has reverse-engineered mechanics without supporting evidence.

## 6. Milestone 1: Technical reconnaissance

### Deliverables
1. Recursive file inventory with paths, sizes, extensions and SHA-256 hashes.
2. Top-level installation tree and extension/size summary.
3. Executable architecture and dependency findings (once tools are available).
4. Candidate data and resource archive formats, with verified signatures.
5. Review of existing Genie-family tools and compatibility tests.
6. Matrix: mechanic/data category; likely source; confidence; next investigation.
7. Recommendation on engine, extraction strategy and first playable prototype.

### Recommended repository layout

```text
rts-modernization/
  README.md
  .gitignore
  .github/
    copilot-instructions.md
  tools/
    inventory.py
  docs/
    HANDOFF.md
    reconnaissance.md
    evidence-log.md
    format-notes.md
    architecture-decisions.md
  specs/
  tests/
  game/                 # future Godot project
  local/                # ignored: private analysis inputs and outputs
```

Store this handoff as `docs/HANDOFF.md`. `local/` is intentionally ignored and should hold only copies or derived local data you have rights to inspect. The original Steam installation stays untouched.

### First practical steps
1. In Steam, right-click the game -> **Manage -> Browse local files**. Copy the installation path. Default Steam libraries may be under `C:\Program Files (x86)\Steam\steamapps\common\`, but custom libraries are common.
2. Create a separate workspace and Git repository, e.g. `rts-modernization`.
3. Copy this document into `docs/HANDOFF.md` and add the Copilot instructions below.
4. Have Copilot create `tools/inventory.py` as a **read-only** Python CLI taking an explicit source directory and output directory. It must recursively list relative paths, byte sizes, extensions, and SHA-256 hashes, export CSV and JSON, summarize extensions, and handle access errors and large files. It must never modify or extract game content.
5. Run the inventory against the Steam installation or a local copy, writing outputs to ignored `local/` (not the Steam directory).
6. Review the inventory and classify candidate files. Do not assume extensions alone prove formats.
7. Research and test only the relevant format tools against copies of a few files. Log outcomes.
8. Decide whether to move next to data parsing, controlled gameplay observation, or Ghidra analysis.

### Initial acceptance criteria
- Inventory tool runs without modifying input files.
- CSV/JSON inventory and extension summary exist.
- No proprietary game files are committed.
- Each claimed format has a signature or parser-based verification.
- `docs/reconnaissance.md` clearly distinguishes confirmed facts, hypotheses and unknowns.

## 7. Future milestones (provisional)

**Milestone 2: Data recovery.** Identify unit/building/technology/civilization data, maps, scenarios and AI scripting if accessible. Design normalized, original schemas and test conversion on a small sample.

**Milestone 3: Gameplay specifications.** Record controlled observations for resource costs, unit speed, construction, combat, pathfinding, formations and economy. Use Ghidra only for targeted unresolved behavior; preserve reproducible evidence.

**Milestone 4: Godot vertical slice.** One small map, one faction, worker/infantry/vehicle, three resources, four buildings, movement, gathering, construction, combat, simple AI and a win condition. Start with placeholder assets. These are proposed scope targets, not already implemented features.

**Milestone 5: Modernization.** Isometric 3D camera, improved models/terrain/lighting/effects/UI, performance tuning, expanded content and optional multiplayer/campaign work.

**Planning caveat:** A previous rough estimate suggested 3-6 months part-time for a playable prototype and potentially years for a polished multi-faction multiplayer game. These were illustrative estimates, not a project schedule or validated budget.

## 8. Suggested Copilot repository instructions

Place the following in `.github/copilot-instructions.md`:

> You are the technical development assistant for a hobby project studying a legitimately installed Steam copy of Star Wars: Galactic Battlegrounds Saga and building an original modern RTS implementation. Read `docs/HANDOFF.md` before proposing work. Start with safe, read-only technical reconnaissance. Never modify the Steam installation or copy proprietary game content into tracked repository files. Put local inputs and generated inventories under ignored `local/`. Do not infer game file formats or algorithms from filenames alone; record evidence, confidence, and reproducible steps. Prefer Python standard-library tools and small, tested increments. Do not invent tool outputs or claim successful extraction without running and validating it. Ask before installing software, using invasive debugging, bypassing protections, or making major architectural commitments. Keep the implementation separate from original binary artifacts. Maintain `docs/reconnaissance.md` and `docs/evidence-log.md` as findings emerge. Initial task: build and test a read-only recursive file inventory CLI with CSV/JSON and SHA-256 outputs.

## 9. First prompt to paste into GitHub Copilot Chat (Agent mode)

> Read `docs/HANDOFF.md` in full. We are starting Milestone 1: Technical Reconnaissance of my legitimately installed Steam copy of Star Wars: Galactic Battlegrounds Saga. Do not assume any formats or findings have been verified. Set up the repository skeleton and `.gitignore` so that `local/`, game binaries, archives and extracted assets cannot be accidentally committed. Create a Python standard-library, read-only CLI at `tools/inventory.py` that accepts `--source` and `--output`, inventories all files recursively with relative path, size, extension and SHA-256, and writes `inventory.csv`, `inventory.json`, and `summary.json` under the output folder. Handle permission errors, symlinks, duplicate filenames and large files safely; never write to the source directory. Add unit tests using temporary synthetic files, a README with Windows PowerShell commands, and initial reconnaissance/evidence templates. Do not download or install tools yet. Show me the files created and test results. Then ask me for the Steam installation path before running the inventory on the real game.

## 10. Decisions to revisit after inventory

- Does the installed Steam version include the Clone Campaigns content, and what exact game executable/version is present?
- Which file formats are actually present and which can existing open-source tools read?
- Is Godot 4 still the best engine, or would Unity/C# better fit the desired visual scale and AI tooling?
- How close should mechanics, factions and artwork be to the original?
- Is the project strictly private or might it be shared?
- What hardware, operating system and Copilot plan/features are available in the VS Code environment?

## 11. Definition of the next session's success

A successful first VS Code/Copilot session ends with a clean Git repository, functioning tested inventory tool, a safe local inventory of the Steam installation, and an evidence-based shortlist of files to investigate next. **Do not begin full game decompilation or a graphics overhaul before this milestone is complete.**
