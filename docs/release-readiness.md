# Release-readiness audit

**Decision:** A local-only skirmish build is in scope. Public or third-party
distribution is blocked: no public release license or project-specific
legal clearance is recorded, and no publication is approved. A working
private build will not change that decision. This audit is engineering
evidence, not legal advice.

## What was audited

- The [local audit transcript](../local/gate27-audit/audit.log) covers the Git
  index, reachable Git history, and candidate files from the exact
  [allowlist](../.gitignore). At audit time one commit was reachable,
  `1aa6f6b9aa2b4e315d645f496752283cfca77c34`, and only
  [the handoff](HANDOFF.md) was tracked. Nothing was staged. The prototype was
  an uncommitted source tree, not the contents of that commit.
- Scanned 87 allowed text files, including 59 Godot source files. There
  were no binary, reparse-point, credential-pattern, disallowed runtime
  type, runtime legacy-branding/private-path or missing `res://` alerts.
  Common private key, credential assignment and provider token patterns
  were checked locally without printing matching values. This is a bounded
  scan, not proof that no secret pattern could have been missed.
- Tested that `local\`, generated Godot cache, unreviewed textures, sample
  sprite payloads, archives, executables and `.env` stay ignored. This is an
  accidental-add guard, not a protection against force-add. The private raw
  inventory, header and DAT payloads, installation and executable copies were not
  scanned or packaged. Documentation naming the legacy game is private
  research context, not a product name, logo or runtime asset.

## Components and notices

| Component | Provenance, license and private-build treatment |
|---|---|
| Skirmish code, map, rules, visual art and effects | Authored for this prototype. The [art provenance table](art-direction.md#native-asset-provenance-and-import) identifies native Godot sources. No imported game assets, fonts, sound or texture files are needed. Do not assign a public license on the owner's behalf. |
| Godot 4.8 Standard Windows x64 | Use the separately installed verified editor, not a bundled executable. Godot is [MIT](https://godotengine.org/license/); preserve its notice and [4.8 third-party notices](https://github.com/godotengine/godot/blob/4.8-stable/COPYRIGHT.txt) if the engine is ever distributed. |
| Godot's bundled UI text | The [4.8 default theme](https://github.com/godotengine/godot/blob/4.8-stable/scene/theme/default_theme.cpp) uses embedded Open Sans; its OFL-1.1 copyright and other engine font notices are in the same pinned `COPYRIGHT.txt`. No custom font is packed by the project. |
| Python and schema validator | Test-only. Python uses the [PSF license](https://docs.python.org/3/license.html). Installed metadata identifies `jsonschema`, `jsonschema-specifications`, `referencing`, `attrs` and `rpds-py` as MIT. Python 3.14 needs no optional extras for this suite. None go into the playable pack. |
| Git and PowerShell | Local build/audit tools, not runtime dependencies or bundled material. No Godot add-ons, DCC tools, web service or new package installation. |
| Reconnaissance references and original installation | Public projects cited in [tool compatibility](tool-compatibility.md) are format references only; no code or media from those repositories is reused in the prototype. The Steam install, private copy and license are not a redistribution grant. |

## Build and verification prerequisites

- Use the already approved Godot 4.8 Standard Windows x64 editor and
  Compatibility renderer. Use the existing Python environment for the
  separate [source test suite](../README.md#run-the-synthetic-tests-windows-powershell).
  No further installation or publisher account is approved.
- Prefer a local project-data pack launched with the existing engine,
  not a standalone executable export. Godot documents
  [`--export-pack`](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_pcks.html#generating-pck-files)
  and the approved engine launches it with `--main-pack`. The
  [verified private build](status.md#gate-28-hud-click-repair) records the
  packed runtime checks and manual smoke. No export templates were installed.
- Run guarded [Godot import and headless checks](../README.md#open-and-test-the-godot-bootstrap-windows-powershell),
  [performance checks](../README.md#reproduce-the-performance-baseline), and
  the [manual smoke checklist](../README.md#rendered-input-checklist) against
  the appropriate source or package. Separate automated inputs from
  human or physical-window observations in the receipt.

## Clean-source checklist

1. Recheck Git status, index and allowlisted paths. Copy only explicitly
   reviewed `game\` source paths to a new ignored staging folder. Do not
   export directly from a potentially contaminated worktree or stage any
   original installation files. Do not treat `HEAD` as the build source
   while prototype files remain uncommitted.
2. Reject links, binary payloads, pre-existing caches, captures, settings,
   saves, raw evidence, `local\`, docs and test data as inputs. Allow
   Godot's freshly generated resource remaps and loader metadata in the
   export. Include runtime scripts, native scenes and the project-authored
   [map](../game/map.cfg) and [rules](../game/rules.cfg). Provisional values
   can be informed by documented reconnaissance without including the
   legacy file bytes, maps or assets.
3. Generate the private output under ignored `local\`. Check the package
   contents and launch it from outside the source tree to prove it does
   not rely on loose development files. Record package hash and a sorted
   source hash manifest as well as `HEAD` and worktree state.
4. Record Windows support, engine version, setup and controls, test results,
   dependency notices, known risks, and the exact reconstruction command.
   Do not report a private build complete until it launches and reaches
   a skirmish result and the required manual smoke is recorded.
5. Before any wider distribution, obtain project-specific legal review of
   the original code/content, source-data provenance and branding, finish
   applicable engine and asset notices, and get explicit owner approval.
   Do not upload a pack, publish a release or include private evidence.
