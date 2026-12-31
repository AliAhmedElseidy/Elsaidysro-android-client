# Android Client Phase History

Full cross-repo history lives in `AliAhmedElseidy/Elsaidysro-server` (`docs/PHASE_HISTORY.md`).

| Version / Phase | Highlights |
|---|---|
| **v5–v7 (Phases 6–9)** | Transitioned from embedded PCKs (`v2–v4`) to small `~34 MiB` `Shell 6` bootstrap APK mounting external `GDPC v4` PCKs (`5/5` provinces, `734/744` gear, `681/681` audio, `38/38` music, `2,086` `.efp`). |
| **v8 (Phases 12–16)** | Pause/crash hardening, `PROTO=10` `p16_compat`, Phase 16 additive `20.6 KB` PCK (`5×` `move.json` + `51/51` `hd_icons.json`). |
| **v9 (Phase 22, commit `68d7286`)** | Visible PvP HUD/menu buttons and functional `pvp_window.gd` (`326` lines) wired to `pvp_cape.gd` (`versionCode=9`, `versionName=0.9.0`). |
| **Phase 23 (Docs-only)** | Proved `0` direct PK2 reads in client code, documented `7` live PCKs & `OpenSRO`-aligned incremental download design (`e.gz` + `ledger` + `R2`). **No new APK built or published.** |
