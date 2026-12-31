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
