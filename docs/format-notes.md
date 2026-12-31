# Format verification notes

## Bounded signature check

These findings apply only to the eight named samples. The
[private inventory](../local/recon-6pnibdtt/inventory/inventory.json) holds their
SHA-256 values keyed by the exact source-relative paths below. The eight
selected copies matched those recorded hashes.

| Confidence | Source-relative sample | Header evidence and limitations |
|---|---|---|
| Confirmed | `Game/Battlegrounds.exe` | `MZ` at 0; `e_lfanew` at `0x3c` points to `PE\0\0` at `0xf0`. COFF machine `0x014c` (x86), optional magic `0x010b` (PE32), eight sections, DLL flag clear. |
| Confirmed | `Game/battlegrounds_x1.exe` | Same x86/PE32 header results with `PE\0\0` at `0x110`. Filenames alone do not prove build or runtime role. |
| Confirmed | `Game/Sound/Terrain/ETERA-B1.wav` | `RIFF` at 0 and `WAVE` at 8; the declared envelope spans all 161,782 bytes. The follow-up in [M1-PCM-001](evidence-log.md#m1-pcm-001) independently confirmed PCM metadata. |
| Probable | `Game/Campaign/Media/1backgrd1.slp` | Marker `2.0N` at 0 and little-endian count of 1 at 4 fit the SLP frame-header hypothesis. No frame or image data was read. |
| Confirmed structure | SLP entries in `Game/Data/*.drs` | All 112,416 frames in the 4,873 archive SLP entries decode as SLP `2.0N` with exact row widths ([M31-SLP-001](evidence-log.md#m31-slp-001)). The user confirmed that the sample renders with palette 50500 look like the game. The loose campaign SLP above was not part of that sweep. |
| Confirmed container | `Game/Data/*.drs` (all ten archives) | The earlier bounded probe found no signature in the two GAMEDATA samples. The later [DRS probe](evidence-log.md#m30-drs-001) verified the container: a 60-byte copyright field, version `1.00`, type `swbg`, 12-byte table records (`<4s i i>`, extension reversed) and 12-byte entry records (`<i i i>` id, offset, size). All bytes were accounted for, and no container-level encryption or compression was found. The first 512 bytes of each entry match SLP, WAV, JASC palette or BMP signatures, or are printable text. Entry contents are not decoded. |
| Confirmed stream and selected records | `Game/Data/GENIE.DAT`, `Game/Data/genie_x1.dat` | The [prefix check](evidence-log.md#m2-dat-001) identified raw DEFLATE and `VER 5.9`. A [bounded record check](evidence-log.md#m2-dat-002) corroborated Worker and Command Center fields in both samples. The [indexed forage task](evidence-log.md#m2-dat-003) was checked only in the base DAT. The complete record layout is not validated. |
| Unknown | `Game/Campaign/XCAM1.CPX` | No verified signature in the bounded probe. No campaign layout or parser compatibility inferred. |

Dependency imports were not inspected, and no executable was run or
decompiled. See [M1-FMT-001](evidence-log.md#m1-fmt-001) for the probe command.
