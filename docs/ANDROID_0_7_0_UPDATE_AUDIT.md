# Android v0.7.0 Update Audit

## Build identity

The v0.7.0 build was exported from the original Android project at HUD
integration commit `d63358f2178aa84cc7c0efd5563249a6db983bf6`. The project
export preset advances the Android version from `0.6.0` / code `6` to `0.7.0`
/ code `7`. The package remains `org.elsaidy.opensro.android`.

The dedicated VPS keystore certificate was independently exported with
`keytool -exportcert` using the existing private Godot signing configuration.
Its SHA-256 fingerprint is
`527f45a27fcde34032eefc7e82ccc85d1bd2a023ba78f9248a76682c2cc52e22`, byte for
byte equal to the recorded v0.6.0 installed certificate and the v0.6.0 APK
certificate. The key file and signing secrets were not added to Git.

## APK verification

| Check | Result |
|---|---|
| Artifact | `OpenSRO-Android-v0.7.0-debug.apk` |
| Package | `org.elsaidy.opensro.android` |
| Version | `0.7.0`, code `7` |
| Minimum / target SDK | 24 / 36 |
| Certificate SHA-256 | `527f45a27fcde34032eefc7e82ccc85d1bd2a023ba78f9248a76682c2cc52e22` |
| APK signatures | v2 and v3 verified |
| ZIP integrity | `unzip -t`: no errors |
| Bytes | 36,486,403 |
| SHA-256 | `08dcbe417adeb74ed917a2720c454c3c774cc1a35bcf373d1421451830cac8f0` |

`apkanalyzer` read the package ID and version fields. `apksigner verify
--verbose --print-certs` verified the APK and reported the same certificate
fingerprint as v0.6.0. These checks establish update compatibility conditions:
same package, same signing certificate, and a greater version code. No install
was attempted because ADB reported no connected device. Therefore an actual
Package Installer update on the Samsung A16 was not observed in this build
session.

## Game asset persistence

Both the v0.6.0 baseline APK and this APK contain the same asset manifest,
SHA-256 `69e6a528508c2c7d3dbd33801395e9380aff9a249dc732278b14ac7e9d15e370`.
It lists 173 SROPACK2 files and 1,134 loose files (1,307 total; 1,713,741,982
bytes).

`asset_paths.gd` keeps these files below `user://opensro/` in the app-private
data directory. `asset_boot.gd` calls `asset_paths.ready()` before downloading;
that check requires the expected file size and a `.ok` marker containing the
manifest SHA-256. The downloader writes and verifies a `.part` file before
renaming it into place and writing the marker. The v0.6.0 device investigation
records all 1,307 installed files matching their manifest hashes. With the
same app ID, compatible signer, retained app data, and unchanged manifest,
the update follows the existing-file path and does not need a fresh asset
download. This was audited from source and baseline evidence; the v0.7.0 APK
was not installed on a device to observe the upgrade.

No app launch, asset download, install, uninstall, data clear, or production
service operation occurred during this build. The isolated build worktree was
based on the original project and included `d63358f`; the existing VPS project
checkout and production services were left untouched.

## HUD validation

Godot 4.7.2 headless editor import completed with exit code 0. The original
project's `tests/test_jangan_scene.tscn` then completed with
`Jangan scene smoke failures=0`, including player identity, current/max vitals,
original top HUD creation, and NPC/panel lifecycle checks. This is headless
scene validation, not a Samsung A16 visual or gameplay test.
