# Development guide

Use Godot 4.7.2 with matching Android export templates, JDK 17 and Android SDK tools. Work in the Android repository. Treat /opt/opensro/repo and /opt/GITHUB_IMPORT/Elsaidysro-android as read-only references. Never commit signing material, APKs, generated packs or downloaded assets.

From the project root:

    godot --headless --editor --path . --import
    godot --headless --path . --script tests/test_codec.gd
    godot --headless --path . res://tests/test_jangan.tscn
    godot --headless --path . res://tests/test_jangan_scene.tscn
    godot --headless --path . res://tests/assets/runtime_assets.tscn
    godot --headless --path . res://tests/assets/download_probe.tscn

Asset tests require a populated OpenSRO asset cache and the download probe requires network access. See test scripts for setup. Use the configured OpenSRO Android debug export preset with a locally supplied signing configuration. Do not publish from the inherited legacy workflow. Its production publishing path targets the legacy deployment.

For upstream changes, record exact commits and paths, review compatibility, then adapt in a dedicated branch. Test each affected feature before updating integration status. See [source tracking](SOURCE_TRACKING.md).
