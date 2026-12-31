# Level-90 Cap Audit — OpenSRO v1.150

**Date:** 2026-12-31  
**Target Version:** `v1.150 (Legend III)`  
**Required Max Level:** `90`

## 1. Live Server Verification (`https://sro.elsaidy.org/portal-api/live`)
```json
"rates": {
  "version": "v1.150 (Legend III)",
  "levelCap": 90,
  "expRate": "1x",
  "spRate": "1x",
  "goldRate": "1x",
  "dropRate": "1x"
}
```
- **Live uniques above Lv.90:** `Black Tortoise Jeonuk` (98), `Vermilion Bird Yeomje` (98), `Azure Dragon Taeho` (99), `White Tiger Soho` (99), `Flame Master Sinmu` (100), `White Snake Baekryeong` (100) are listed by the portal endpoint with `"alive": false`.
- **Active uniques:** All `7` alive uniques are `<= Lv.90` (`Tiger Girl` 20, `Cerberus` 24, `Captin Ivy` 30, `Uruchi` 40, `Isyutaru` 60, `Lord Yarkan` 80, `Demon Shaitan` 90).

## 2. Upstream OpenSRO Reference Configuration (`opensro-release-2026-12-25-14f6cf174`)
- `apps/server/internal/game/progression/levelcap.go`:
  - `SRO_MAX_LEVEL` / `SRO_LEVEL_CAP`: unset or empty defaults to **native `90`**.
  - `Degree10LevelCap = 100`, `ExpansionLevelCap = 110`, `MaxLevelMax = 140` exist in the server codebase solely as optional switches — **none are enabled** on `sro.elsaidy.org`.
- `https://sro.elsaidy.org/assets/data/levelData.json`:
  - Ships curve rows `1..140` (shared upstream EXP table). Rows `91..140` must **not** be surfaced or enabled in client progression UI.

## 3. Client-Side Enforcement (`D:\OpenSRo`)
- `OpenSROConstants.MAX_LEVEL := 90` (`scripts/net/opensro_constants.gd`)
- `OpenSROConstants.clamp_level(level)` clamps all displayed levels to `1..90`.
- `OpenSROSession` clamps roster character levels and `local_player_state.level` to `1..90`, and caps `server_level_cap = mini(90, dto.levelCap)`.
- `OpenSROWorldScene` HUD displays `Lv.<level> / 90 (v1.150 (Legend III))`.
- No level 100/110/120 content, assets, or toggles exist in the client.
- Unit-tested in `tests/test_codec.gd` (`clamp_level(110) == 90`, `clamp_level(120) == 90`).
