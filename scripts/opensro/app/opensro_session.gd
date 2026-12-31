class_name OpenSROSession
extends Node

## Orchestrates the complete OpenSRO v1.150 native client lifecycle:
## Connect -> Login -> Roster -> Select -> Tickets -> WebSocket Hello/Welcome -> EnterWorld -> 3D World & Movement

enum Phase {
	DISCONNECTED,
	CHECKING_SERVER,
	READY_TO_LOGIN,
	LOGGING_IN,
	FETCHING_ROSTER,
	ROSTER_READY,
	SELECTING_CHARACTER,
	ENTERING_WORLD,
	IN_WORLD,
	ERROR,
}

signal state_changed(phase: int, status_text: String)
signal server_info_updated(build_info: Dictionary, servers: Array)
signal roster_updated(characters: Array)
signal character_selected(character: CharacterEntry)
signal world_entered(player_state: Dictionary)
signal world_status_updated(stats: Dictionary)
signal movement_receipt_received(receipt: Dictionary)
signal native_movement_received(mv: Dictionary)
signal vitals_received(vitals: Dictionary)
signal chat_received(line: Dictionary)
signal entity_spawned(row: Dictionary)
signal entity_moved(row: Dictionary, correction: bool)
signal entity_despawned(gid: int)
signal npc_selected(result: Dictionary)

var logger: OpenSROLogger
var http: OpenSROHttpClient
var ws: OpenSROWSClient

var phase: int = Phase.DISCONNECTED
var base_url: String = OpenSROConstants.DEFAULT_BASE_URL
var build_info: Dictionary = {}
var servers: Array = []
var selected_server: Dictionary = {}
var session_token: String = ""
var division_id: String = ""
var advertised_transport_url: String = ""
var account_id: String = ""
var characters: Array = []
var selected_character: CharacterEntry = null
var enter_world_confirmed: bool = false
var enter_world_blob_bytes: int = 0
var enter_world_error_code: int = 0
var local_gid: int = 0
var local_player_state: Dictionary = {}
var server_level_cap: int = OpenSROConstants.MAX_LEVEL
var world_init_frames: int = 0
var world_init_opcodes: Array[String] = []
var _pending_enter_world: bool = false
var _enterworld_token: String = ""
var _stats_timer: float = 0.0


func _ready() -> void:
	logger = OpenSROLogger.new()
	http = OpenSROHttpClient.new()
	http.logger = logger
	add_child(http)

	ws = OpenSROWSClient.new()
	ws.logger = logger
	add_child(ws)

	ws.welcome_received.connect(_on_ws_welcome)
	ws.enter_world_result_received.connect(_on_ws_enter_world_result)
	ws.sidecar_received.connect(_on_ws_sidecar)
	ws.world_frame_received.connect(_on_ws_world_frame)
	ws.movement_receipt_received.connect(func(r): movement_receipt_received.emit(r))
	ws.native_movement_received.connect(func(m): native_movement_received.emit(m))
	ws.vitals_received.connect(func(v): vitals_received.emit(v))
	ws.chat_received.connect(func(v): chat_received.emit(v))
	ws.entity_spawned.connect(func(v): entity_spawned.emit(v))
	ws.entity_moved.connect(func(v, c): entity_moved.emit(v, c))
	ws.entity_despawned.connect(func(v): entity_despawned.emit(v))
	ws.npc_selected.connect(func(v): npc_selected.emit(v))
	ws.bye_received.connect(_on_ws_bye)
	ws.socket_closed.connect(_on_ws_closed)
	ws.socket_error.connect(_on_ws_error)

	logger.info("APP", "OpenSRO Native Android Client %s (maxLv=%d, protocol %s, pkg %s)" % [
		OpenSROConstants.TARGET_VERSION,
		OpenSROConstants.MAX_LEVEL,
		OpenSROConstants.RELEASE_PROTOCOL_VERSION,
		OpenSROConstants.ANDROID_PACKAGE_ID,
	])


func _process(delta: float) -> void:
	if phase == Phase.IN_WORLD or phase == Phase.ENTERING_WORLD:
		_stats_timer += delta
		if _stats_timer >= 0.5:
			_stats_timer = 0.0
			world_status_updated.emit(_build_world_stats())


func _set_phase(new_phase: int, status_text: String) -> void:
	phase = new_phase
	state_changed.emit(phase, status_text)


func check_server(endpoint: String) -> void:
	base_url = endpoint.strip_edges().trim_suffix("/")
	http.base_url = base_url
	_set_phase(Phase.CHECKING_SERVER, "Checking %s ..." % base_url)
	logger.info("CONN", "Probing OpenSRO endpoint %s (X-OpenSRO-Protocol: %s)" % [
		base_url, OpenSROConstants.RELEASE_PROTOCOL_VERSION
	])

	var b_resp := await http.get_build_info()
	if not b_resp.get("ok", false):
		var err_msg := _extract_error(b_resp, "Failed to reach /api/title/build")
		logger.error("CONN", err_msg)
		_set_phase(Phase.ERROR, err_msg)
		return
	build_info = b_resp["data"].get("build", {}) if typeof(b_resp.get("data")) == TYPE_DICTIONARY else {}
	logger.info("CONN", "Server build rev=%s uptime=%ds" % [
		str(build_info.get("revision", "unknown")).left(12),
		int(build_info.get("uptimeSeconds", 0)),
	])

	var s_resp := await http.get_servers()
	if not s_resp.get("ok", false):
		var err_msg2 := _extract_error(s_resp, "Failed to fetch /api/title/servers")
		logger.error("CONN", err_msg2)
		_set_phase(Phase.ERROR, err_msg2)
		return

	servers = s_resp["data"] if typeof(s_resp.get("data")) == TYPE_ARRAY else []
	selected_server = {}
	for srv in servers:
		if typeof(srv) == TYPE_DICTIONARY and bool(srv.get("operating", false)) and not bool(srv.get("comingSoon", false)):
			selected_server = srv
			break
	if selected_server.is_empty() and servers.size() > 0 and typeof(servers[0]) == TYPE_DICTIONARY:
		selected_server = servers[0]

	if selected_server.is_empty():
		logger.warn("CONN", "No shards returned by server")
		_set_phase(Phase.ERROR, "No shards available on server")
		return

	logger.info("CONN", "Selected shard id=%s name=\"%s\" operating=%s online=%d/%d transport=%s" % [
		str(selected_server.get("id", "")),
		str(selected_server.get("name", "")),
		str(selected_server.get("operating", false)),
		int(selected_server.get("onlinePlayers", 0)),
		int(selected_server.get("capacity", 0)),
		str(selected_server.get("transportUrl", "")),
	])
	server_info_updated.emit(build_info, servers)
	_set_phase(Phase.READY_TO_LOGIN, "Connected to %s" % str(selected_server.get("name", "OpenSRO")))


func login_and_load_roster(endpoint: String, username: String, password: String) -> void:
	var clean_user := username.strip_edges()
	if clean_user.is_empty() or password.is_empty():
		_set_phase(Phase.ERROR, "Enter both account ID and password.")
		return

	if selected_server.is_empty() or base_url != endpoint.strip_edges().trim_suffix("/"):
		await check_server(endpoint)
		if phase == Phase.ERROR:
			return

	var server_id := str(selected_server.get("id", ""))
	account_id = clean_user
	_set_phase(Phase.LOGGING_IN, "Authenticating against %s ..." % server_id)
	logger.info("AUTH", "POST /api/title/login shard=%s account=%s" % [server_id, clean_user])

	var resp := await http.login(clean_user, password, server_id)
	if not resp.get("ok", false) or typeof(resp.get("data")) != TYPE_DICTIONARY:
		var err_msg := _extract_error(resp, "Login HTTP request failed")
		logger.error("AUTH", err_msg)
		_set_phase(Phase.ERROR, err_msg)
		return

	var data: Dictionary = resp["data"]
	if not bool(data.get("ok", false)):
		var code := str(data.get("code", "LOGIN_REFUSED"))
		var msg := str(data.get("message", "Login refused"))
		logger.warn("AUTH", "Login refused code=%s msg=%s" % [code, msg])
		_set_phase(Phase.ERROR, "%s: %s" % [code, msg])
		return

	session_token = str(data.get("sessionToken", ""))
	division_id = str(data.get("divisionId", server_id))
	advertised_transport_url = str(data.get("transportUrl", selected_server.get("transportUrl", "")))
	OpenSRORedactor.register_secret(session_token)
	logger.info("AUTH", "Login OK division=%s transportUrl=%s sessionToken=[REDACTED]" % [
		division_id, advertised_transport_url
	])
	await refresh_roster()


func refresh_roster() -> void:
	if session_token.is_empty():
		_set_phase(Phase.ERROR, "Not authenticated.")
		return
	_set_phase(Phase.FETCHING_ROSTER, "Loading character roster ...")
	var resp := await http.get_character_list(session_token)
	if not resp.get("ok", false) or typeof(resp.get("data")) != TYPE_DICTIONARY:
		var err_msg := _extract_error(resp, "Failed to load character roster")
		logger.error("ROSTER", err_msg)
		_set_phase(Phase.ERROR, err_msg)
		return

	var data: Dictionary = resp["data"]
	var contract_ver := int(data.get("characterRosterContractVersion", 0))
	if int(data.get("nativeResult", 0)) != 1:
		var err_txt := "Roster refused (nativeResult=%d)" % int(data.get("nativeResult", 0))
		logger.error("ROSTER", err_txt)
		_set_phase(Phase.ERROR, err_txt)
		return

	characters.clear()
	var rows: Variant = data.get("characters", [])
	if typeof(rows) == TYPE_ARRAY:
		for row in rows:
			if typeof(row) == TYPE_DICTIONARY:
				var entry := CharacterEntry.from_dict(row)
				entry.level = OpenSROConstants.clamp_level(entry.level)
				characters.append(entry)

	logger.info("ROSTER", "Loaded %d character(s) (contract v%d)" % [characters.size(), contract_ver])
	selected_character = characters[0] if characters.size() > 0 else null
	roster_updated.emit(characters)
	if selected_character != null:
		character_selected.emit(selected_character)
	_set_phase(Phase.ROSTER_READY, "Roster loaded (%d character%s)" % [
		characters.size(), "" if characters.size() == 1 else "s"
	])


func select_character(entry: CharacterEntry) -> void:
	selected_character = entry
	logger.info("SELECT", "Selected character name=%s level=%d/%d id=%d" % [
		entry.name, entry.level, OpenSROConstants.MAX_LEVEL, entry.id
	])
	character_selected.emit(entry)


func attempt_enter_world() -> void:
	if session_token.is_empty():
		_set_phase(Phase.ERROR, "Authenticate first.")
		return
	if selected_character == null:
		_set_phase(Phase.ERROR, "Select a character first.")
		return
	if selected_character.delete_pending:
		_set_phase(Phase.ERROR, "Character is pending deletion and cannot enter world.")
		return

	enter_world_confirmed = false
	enter_world_blob_bytes = 0
	enter_world_error_code = 0
	world_init_frames = 0
	world_init_opcodes.clear()
	_pending_enter_world = true

	var char_name := selected_character.name
	_set_phase(Phase.SELECTING_CHARACTER, "Validating selection for %s (0x7426) ..." % char_name)
	var sel_resp := await http.send_select_start(session_token, char_name, division_id)
	if not sel_resp.get("ok", false) or typeof(sel_resp.get("data")) != TYPE_DICTIONARY or int(sel_resp["data"].get("nativeResult", 0)) != 1:
		var msg := _extract_error(sel_resp, "Select-start refused (0xB426)")
		logger.warn("ENTER", msg)
		_pending_enter_world = false
		_set_phase(Phase.ERROR, msg)
		return
	logger.info("ENTER", "Select-start accepted (0xB426 nativeResult=1)")

	_set_phase(Phase.ENTERING_WORLD, "Minting transport admission ticket ...")
	var t_resp := await http.mint_transport_token(session_token)
	if not t_resp.get("ok", false) or typeof(t_resp.get("data")) != TYPE_DICTIONARY or not bool(t_resp["data"].get("ok", false)):
		var msg3 := _extract_error(t_resp, "Transport token mint failed")
		logger.error("ENTER", msg3)
		_pending_enter_world = false
		_set_phase(Phase.ERROR, msg3)
		return
	var admission_token := str(t_resp["data"].get("token", ""))

	_set_phase(Phase.ENTERING_WORLD, "Minting EnterWorld bind ticket ...")
	var ew_resp := await http.mint_enterworld_token(session_token, char_name, division_id)
	if not ew_resp.get("ok", false) or typeof(ew_resp.get("data")) != TYPE_DICTIONARY or not bool(ew_resp["data"].get("ok", false)):
		var msg4 := _extract_error(ew_resp, "EnterWorld token mint failed")
		logger.error("ENTER", msg4)
		_pending_enter_world = false
		_set_phase(Phase.ERROR, msg4)
		return
	_enterworld_token = str(ew_resp["data"].get("token", ""))
	OpenSRORedactor.register_secret(_enterworld_token)

	var ws_url := OpenSROConstants.build_ws_url(base_url, advertised_transport_url)
	_set_phase(Phase.ENTERING_WORLD, "Connecting WebSocket %s ..." % ws_url)
	var err := ws.connect_transport(ws_url, admission_token)
	if err != OK:
		_pending_enter_world = false
		_enterworld_token = ""
		_set_phase(Phase.ERROR, "WebSocket failed to start (err=%d)" % err)


func send_move_destination(region_id: int, x: float, y: float, z: float) -> int:
	return ws.send_predicted_move_destination(region_id, x, y, z)


func send_predicted_move_direction(heading_word: int) -> int:
	return ws.send_predicted_move_direction(heading_word)


func send_stop_move() -> Error:
	return ws.send_stop_move()


func disconnect_and_logout() -> void:
	_pending_enter_world = false
	_enterworld_token = ""
	enter_world_confirmed = false
	ws.disconnect_transport(true)
	if not session_token.is_empty():
		await http.logout(session_token)
		session_token = ""
	characters.clear()
	selected_character = null
	roster_updated.emit(characters)
	OpenSRORedactor.clear_secrets()
	logger.info("AUTH", "Logged out and cleared session tokens")
	_set_phase(Phase.READY_TO_LOGIN if not selected_server.is_empty() else Phase.DISCONNECTED, "Disconnected")


func _on_ws_welcome(info: Dictionary) -> void:
	logger.info("ENTER", "WebSocket handshake verified (sessionID=0x%s)" % str(info.get("session_id_hex", "")))
	if _pending_enter_world and selected_character != null and not _enterworld_token.is_empty():
		_set_phase(Phase.ENTERING_WORLD, "Sending OP_ENTER_WORLD (0x0006) for %s ..." % selected_character.name)
		var tok := _enterworld_token
		_enterworld_token = ""
		var err := ws.send_enter_world(division_id, selected_character.name, tok)
		if err != OK:
			_pending_enter_world = false
			_set_phase(Phase.ERROR, "Failed to send OP_ENTER_WORLD (err=%d)" % err)


func _on_ws_enter_world_result(result: Dictionary) -> void:
	_pending_enter_world = false
	if not result.get("ok", false):
		_set_phase(Phase.ERROR, str(result.get("parse_error", "Malformed OP_ENTER_WORLD_RESULT")))
		return
	var entered := bool(result.get("entered", false))
	enter_world_error_code = int(result.get("native_error_code", 0))
	enter_world_blob_bytes = int(result.get("blob_len", 0))
	if not entered:
		enter_world_confirmed = false
		var msg := "Server refused EnterWorld (nativeErrorCode=0x%X, blobBytes=%d)" % [
			enter_world_error_code, enter_world_blob_bytes
		]
		logger.warn("WORLD", msg)
		_set_phase(Phase.ERROR, msg)
		return

	enter_world_confirmed = true
	var blob: PackedByteArray = result.get("blob", PackedByteArray())
	var dto := OpenSROCodec.parse_enter_world_blob(blob)
	local_player_state = _extract_local_player_state(dto)
	server_level_cap = mini(OpenSROConstants.MAX_LEVEL, int(dto.get("levelCap", OpenSROConstants.MAX_LEVEL)))
	logger.info("WORLD", "SERVER CONFIRMED ENTER_WORLD! gid=%d region=%s pos=(%.1f,%.1f,%.1f) serverCap=%d enforcedCap=%d blobBytes=%d" % [
		local_gid,
		OpenSROConstants.region_hex(int(local_player_state.get("regionId", 0))),
		float(local_player_state.get("x", 0.0)),
		float(local_player_state.get("y", 0.0)),
		float(local_player_state.get("z", 0.0)),
		int(dto.get("levelCap", OpenSROConstants.MAX_LEVEL)),
		OpenSROConstants.MAX_LEVEL,
		enter_world_blob_bytes,
	])
	_set_phase(Phase.IN_WORLD, "World entry confirmed for %s" % str(local_player_state.get("name", "?")))
	world_entered.emit(local_player_state)
	world_status_updated.emit(_build_world_stats())


func _inventory_snapshot(dto: Dictionary) -> Array:
	var refs: Dictionary = {}
	var ref_rows: Variant = dto.get("refObjSnapshot", [])
	if not ref_rows is Array: ref_rows = []
	for row: Variant in ref_rows:
		if row is Dictionary: refs[int(row.get("refObjId", 0))] = row
	var result: Array = []
	var item_rows: Variant = dto.get("equipItems", [])
	if not item_rows is Array: item_rows = []
	for row: Variant in item_rows:
		if not row is Dictionary: continue
		var id := int(row.get("refObjId", 0))
		var ref: Dictionary = refs.get(id, {})
		var label := str(ref.get("name", ""))
		if label.is_empty(): label = str(ref.get("codename", str(id)))
		result.append({"slot":int(row.get("slot", -1)), "refObjId":id, "name":label})
	return result

func _extract_local_player_state(dto: Dictionary) -> Dictionary:
	var fallback_rid := selected_character.region_id if (selected_character != null and selected_character.region_id > 0) else OpenSROConstants.PREVIEW_REGION_ID
	var state := {
		"modelCodename": selected_character.model_codename if selected_character != null else "",
		"items": selected_character.visual_items if selected_character != null else [],
		"expPercent": selected_character.experience_percent if selected_character != null else -1.0,
		"inventory": _inventory_snapshot(dto),
		"name": selected_character.name if selected_character != null else "Player",
		"level": OpenSROConstants.clamp_level(selected_character.level if selected_character != null else 1),
		"hp": int(dto.get("hp", selected_character.current_hp if selected_character != null else 100)),
		"maxHp": maxi(1, int(dto.get("maxHp", selected_character.max_hp if selected_character != null else 100))),
		"mp": int(dto.get("mp", selected_character.current_mp if selected_character != null else 100)),
		"maxMp": maxi(1, int(dto.get("maxMp", selected_character.max_mp if selected_character != null else 100))),
		"regionId": fallback_rid,
		"x": 960.0,
		"y": 0.0,
		"z": 960.0,
		"angle": 0,
		"walkSpeed": OpenSROConstants.DEFAULT_WALK_SPEED,
		"runSpeed": OpenSROConstants.DEFAULT_RUN_SPEED,
	}
	var lpe: Variant = dto.get("localPlayerEntry", null)
	if typeof(lpe) == TYPE_DICTIONARY:
		local_gid = int(lpe.get("id", 0))
		state["walkSpeed"] = float(lpe.get("walkSpeed", state["walkSpeed"]))
		state["runSpeed"] = float(lpe.get("runSpeed", state["runSpeed"]))
		var sp: Variant = lpe.get("startProfile", null)
		if typeof(sp) == TYPE_DICTIONARY:
			state["regionId"] = int(sp.get("regionId", state["regionId"]))
			state["x"] = float(sp.get("x", state["x"]))
			state["y"] = float(sp.get("y", state["y"]))
			state["z"] = float(sp.get("z", state["z"]))
			state["angle"] = int(sp.get("angle", state["angle"]))
	var ch: Variant = dto.get("character", null)
	if typeof(ch) == TYPE_DICTIONARY:
		state["name"] = str(ch.get("name", state["name"]))
		state["level"] = OpenSROConstants.clamp_level(int(ch.get("level", state["level"])))
	return state


func _on_ws_sidecar(info: Dictionary) -> void:
	if enter_world_confirmed:
		world_init_frames += 1
		var label := "SIDECAR(kind=%d)" % int(info.get("kind", 0))
		if not world_init_opcodes.has(label) and world_init_opcodes.size() < 24:
			world_init_opcodes.append(label)


func _on_ws_world_frame(opcode: int, _byte_len: int) -> void:
	if enter_world_confirmed:
		world_init_frames += 1
		var label := OpenSROConstants.describe_opcode(opcode)
		if not world_init_opcodes.has(label) and world_init_opcodes.size() < 24:
			world_init_opcodes.append(label)


func _on_ws_bye(reason_code: int, reason_name: String) -> void:
	_pending_enter_world = false
	enter_world_confirmed = false
	_set_phase(Phase.ERROR, "Server sent OP_BYE: %s (%d)" % [reason_name, reason_code])


func _on_ws_closed(code: int, reason: String) -> void:
	if _pending_enter_world:
		_pending_enter_world = false
		_enterworld_token = ""
		_set_phase(Phase.ERROR, "Socket closed before EnterWorld result (code=%d %s)" % [code, reason])
	elif phase == Phase.IN_WORLD:
		enter_world_confirmed = false
		_set_phase(Phase.ROSTER_READY, "World socket closed (code=%d %s)" % [code, reason])
	world_status_updated.emit(_build_world_stats())


func _on_ws_error(message: String) -> void:
	_pending_enter_world = false
	_enterworld_token = ""
	_set_phase(Phase.ERROR, message)


func _build_world_stats() -> Dictionary:
	var ws_stats := ws.get_stats()
	return {
		"entered": enter_world_confirmed,
		"blob_bytes": enter_world_blob_bytes,
		"error_code": enter_world_error_code,
		"world_init_frames": world_init_frames,
		"world_init_opcodes": world_init_opcodes.duplicate(),
		"ws_welcomed": ws_stats["welcomed"],
		"session_id_hex": ws_stats["session_id_hex"],
		"frames_received": ws_stats["frames_received"],
		"bytes_received": ws_stats["bytes_received"],
		"ping_count": ws_stats["ping_count"],
		"unique_opcodes": ws_stats["unique_opcodes"],
	}


func _extract_error(resp: Dictionary, fallback: String) -> String:
	if resp.has("error") and not str(resp["error"]).is_empty():
		return str(resp["error"])
	var data: Variant = resp.get("data", null)
	if typeof(data) == TYPE_DICTIONARY:
		var code := str(data.get("code", ""))
		var msg := str(data.get("message", ""))
		if not code.is_empty() or not msg.is_empty():
			return ("%s %s" % [code, msg]).strip_edges()
	var status := int(resp.get("http_status", 0))
	if status > 0:
		return "%s (HTTP %d)" % [fallback, status]
	return fallback
