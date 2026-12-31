# Assets and downloads

The pinned opensro_asset_manifest.json lists 173 SROPACK2 containers and 1,134 loose files, totaling 1,713,741,982 bytes. URLs point to sro.elsaidy.org/assets, not JOBSRO. The APK contains the manifest and essential startup resources.

asset_boot.gd owns progress and retry UI. The reused boot/content6.gd performs ranged transfers and SHA-256 verification. asset_paths.gd resolves storage paths and asset_store.gd mounts packs and loose files in app-private storage. asset_catalog.gd resolves model references. Native region and dungeon loaders live in world/.

The complete VPS transfer was independently checked against all 1,307 file hashes. The download probe verified resume and rejected a mismatched checksum. Runtime smoke tests covered selected terrain, scenery, character, equipment, NPC and audio resources. Catalog path coverage is 60 character, 1,088 equipment and 373 NPC references. Path coverage is not proof that every asset renders.

The inventory comparison is in data/opensro/inventory_comparison.json and runtime_compatibility.json. Original JOBSRO source lacks the full runtime pack inventory, so complete byte equivalence is unknown. A new APK with a revised manifest reuses unchanged files. A separately hosted automatic manifest update channel is not implemented.

## v0.6.0 physical-device integrity check

The installed APK manifest matched 173 packs and 1,134 loose files on the SM-A165F, totaling 1,713,741,982 bytes. All sizes and SHA-256 hashes matched. This does not prove virtual-store resolution or rendering. The disabled JOBSRO PCK mount is separate from the SROPACK2 store. See [device investigation](V060_DEVICE_INVESTIGATION.md).
