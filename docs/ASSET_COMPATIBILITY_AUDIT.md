# Asset Compatibility Audit — OpenSRO v1.150 vs JOBSRO v13

**Date:** 2026-12-31 (read-only inspection on VPS `144.91.120.177`)

## 1. Authorized OpenSRO v1.150 Published Assets (`/opt/opensro/repo/.generated/client-public/assets`)
- **Manifest:** `manifest.json` — **`31,595` files**, **`4,362.0 MiB`** total declared size.
- **Category Breakdown:**
  - `world`: `16,805`
  - `images`: `8,553`
  - `char`: `1,351`
  - `npc`: `1,275`
  - `audio`: `1,250` (`.wav`: `1,222`, `.mp3`: `22`)
  - `effects`: `1,212`
  - `anim`: `574` (`.ban`: `573`)
  - `cif`: `232`
  - `packs`: `174` (`1.5 GiB` packed `.bin` bundles)
  - `skillfx`: `58`, `itemdrop`: `40`, `data`: `23`, `cursors`: `10`, `cos`: `8`, `fonts`: `6`, `text`: `6`, `character-select`: `5`, `config`: `3`, `textdata`: `3`, `skill`: `2`
- **Formats Ready for Godot 4.7.2:**
  - **`.glb`:** **`1,991` models** (characters, NPCs, equipment, item drops) — natively loadable via Godot's glTF runtime importer!
  - **`.json`:** **`1,915` manifests/bundles** (including `world-region-catalog.json` with `2,124` regions & heightfield terrain already rendered by `scripts/opensro/world/region_loader.gd`).
  - **`.wav`/`.mp3`/`.png`/`.ttf`:** directly supported by Godot 4.7.2.
  - **`.texture`/`.ban`/`.bin`:** custom OpenSRO formats (`.texture`: `17,298` files) — require lightweight decoder/converter before direct Godot texture/animation binding.

## 2. Original v1.150 PK2 Archives (`/opt/opensro/client-v1150`)
- `Data.pk2` (`1.3G`), `Map.pk2` (`594M`), `Media.pk2` (`276M`), `Music.pk2` (`34M`), `Particles.pk2` (`65M`) + `extracted/Music_mp3/` — kept strictly read-only.

## 3. Compatibility Verdict on v13 / vSRO 1.188 Assets
- **Reused safely from v13:** UI boot splash (`loading_zangan.webp`), launcher/adaptive icons (`rc_assets/`), shaders (`assets/shaders/`, `scripts/*.gdshader`), UI scripts, and touch controls.
- **NOT reused blindly:** v13 expects `990 MiB` of external JOBSRO PCKs (`heights.bin`, `splat.bin`, `base.glb`) from `hag.elsaidy.org` — auto-download/mount is **disabled**.
- **Caution on `data/*.json`:** v13's `data/` (`17M`, e.g., `skill_tree/*.json`, `alchemy_items.json`) comes from vSRO 1.188 lineage. Before enabling gameplay combat/skills/items, replace with OpenSRO v1.150 `/assets/data/*` catalogues.

## 4. Recommended Next Asset Milestone
Build a runtime HTTP/cache loader in `scripts/opensro/world/` targeting OpenSRO's **`1,991` v1.150 `.glb` models** + `.texture` decoder + audio streaming (zero proprietary assets committed to git).
