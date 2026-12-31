# v0.5.0 release

## Implemented

- Converted native-derived terrain, texture atlases and BSR/BMS scenery for 0x61a8, 0x62a8, 0x62a9, 0x61a9 and 0x63a8. The palace sector contains 469 placements. Scenery uses instancing.
- Converted 52 playable skinned models and 110 first-tier equipment models covering 586 item references. Native body coverage and bone poses are applied for supported equipment.
- Restored original-texture HUD elements, mobile controls, character and read-only inventory snapshot panels, and a basic all-chat input.
- Added game-ready after scene load, native vitals, movement reconciliation, chat acknowledgement and 25 catalogued NPC models with spawn, movement, despawn and selection handling.

## Verified

Godot import and the codec, region and scene smoke tests passed. The scene test includes synthetic NPC lifecycle and equipment checks. A software-rendered offline preview showed the actual palace courtyard and character. The local capture is in `build-logs/jangan-capture.png`.

Android debug export passed. APK signature v2/v3, ZIP integrity and packaged resource checks passed.

SHA-256 `46c7e58e2a2aa487a768df32cd606e3723ed385623aed04dc791e63420eec629`

## Remaining

Live authenticated entry, movement, chat and NPC selection have not been verified on the server or Samsung device. Remote players and other uncatalogued entities are not rendered. Full inventory, skill operations, NPC dialogue/shop actions, higher-tier equipment and additional regions remain unimplemented. Terrain blending is baked and approximates the native renderer.

The GitHub repository is public. Source was committed locally and not pushed. The existing publish workflow targets hag.elsaidy.org and legacy JOBSRO, which are outside this milestone's permitted scope. No publication was performed.
