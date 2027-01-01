# JOBSRO Character Selection Asset Recovery

Date: 2027-01-01 UTC
Repository: `AliAhmedElseidy/Elsaidysro-android-client`
Branch: `task/restore-jobsro-character-selection`

## Result

The exact JOBSRO-PC-1.1.4 client archive is available on the authorized VPS and was inspected read only. It confirms the zone needed by the original selection stage is not present in that build's PCK file index. This blocks faithful restoration.

The four GLBs added in commit `e4e943d` were converted from vSRO 1.188 PK2 resources. Their names correspond to the paths in `char_stage_orig.gd`, but matching names do not prove JOBSRO-PC-1.1.4 identity or compatibility. They have therefore been removed from the current task branch worktree and are not treated as recovered original assets. The prior commit remains in history.

No UI, networking, APK, production service, production database, or original JOBSRO checkout was modified.

## Exact-version source inspected

Read-only VPS paths:

- Archive: `/opt/JOBSRO_REVERSE_ENGINEERING/original_windows_client/JOBSRO-PC-1.1.4.zip`
- Extracted PCK: `/opt/JOBSRO_REVERSE_ENGINEERING/extracted_windows_client/JOBSRO-PC-1.1.4/JOBSRO.pck`
- PCK file index: `/opt/JOBSRO_REVERSE_ENGINEERING/extracted_windows_client/JOBSRO_pck_files.txt`
- Archive metadata: `/opt/JOBSRO_REVERSE_ENGINEERING/original_windows_client/DOWNLOAD_METADATA.json`

Evidence:

- Archive size: 831,133,107 bytes; SHA-256 `4c35c3e1a06084f2d36debb557be29c82a8dbb38b8b96770feedf71191c7377c`.
- Archive metadata names the source download `JOBSRO-PC-1.1.4.zip`, records the download date as 2026-12-29, and labels the archive unmodified.
- Extracted `JOBSRO.pck` size: 1,302,817,120 bytes; SHA-256 `6263a63d9f92c98b154f2e2f848aa6ba63e3688b82ab8708621af639ff909ffd`.
- The ZIP contains the client executable, PCK, two launcher batch files, and `override.cfg`; it does not contain a loose asset directory.

The PCK file index lists zone data for `ctf`, `donwhang`, `europe`, `hotan`, `jangan`, `samarkand`, `sook_ctf`, and `survival_colosseum`. It has no `res://zones/charsel_select/` entries and no `res://assets/terrain/tiles_charsel_select.png` entry. This is direct evidence that the required selection zone package is absent from this exact archived build, not just absent from the OpenSRO checkout.

The PCK index does include imported idol/lizard scene resources under `.godot/imported/` and `.glb.import` metadata under `assets/charsel/`. It does not list the source GLB files for those props. A packaged imported scene is not byte evidence for the four GLB files currently in Git, and no geometry-equivalence comparison has been established. `box.glb` likewise has only import metadata listed. Therefore none of the four recovered GLBs is verified against JOBSRO-PC-1.1.4.

## Unverified vSRO-derived candidates removed

The removed files were copied from `/opt/JOBSRO_STAGING/phase7/visual_pack_proj/assets/charsel/`, created by a conversion tool using the local vSRO 1.188 PK2 extraction. Their previous SHA-256 values are retained here to identify the artifacts without claiming they are original JOBSRO assets:

| Candidate path | Bytes | SHA-256 | Status |
| --- | ---: | --- | --- |
| `assets/charsel/box.glb` | 797,996 | `bcac3d7e63c22ce9dfd77d0e9475b9b646cde7fff3845d781e1ec2c4e6c75390` | vSRO 1.188-derived; not JOBSRO-verified |
| `assets/charsel/interface_idol_europe.glb` | 198,828 | `990d81ada41220811f8947f3e413913275be070bce6679d69511a421e0ffab7f` | vSRO 1.188-derived; not JOBSRO-verified |
| `assets/charsel/interface_idol_china.glb` | 196,312 | `f2e5bff73d462d5fb0ee196b3ac53144150b86dbc1f48a91a46740ebe4bdb2cc` | vSRO 1.188-derived; not JOBSRO-verified |
| `assets/charsel/interface_lizard.glb` | 439,904 | `62ac59bd8703a47d3bde7bc1c45f0bf2010b42877230f52774f38714889b37ac` | vSRO 1.188-derived; not JOBSRO-verified |

Their old embedded PNGs and Godot import sidecars were removed with them. No converted files from that source are left in the task branch worktree.

## Required recovery inputs and current blockers

The original stage source has fixed world coordinates and references the four prop paths above. Its entry gate checks `res://zones/charsel_select/heights.bin`; the zone loader then reads `heights.bin`, `splat.bin`, and `statics.json`, while terrain rendering also requires the exact tile texture selected by the zone definition. Water and environment data are loaded from zone configuration when configured. The contents of that missing zone's `statics.json` and zone definition are not available here, so all model, texture, water, and environment references cannot yet be enumerated safely.

Current exact-build gaps:

- `zones/charsel_select/heights.bin` — absent from PCK index.
- `zones/charsel_select/splat.bin` — absent from PCK index.
- `zones/charsel_select/statics.json` — absent from PCK index.
- `zones/charsel_select/water.json` and any configured `env.bin` or other zone data — absent from PCK index; exact per-zone dependencies unknown.
- `assets/terrain/tiles_charsel_select.png` — absent from PCK index.
- Source GLBs corresponding to `box.glb`, `interface_idol_europe.glb`, `interface_idol_china.glb`, and `interface_lizard.glb` — absent from PCK index. Some imported prop scenes and textures exist inside the PCK, but they have not been extracted and compared to the vSRO-derived candidate GLBs.
- Any additional models/materials/textures referenced by the missing `statics.json` — cannot be enumerated until the exact zone file is recovered.

Recovery is blocked at the source artifact: the public/client archive labeled JOBSRO-PC-1.1.4 was available and inspected, but its PCK does not contain the selection zone files or tile sheet. The exact assets may belong to a different JOBSRO client archive/build or an unshipped server-side/client patch, but that is not proven. No substitute map or vSRO assets should be used to activate the stage.

Next valid input is an authorized JOBSRO asset archive or extraction with a trustworthy build label and checksum that includes the complete `charsel_select` zone, tile texture, and referenced static dependencies. The four props also need source files or a documented, reproducible geometry/material equivalence check against extracted resources from this exact PC build before they can be called verified.

## Checks performed

- Read the three requested restoration/recovery review documents from the fetched task branch before acting.
- Inspected the exact-version ZIP contents and `JOBSRO_pck_files.txt` on the VPS without modifying either.
- Recomputed SHA-256 for the JOBSRO-PC-1.1.4 ZIP and extracted PCK; both match their recorded values above.
- Confirmed the PCK index has no selection-zone or selection-tile entries and lists only the eight zone families named above.
- Removed the unverified vSRO-derived GLBs and their textures/import sidecars from the current branch worktree.
- No Godot runtime or Android tests were run: no product integration was made, and the exact zone is absent.
