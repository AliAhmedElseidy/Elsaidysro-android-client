# Active script responsibilities

| Script | Responsibility |
|---|---|
| scripts/opensro/assets/asset_boot.gd | First-run download and progress |
| scripts/boot/content6.gd | Reused ranged downloader |
| scripts/opensro/assets/asset_store.gd | Pack index, texture, model and audio loading |
| scripts/opensro/assets/asset_catalog.gd | Resolve resource identifiers |
| scripts/opensro/ui/main.gd | Lobby and world scene lifecycle |
| scripts/opensro/app/opensro_session.gd | Login, selection, tickets and session events |
| scripts/opensro/net/opensro_http_client.gd | HTTP requests |
| scripts/opensro/net/opensro_ws_client.gd | Transport and native frame dispatch |
| scripts/opensro/net/opensro_codec.gd | Binary frame layouts |
| scripts/opensro/world/region_loader.gd | Region selection and terrain |
| scripts/opensro/world/native_region.gd | Outdoor native scenery |
| scripts/opensro/world/dungeon_region.gd | Dungeon scenery |
| scripts/opensro/world/terrain_atlas.gd | Terrain texture composition |
| scripts/opensro/world/entity_avatar.gd | Avatar skeleton and equipment |
| scripts/opensro/world/remote_npcs.gd | NPC presentation and picking |
| scripts/opensro/world/world_scene.gd | Camera, controls, movement and scene state |
| scripts/opensro/ui/game_hud.gd | HUD, panels and chat input |

Paths are relative to the project root. See the [full script index](../GODOT_SCRIPTS_INDEX.md) for inherited and active scripts.
