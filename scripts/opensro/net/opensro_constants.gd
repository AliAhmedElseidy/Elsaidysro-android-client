class_name OpenSROConstants
extends RefCounted

## Target OpenSRO v1.150 (Legend III) deployment — strict read-only server reuse.
const DEFAULT_BASE_URL := "https://sro.elsaidy.org"
const TARGET_VERSION := "v1.150 (Legend III)"
const MAX_LEVEL := 90 # Strictly enforced v1.150 cap; never enable 100/110/120 content.
const API_PREFIX := "/api"
const RELEASE_PROTOCOL_HEADER := "X-OpenSRO-Protocol"
const RELEASE_PROTOCOL_VERSION := "35"
const ROSTER_CONTRACT_VERSION := 2
const ANDROID_PACKAGE_ID := "org.elsaidy.opensro.android"

## World coordinate space (matches apps/client-next/src/engine/foundation/world/world-space.ts)
const REGION_SIZE := 1920.0
const DUNGEON_REGION_BIT := 0x8000
const WORLD_TO_GODOT := 0.1 # 1920 SRO units = 192 Godot meters
const HEADING_SCALE := 65535.0
const DEFAULT_WALK_SPEED := 16.0
const DEFAULT_RUN_SPEED := 50.0
const PREVIEW_REGION_ID := 0x61A8 # Jangan outdoor sector (168, 97)

## Verified HTTP routes (commit 621bf13bf54ab1a61212de8d35eb6431d28eaa37)
const PATH_BUILD := "/title/build"
const PATH_SERVERS := "/title/servers"
const PATH_LOGIN := "/title/login"
const PATH_LOGOUT := "/title/logout"
const PATH_CHARACTER_LIST := "/character/list"
const PATH_AGENT_PACKET := "/agent/packet"
const PATH_TRANSPORT_TOKEN := "/auth/transport-token"
const PATH_ENTERWORLD_TOKEN := "/auth/enterworld-token"
const PATH_WS_SUFFIX := "/transport/ws"

## Public live v1.150 runtime asset endpoints (fetched on demand, never committed)
const ASSET_REGION_CATALOG := "/assets/world/world-region-catalog.json"
const ASSET_LEVEL_DATA := "/assets/data/levelData.json"

## Native SRO HTTP select-start packet opcodes
const OPCODE_SELECT_START_REQ := 0x7426 # 29734
const OPCODE_SELECT_START_RESP := 0xB426 # 46118

## Transport plane envelope constants (apps/server/internal/transport/envelope.go)
const TRANSPORT_PROTOCOL_VERSION := 2
const MAX_SERVER_FRAME_BYTES := 16 * 1024 * 1024 # 16 MiB
const MAX_CLIENT_FRAME_BYTES := 64 * 1024 # 64 KiB
const RESUME_TOKEN_LEN := 16
const MAX_PING_PAYLOAD_BYTES := 64

## Transport control opcodes (0x0001 - 0x00FF)
const OP_HELLO := 0x0001
const OP_WELCOME := 0x0002
const OP_PING := 0x0003
const OP_PONG := 0x0004
const OP_BYE := 0x0005
const OP_ENTER_WORLD := 0x0006
const OP_ENTER_WORLD_RESULT := 0x0007
const OP_STRUCTURED_SIDECAR := 0x0008
const OP_PREDICTED_MOVE := 0x0009
const OP_PREDICTED_MOVE_RESULT := 0x000A
const OP_STREAM_ACK := 0x000B
const OP_TRANSPORT_REPORT := 0x000C

## Verified native v1.150 gameplay opcodes
const OP_MOVE_REQ := 0x7738 # C->S native move (mode 0 angular / mode 1 destination)
const OP_MOVE_ACK := 0xB738 # S->C movement ack
const OP_STEER_REQ := 0x72CF # C->S steering heading update
const OP_STOP_REQ := 0x72F5 # C->S stop angular walk
const OP_OBJECT_SOURCE_MOVE := 0x30E3 # S->C speed/move mode
const OP_OBJECT_SOURCE_CORRECTION := 0xB2F5 # S->C authoritative move correction
const OP_BASE_STATS := 0x343C # S->C max HP/MP/base stats
const OP_VITALS_UPDATE := 0x33A6
const OP_CURRENTS := 0x32B3 # S->C current vitals
const OP_NOTICE_OR_CHAT := 0x3667

## Movement modes (0x7738 / 0xB738)
const MOVE_MODE_ANGULAR := 0
const MOVE_MODE_DESTINATION := 1
const MOVE_ANGULAR_GO := 1
const PREDICTED_ENVELOPE_PLAYER := 1

## Transport fallback reasons (OpTransportReport)
const TRANSPORT_REPORT_VERSION := 1
const FALLBACK_NONE := 0
const BYE_REASON_NORMAL := 0


static func describe_opcode(opcode: int) -> String:
	match opcode:
		OP_HELLO: return "OP_HELLO"
		OP_WELCOME: return "OP_WELCOME"
		OP_PING: return "OP_PING"
		OP_PONG: return "OP_PONG"
		OP_BYE: return "OP_BYE"
		OP_ENTER_WORLD: return "OP_ENTER_WORLD"
		OP_ENTER_WORLD_RESULT: return "OP_ENTER_WORLD_RESULT"
		OP_STRUCTURED_SIDECAR: return "OP_STRUCTURED_SIDECAR"
		OP_PREDICTED_MOVE: return "OP_PREDICTED_MOVE"
		OP_PREDICTED_MOVE_RESULT: return "OP_PREDICTED_MOVE_RESULT"
		OP_STREAM_ACK: return "OP_STREAM_ACK"
		OP_TRANSPORT_REPORT: return "OP_TRANSPORT_REPORT"
		OP_MOVE_REQ: return "MOVE_REQ_0x7738"
		OP_MOVE_ACK: return "MOVE_ACK_0xB738"
		OP_STEER_REQ: return "STEER_REQ_0x72CF"
		OP_STOP_REQ: return "STOP_REQ_0x72F5"
		OP_OBJECT_SOURCE_MOVE: return "OBJECT_SOURCE_MOVE"
		OP_OBJECT_SOURCE_CORRECTION: return "OBJECT_SOURCE_CORRECTION"
		OP_BASE_STATS: return "BASE_STATS_0x343C"
		OP_CURRENTS: return "CURRENTS_0x32B3"
		OP_NOTICE_OR_CHAT: return "NOTICE_OR_CHAT"
		_: return "NATIVE_0x%04X" % opcode


static func bye_reason_name(reason: int) -> String:
	match reason:
		0: return "NORMAL"
		1: return "PROTOCOL_ERR"
		2: return "HELLO_TIMEOUT"
		3: return "IDLE_TIMEOUT"
		4: return "SLOW_CONSUMER"
		5: return "SHUTDOWN"
		6: return "REPLACED"
		7: return "SERVER_BUSY"
		8: return "UNAUTHORIZED"
		9: return "ADDRESS_REFUSED"
		_: return "UNKNOWN_%d" % reason


static func clamp_level(level: int) -> int:
	return clampi(level, 1, MAX_LEVEL)


static func is_dungeon_region(region_id: int) -> bool:
	return (region_id & DUNGEON_REGION_BIT) != 0


static func sector_x(region_id: int) -> int:
	return region_id & 0xFF


static func sector_y(region_id: int) -> int:
	return (region_id >> 8) & 0x7F


static func make_region_id(sx: int, sy: int) -> int:
	return ((sy & 0x7F) << 8) | (sx & 0xFF)


static func region_hex(region_id: int) -> String:
	return "0x%04x" % (region_id & 0xFFFF)


static func build_api_url(base_url: String, path: String) -> String:
	return base_url.strip_edges().trim_suffix("/") + API_PREFIX + path


static func build_asset_url(base_url: String, asset_path: String) -> String:
	var p := asset_path.strip_edges()
	if not p.begins_with("/"):
		p = "/" + p
	return base_url.strip_edges().trim_suffix("/") + p


static func build_ws_url(base_url: String, advertised_transport_url: String) -> String:
	var clean_base := base_url.strip_edges().trim_suffix("/")
	var ws_base := clean_base
	if clean_base.begins_with("https://"):
		ws_base = "wss://" + clean_base.substr(8)
	elif clean_base.begins_with("http://"):
		ws_base = "ws://" + clean_base.substr(7)
	var transport := advertised_transport_url.strip_edges().trim_suffix("/")
	if transport.begins_with("wss://") or transport.begins_with("ws://"):
		return transport + PATH_WS_SUFFIX
	if not transport.begins_with("/"):
		transport = "/" + transport
	return ws_base + transport + PATH_WS_SUFFIX
