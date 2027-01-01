# Avatar rendering investigation and fix

## Baseline and scope

Development branch based on preserved v0.6.0 revision
`ce82e95bc9e4317ed3a37fb30489a1d898344240`. The preservation branch is unchanged.
The documentation history from main (`5278361b50ef4281f09440a58f407e07935dfd39`)
is retained as a merge parent. Main's documentation is also available under
[main-documentation](main-documentation/PROJECT_MASTER_INDEX.md), with its
individual files in the same directory.

## Finding

In the reproducible region 0x61a8, `OpenSROEntityAvatar.set_model()` successfully
loads the GLB, adds it to the avatar and finds its skeleton and animation.
`world_scene.gd::_on_region_ready()` calls
`region_loader.gd::sample_height_sro()` before synchronizing the player.
The original sampler used only the terrain heightfield. The authored scenery
contains a raised surface at the test position (960, 960), so the avatar was
placed under that surface. Hiding native scenery made the baseline avatar
visible. The gate floor was approximately -3.26089 Godot units, while the
heightfield was -5.43942, a difference of about 2.18 units.

This establishes a cause for the reproduced location, not every possible
missing-avatar case. It does not establish that all live equipment or other
regions render correctly.

## Changes

- `scripts/opensro/world/native_region.gd` indexes nearby scenery meshes and
  samples upward-facing triangles between the terrain and 3 Godot units above it.
- `scripts/opensro/world/region_loader.gd` incorporates the sampled surface
  height into the existing position calculation.
- `scripts/opensro/world/entity_avatar.gd` reports model, mesh, skin, skeleton,
  animation and equipment bone matching in debug builds.
- `scripts/opensro/assets/asset_store.gd` reports the failing GLB decoding stage
  in debug builds.
- `tests/assets/avatar_rendering.*` and `avatar_world_probe.*` provide local
  asset and world regression probes. Assets are not included in the repository.

## Godot evidence

Godot 4.7.2, Windows, locally mounted assets copied read-only from the device.
The 60 catalog entries passed mesh, surface and bone checks. The representative
`CHAR_CH_MAN_ADVENTURER` loaded 9 meshes, 9 skins, 43 bones and animation.
The fixed world probe reported
`height=-3.26093029975891 terrain=true model=true skeleton=true result=PASS`.
The Windows Godot processes exited with access violation -1073741819 during
shutdown after the tests and screenshot completed. This remains an unresolved
test-environment issue, so the process exit is not a clean pass.

[Before](evidence/avatar-world-before.png) and
[after](evidence/avatar-world-after.png) are local Godot preview screenshots
using the same region, position and model. They are not live account screenshots.

Run with the locally available assets mounted in the project user-data directory.

```text
godot --headless --path . res://tests/assets/avatar_rendering.tscn
godot --path . res://tests/assets/avatar_world_probe.tscn
```

Set `AVATAR_PROBE_OUTPUT` to an absolute PNG path for a visual capture.
The surface heuristic can select low overhead scenery and cannot represent
stacked walkable levels or surfaces more than 3 units above terrain. Test
additional locations before treating it as a general collision solution.

## Samsung A16 verification

ADB identified Samsung SM-A165F, serial RK8Y10222SL. A separate debug package
`org.elsaidy.opensro.avatarprobe` was installed with version 0.6.0. Its installed
base APK SHA-256 matched the local debug export
`e4203f8600ca469d943c372d779e909dbcfc80200ba9c8b4c563231fb6ee95e`.
A second isolated visual-test package, `org.elsaidy.opensro.avatarvisual`,
was installed with the updated cache cleanup and the offline world probe.
The app assets were copied to the development packages. Neither replaced
the original app.

The device reported `showing=true`, `inputRestricted=true` and
`deviceLocked=1` during the attempted test. The user was asked to unlock it.
No successful Android world frame or live login was observed in this test.
The local screenshots above are the visual evidence currently available.
The live debug package was exported just before the cache cleanup, which
only clears prior region caches. The offline visual package includes it.

No production server, account data, original installed APK or legacy project
was changed. No release APK was published.

## Next implementation task

Replace the height heuristic with authored walkable collision data, and
verify it against a live A16 character across raised surfaces and stacked
levels. First complete the pending unlocked-device visual check.

