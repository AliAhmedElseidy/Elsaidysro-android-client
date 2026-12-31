# Frame map

The local reference is OpenSRO main at 621bf13bf54ab1a61212de8d35eb6431d28eaa37. Frame support is scoped to the Android implementation.

| Direction / frame | Client behavior | Server reference under apps/server/internal |
|---|---|---|
| Transport hello 0x0001, welcome 0x0002 | WS handshake and session state | transport/envelope.go, conn_ws.go |
| Enter 0x0006 / result 0x0007 | Session requests entry with selected character | transport/dispatch.go, game/enterworld/entry.go |
| Predicted move 0x0009 / result 0x000A | Local prediction receipt | transport/dispatch.go |
| Native move 0x7738 / 0xB738 | Destination or direction and acknowledgement | game/world/simulation/moverequest.go, move.go |
| Stop 0x72F5 | End movement | game/world/movement/runtime.go |
| Ready 0x3012 | Sent after region load | game/enterworld/register.go |
| Base 0x343C, vitals 0x33A6 | Update HUD maxima and current values | game/enterworld/wire.go |
| Spawn 0x30D7, move 0x30E3, correction 0xB2F5, remove 0x36AB | NPC presentation for recognized rows | game/item/wire/objectmove.go, game/enterworld/objectlist.go |
| Select 0x745A / 0xB45A | NPC selection result | game/action/select.go |
| All chat 0x7367 / 0xB367 / 0x3667 | Submit, acknowledge and display | game/social/chat/register.go, wire.go |

The WS client ignores unsupported frame types. Synthetic tests cover selected layouts. Live authenticated acceptance remains open.
