# Feature status matrix

Status is scoped to the v0.6.0 development build. Tested means the listed test only, not complete live acceptance.

| Feature | Implementation | Evidence / gap |
|---|---|---|
| First-run assets | Implemented | Full VPS download and hash check, range probe. Phone download unverified |
| Login and roster | Partial | UI and HTTP sequence present, build and server discovery HTTP 200. Authenticated login unverified |
| World entry | Partial | Session and transport flow present. Live entry unverified |
| Terrain and scenery | Partial | Native outdoor and dungeon render smoke tests. Full navigation and dungeon portals incomplete |
| Avatar and equipment | Partial | Native model and equipment smoke tests. Full appearance synchronization unverified |
| HUD and minimap | Partial | Native art, state updates and region texture. Device layout unverified |
| Inventory | Partial | Display scaffolding and snapshots where available. Full live item operations unverified |
| Skills and combat | Incomplete | Server implements operations beyond client coverage. No complete client combat acceptance |
| NPC interaction | Partial | Spawn, movement and selection handlers. Shop and dialogue actions incomplete |
| Chat | Partial | All-chat codec and UI connected. Live delivery unverified |
| Movement | Partial | Touch, prediction and reconciliation code. Live movement unverified |
| Remote players | Incomplete | No complete remote-player rendering and synchronization |
| Legacy JOBSRO services | Unsupported | OpenSRO entry is isolated from legacy service flow |
| Android installation | Tested | ADB install succeeded on SM-A165F. Earlier manual failure unexplained |
| Android runtime | Untested | Device installation is not a game launch or performance test |
