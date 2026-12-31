# OpenSRO Native Android Client — Project Master Index

- **Workspace (VPS):** `/opt/opensro-android-client`
- **Target Repository:** `https://github.com/AliAhmedElseidy/Elsaidysro-android-client` (push HELD while repo is public — see [SECURITY_AND_ROUTING_AUDIT.md](docs/SECURITY_AND_ROUTING_AUDIT.md))
- **Upstream Source (READ-ONLY):** `/opt/GITHUB_IMPORT/Elsaidysro-android` (`2cc89fccb6d6fa18a61ed51a413a19e3f43d8287`, v13)
- **Target Backend (READ-ONLY):** `https://sro.elsaidy.org` (OpenSRO v1.150 Legend III, Protocol `35`, Max Level `90`, server revision `621bf13bf54ab1a61212de8d35eb6431d28eaa37`)
- **Android Package:** `org.elsaidy.opensro.android` (`versionName=0.4.0`, `versionCode=4`, `arm64-v8a`)
- **Engine:** Godot `4.7.2-stable` (Linux headless export on VPS)
- **Latest Debug APK:** `/opt/opensro-android-client/releases/OpenSRO-Android-v0.4.0-debug.apk`
  - **Size:** `37,575,046` bytes (`35.83 MiB`)
  - **SHA256:** `652deda54ea8ea4631537a8b11b869398205773fd34b74c33a1b520eb5c748f8`
  - **Signing Cert SHA256:** `527f45a27fcde34032eefc7e82ccc85d1bd2a023ba78f9248a76682c2cc52e22` (isolated keystore `.signing/opensro-debug.keystore`, gitignored)

## Core Documentation
- [docs/OPENSRO_MIGRATION_STATUS.md](docs/OPENSRO_MIGRATION_STATUS.md)
- [docs/PROTOCOL35_INTEGRATION_MATRIX.md](docs/PROTOCOL35_INTEGRATION_MATRIX.md)
- [docs/ASSET_COMPATIBILITY_AUDIT.md](docs/ASSET_COMPATIBILITY_AUDIT.md)
- [docs/SECURITY_AND_ROUTING_AUDIT.md](docs/SECURITY_AND_ROUTING_AUDIT.md)
- [docs/PROTOCOL.md](docs/PROTOCOL.md)
- [docs/LEVEL90_CAP_AUDIT.md](docs/LEVEL90_CAP_AUDIT.md)

## Isolation Guarantees
- `hag.elsaidy.org` and legacy JOBSRO services: **NEVER modified or targeted**.
- `/opt/opensro` production deployment, database, nginx, DNS: **NEVER modified or restarted**.
- Local Windows prototype `D:\OpenSRo`: **preserved untouched** (HEAD `2491aff`).
