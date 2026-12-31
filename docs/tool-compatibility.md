# Genie-family tool compatibility

Public upstream evidence checked 2026-12-30. These are source and documentation
findings, not tests on this Steam build. No tool was installed or run on a game
sample, and no private data was sent to any upstream service.

| Tool | Upstream game/format evidence | License and build requirements | Local verdict |
|---|---|---|---|
| openage | The [conversion guide](https://github.com/SFTtech/openage/blob/af7221561d5dcf419f1aae50df3dbaee0aa1d774/doc/media_convert.md) explicitly lists Star Wars: Galactic Battlegrounds + Clone Campaigns for **asset conversion**. It describes generating converted files, not a read-only one-file metadata check. The [project README](https://github.com/SFTtech/openage/blob/af7221561d5dcf419f1aae50df3dbaee0aa1d774/README.md) does not establish playable SWGB parity or promise every campaign, archive, and scenario variant. | [GPL-3.0-or-later with documented exceptions](https://github.com/SFTtech/openage/blob/af7221561d5dcf419f1aae50df3dbaee0aa1d774/copying.md); [CMake 3.28+, native compiler/dependencies and Python tooling](https://github.com/SFTtech/openage/blob/af7221561d5dcf419f1aae50df3dbaee0aa1d774/doc/building.md). | Candidate for asset-conversion research, not a minimal first test. Exact Steam paths, formats, and conversion coverage remain unverified. |
| Tapsa/genieutils | [Game versions](https://github.com/Tapsa/genieutils/blob/e7fcf4b6bd9cbdf0a6eb71442a43c9a0b4fd150c/include/genie/Types.h) distinguish SWGB 1.0, Clone Campaigns 1.1, and patched CC variants. The [README](https://github.com/Tapsa/genieutils/blob/e7fcf4b6bd9cbdf0a6eb71442a43c9a0b4fd150c/README.md) describes DAT reading/writing and **partial** DRS/SLP/PAL and SCN/SCX reading. The [DAT implementation](https://github.com/Tapsa/genieutils/blob/e7fcf4b6bd9cbdf0a6eb71442a43c9a0b4fd150c/src/dat/DatFile.cpp) passes a game version to its data structures. No upstream evidence here establishes CPX support. | LGPL-3.0-or-later per the source headers; [pinned CMake configuration](https://github.com/Tapsa/genieutils/blob/e7fcf4b6bd9cbdf0a6eb71442a43c9a0b4fd150c/CMakeLists.txt) requires CMake 3.11+, zlib, LZ4, Iconv, and Boost iostreams, with more Boost components for tools/tests. | Best candidate for a later, approved **read-only DAT** experiment; not proof that `GENIE.DAT` or either DRS sample parses with this revision. Do not invoke write/extract operations. |
| AoE2ScenarioParser | Its [README](https://github.com/KSneijders/AoE2ScenarioParser/blob/master/README.md) limits its support claim to Age of Empires II Definitive Edition `.aoe2scenario` files. It does not document SWGB CPX support. | The README and [package metadata](https://github.com/KSneijders/AoE2ScenarioParser/blob/master/pyproject.toml) say MIT, but the upstream [LICENSE](https://github.com/KSneijders/AoE2ScenarioParser/blob/master/LICENSE) contains GPLv3. Resolve that conflict before reuse. Package metadata declares Python 3.8+ and package dependencies. | Excluded for the current SWGB scenario question; engine-family similarity is not compatibility evidence. |

## Recommended first proof of concept

Use Python 3.14's [standard-library `wave`](https://docs.python.org/3.14/library/wave.html)
in read mode on the already identified RIFF/WAVE sample from
[M1-FMT-001](evidence-log.md#m1-fmt-001). Expect only channel count, sample
width, sample rate, frame count, and encoding metadata. Compare with
independently read `fmt ` fields and the declared `data` chunk extent; do not
decode samples, copy payloads, or write extracted files. If the codec is
unsupported or the fields disagree, log that failure rather than generalizing.

This tests the local evidence workflow without new tools. It says nothing
about DAT, DRS, CPX, or third-party compatibility. Revisit genieutils only if
a specific data question justifies requesting approval for its dependencies.
