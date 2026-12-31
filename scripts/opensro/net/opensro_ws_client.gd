class_name OpenSROWSClient
extends Node

## Pure native Godot WebSocketPeer transport for OpenSRO (no WebView).
## Handles TLS wss://, 16 MiB inbound frame buffer, Hello/Welcome,
## Ping/Pong keepalive, OpEnterWorld, OpEnterWorldResult,
## OpPredictedMove (0x0009/0x000A), native 0xB738/0x72F5, and frame telemetry.

signal socket_connected()
signal socket_closed(code: int, reason: String)
signal socket_error(message: String)
signal welcome_received(info: Dictionary)
signal enter_world_result_received(result: Dictionary)
signal sidecar_received(info: Dictionary)
signal movement_receipt_received(receipt: Dictionary)
signal native_movement_received(mv: Dictionary)
signal vitals_received(vitals: Dictionary)
signal chat_received(line: Dictionary)
signal entity_spawned(row: Dictionary)
signal entity_moved(row: Dictionary, correction: bool)
signal entity_despawned(gid: int)
signal npc_selected(result: Dictionary)
signal world_frame_received(opcode: int, byte_len: int)
signal bye_received(reason_code: int, reason_name: String)

var logger: OpenSROLogger = null

var _ws: WebSocketPeer = null
var _admission_token: String = ""
var _hello_sent: bool = false
var _welcomed: bool = false
var _was_open: bool = false
var _closed_emitted: bool = false
var _ws_url: String = ""
var _session_id_hex: String = ""
var _ping_count: int = 0
var _frames_received: int = 0
var _bytes_received: int = 0
var _opcode_counts: Dictionary = {}
var _move_seq: int = 0
var _pending_chat := ""


func connect_transport(ws_url: String, admission_token: String) -> Error:
	disconnect_transport(false)
	_ws_url = ws_url
	_admission_token = admission_token
	OpenSRORedactor.register_secret(admission_token)
	_hello_sent = false
	_welcomed = false
	_was_open = false
	_closed_emitted = false
	_session_id_hex = ""
	_ping_count = 0
	_frames_received = 0
	_bytes_received = 0
	_move_seq = 0
	_opcode_counts.clear()

	_ws = WebSocketPeer.new()
	# Critical: EnterWorld snapshot & world init frames can approach 1-16 MiB.
	_ws.inbound_buffer_size = OpenSROConstants.MAX_SERVER_FRAME_BYTES
	_ws.outbound_buffer_size = 128 * 1024
	_ws.max_queued_packets = 8192

	if logger != null:
		logger.info("WS", "Connecting to %s (inbound_buf=%d MiB)" % [ws_url, _ws.inbound_buffer_size / (1024 * 1024)])

	# Omit Origin header: OpenSRO originChecker explicitly allows originless native clients.
	var err := _ws.connect_to_url(ws_url, TLSOptions.client())
	if err != OK:
		if logger != null:
			logger.error("WS", "connect_to_url failed: err=%d" % err)
		socket_error.emit("WebSocket connect_to_url failed (err=%d)" % err)
		_ws = null
	return err


func is_socket_open() -> bool:
	return _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN


func is_welcomed() -> bool:
	return _welcomed


func send_enter_world(division: String, char_name: String, enterworld_token: String) -> Error:
	if not is_socket_open() or not _welcomed:
		return ERR_UNAVAILABLE
	OpenSRORedactor.register_secret(enterworld_token)
	var frame := OpenSROCodec.encode_enter_world(division, char_name, enterworld_token)
	var err := _ws.send(frame, WebSocketPeer.WRITE_MODE_BINARY)
	if logger != null:
		logger.info("WS", "TX OP_ENTER_WORLD (0x0006) div=%s char=%s bytes=%d err=%d" % [
			division, char_name, frame.size(), err
		])
	return err


func send_predicted_move_destination(region_id: int, x: float, y: float, z: float) -> int:
	if not is_socket_open() or not _welcomed:
		return -1
	_move_seq += 1
	var body := OpenSROCodec.encode_move_destination_body(region_id, x, y, z)
	var frame := OpenSROCodec.encode_predicted_move(_move_seq, body)
	var err := _ws.send(frame, WebSocketPeer.WRITE_MODE_BINARY)
	if err != OK:
		return -1
	return _move_seq


func send_predicted_move_direction(heading_word: int) -> int:
	if not is_socket_open() or not _welcomed:
		return -1
	_move_seq += 1
	var body := OpenSROCodec.encode_move_direction_body(heading_word)
	var frame := OpenSROCodec.encode_predicted_move(_move_seq, body)
	var err := _ws.send(frame, WebSocketPeer.WRITE_MODE_BINARY)
	if err != OK:
		return -1
	return _move_seq


func send_steer_heading(heading_word: int) -> Error:
	if not is_socket_open() or not _welcomed:
		return ERR_UNAVAILABLE
	var b := PackedByteArray()
	b.resize(2)
	b.encode_u16(0, clampi(heading_word, 0, 65535))
	return _ws.send(OpenSROCodec.encode_frame(OpenSROConstants.OP_STEER_REQ, b), WebSocketPeer.WRITE_MODE_BINARY)


func select_npc(gid: int) -> Error:
	if not is_socket_open() or not _welcomed or gid <= 0: return ERR_UNAVAILABLE
	var payload := PackedByteArray()
	payload.resize(4)
	payload.encode_u32(0, gid)
	return _ws.send(OpenSROCodec.encode_frame(0x745A, payload), WebSocketPeer.WRITE_MODE_BINARY)

func send_all_chat(text: String) -> Error:
	if not is_socket_open() or not _welcomed or not _pending_chat.is_empty(): return ERR_UNAVAILABLE
	var frame := OpenSROCodec.encode_all_chat(text)
	if frame.is_empty(): return ERR_INVALID_PARAMETER
	var err := _ws.send(frame, WebSocketPeer.WRITE_MODE_BINARY)
	if err == OK: _pending_chat = text
	return err

func send_game_ready() -> Error:
	if not is_socket_open() or not _welcomed: return ERR_UNAVAILABLE
	return _ws.send(OpenSROCodec.encode_frame(0x3012), WebSocketPeer.WRITE_MODE_BINARY)

func send_stop_move() -> Error:
	if not is_socket_open() or not _welcomed:
		return ERR_UNAVAILABLE
	return _ws.send(OpenSROCodec.encode_frame(OpenSROConstants.OP_STOP_REQ), WebSocketPeer.WRITE_MODE_BINARY)


func send_ping() -> Error:
	if not is_socket_open():
		return ERR_UNAVAILABLE
	var payload := PackedByteArray()
	payload.resize(4)
	payload.encode_u32(0, Time.get_ticks_msec())
	var frame := OpenSROCodec.encode_frame(OpenSROConstants.OP_PING, payload)
	return _ws.send(frame, WebSocketPeer.WRITE_MODE_BINARY)


func disconnect_transport(send_bye: bool = true) -> void:
	if _ws != null:
		if send_bye and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			var bye_frame := OpenSROCodec.encode_bye(OpenSROConstants.BYE_REASON_NORMAL)
			_ws.send(bye_frame, WebSocketPeer.WRITE_MODE_BINARY)
			if logger != null:
				logger.info("WS", "TX OP_BYE (0x0005) reason=NORMAL")
		_ws.close(1000, "client closing")
		_ws = null
	_hello_sent = false
	_welcomed = false
	_admission_token = ""


func get_stats() -> Dictionary:
	return {
		"welcomed": _welcomed,
		"session_id_hex": _session_id_hex,
		"frames_received": _frames_received,
		"bytes_received": _bytes_received,
		"ping_count": _ping_count,
		"unique_opcodes": _opcode_counts.size(),
		"opcode_counts": _opcode_counts.duplicate(),
	}


func _process(_delta: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	var state := _ws.get_ready_state()
	match state:
		WebSocketPeer.STATE_OPEN:
			if not _was_open:
				_was_open = true
				if logger != null:
					logger.info("WS", "Transport OPEN (%s)" % _ws_url)
				socket_connected.emit()
				if not _hello_sent:
					_send_hello()
			while _ws.get_available_packet_count() > 0:
				var raw := _ws.get_packet()
				if not _ws.was_string_packet():
					_handle_binary_frame(raw)
				elif logger != null:
					logger.warn("WS", "Unexpected text WS packet (%d bytes)" % raw.size())
		WebSocketPeer.STATE_CLOSED:
			if not _closed_emitted:
				_closed_emitted = true
				var code := _ws.get_close_code()
				var reason := _ws.get_close_reason()
				if logger != null:
					logger.info("WS", "Transport CLOSED code=%d reason=%s" % [code, reason])
				_ws = null
				_welcomed = false
				socket_closed.emit(code, reason)


func _send_hello() -> void:
	_hello_sent = true
	var frame := OpenSROCodec.encode_hello(_admission_token)
	_admission_token = ""
	var err := _ws.send(frame, WebSocketPeer.WRITE_MODE_BINARY)
	if logger != null:
		logger.info("WS", "TX OP_HELLO (0x0001) proto=%d bytes=%d err=%d" % [
			OpenSROConstants.TRANSPORT_PROTOCOL_VERSION, frame.size(), err
		])
	if err != OK:
		socket_error.emit("Failed to send OP_HELLO (err=%d)" % err)


func _handle_binary_frame(raw: PackedByteArray) -> void:
	_frames_received += 1
	_bytes_received += raw.size()
	var decoded := OpenSROCodec.decode_frame(raw)
	if not decoded.get("ok", false):
		if logger != null:
			logger.error("WS", "Invalid frame: %s" % decoded.get("error", "unknown"))
		return
	var opcode: int = int(decoded["opcode"])
	var payload: PackedByteArray = decoded["payload"]
	_opcode_counts[opcode] = int(_opcode_counts.get(opcode, 0)) + 1

	match opcode:
		OpenSROConstants.OP_WELCOME:
			var welcome := OpenSROCodec.decode_welcome(payload)
			if not welcome.get("ok", false):
				if logger != null:
					logger.error("WS", "Bad OP_WELCOME: %s" % welcome.get("error", "unknown"))
				socket_error.emit("Bad OP_WELCOME: %s" % welcome.get("error", "unknown"))
				return
			_welcomed = true
			_session_id_hex = str(welcome["session_id_hex"])
			var rtok: PackedByteArray = welcome["resume_token"]
			if rtok.size() > 0:
				OpenSRORedactor.register_secret(rtok.hex_encode())
			if logger != null:
				logger.info("WS", "RX OP_WELCOME (0x0002) ver=%d resumed=%s sessionID=0x%s resumeTokLen=%d" % [
					int(welcome["version"]),
					str(welcome["resumed"]),
					_session_id_hex,
					int(welcome["resume_token_len"]),
				])
			_ws.send(OpenSROCodec.encode_transport_report(OpenSROConstants.FALLBACK_NONE), WebSocketPeer.WRITE_MODE_BINARY)
			welcome_received.emit(welcome)

		OpenSROConstants.OP_PING:
			_ping_count += 1
			_ws.send(OpenSROCodec.encode_pong(payload), WebSocketPeer.WRITE_MODE_BINARY)

		OpenSROConstants.OP_PONG:
			if logger != null:
				logger.info("WS", "RX OP_PONG (0x0004) bytes=%d" % payload.size())

		OpenSROConstants.OP_BYE:
			var reason := payload.decode_u8(0) if payload.size() >= 1 else 255
			var rname := OpenSROConstants.bye_reason_name(reason)
			if logger != null:
				logger.warn("WS", "RX OP_BYE (0x0005) reason=%d (%s)" % [reason, rname])
			bye_received.emit(reason, rname)

		OpenSROConstants.OP_ENTER_WORLD_RESULT:
			var res := OpenSROCodec.decode_enter_world_result(payload)
			if not res.get("ok", false):
				if logger != null:
					logger.error("WS", "Bad OP_ENTER_WORLD_RESULT: %s" % res.get("parse_error", "unknown"))
			elif logger != null:
				logger.info("WS", "RX OP_ENTER_WORLD_RESULT (0x0007) entered=%s errCode=0x%X blobBytes=%d" % [
					str(res["entered"]), int(res["native_error_code"]), int(res["blob_len"])
				])
			enter_world_result_received.emit(res)

		OpenSROConstants.OP_PREDICTED_MOVE_RESULT:
			var receipt := OpenSROCodec.decode_predicted_move_result(payload)
			if receipt.get("ok", false):
				movement_receipt_received.emit(receipt)
			elif logger != null:
				logger.warn("WS", "Bad OP_PREDICTED_MOVE_RESULT: %s" % str(receipt.get("error", "")))

		0xB45A:
			if payload.size() == 11 and payload.decode_u8(0) == 1 and payload.decode_u8(5) == 0:
				npc_selected.emit({"gid":payload.decode_u32(1), "flags":payload.decode_u32(6)})
			elif payload.size() == 2 and payload.decode_u8(0) == 2:
				npc_selected.emit({"error":payload.decode_u8(1)})

		0x30D7:
			var row := OpenSROCodec.decode_entity_position(payload, "spawn")
			if not row.is_empty(): entity_spawned.emit(row)

		0x30E3, 0xB2F5:
			var row := OpenSROCodec.decode_entity_position(payload, "move" if opcode == 0x30E3 else "correction")
			if not row.is_empty(): entity_moved.emit(row, opcode == 0xB2F5)

		0x36AB:
			if payload.size() == 4: entity_despawned.emit(payload.decode_u32(0))

		0x3667:
			var line := OpenSROCodec.decode_chat_line(payload)
			if not line.is_empty(): chat_received.emit(line)

		0xB367:
			if payload.size() >= 3 and not _pending_chat.is_empty():
				if payload.decode_u8(0) == 1 and payload.decode_u8(1) == 1 and payload.decode_u8(2) == 255:
					chat_received.emit({"kind":1,"sender":"You","text":_pending_chat})
				elif payload.decode_u8(0) == 2:
					chat_received.emit({"kind":0,"sender":"System","text":"Chat rejected"})
				_pending_chat = ""

		OpenSROConstants.OP_VITALS_UPDATE:
			var vitals := OpenSROCodec.decode_vitals(payload)
			if vitals.get("ok", false): vitals_received.emit(vitals)

		OpenSROConstants.OP_BASE_STATS:
			if payload.size() == 36:
				vitals_received.emit({"maxHp":payload.decode_u32(24), "maxMp":payload.decode_u32(28), "base":true})

		OpenSROConstants.OP_MOVE_ACK:
			var mv := OpenSROCodec.decode_native_movement(payload)
			if mv.get("ok", false):
				native_movement_received.emit(mv)

		OpenSROConstants.OP_STRUCTURED_SIDECAR:
			var sc := OpenSROCodec.decode_sidecar(payload)
			if sc.get("ok", false):
				if logger != null and _frames_received <= 30:
					logger.info("WS", "RX OP_STRUCTURED_SIDECAR (0x0008) kind=%d blobBytes=%d" % [
						int(sc["kind"]), int(sc["blob_len"])
					])
				sidecar_received.emit(sc)

		_:
			if logger != null and int(_opcode_counts[opcode]) <= 3 and _frames_received <= 40:
				logger.info("WS", "RX %s bytes=%d" % [OpenSROConstants.describe_opcode(opcode), payload.size()])
			world_frame_received.emit(opcode, payload.size())
