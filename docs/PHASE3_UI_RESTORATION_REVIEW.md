# Phase 3 UI Restoration Review

Review date: 2027-01-01 (UTC)  
Reviewed branch: `development/avatar-rendering-fix` at `919ab39fda3aab5bca2db265140afeb0461508c6`  
Review scope: visual route, Top HUD ownership/data, character selection stage, avatar fix, and Godot validation.

## Access and scope

SSH access to the supplied VPS succeeded. The actual project at `/opt/opensro-android-client` was inspected. Before switching to the requested branch, the checkout was clean on `docs/unified-source-tracking` at `f7b3a2e`; the requested branch was confirmed on GitHub at `919ab39`, fetched, and checked out locally. The review was then performed against that requested branch. No pre-existing modifications were present at checkout. The original source directory `/opt/GITHUB_IMPORT/Elsaidysro-android` was read only; no files there were changed. The relevant `scripts/ui/login/{login_flow,char_select,char_stage,char_stage_orig}.gd` files match the original mirror at `upstream/main`.

The working project is a Godot 4.7.2 Linux VPS checkout. No Android device interaction was performed during this review. The checks do not establish Android runtime behavior.

## Runtime and scene ownership

`project.godot` selects `res://scenes/boot.tscn` as the startup scene. That scene attaches `scripts/opensro/assets/asset_boot.gd`. The boot screen provides two separate choices (`asset_boot.gd:99-109`): “Play OpenSRO v1.150 (3D Client)” loads `scripts/opensro/ui/main.tscn`; “Open v13 UI Shell” loads `scenes/main.tscn`.

The OpenSRO 3D path is the primary Protocol 35 path. `scripts/opensro/ui/main.gd:371-380` creates `OpenSROWorldScene` and hides the lobby; `scripts/opensro/world/world_scene.gd:213-234` owns its `CanvasLayer`, `OpenSROGameHUD`, session controls, and touch stick. It does **not** instantiate `scripts/ui/ui_root.gd` or `scripts/ui/top_hud.gd`. Thus the original Top HUD is not attached to the active OpenSRO world scene.

The separate v13 shell (`scenes/main.tscn` → `scripts/main.gd`) can create `UiRoot`, which instantiates `UiTopHud` (`scripts/ui/ui_root.gd:52-66`). That legacy HUD is shown only after `main.online`, a self entity exists, and loading has completed; it is hidden otherwise (`ui_root.gd:548-569`). This is the original HUD ownership and world-only visibility behavior.

## Verified visual and interaction differences

| Area | Original JOBSRO UI | Current OpenSRO Protocol 35 path |
| --- | --- | --- |
| Login/title | `scripts/ui/login/login_screen.gd:244-250` draws the original localized title and tagline in the original login screen. | `asset_boot.gd:57-90` uses an OpenSRO Android boot card. The OpenSRO lobby header is “OPENSRO … · MAX LV …” (`scripts/opensro/ui/main.gd:128-144`). The original login screen is not in this active route. |
| Character selection | `scripts/ui/login/login_flow.gd:89-99,222-257` can attach and start `char_stage_orig.gd` when the legacy zone files exist. `char_select.gd` feeds the OpenSRO-shaped legacy list into the stage and uses it for selection/labels. | `scripts/opensro/ui/main.gd:235-280,445-471` renders a scrollable list of ordinary buttons and a selected-character text summary. It has no 3D roster stage or character preview in the selection screen. |
| HUD | `scripts/ui/ui_root.gd:586-605` feeds character name/level, HP/MP, Hwan, portrait and buffs into the original `top_hud.gd` frame. | A distinct `OpenSROGameHUD` renders player frame, HP/MP, minimap, and four bottom buttons (`scripts/opensro/ui/game_hud.gd:184-208`). It does not reproduce the original Top HUD’s buff row, Hwan gauge, target panel/action row, channel pill, or complete original menu interactions. Inventory and skill panels are minimal; the skill panel explicitly reports unavailable session data (`game_hud.gd:223-239`). |
| World controls | Original `UiRoot` composes the Top HUD with the original windows and native in-world HUD/control systems. | `world_scene.gd:226-258` adds separate Log/Exit buttons and a custom mobile thumbstick alongside the custom HUD. The active world camera is an orbit pivot at the player (`world_scene.gd:497-502`), rather than the legacy camera/UI ownership path. |

The OpenSRO HUD does receive actual state for the live world. `world_scene.gd:89-108` initializes it from the entered player state; `522-529` applies server vitals; and `564-571` sends name, level, HP/MP, region, coordinates, inventory and EXP to the HUD. Movement receipts and native movement update coordinates (`531-562`). The offline preview deliberately supplies sample values (`scripts/opensro/ui/main.gd:347-364`); live values are not inferred from that preview path. EXP/inventory and some other fields depend on the initial payload and are not demonstrated as continuously refreshed gameplay values.

## Character stage and dependencies

The original selection stage is still implemented, not deleted. `scripts/ui/login/char_stage_orig.gd:13-23` identifies the original `charsel_select` zone, character row endpoints, yaw range, camera target/FOV, and original idol/box props. `:80-124` positions up to four characters and loads those props; `:126-154` frames the stage camera. Its base `char_stage.gd:163-202,212-255` builds equipped character previews, starts idle/walk clips, moves the selected character to the center, sends others back, and animates selection transitions.

However, the stage is only entered through the legacy login flow and requires `res://zones/charsel_select/heights.bin` (`login_flow.gd:222-244`). That file is absent in this checkout. `assets/charsel` props are also absent. The current OpenSRO lobby never constructs `LoginFlow` or the stage, and its `CharacterEntry` list has no visible 3D preview. Therefore the former stage’s camera, poses/animations and selection interactions remain in source but are not available in the primary OpenSRO route. The missing assets also prevent confirming that the legacy stage can render from this source checkout.

## Avatar fix status

The avatar fix is present in the branch history: `5393714` adds scenery-surface height sampling in `scripts/opensro/world/native_region.gd`, uses it from `scripts/opensro/world/region_loader.gd:149-171`, and keeps avatar model/skeleton/animation loading in `scripts/opensro/world/entity_avatar.gd:28-67`. The OpenSRO world scene still creates and synchronizes the avatar. The fix commit has not been reverted.

The branch already contains prior Windows Godot evidence and before/after screenshots in [`docs/AVATAR_RENDERING_FIX.md`](AVATAR_RENDERING_FIX.md) and [`docs/evidence/avatar-world-before.png`](evidence/avatar-world-before.png) / [`docs/evidence/avatar-world-after.png`](evidence/avatar-world-after.png). That document explicitly limits the result to the reproduced position and notes the device was locked during attempted Android verification. These are avatar/world probe screenshots, not screenshots of the current login, character-selection, or HUD layout.

This review could not rerun the avatar probe: `tests/assets/avatar_rendering.tscn` exited with `FAIL asset mount` because `OpenSROAssets.mount()` did not find a mounted test manifest. The `generated/jangan` folder is present, but that alone does not satisfy the test’s pack/loose manifest mount. No new avatar rendering claim is made from this run.

## Godot checks

- `/opt/JOBSRO_BUILD/Godot_v4.7.2-stable_linux.x86_64 --version`: `4.7.2.stable.official.ed1daf0bf`.
- `--headless --path . --editor --quit`: completed with exit code 0. Godot scanned/registered project classes and imported the existing avatar evidence images. It warned that Android build tools matching the project target SDK were unavailable and used SDK 34. This editor scan did not catch every script loaded dynamically at runtime.
- Headless `res://scripts/opensro/ui/main.tscn` launch: exit code 0; the UI scene initialized and its read-only OpenSRO build probe returned HTTP 200. This is a scene startup check, not a live login or gameplay test.
- Headless `res://scenes/main.tscn` launch: exit code 0, but the legacy shell emitted runtime errors. `scripts/update_guard.gd:1` extends `scripts/boot/boot.gd`, which is now the unrelated OpenSRO boot screen. Consequently updater calls/members such as `_pack_ok`, `_say`, `_download`, `_save_json`, `_fsize`, `_save_list`, `p67_mount_file`, and `PACK_DIR` are undefined. `scripts/main.gd` also logged missing `zones/jangan` terrain/statics/water and missing sky assets. The shell did not validate cleanly despite the process exit code.
- Existing `tests/assets/avatar_rendering.tscn`: exit code 1, `FAIL asset mount`; the scene did not reach model checks.
- No Android device test or screenshot of the current OpenSRO UI was available in this review.

## Recommended safe corrections

1. Keep Protocol 35 networking as-is and make a UI-only plan to bring the original character-selection visual composition into the OpenSRO route. First provide or mount the selection-stage zone/props and adapt OpenSRO `CharacterEntry` data at the UI boundary; do not route that screen through legacy networking.
2. Decide whether the OpenSRO world scene should own a restored `UiTopHud` or a Protocol 35 data adapter for its original visual components. Bind supported fields to the existing session signals and clearly leave unsupported gameplay values unavailable; preserve the OpenSRO live/preview distinction.
3. Repair or isolate the legacy updater inheritance before treating “Open v13 UI Shell” as a functioning route. `update_guard.gd` currently extends the OpenSRO boot screen but calls updater members not defined there. Keep this separate from Protocol 35 networking changes.
4. Re-run the avatar probe with its authorized runtime asset manifest mounted; then verify the scenery-height heuristic at raised and stacked surfaces. The current fix documentation already identifies those limits.
5. Capture actual current OpenSRO login/roster and world HUD screenshots on an unlocked device before claiming mobile visual restoration.

## Files inspected

- `project.godot`, `scenes/boot.tscn`, `scripts/opensro/assets/asset_boot.gd`
- `scripts/opensro/ui/main.tscn`, `scripts/opensro/ui/main.gd`, `scripts/opensro/ui/game_hud.gd`
- `scripts/opensro/world/world_scene.gd`, `scripts/opensro/world/entity_avatar.gd`, `scripts/opensro/world/native_region.gd`, `scripts/opensro/world/region_loader.gd`
- `scripts/ui/ui_root.gd`, `scripts/ui/top_hud.gd`
- `scripts/ui/login/login_screen.gd`, `scripts/ui/login/login_flow.gd`, `scripts/ui/login/char_select.gd`, `scripts/ui/login/char_stage.gd`, `scripts/ui/login/char_stage_orig.gd`
- `scripts/update_guard.gd`, `scripts/boot/boot.gd`
- `tests/assets/avatar_rendering.gd`, `tests/assets/avatar_rendering.tscn`, `tests/assets/avatar_world_probe.gd`, `tests/assets/avatar_world_probe.tscn`
- Prior evidence: `docs/AVATAR_RENDERING_FIX.md`, `docs/evidence/avatar-world-before.png`, `docs/evidence/avatar-world-after.png`

## Follow-up: exact character-selection source check

On 2027-01-01, the authorized VPS archive labeled JOBSRO-PC-1.1.4 was inspected read only. Its ZIP SHA-256 is `4c35c3e1a06084f2d36debb557be29c82a8dbb38b8b96770feedf71191c7377c`; its extracted PCK SHA-256 is `6263a63d9f92c98b154f2e2f848aa6ba63e3688b82ab8708621af639ff909ffd`. The PCK index lists eight zone families and no `charsel_select` files or `tiles_charsel_select.png`. It lists imported prop scenes and `.glb.import` metadata, but not source GLBs. The vSRO 1.188-derived prop GLBs previously committed on the task branch were removed from its worktree because exact JOBSRO equivalence was not proven. Recovery remains blocked on the complete original zone package and verifiable prop sources; details and missing inputs are in [`CHAR_SELECTION_ASSET_RECOVERY.md`](CHAR_SELECTION_ASSET_RECOVERY.md).
