# OpenSRO Protocol Reference (Read-Only Verified)

Verified against live `https://sro.elsaidy.org` and exact upstream revision `621bf13bf54ab1a61212de8d35eb6431d28eaa37` (`opensro-dev/opensro`, AGPL-3.0) on 2026-12-31.

## 1. HTTP Control Plane (Agent & GameWorld)
- **Base URL:** `https://sro.elsaidy.org/api`
- **Required Release Header:** `X-OpenSRO-Protocol: 35`
  - Missing or mismatched version returns `HTTP 426 Upgrade Required` (verified live).
- **Origin Header:** Native clients omit `Origin`, which is explicitly allowed by both Agent `cors()` and GameWorld `originChecker()`.

| Method | Path | Auth | Purpose |
|---|---|---|---|
| `GET` | `/api/title/build` | None | Server revision & uptime (`{"build":{"revision":"...","uptimeSeconds":...},"ok":true}`) |
| `GET` | `/api/title/servers` | None | Public shard list including `id`, `name`, `operating`, `onlinePlayers`, `capacity`, `transportUrl` |
| `POST` | `/api/title/login` | None | JSON `{id, password, serverId, divisionId}` → `{ok, sessionToken, divisionId, transportUrl, ...}` |
| `GET` | `/api/character/list` | `Bearer <sessionToken>` | Roster (`characterRosterContractVersion: 2`, `nativeResult: 1`, `characters: [...]`) |
| `POST` | `/api/agent/packet` | `Bearer <sessionToken>` | Select-start gate `{nativeOpcode: 0x7426, characterName, divisionId}` → `0xB426` |
| `POST` | `/api/auth/transport-token` | `Bearer <sessionToken>` | One-use admission token for WebSocket `OP_HELLO` |
| `POST` | `/api/auth/enterworld-token` | `Bearer <sessionToken>` | One-use bind token for WebSocket `OP_ENTER_WORLD` |
| `POST` | `/api/title/logout` | `Bearer <sessionToken>` | Revokes session on Agent & shards |

### Live Verified Shard Info
```json
[{
  "id": "global-official",
  "nativeServerId": 1,
  "nativeFarmId": 0,
  "name": "OpenSRO [TEST]",
  "isTest": false,
  "onlinePlayers": 0,
  "capacity": 1000,
  "operating": true,
  "comingSoon": false,
  "transportUrl": "/shards/global-official"
}]
```

## 2. WebSocket Transport Plane
- **Endpoint:** `wss://sro.elsaidy.org/shards/global-official/transport/ws`
  - Derived dynamically from `<base_url>` + `shard.transportUrl` + `/transport/ws`.
  - Live HTTP 101 Switching Protocols verified (`Sec-WebSocket-Version: 13`, originless).
- **Binary Envelope:** `[u16 LE opcode][payload bytes]`
- **Limits:**
  - Server → Client max frame: **16 MiB** (`16 << 20`). Godot `WebSocketPeer.inbound_buffer_size` is explicitly raised to 16 MiB so the ~930 KB+ EnterWorld record is not dropped.
  - Client → Server max frame: **64 KiB** (`64 << 10`).
- **Transport Protocol Version:** `2`

### Control Opcodes
| Opcode | Name | Direction | Payload Layout |
|---|---|---|---|
| `0x0001` | `OP_HELLO` | C → S | `[u8 ver=2][u8 resumeLen=0][u16 LE admLen][adm utf8]` |
| `0x0002` | `OP_WELCOME` | S → C | `[u8 ver][u8 resumed][u64 LE sessionID][u8 tokenLen][resumeToken]` |
| `0x0003` | `OP_PING` | Both | Opaque bytes (≤ 64 bytes) |
| `0x0004` | `OP_PONG` | Both | Echo of `OP_PING` payload |
| `0x0005` | `OP_BYE` | Both | `[u8 reason]` (`0` = normal) |
| `0x0006` | `OP_ENTER_WORLD` | C → S | `[u16 LE divLen][div][u16 LE nameLen][name][u16 LE tokLen][tok]` (optional `[u16 LE digestLen][digest]`) |
| `0x0007` | `OP_ENTER_WORLD_RESULT` | S → C | `[u8 ok][u32 LE nativeErrorCode][u32 LE blobLen][blob]` |
| `0x0008` | `OP_STRUCTURED_SIDECAR` | S → C | `[u16 LE kind][u32 LE blobLen][blob]` |
| `0x000C` | `OP_TRANSPORT_REPORT` | C → S | `[u8 ver=1][u8 fallbackReason=0]` |

## 3. World Entry Confirmation Criteria
A world entry is **only** considered successful when:
1. `POST /api/agent/packet` (`0x7426`) returns `nativeResult == 1`.
2. `POST /api/auth/transport-token` and `POST /api/auth/enterworld-token` both succeed.
3. WebSocket upgrade succeeds and `OP_WELCOME` (`0x0002`) is received.
4. `OP_ENTER_WORLD_RESULT` (`0x0007`) is received with `ok == 1` (`entered == true`).
5. Subsequent native world initialization frames begin arriving over the socket (counted and cataloged by opcode in the UI and redacted log).
