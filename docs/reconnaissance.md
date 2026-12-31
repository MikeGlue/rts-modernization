# Milestone 1: Technical reconnaissance

## Status

The inventory of a separate Steam copy is complete. The shortlist below is
based on inventory metadata; separate [header results](format-notes.md)
identify x86 PE32 and RIFF/WAVE samples and leave the archive variant unknown.

## Confirmed observations

[M1-INV-001](evidence-log.md#m1-inv-001) records 3,050 files hashed, totaling
831,032,357 bytes, with no skips or errors. The 36 extension groups describe
filenames only. Generated inventories are private under `local/`.

## Hypotheses

The handoff suggests possible Genie-family lineage and candidate formats and
tools. These are leads, not findings about this Steam installation.

## Priority samples from the inventory

| Priority | Observed source-relative path | Observed bytes | Reason to check (hypothesis, not a finding) |
|---|---|---:|---|
| 1 | `Game/Battlegrounds.exe` | 3,208,720 | Likely base-game executable; compare machine type with the alternate name. |
| 1 | `Game/battlegrounds_x1.exe` | 3,216,912 | Possible expansion executable; the name alone does not establish its role or build. |
| 1 | `Game/Data/GENIE.DAT` | 752,022 | Likely structured data candidate; the extension does not establish encoding or contents. |
| 1 | `Game/Data/GAMEDATA.DRS` | 1,259,867 | Candidate resource container; compare with the separately named data file. |
| 1 | `Game/Data/gamedata_x1.drs` | 1,707,549 | Compare the same header fields across the two named variants. |
| 2 | `Game/Campaign/XCAM1.CPX` | 613,028 | Candidate campaign container; avoid assuming scenario layout. |
| 2 | `Game/Campaign/Media/1backgrd1.slp` | 277,557 | Candidate graphic; a small standalone sample avoids touching container payloads. |
| 2 | `Game/Sound/Terrain/ETERA-B1.wav` | 161,782 | Candidate for bounded audio-header metadata, without decoding samples. |

The [private JSON inventory](../local/recon-6pnibdtt/inventory/inventory.json)
contains SHA-256 values keyed by these exact paths. `GRAPHICS.DRS` and
`SOUNDS.DRS` are larger candidates; there is no need to process their payloads
to test a container header hypothesis.

## Investigation matrix

| Category | Possible source | Confidence | Next verification | Evidence ID |
|---|---|---|---|---|
| Installation layout and extensions | Local copy | Verified for this copy | Use the shortlist for bounded header checks | [M1-INV-002](evidence-log.md#m1-inv-002) |
| Executable architecture and dependencies | Two executable candidates above | x86 PE32 headers confirmed; imports unknown | Defer import analysis until it serves a specific question | [M1-FMT-001](evidence-log.md#m1-fmt-001) |
| Units, buildings, technologies | Candidate structured data | Unknown | Verify signatures or parser behavior before interpreting contents | Pending |
| Scenarios, AI, visual and audio resources | Candidate files or archives | Unknown | Group candidates based on inventory; distinguish extensions from verified formats | Pending |
| Mechanics | Controlled gameplay observations | Unknown | Identify behaviors that data alone cannot verify | Pending |

## Open decisions

- Which existing tools, if any, can read the identified formats?
- Which data can be recovered reliably, and which behaviors need observation?
- What should inform the engine choice and first playable prototype?
