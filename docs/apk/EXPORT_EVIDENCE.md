# Export evidence

The v0.6.0 artifact is stored outside Git at releases/OpenSRO-Android-v0.6.0-debug.apk. Its checksum and package metadata are in [APK analysis](../APK_ANALYSIS.md).

export_presets.cfg defines OpenSRO-Android-Debug with ARM64 enabled and other ABIs disabled. The export excludes generated assets, docs, tools, tests, logs, releases and local signing files. The pinned manifest is included. The exported manifest declares min SDK 24 and target SDK 36.

Godot export completed in build-logs/export-v060.log. The archive was verified independently with ZIP testing, aapt, apksigner and a fresh HTTPS download. ADB installed the exact artifact on SM-A165F. No release-signing claim is made.
