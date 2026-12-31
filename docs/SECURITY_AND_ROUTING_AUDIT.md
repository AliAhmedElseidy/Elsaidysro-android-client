# Security, Signing & Routing Audit — OpenSRO Native Android Client

**Date:** 2026-12-31

## 1. Legacy Routing Audit (`/opt/opensro-android-client`)
- Executable references to `hag.elsaidy.org`: **`0`** (only 1 comment line in `scripts/boot/boot.gd:4`).
- Executable references to `PROTO = 10`: **`0`** (`scripts/net.gd` uses `PROTO = 35`).
- `Net.p163_origin_ours()` allowlist: **`["sro.elsaidy.org"]`** only (plus loopback in editor).
- External JOBSRO PCK auto-mount (`user://packs/mount6.json`): **disabled** in `scripts/boot/early_tree.gd`.
- Unmapped JOBSRO `/api/v1/*` REST routes: return honest HTTP `501 unsupported_on_opensro_p35` without leaving the OpenSRO host.

## 2. Signing Isolation
- **Dedicated Keystore:** `/opt/opensro-android-client/.signing/opensro-debug.keystore` (`chmod 600`, `.signing/` in `.gitignore`)
- **Signer DN:** `CN=OpenSRO Debug, O=Elsaidy Community, C=EG`
- **Signer Cert SHA-256:** `527f45a27fcde34032eefc7e82ccc85d1bd2a023ba78f9248a76682c2cc52e22`
- **Verified Schemes:** APK Signature Scheme v2 (`true`), v3 (`true`)
- **Existing Keystores NOT Reused:** `/opt/JOBSRO_BUILD/elsaidsy_jobsro_test.keystore`, `/opt/opensro/twa/elsaidy-sro-twa.jks`
- **Existing Godot Editor Settings NOT Modified:** `/root/.config/godot/editor_settings-4.7.tres` untouched (export used isolated `XDG_CONFIG_HOME=.signing/xdg_config`).

## 3. Secret Scanning & GitHub Push Hold
- `.gitignore` excludes `.signing/`, `releases/*.apk`, `releases/*.apk.idsig`, `*.jks`, `*.keystore`, `*.pem`, `*.key`, `.env`, `test_credentials*`.
- Regex scan across `scripts/`, `addons/`, `scenes/`, `docs/`, `project.godot`, `export_presets.cfg`: **CLEAN** (no private keys or API tokens).
- `OpenSRORedactor` scrubs runtime passwords, `sessionToken`, admission tokens, EnterWorld tokens, and resume tokens from UI/disk logs.
- **GitHub Push Status:** **HELD intentionally.** Remote `origin` is configured to `git@github.com:AliAhmedElseidy/Elsaidysro-android-client.git`, which is currently **public**. Per policy, commits remain local on `/opt/opensro-android-client` (`main`) until the repo is switched to **private** or public exposure is explicitly approved.

## 4. Production Safety Confirmation
- `opensro.service`: `active` (untouched, zero restarts)
- `opensro-portal.service`: `active` (untouched, zero restarts)
- `nginx.service`: `active` (untouched, zero reloads)
- `/opt/opensro/repo`, `/opt/opensro/state`, `/opt/opensro/twa`, `/opt/GITHUB_IMPORT/Elsaidysro-android`: **untouched**
- `hag.elsaidy.org` & Docker stacks: **untouched**
