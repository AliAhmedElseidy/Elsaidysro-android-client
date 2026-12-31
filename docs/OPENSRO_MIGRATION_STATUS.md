# OpenSRO Migration Status (`Elsaidysro-android` v13 → OpenSRO v1.150 Protocol 35)

**Date:** 2026-12-31  
**Workspace:** `/opt/opensro-android-client`  
**Base Commit:** `2cc89fccb6d6fa18a61ed51a413a19e3f43d8287` (`upstream`, push disabled)

## File-Level Integration Map
| Area | Strategy | Files | Status |
|---|---|---|---|
| v13 UI, scenes, shaders, icons, touch controls | Preserved from v13 | `scenes/boot.tscn`, `scenes/main.tscn`, `assets/`, `rc_assets/`, `addons/`, `scripts/ui/*` (220 `.gd` base) | **Preserved** |
| OpenSRO Protocol 35 core modules | Added cleanly alongside v13 (`scripts/opensro/`) | `opensro_constants.gd`, `opensro_codec.gd`, `opensro_redactor.gd`, `opensro_logger.gd`, `opensro_http_client.gd`, `opensro_ws_client.gd`, `opensro_session.gd`, `character_entry.gd`, `region_loader.gd`, `entity_avatar.gd`, `world_scene.gd`, `ui/main.{gd,tscn}` | **Integrated & Tested** |
| `scripts/net.gd` | Surgically adapted (v13 signals/`p*` hooks preserved) | Replaced `BASE`/`PROTO=10`/`_http`/`_open`/`send`/`_process`/`_p19j_load_origin`/`P163_HOSTS`; added `_opensro_handle_frame` for binary Protocol 35 | **Integrated** |
| `scripts/boot/boot.gd` | Adapted (v13 Silkroad visual layout kept) | Removed `hag.elsaidy.org` PCK updater; added `https://sro.elsaidy.org/api/title/servers` probe (`Protocol 35`) + launcher buttons | **Integrated & Smoke-Tested** |
| `scripts/boot/early_tree.gd` | Adapted | Disabled external JOBSRO `user://packs/mount6.json` auto-mount | **Integrated** |
| Legacy host literals | Replaced | `changelog_window.gd`, `mall_window.gd`, `settings_window.gd` → `https://sro.elsaidy.org` | **Clean** |
| Level-90 Cap | Enforced | `project.godot` (`max_level=90`), `event_ctf.gd` (`140` → `90`), `OpenSROConstants.MAX_LEVEL = 90` | **Enforced** |
| App Identity & Signing | Isolated | `org.elsaidy.opensro.android` (`0.4.0+4`), `.signing/opensro-debug.keystore` | **Verified** |

## Automated Validation Results (VPS)
| Check | Exit / Result | Evidence |
|---|---|---|
| Godot `4.7.2` headless import & script parse (235 `.gd` files) | **PASS** (`exit=0`, `0` error lines) | `/tmp/opensro_import.log` |
| Codec, movement (`0x0009`/`0x000A`/`0x7738`/`0xB738`), cap-90 & redactor unit tests | **PASS** (`exit=0`, `17/17` groups) | `tests/test_codec.gd` |
| Live read-only Protocol 35 HTTPS/TLS test inside Godot `4.7.2` | **PASS** (`exit=0`) | `build_rev=621bf13bf54ab1a61212de8d35eb6431d28eaa37`, shard `global-official`, `online=1/1000` |
| `boot.tscn` headless smoke test | **PASS** (`exit=0`) | Loads cleanly; non-fatal shutdown notice in inherited `scripts/bench.gd:234` |
| Android `arm64-v8a` debug APK build & `apksigner` v2+v3 verify | **PASS** | `/opt/opensro-android-client/releases/OpenSRO-Android-v0.4.0-debug.apk` |
| Authenticated login / roster / `EnterWorld` / live move acks | **NOT TESTED** | Requires test account credentials |
| Physical Samsung SM-A165F install/runtime | **NOT TESTED** | No ADB device attached |
