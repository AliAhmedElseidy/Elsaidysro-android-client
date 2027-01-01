# JOBSRO Character Selection Asset Recovery

Date: 2027-01-01 UTC
Repository: AliAhmedElseidy/Elsaidysro-android-client
Branch: task/restore-jobsro-character-selection
Recovery base: 54de746dd2ac7c27d3d50a5512a34574e3160476

## Result

Four of the five requested original resources were recovered from the local, documented vSRO 1.188 PK2 extraction. Their BSR source names match the hard-coded paths in the original JOBSRO stage script. The charsel_select zone package was not present, so the stage is still incomplete and must not be activated yet.

No application scripts, original JOBSRO files, server code, production services, databases, or APKs were modified. The only new client files are the four recovered GLBs and their exact embedded textures; Godot generated import metadata for those resources.

## Source and version

The original JOBSRO Android source checkout is at commit 2cc89fccb6d6fa18a61ed51a413a19e3f43d8287 (2026-12-31, "fix updater: default boot channel to production and upgrade progress UI (v13)"). Its export configuration is package org.elsaidy.sro.jobsro.test, versionCode=13, versionName=0.13.0. The original checkout was inspected read-only and retains its pre-existing working-tree changes.

The authentic static prop sources came from the VPS existing vSRO 1.188 PK2 extraction, not from a web download or from OpenSRO assets:

- PK2 source directory recorded by the local asset ledger: /opt/sro-mobile/pc-client/VSRO_Client/.
- Existing extracted index: /opt/sro-mobile/extracted_pk2/pk2_master_index.json, generated 2026-12-26. It records all four Data.pk2 BSR entries as extracted.
- Existing phase 7 conversion tool: /opt/JOBSRO_STAGING/phase7/tools/build_visual_recovery_proj.py. It reads the PK2 extraction and explicitly converts the four interface BSRs to the same res://assets/charsel/*.glb names expected by the original stage.
- Existing phase 7 conversion report marks all four GLBs successful and reports their mesh/material/image counts.
- The broader source audit states the special charsel_* maps from JOBSRO-PC-1.1.4 were not converted. That missing map source is why only the props could be recovered here.

This establishes the prop assets source lineage and the Android source configuration. The local metadata does not prove that the archived v13 APK was built from exactly commit 2cc89fcc; no claim is made that it does.

## Recovered resources

| Destination | Bytes | SHA-256 | Verification |
| --- | ---: | --- | --- |
| assets/charsel/box.glb | 797,996 | bcac3d7e63c22ce9dfd77d0e9475b9b646cde7fff3845d781e1ec2c4e6c75390 | GLB v2; 1 mesh, 5 materials, 4 embedded images |
| assets/charsel/interface_idol_europe.glb | 198,828 | 990d81ada41220811f8947f3e413913275be070bce6679d69511a421e0ffab7f | GLB v2; 1 mesh, 1 material, 1 embedded image |
| assets/charsel/interface_idol_china.glb | 196,312 | f2e5bff73d462d5fb0ee196b3ac53144150b86dbc1f48a91a46740ebe4bdb2cc | GLB v2; 1 mesh, 1 material, 1 embedded image |
| assets/charsel/interface_lizard.glb | 439,904 | 62ac59bd8703a47d3bde7bc1c45f0bf2010b42877230f52774f38714889b37ac | GLB v2; 1 mesh, 1 material, 1 embedded image |

Their four corresponding BSR files in the existing extraction were 518, 497, 495, and 840 bytes. The recovery process did not rewrite or reconvert them; it copied the already converted GLBs from the phase 7 visual project into the resource paths used by char_stage_orig.gd.

Godot 4.7.2 extracted these exact embedded image resources on import. All seven extracted PNGs byte-match the phase 7 visual project files:

| PNG | Bytes | SHA-256 |
| --- | ---: | --- |
| assets/charsel/box_0.png | 104,364 | cf178d472bc9599626a79d9b662c71e38d01cc4c9900b49335e0c74ee238f52f |
| assets/charsel/box_1.png | 220,573 | 2dec5e841cfde2a9285b841ba05389d881d497e24c1fc341610dfb2094e7c0bd |
| assets/charsel/box_2.png | 195,429 | ae5c315ff6b34db6de6ab7ec8f8d148dc3fcd75a5de51085c659297325034964 |
| assets/charsel/box_3.png | 257,697 | 05388fbb814b4601013f5401bd5d9d0064cb6ca783ef75d53928e5699000e4e2 |
| assets/charsel/interface_idol_china_0.png | 173,837 | e800aeb6139af1faf163637457fb54b1c01fdf172e09d8c033cc1944378c55ac |
| assets/charsel/interface_idol_europe_0.png | 179,345 | 4b20fe342b9d873b76a5f3e264212808839df95568294b6c712092e070579ae1 |
| assets/charsel/interface_lizard_0.png | 391,294 | 10b090aa61d53d1c7a676503152c49160c2be61616c85de22956eba5ae05d4e9 |

## Verification

- Confirmed each GLB has a valid glTF 2 header, matching total file length, and parseable JSON chunk.
- Confirmed all embedded images and no external buffer/image URIs; the props need no additional model texture files.
- Confirmed the original char_stage_orig.gd references these exact four resource paths.
- Godot 4.7.2 editor import scan completed with exit code 0 and imported all four GLBs. It also recreated unrelated missing test-script UID metadata from its cache; those generated unrelated files were removed before commit.
- The original JOBSRO checkout stayed unchanged during recovery.

## Still missing: complete character-selection zone

No zones/charsel_select directory or heights.bin was found in the original source checkout, the phase staging tree, or the searched VPS asset stores. Existing local audit records explicitly classify the 15 special maps, including charsel_select, as missing from converted assets and PCKs.

The original zone loader also needs more than the height grid: it reads the zone's splat.bin, statics.json, and configured water.json; the zone record selects assets/terrain/tiles_charsel_select.png. Therefore the minimal authorized recovery input is the complete charsel_select zone asset folder and its referenced terrain tile texture from the matching JOBSRO-PC-1.1.4 client asset build. At minimum, supply:

- zones/charsel_select/heights.bin
- zones/charsel_select/splat.bin
- zones/charsel_select/statics.json
- zones/charsel_select/water.json
- assets/terrain/tiles_charsel_select.png

If these are packed, provide the authorized JOBSRO-PC-1.1.4 asset archive that contains them, along with its archive checksum and build/version label. Do not substitute jangan or another zone, and do not enable the stage until the zone files and remaining referenced resources are verified.

## Git and storage

The recovered files are approximately 3.1 MiB including textures and import metadata. Individual files are far below GitHub's 100 MiB ordinary Git file limit; Git LFS is not needed for this recovery. No APK or PCK was added.
