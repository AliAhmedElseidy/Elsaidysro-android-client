# Known issues

- Full combat, skills, remote-player synchronization and NPC transactions remain incomplete.
- Dungeon collision, navigation and portals need implementation and live verification.
- Some UI panels show placeholders or partial data. Original art does not establish full v13 behavior.
- Surface-specific audio and effects playback remain incomplete.
- Device first-run download, touch usability, memory use and sustained performance remain unverified.
- The earlier manual Samsung install failure was not reproduced by ADB. The shared themed icon warning is not an established root cause.
- OpenSRO remote main differs from the local reference. Changed paths are recorded but not fully reviewed or integrated.
- The complete original JOBSRO runtime inventory is unavailable for byte comparison.
- The inherited CI workflow contains a legacy publishing path. Do not use it for OpenSRO releases.

## v0.6.0 world entry remains unverified

The device showed the connected lobby with no selected character and world entry unconfirmed. The legacy PCK mount is intentionally disabled. OpenSRO virtual-store runtime resolution and authenticated world entry still require acceptance testing. No causal link between the legacy mount message and the lobby has been established. See [investigation and prioritized plan](V060_DEVICE_INVESTIGATION.md).

## v0.6.0 rendering acceptance remains open

Historical device logs show server-confirmed world entry, but they do not prove terrain or avatar rendering. Region-ready and model-load results lack sufficient explicit log evidence. The first failing stage is unknown. The prioritized next task is a development-only runtime acceptance trace with a visible world capture. See [investigation](V060_DEVICE_INVESTIGATION.md).

## v0.6.0 avatar visibility

The authorized live test showed a 3D scene and character label after ENTER_WORLD confirmation. The avatar body was not discernible. The model-loading return value is ignored by the world scene, and current logs do not establish the failing function. Add an isolated development diagnostic trace before choosing a fix. See [live evidence](V060_DEVICE_INVESTIGATION.md#live-device-test).

## Avatar rendering follow-up

See [Avatar rendering investigation](../AVATAR_RENDERING_FIX.md) for the development fix, evidence and test limitations.
