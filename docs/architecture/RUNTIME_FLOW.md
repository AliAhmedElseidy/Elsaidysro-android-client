# Runtime flow

1. Godot loads scenes/boot.tscn and asset_boot.gd. The OpenSROAssets autoload owns the virtual resource index.
2. The boot worker checks storage, downloads missing manifest entries and verifies their hashes. The lobby opens after mounting.
3. The lobby owns an OpenSROSession. HTTP discovers servers and loads the roster after login. The session selects a character and obtains the two tickets required by world transport.
4. The WebSocket client decodes transport frames and emits signals. The session forwards movement, vitals, chat and entity events.
5. The lobby creates world_scene.gd on entry. Region loading creates native terrain and scenery. The scene sends game-ready after region load, then updates the avatar, HUD and NPCs from available state.
6. Preview creates local state and does not connect to the world. It cannot validate gameplay on the server.

The Android export is ARM64 only. Android app-private user storage contains downloaded assets. Device installation has been verified, while Android runtime, storage pressure and touch behavior still require physical testing.
