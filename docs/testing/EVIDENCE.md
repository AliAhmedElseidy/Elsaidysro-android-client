# Test evidence

See [testing and verification](../TESTING_AND_VERIFICATION.md) for exact log names and outcomes. Logs are VPS-local and excluded from the Android export.

The runtime asset test mounts the cache and checks a native character, equipment, NPC, terrain texture, audio, outdoor regions and dungeon scenery. The download probe exercises HTTP Range and rejects an incorrect hash. The Jangan tests are headless scenes. Codec tests use synthetic data.

The lobby probe reached the live build and server-list endpoints with HTTP 200. It did not authenticate. ADB installation on the physical SM-A165F succeeded. No physical gameplay, live combat, sustained download or device performance result is recorded.
