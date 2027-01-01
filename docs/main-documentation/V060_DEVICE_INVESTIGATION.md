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


## Follow-up — source recovery and world-entry evidence

### Source provenance

Recovered Git commit `ce82e95bc9e4317ed3a37fb30489a1d898344240` (Implement OpenSRO runtime asset delivery and native resource loaders). This is the release-associated source revision. Its `releases/OpenSRO-Android-v0.6.0-debug.apk.sha256` matches the installed APK SHA-256 above. Its `opensro_asset_manifest.json` is byte-identical to the APK manifest (SHA-256 `69e6a528508c2c7d3dbd33801395e9380aff9a249dc732278b14ac7e9d15e370`). The compiled script identifiers and startup message agree with the revision. This supersedes the earlier statement that the matching source could not be recovered. No independent build attestation or export log tying every binary byte to this commit was available, so a reproducible-build identity remains unproven. The repository's current main is documentation-only and is not the release source. Build logs are described as VPS-local and are absent from the revision tree.

### Verified source flow

All line numbers below refer to the recovered commit. Arrows describe code paths. Labels in brackets describe observed evidence.

```text
project.godot -> scenes/boot.tscn -> asset_boot._ready / _start
  -> _download -> OpenSROAssets.mount -> lobby
     [lobby displayed; mount returned true on this path]
  -> login_and_load_roster -> refresh_roster -> select_character
     [historical login HTTP 200, roster contract v2, selection logged]
  -> attempt_enter_world -> select-start -> admission / enter-world tickets
  -> _on_ws_welcome -> send_enter_world -> _on_ws_enter_world_result
     [historical select-start accepted, handshake, server confirmed twice]
  -> world_entered -> main._on_world_entered -> _enter_3d_scene
  -> world_scene._ready -> region_loader.load_region
  -> catalog.region_path -> store.read_json -> terrain / scenery
  -> _on_region_ready -> attach terrain -> send_game_ready
  -> avatar.set_model -> store.model -> GLTFDocument.generate_scene
     [rendered terrain and avatar not observed]
```

The avatar is initialized during world scene setup, before the region-ready callback. The diagram groups rendering work for readability. Offline preview calls `_enter_3d_scene` without server confirmation.

### Asset implementation

- `project.godot` declares the OpenSROAssets autoload. `scenes/boot.tscn` uses asset_boot.gd. In `scripts/opensro/assets/asset_boot.gd:21,64,97,133`, _ready loads the manifest, _start validates format/protocol and space, _download uses Paths.ready and Downloader._get_to with .part files, and _process mounts at line 157. Failure leaves the installer visible at lines 158–160. The lobby transition is at 162.
- `scripts/opensro/assets/asset_paths.gd:4–13` maps loose and pack destinations and checks sizes and .ok markers. `scripts/boot/content6.gd:214–339` handles download and SHA-256 verification. Installed files were independently hashed in the earlier inspection.
- `scripts/opensro/assets/asset_store.gd` Its `mount:17–55` reads each SROPACK2 header, validates version, lengths, offsets and duplicate keys, then indexes loose files. It returns false on invalid input. _key at 57–62 tries exact, .gz and .tex-to-.texture names. read_bytes at 67–80 opens the indexed file, seeks, decompresses gzip if needed and checks decoded length. Failure returns an empty byte array. read_json at 82–86 parses JSON. texture at 116–125 decodes NTX or PNG. model at 128–170 converts embedded NTX textures and calls GLTFDocument.append_from_buffer and generate_scene. A mounted index alone cannot prove successful model or texture rendering.
- `scripts/opensro/assets/asset_catalog.gd:9–57` resolves character, equipment, NPC and region paths. `scripts/opensro/world/region_loader.gd:92–121` reads the region bundle, constructs terrain and scenery and emits ready or failure. `scripts/opensro/world/entity_avatar.gd:28–39` loads the model and checks its skeleton. `scripts/opensro/world/world_scene.gd:268–295` attaches the terrain and handles failure in HUD state. The failure callback has no explicit logger call. This limits log-only diagnosis.

### Protocol comparison

The server source was inspected read-only at `621bf13bf54ab1a61212de8d35eb6431d28eaa37`, matching the build revision prefix reported by the device. Remote main was `8fd6fe65859526ff7f14214bd0504cf0165b5751` and was not assumed to be the deployed revision.

- Client `opensro_session.gd:163–248` expects successful login and roster nativeResult=1 with characters. Server `apps/server/internal/agent/api/characters.go:106,496` implements the roster response and contract version. Device logs show HTTP 200 and one character.
- Client `opensro_session.gd:251–307` checks select-start and obtains the tickets. Server `characters.go:508,578` handles selection and the enter-world ticket. `agentapi.go:145–146` identifies the 0xB426 response and mission scene. The client checks nativeResult=1 at line 272.
- Client `opensro_session.gd:338–384` sends the world request after welcome, parses the result and emits world_entered on success. Server `apps/server/internal/game/enterworld/bootstrap.go:67,101` builds the bootstrap result. Prior logs show confirmation with 796,569 blob bytes. Full field-by-field compatibility of the large bootstrap and rendered placement was not verified.

### Test evidence and limit

Existing device `files/logs/opensro_client.log` contains two prior sequences with select-start accepted, WebSocket handshake verified and `SERVER CONFIRMED ENTER_WORLD!` for region 0x61a8, position (960,0,960), blobBytes=796569. A later sequence logged roster and selection followed by offline preview. These are historical observations. No account was used by this investigation. The phone disconnected during follow-up inspection. No live Godot resource probe or visible 3D world was captured.

The earliest unverified stage after server confirmation is scene initialization and resource resolution through region-ready and avatar creation. No exact failing stage has been established. The previous lobby screenshot does not show a failed authenticated entry. The requested read-only runtime resolution proof remains outstanding.

### One prioritized task

Add a development-only, read-only runtime acceptance trace in a future authorized implementation. Record mount result, requested and resolved catalog/region/model paths, byte counts, decode results, avatar skeleton status, region-ready or region-failed, and first rendered frame. Keep session data redacted. With explicit account authorization and a reconnected phone, capture the actual world screen alongside the trace. No source change or rebuild was made in this investigation.


## Live device test

The authorized user completed login and selected the existing character on the Samsung SM-A165F. The installed v0.6.0 APK SHA-256 was `eca54d9cb0482ad6e2e9892cc102ee3b9ddb4fc3176b89f5316ff785c2ae8409`. A continuous, allowlisted event capture ran from before launch until over 30 seconds after world confirmation. No credentials or session tokens were recorded in the inspection report.

PASS means the stage was observed. FAIL for an unverified stage means the acceptance evidence is missing, not necessarily that the function failed.

| Stage | Result | Evidence |
|---|---|---|
| Startup and server discovery | PASS | Godot setup, main loop, build and server HTTP 200 |
| Login and roster | PASS | Login OK, roster HTTP 200 and loaded |
| Selection and handshake | PASS | Select-start accepted, WebSocket handshake verified |
| ENTER_WORLD | PASS | Server confirmation logged |
| SROPACK2 mount | PASS | Lobby transition implies mount returned true in the recovered boot code |
| Visible 3D scene | PASS | Device screenshots show region 61A8 scenery, ground and HUD |
| Region decoding and terrain attachment | PASS by visual inference | Region 61A8 and scenery visible; exact decode and attachment calls were not logged |
| Camera and first frame | PASS by visual inference | A visible world view was captured; first-frame timestamp unavailable |
| Individual resource lookups | FAIL to verify | No per-path runtime lookup trace or missing-resource error was emitted |
| Avatar model and animation | FAIL | Character name label visible, body not discernible in either capture. Decode and animation results are unknown |

The two screenshots captured more than 30 seconds apart were byte-identical. This does not by itself establish a renderer hang. Evidence is stored locally under `D:\\opt\\opensro-android-client\\reports\\live-device-test`, in `world-now.png`, `world-plus-30s.png` and `sanitized-events.jsonl`. Screenshots are not published here.

The first visible defect is the absent or indistinguishable avatar body after server-confirmed entry. The exact failing function is unknown. In `scripts/opensro/world/world_scene.gd:182`, _build_entities ignores the return value of set_model. In `scripts/opensro/world/entity_avatar.gd:28–39`, set_model can return false on model decode or missing skeleton. Neither condition was proven by this capture. No Godot script error was captured by the event filter.

**Next single task** — In an isolated development copy, add a read-only avatar and region acceptance trace that records the requested model path, byte count, GLTF decode result, skeleton and animation presence, camera transform and region attachment. Reproduce with authorization before selecting a repair. No instrumentation or rebuild was performed in this test.

## Avatar rendering follow-up

See [Avatar rendering investigation](../AVATAR_RENDERING_FIX.md) for the development fix, evidence and test limitations.
