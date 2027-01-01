# Testing and verification

| Evidence | Result | Scope |
|---|---|---|
| build-logs/import-v060.log | Godot import completed | Headless import |
| build-logs/legacy-test_codec.gd.log | 17 groups passed | Synthetic codec fixtures |
| build-logs/test_jangan-v060.log | failures=0 | Headless smoke |
| build-logs/test_jangan_scene-v060.log | failures=0 | Headless scene |
| build-logs/runtime-assets-v060.log | failures=0 | Native assets, outdoor and dungeon scenes |
| build-logs/download-probe-v060.log | Resume true, checksum rejection true | HTTP probe |
| build-logs/download-v060.log | Download reached lobby | Full transfer, all hashes independently checked |
| build-logs/lobby-v060.log | Build and servers HTTP 200 | Read-only live discovery |
| build-logs/export-v060.log | Export done, signed | ARM64 debug artifact |
| ADB install -r on SM-A165F | Success, version code 6 | Physical installation only |

Logs are local VPS evidence and may not be in Git. ADB package manager reported installation completed. The first manual installation failure was not reproduced and its cause is unknown. No authenticated game session, full device runtime test, sustained performance measurement or full asset-by-asset render test is recorded. No screenshot is claimed.

## v0.6.0 device inspection

The installed APK hash matched the published v0.6.0 hash. ADB captured the home screen, splash and lobby after 10 seconds. Godot initialized and server discovery returned HTTP 200. All 1,307 downloaded files matched the installed manifest. No authentication, live world entry or preview was tested. See [device investigation](V060_DEVICE_INVESTIGATION.md) for scope and evidence.

## v0.6.0 follow-up

The recovered release-associated revision is `ce82e95bc9e4317ed3a37fb30489a1d898344240`. Its manifest and recorded APK checksum match the installed artifact. Existing device logs record successful login, roster, select-start, handshake and server-confirmed entry in earlier sessions. No new account use was authorized or performed. The device disconnected before a live resolution check could complete. No 3D world screenshot was obtained. See [investigation](V060_DEVICE_INVESTIGATION.md) for source locations and evidence limits.

## Authorized v0.6.0 live test

The A16 ran the matching APK. Login, roster, selection, handshake and ENTER_WORLD passed. Screenshots show region 61A8 scenery and HUD. The avatar body was not discernible. Capture continued beyond 30 seconds after confirmation. Individual resource lookups and animation remain unverified. See [stage results](V060_DEVICE_INVESTIGATION.md#live-device-test).

## Avatar rendering follow-up

See [Avatar rendering investigation](../AVATAR_RENDERING_FIX.md) for the development fix, evidence and test limitations.
