# Manifest notes

The export contains opensro_asset_manifest.json. Its origin and base URLs point to the OpenSRO public assets endpoint. Each entry includes its path, size and SHA-256.

The app stores packs under user://opensro/packs and loose resources under user://opensro/loose. A partial transfer uses a .part file. A successful verification creates a matching .ok marker. The boot checks available space and retries failed transfers up to four times.

The full source inventory and catalog path coverage reports are in data/opensro. Those reports describe the pinned snapshot. A path in the manifest does not prove its model or animation is rendered correctly. The original JOBSRO full runtime pack inventory was not available for a complete comparison.
