# OpenSRO Android v0.6.0 development build

## Delivery

The Android export excludes the bundled Jangan models and legacy data. On first launch,
the v13 downloader transfers the pinned OpenSRO Protocol 35 inventory into app-private
storage under `user://opensro/`. The manifest is `opensro_asset_manifest.json`.

The inventory contains 173 SROPACK2 containers and 1,134 loose files, totaling
1,713,741,982 bytes. Downloads are checked against SHA-256, resumed with HTTP Range,
retried up to four times and finalized only after verification. The installer checks
free space and mounts the verified inventory before opening the lobby. A new APK
with a revised manifest reuses unchanged files and downloads changed entries.
A separately hosted automatic manifest update channel is not implemented.

## Runtime

The virtual asset store reads compressed pack entries and loose files without
extracting the whole package. It decodes NTX textures, converts embedded GLB
textures for Godot, loads character and equipment skeletons, and resolves NPC and
monster models from the OpenSRO catalogs. Outdoor terrain uses authored height
samples and blended tile textures, with instanced native scenery. Dungeon bundles
render their embedded scenery. The HUD uses native textures and movement plays
the native ground footstep sound.

## Verification

The complete VPS download was independently checked against all 1,307 hashes.
`tests/assets/download_probe.tscn` verifies HTTP resume and checksum rejection.
`tests/assets/runtime_assets.tscn` verifies the mounted inventory, NTX decoding,
native character, equipment, NPC, audio, outdoor scenes 0x62a8 and 0x694e, and
dungeon scenery 0x8001. Logs are in `build-logs/`.

The source inventory comparison is in `data/opensro/inventory_comparison.json`.
`data/opensro/runtime_compatibility.json` lists catalog coverage. All 60 character,
1,088 equipment and 373 NPC resource references have a delivered path. The
original JOBSRO source tree does not include its complete runtime pack inventory,
so a byte-for-byte comparison to that inventory is unavailable.

## Remaining acceptance work

This is a development build. Full dungeon collision, navigation and portals,
remote-player synchronization, complete combat/skills and NPC transactions,
surface-specific sound and effect playback, and complete v13 UI integration
remain incomplete. Device installation, memory use, touch performance and live
authenticated gameplay have not been verified. No new build has been published.
The v0.5.0 source commit and APK remain available for rollback.

## Build artifact

ARM64 debug APK: `releases/OpenSRO-Android-v0.6.0-debug.apk`

SHA-256: `eca54d9cb0482ad6e2e9892cc102ee3b9ddb4fc3176b89f5316ff785c2ae8409`
