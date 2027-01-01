# JOBSRO Character Selection Restoration Audit

Date: 2027-01-01 UTC
Repository: `AliAhmedElseidy/Elsaidysro-android-client`
Task branch: `task/restore-jobsro-character-selection`
Audit base: `b03772c6efc4acb9b38cdd974717ce45802a0482`
Godot: `4.7.2.stable.official.ed1daf0bf`

## Outcome

Implementation is blocked by missing original stage assets. No character selection code or asset was changed. Reusing the existing OpenSRO roster models with a different environment would not restore the original JOBSRO scene faithfully, so the task branch records the audit instead of shipping an altered presentation.

## Repository and safety checks

- The OpenSRO checkout was clean at the supplied HEAD on `development/avatar-rendering-fix`.
- The requested development branch was fetched from origin and matched the supplied HEAD.
- Created `task/restore-jobsro-character-selection` from that head.
- The original JOBSRO checkout is read only for this work. It had pre-existing modified import metadata and one untracked UID file; none were changed.
- The configured upstream for the OpenSRO checkout points to `/opt/GITHUB_IMPORT/Elsaidysro-android` for fetch and is disabled for push. The origin is the requested client repository.

## Original selection implementation found

The JOBSRO source still has its selection flow and stage scripts:

- `scripts/ui/login/login_flow.gd` creates `char_stage_orig.gd`, attaches it to `char_select.gd`, and only starts the original selection stage when `res://zones/charsel_select/heights.bin` exists.
- `scripts/ui/login/char_select.gd` converts each roster entry's equipment, plus values, and devil appearance into stage inputs, emits selection changes, and routes enter/create/delete/logout actions.
- `scripts/ui/login/char_stage.gd` instantiates characters through `scripts/character.gd` and `scripts/ui/login/preset_body.gd`; it applies equipped parts and devil look, chooses idle/walk clips, and animates selection movement.
- `scripts/ui/login/char_stage_orig.gd` sets the original stage coordinates, row positions, yaw, camera framing, FOV, and original box/EU idol/China idol/lizard props. The prop transforms and selection camera logic remain in script.
- `scripts/ui/login/char_preview.gd`, `scripts/anim.gd`, `scripts/devil.gd`, `scripts/ui/item_db.gd`, and `scripts/ui/login/login_text.gd` are additional visual/data dependencies.

## Dependency comparison

| Dependency | JOBSRO reference | OpenSRO checkout | Result |
| --- | --- | --- | --- |
| Original selection terrain | `zones/charsel_select/heights.bin` | Missing | Required by the legacy flow's explicit gate and stage ground sampling |
| Original stage props | `assets/charsel/box.glb`, `interface_idol_europe.glb`, `interface_idol_china.glb`, `interface_lizard.glb` | Missing | Optional in the old script at runtime, but required to match its composed stage |
| Original character assembly code | Legacy scripts listed above | Present | Not connected to the active OpenSRO lobby |
| OpenSRO character GLBs and equipment | N/A | `generated/jangan/characters.json`, character GLBs, equipment GLBs; runtime SROPACK2 catalog also supports character/equipment lookup | Available for current OpenSRO avatars, but do not provide the missing original zone or props |
| OpenSRO lobby roster | N/A | `scripts/opensro/ui/main.gd` and `OpenSROSession` | Protocol 35 roster flow currently renders text buttons and selected-character details |
| OpenSRO world avatar | N/A | `scripts/opensro/world/entity_avatar.gd` and existing avatar fix | Existing behavior retained at audit base |

Searches of both project trees and Git histories found no copies of the missing zone or prop files. The OpenSRO asset store mounts verified SROPACK2 content under `/assets/`; its checked manifest has no declared legacy `res://zones/charsel_select` or `res://assets/charsel` files. The current generated Jangan models are real assets and can support an OpenSRO character preview, but using them against a substitute background would not reproduce the original stage.

## Safe recovery path

Recover the original selection zone and prop GLBs from an authorized JOBSRO client asset archive or a verified extraction of the exact JOBSRO client version that produced these scripts. Keep the archive/extraction read only, record its source/version and checksums, and copy only the stage dependencies into the OpenSRO task branch after confirming they load with Godot 4.7.2 and are permitted for this client repository. Then adapt only the presentation boundary to OpenSRO roster entries. Do not source assets from the production server or infer them from a different map. The inspected JOBSRO mirror and repository history do not contain a recoverable copy, so implementation cannot proceed faithfully from the files currently available.

## Test evidence

- Godot 4.7.2 editor scan: passed, exit code 0.
- OpenSRO UI scene launch: initialized and contacted the public build/server endpoints successfully, then remained running until the 45-second timeout (exit 124). This is not an integration pass.
- Existing `tests/assets/avatar_rendering.tscn`: failed with `FAIL asset mount`; it did not reach character model checks.
- Character model load tests: not established; the mounted test manifest was unavailable. Existing loose generated models were found, but that does not verify the selection-stage assembled avatar.
- Character-selection integration, authenticated roster, and ENTER_WORLD regression: not run; no changes were made, and no authenticated account flow was exercised.
- Samsung A16: not tested. `adb devices -l` reported that it could not connect to the ADB daemon, and no device was listed.
- No character-selection screenshot was captured because the original stage assets are absent and no authenticated Android runtime was available. Existing avatar-world screenshots are not selection-screen evidence.

## Implementation delta

No product code changed. This report is the only intended change on this branch. Do not merge it as a completed restoration; use it to unblock asset recovery, then continue implementation and rerun the requested checks.
