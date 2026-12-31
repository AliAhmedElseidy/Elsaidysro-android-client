# Protocol 35 integration

Reference snapshot: OpenSRO local commit 621bf13bf54ab1a61212de8d35eb6431d28eaa37. Paths below are relative to the external OpenSRO repository. The latest remote main differs, as recorded in [source tracking](SOURCE_TRACKING.md). No compatibility claim is made for the unintegrated remote changes.

| UI / operation | Android path | Server reference | Evidence |
|---|---|---|---|
| Server discovery, login, roster | ui/main.gd → app/opensro_session.gd → net/opensro_http_client.gd | apps/server/internal/agent/api/agentapi.go and agent/server/server.go | HTTP build and servers 200 in lobby log. Authenticated flow unverified |
| Select and enter | session attempt_enter_world → HTTP select-start and tickets → ws client → codec | apps/server/internal/game/enterworld/entry.go, register.go, wire.go | Codec fixtures and source comparison. Live authenticated entry unverified |
| Transport | net/opensro_ws_client.gd, opensro_codec.gd | apps/server/internal/transport/envelope.go, conn_ws.go, dispatch.go | Synthetic codec tests. No live authenticated transport evidence |
| Ready and vitals | world/world_scene.gd sends game-ready after region load, WS decodes 0x343C and 0x33A6 | apps/server/internal/game/enterworld/register.go and wire.go | Synthetic stats and source contract |
| Movement | world/world_scene.gd → session → WS predicted 0x7738, 0xB738 receipts, stop | apps/server/internal/game/world/simulation/move.go, moverequest.go and world/movement/steer.go | Synthetic codec and scene checks. Live reconciliation unverified |
| NPCs | world/remote_npcs.gd, WS 0x30D7, 0x30E3, 0xB2F5, 0x36AB, selection 0x745A / 0xB45A | apps/server/internal/game/action/select.go, item/wire/objectmove.go and enterworld/objectlist.go | Synthetic scene and source checks. NPC transactions incomplete |
| All chat | hud → world scene → WS codec 0x7367 / 0xB367 / 0x3667 | apps/server/internal/game/social/chat/{register,chat,wire}.go | Synthetic codec checks. Live chat unverified |

Android paths in the table are under scripts/opensro/. Frame definitions live in net/opensro_constants.gd and net/opensro_codec.gd. Native server support does not imply that the Android client implements every corresponding operation. Unknown frames are not evidence of successful handling.
