# Protocol 35 Integration Matrix (OpenSRO v1.150)

Backend: `https://sro.elsaidy.org` (`X-OpenSRO-Protocol: 35`, transport envelope v2, WSS `/shards/global-official/transport/ws`)

| System | OpenSRO v1.150 Endpoint / Opcode | Status in Client | Notes |
|---|---|---|---|
| Server Build / Health | `GET /api/title/build` | **IMPLEMENTED & LIVE-TESTED (RO)** | Verified HTTP 200 in Godot 4.7.2 on VPS |
| Shard List / Discovery | `GET /api/title/servers` | **IMPLEMENTED & LIVE-TESTED (RO)** | Shard `global-official`, `operating=true` |
| WebSocket Upgrade | `WSS /shards/global-official/transport/ws` | **IMPLEMENTED & LIVE-TESTED (RO)** | Originless upgrade -> `101 Switching Protocols`; 16 MiB inbound buffer |
| Login / Auth | `POST /api/title/login` | **IMPLEMENTED / NOT AUTH-TESTED** | Mapped from `Net.login()` and `OpenSROSession` |
| Session Check / Logout | `GET /api/character/list` / `POST /api/title/logout` | **IMPLEMENTED / NOT AUTH-TESTED** | Never falls back to legacy `/api/v1/*` |
| Character Roster | `GET /api/character/list` (contract v2) | **IMPLEMENTED / NOT AUTH-TESTED** | Clamps level `1..90`; translates fields for v13 UI |
| Character Select Gate | `POST /api/agent/packet` (`0x7426` → `0xB426`) | **IMPLEMENTED / NOT AUTH-TESTED** | Required before minting tickets |
| Admission & Bind Tickets | `POST /api/auth/transport-token`, `/auth/enterworld-token` | **IMPLEMENTED / NOT AUTH-TESTED** | Redacted from logs |
| WS Handshake & Keepalive | `OP_HELLO (0x0001)`, `OP_WELCOME (0x0002)`, `OP_PING`/`OP_PONG`, `OP_TRANSPORT_REPORT (0x000C)`, `OP_BYE (0x0005)` | **UNIT-TESTED / NOT AUTH-TESTED** | Binary LE framing |
| EnterWorld & World Init | `OP_ENTER_WORLD (0x0006)` → `OP_ENTER_WORLD_RESULT (0x0007)` | **UNIT-TESTED / NOT AUTH-TESTED** | Never fakes success unless server returns `ok == 1` |
| Movement | `OP_PREDICTED_MOVE (0x0009)` (`0x7738`), `0x72F5`, `OP_PREDICTED_MOVE_RESULT (0x000A)`, `0xB738` | **UNIT-TESTED / NOT AUTH-TESTED** | Both 4-byte angular & 9-byte destination forms |
| Combat & Skills | Native v1.150 combat/skill opcodes | **NOT YET IMPLEMENTED** | Unmapped actions logged honestly; never invented |
| Inventory & Equipment | Native v1.150 item/equip opcodes | **NOT YET IMPLEMENTED** | Needs Protocol 35 wire mapping |
| NPC Interactions / Shops | Native v1.150 NPC/shop opcodes | **NOT YET IMPLEMENTED** | Needs Protocol 35 wire mapping |
| Chat / Party / Guild / Trade / Social | Native v1.150 social opcodes | **NOT YET IMPLEMENTED** | Legacy `/api/v1/*` returns honest HTTP `501` |
| Legacy JOBSRO-only REST (`/api/v1/*`) | N/A | **DISABLED (HTTP 501)** | Zero fallback to `hag.elsaidy.org` |
