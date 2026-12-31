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
