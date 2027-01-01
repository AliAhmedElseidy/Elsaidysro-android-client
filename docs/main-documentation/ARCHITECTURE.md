# Architecture

## Entry and ownership
The exported project starts at scenes/boot.tscn. scripts/opensro/assets/asset_boot.gd verifies the pinned manifest, downloads missing resources using scripts/boot/content6.gd, mounts the virtual store and opens scripts/opensro/ui/main.tscn. OpenSROAssets is an autoload declared in project.godot. The inherited JobsroTree and legacy scripts remain in the tree. Their presence does not mean the OpenSRO entry uses the legacy game flow.

## Runtime flow
The lobby constructs OpenSROSession, which owns the HTTP and WebSocket clients. Server discovery leads to login, roster selection, select-start, transport and enter-world tickets, then the world handshake. On world entry the lobby creates OpenSROWorldScene. The scene owns region loading, local avatar, camera, touch controls, HUD and remote NPC presentation. Session signals deliver decoded server state to the scene.

## Boundaries
The server repository is an external read-only reference. The client speaks Protocol 35 over the agent HTTP API and the transport WebSocket. Native gameplay frames are carried inside the transport envelope. Rendering assets are loaded from the app-private virtual asset store. Preview mode creates local state and cannot prove server acceptance.

See [protocol mapping](PROTOCOL35_INTEGRATION.md), [feature status](FEATURE_STATUS_MATRIX.md), and [asset delivery](ASSETS_AND_DOWNLOADS.md).

## v0.6.0 device observation

The legacy JOBSRO PCK mount and the OpenSRO SROPACK2 virtual store are separate. The startup log explicitly disables the legacy mount. The observed lobby is awaiting authentication and character selection. See [device investigation](V060_DEVICE_INVESTIGATION.md) for the verified flow, evidence and uncertainties.
