# v0.6.0 runtime asset delivery (development)

See [runtime assets and verification](docs/V060_RUNTIME_ASSETS.md). The v0.5.0 release remains available for rollback.

# OpenSRO Android

Godot 4.7.2 Android client for OpenSRO v1.150, Protocol 35, level cap 90.

## v0.5.0

Native-derived Jangan terrain, buildings and textures render in five sectors. The client loads skinned character models, first-tier equipment, and catalogued server-spawned NPCs. The mobile HUD uses original interface textures. Movement, game-ready, vitals, all chat and NPC selection use verified Protocol 35 layouts.

The live account flow and Samsung SM-A165F have not been tested for this release. Remote player rendering, full inventory and skills, NPC shop/dialogue actions, higher-tier equipment and other regions remain incomplete. The offline preview is available from the lobby.

## Rebuild

Run from the project root with Python 3, Pillow with BCn support, Godot 4.7.2 and Android export templates. The native-derived asset directory must already exist at the default path used by the conversion tools. Generated assets are local and excluded from Git.

```sh
python3 tools/convert_jangan.py
for id in 62a8 62a9 61a9 63a8; do
  python3 tools/convert_jangan.py --region "$id" --output "generated/jangan/regions/$id"
done
python3 tools/convert_jangan_ui.py
python3 tools/convert_equipment.py
python3 tools/convert_jangan_npcs.py
godot --headless --editor --path . --import
godot --headless --path . --script tests/test_codec.gd
godot --headless --path . --script tests/test_jangan.gd
godot --headless --path . --script tests/test_jangan_scene.gd
```

Use the configured isolated Android signing environment for the debug export preset `OpenSRO-Android-Debug`. Never commit signing material or generated APKs.

## Artifact

`releases/OpenSRO-Android-v0.5.0-debug.apk`

SHA-256 `46c7e58e2a2aa487a768df32cd606e3723ed385623aed04dc791e63420eec629`

The APK passed v2/v3 signature verification and ZIP integrity checks. A rendered offline scene was inspected on the VPS. The current publishing workflow targets legacy JOBSRO infrastructure and is excluded from this release.

See [milestone details](docs/V050_RELEASE.md) and the [protocol matrix](docs/PROTOCOL35_INTEGRATION_MATRIX.md).
