# v0.6.0 device investigation

## Finding

The captured screen is the unauthenticated lobby. It reports a connected test shard, no selected character and world entry NOT CONFIRMED. The screen alone does not establish a world-loading failure. The disabled PCK message refers to the legacy JOBSRO Godot pack mount. OpenSRO uses a separate SROPACK2 virtual asset store. Enabling the legacy mount is not an established fix.

## Device evidence

Samsung SM-A165F, ADB serial ending 22SL, package org.elsaidy.opensro.android, versionName 0.6.0, versionCode 6. The installed base APK SHA-256 is `eca54d9cb0482ad6e2e9892cc102ee3b9ddb4fc3176b89f5316ff785c2ae8409`, matching V060_RUNTIME_ASSETS.md. Screenshots show the home screen, splash, then the lobby after 10 seconds.

The debug app's run-as identity could list and read its own files. Under `/data/user/0/org.elsaidy.opensro.android/files/opensro/` we counted 173 .bin packs (1,591,608,567 bytes), 1,134 loose files (122,133,415 bytes), and 1,307 .ok markers. The packs and loose directories were owned by the app with mode 0700. Example pack `packs/developer-labs-001-a3be5bdf7549.bin` had mode 0600. There were no .part files in the enumerated inventory. All 1,307 files matched both size and SHA-256 against `assets/opensro_asset_manifest.json` from the installed APK. Total data bytes were 1,713,741,982. This validates file integrity, not virtual path resolution or rendering.

The captured log contains `OPENSRO tree init: isolated v1.150 Protocol 35 mode (JOBSRO PCK mount disabled)`, Godot setup and main-loop completion, Vulkan renderer initialization, HTTP 200 for /title/build and /title/servers, and selection of global-official with operating=true. No AndroidRuntime fatal exception or explicit asset error was present in the capture. Two Android AppOps errors reported an undeclared attribution tag. No authenticated session or world-entry response was captured.

## Code and lifecycle

The public repository contains documentation only. The installed APK contains compiled .gdc scripts, so exact v0.6 source line numbers cannot be verified from this checkout. The following names were extracted from the installed bytecode identifier tables, and the architecture descriptions are from the repository documentation. They establish presence, not execution of each function.

- `scripts/boot/early_tree.gd`, `_init` contains the disabled-PCK message in the installed bytecode. Its identifier table has no ProjectSettings or load_resource_pack identifier. A separate local OpenSRO v0.3 snapshot at 2491aff has an explicitly isolated implementation in this file, lines 4–15. Its message differs from the installed build. This is supporting historical evidence, not the exact v0.6 source.
- `scripts/opensro/assets/asset_boot.gd` contains `_ready`, `_start`, `_download`, `_process`, `mount` and the messages “Mounting verified OpenSRO resources” and “Resource mount failed. Retry the download.” It references the lobby scene `res://scripts/opensro/ui/main.tscn`.
- `scripts/opensro/assets/asset_store.gd` contains `mount`, `is_mounted`, `_mounted`, model and texture loaders, the SROPACK2 literal, manifest path `res://opensro_asset_manifest.json` and the `user://opensro/packs/` and `user://opensro/loose/` paths. These are custom data containers, not Godot PCKs.
- The documented downloader is `scripts/boot/content6.gd` and path resolver is `scripts/opensro/assets/asset_paths.gd`. The manifest pins filenames, sizes and hashes. The device files match the manifest. Exact v0.6 downloader call sites and mount return handling require the matching source checkout.
- `scripts/opensro/assets/asset_catalog.gd` has region and roster resolution identifiers. `scripts/opensro/world/region_loader.gd` contains `load_region`, `is_mounted`, `region_path` and `region_mesh_ready`. `scripts/opensro/world/world_scene.gd` contains `_ready`, `_on_region_ready`, `_on_region_failed` and `send_game_ready`.
- `scripts/opensro/app/opensro_session.gd` contains `login_and_load_roster`, `refresh_roster`, `select_character`, `attempt_enter_world`, `send_select_start`, `mint_enterworld_token`, `send_enter_world` and `_on_ws_enter_world_result`. `scripts/opensro/ui/main.gd` contains `_on_world_entered`, `_enter_3d_scene` and `_open_preview_world`. The documented flow requires login, a character, selection, admission and enter-world tickets, WebSocket handshake and server confirmation before creating the live scene. Offline preview is a separate path. No login was attempted during inspection.

## Original JOBSRO comparison

The available original checkout is commit 2cc89fccb6d6fa18a61ed51a413a19e3f43d8287. In `scripts/boot/early_tree.gd:33–81`, `_init` reads a mount list, checks sizes and calls `ProjectSettings.load_resource_pack` or the optional batch API. In `scripts/boot/content6.gd:48`, `is_ok` checks size and marker, `fetch_blocking` at line 130 downloads to .part and finalizes a marker. In `scripts/boot/boot.gd:632`, `_p6_mount_and_launch` uses `load_resource_pack` at line 648 if needed, probes resources at line 655 and changes to the main scene at line 667. Original login flow includes `scripts/ui/login/login_flow.gd:298` (`_show_select`) and line 464 (`enter_world`). The original complete runtime pack inventory is unavailable, so byte equivalence is unverified.

The legacy mount was deliberately disabled in the isolated OpenSRO adaptation. The OpenSRO data format and virtual loader replace that role. The available evidence does not prove whether all requested resources resolve on this phone or whether authenticated world entry succeeds.

## Prioritized recovery plan

1. Obtain the exact v0.6 source revision and build provenance. Preserve the installed APK and existing data. Verify the active startup scene and source-to-bytecode correspondence.
2. Add a read-only runtime acceptance test in a future development build for the virtual store mount result and representative catalog, terrain, scenery and avatar resolution. Record explicit failures and paths. Do not re-download verified files without evidence.
3. With an authorized test account, verify login, roster, selection, ticket issuance, handshake and enter-world confirmation. Record redacted phase transitions and server error codes. Separately test offline preview with the user's approval.
4. If mounting or resolution fails, repair the OpenSRO store or path mapping at the demonstrated failure. If session entry fails, investigate the specific response and protocol mapping. Preserve legacy JOBSRO and production server.
5. Only after the failing stage is identified, prepare a separately versioned test build with rollback to v0.6.0 and reuse of verified assets. No rebuild was performed here.

## Evidence retention

Local inspection reports are under `D:\\opt\\opensro-android-client\\reports\\device-inspection` on the inspection host. They include the three screenshots, filtered logcat, installed manifest, file hashes and marker listing. The APK copy and full device inventory are not published in this repository.
