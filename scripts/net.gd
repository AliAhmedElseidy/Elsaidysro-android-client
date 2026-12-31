extends Node







signal frame(t: String, d)
signal status(msg: String)
signal closed(code: int, reason: String)

const BASE: = "https://sro.elsaidy.org"
const VERSION: = "opensro-v1.150-0.4.0"
const PROTO: = 35
const SESSION_FILE: = "user://opensro_session.json"

## OpenSRO v1.150 Protocol 35 state (all secrets scrubbed via OpenSRORedactor)
var opensro_division_id: String = "global-official"
var opensro_transport_url: String = "/shards/global-official"
var opensro_adm_token: String = ""
var opensro_ew_token: String = ""
var opensro_char_name: String = ""
var opensro_local_gid: int = 0
var opensro_region_id: int = OpenSROConstants.PREVIEW_REGION_ID
var opensro_move_seq: int = 0
var opensro_hello_sent: bool = false
var opensro_welcomed: bool = false
var opensro_enter_sent: bool = false
var opensro_level_cap: int = OpenSROConstants.MAX_LEVEL
var _opensro_roster_by_id: Dictionary = {}

var channel: = 1
var token: = ""
var session_token: = ""
var account: = {}
var ws: = WebSocketPeer.new()
var connected: = false
var server_time0: = 0.0
var local_time0: = 0.0
var rtt_ms: = 0.0
var _q: = 0
var _ping_t: = 0.0
var _was_open: = false
var bytes_in: = 0
var bridge_mode: = false
var overlay: Object = null
var frames_in: = 0

func chq(path: String) -> String:

	if channel <= 1 or path.contains("ch=%d" % channel):
		return path
	return path + ("&" if path.contains("?") else "?") + "ch=%d" % channel

func _ready() -> void :
	_p19j_load_origin()
	p_dev_warm()

	process_mode = Node.PROCESS_MODE_ALWAYS
	_peer_setup(ws)
	p_late_ensure()
	p_pp_start()
	if Engine.has_singleton("SroOverlay"):
		overlay = Engine.get_singleton("SroOverlay")
		bridge_mode = true
		overlay.frame.connect(_on_overlay_frame)
		overlay.ws_open.connect( func(): _was_open = true)
		overlay.ws_close.connect( func(code: int):
			connected = false
			_was_open = false
			closed.emit(code, "overlay"))

func _on_overlay_frame(text: String) -> void :
	bytes_in += text.length()
	var msg = JSON.parse_string(text)
	if msg is Dictionary:
		_dispatch(msg)


func _raw_http(method: int, full_url: String, body = null, auth_token: = "", timeout_s: = 20.0) -> Dictionary:
	var req: = HTTPRequest.new()
	req.set_tls_options(TLSOptions.client())
	req.timeout = timeout_s
	add_child(req)
	var headers: = PackedStringArray([
		"%s: %s" % [OpenSROConstants.RELEASE_PROTOCOL_HEADER, OpenSROConstants.RELEASE_PROTOCOL_VERSION],
		"Accept: application/json",
	])
	var payload: = ""
	if body != null and method != HTTPClient.METHOD_GET:
		headers.append("Content-Type: application/json")
		payload = JSON.stringify(body)
	if auth_token != "":
		headers.append("Authorization: Bearer " + auth_token)
	var box: = [false, []]
	req.request_completed.connect( func(a, b, c, d) -> void :
		box[0] = true
		box[1] = [a, b, c, d])
	var err: = req.request(full_url, headers, method, payload)
	if err != OK:
		req.queue_free()
		return {"code": 0, "body": {"error": "request failed %d" % err}}
	var tw: = Time.get_ticks_msec()
	while not box[0]:
		await get_tree().process_frame
		if Time.get_ticks_msec() - tw > timeout_s * 1000.0:
			req.cancel_request()
			req.queue_free()
			return {"code": 0, "body": {"error": "timeout"}}
	var res: Array = box[1]
	req.queue_free()
	var txt: String = (res[3] as PackedByteArray).get_string_from_utf8()
	var parsed = JSON.parse_string(txt) if txt != "" else {}
	return {"code": int(res[1]), "body": parsed if parsed != null else {"raw": txt}}


func _opensro_translate_char(row: Dictionary) -> Dictionary:
	var lv: = OpenSROConstants.clamp_level(int(row.get("level", 1)))
	var vl: Dictionary = row.get("visualLoadout", {}) if row.get("visualLoadout") is Dictionary else {}
	var race_idx: = int(row.get("raceIndex", 0))
	var gender: = int(row.get("gender", 0))
	var style: = "chinaman_warrior" if race_idx == 0 else "european_warrior"
	if gender == 1:
		style = "chinawoman_warrior" if race_idx == 0 else "european_woman"
	var max_hp_v: = maxi(1, int(row.get("maxHp", 100)))
	var max_mp_v: = maxi(1, int(row.get("maxMp", 100)))
	var cid: = str(row.get("id", row.get("name", "")))
	return {
		"id": cid,
		"name": str(row.get("name", "")),
		"level": lv,
		"hp": int(row.get("currentHp", max_hp_v)),
		"maxHp": max_hp_v,
		"mp": int(row.get("currentMp", max_mp_v)),
		"maxMp": max_mp_v,
		"race": "chinese" if race_idx == 0 else "europe",
		"raceIndex": race_idx,
		"gender": gender,
		"style": str(vl.get("modelCodename", style)),
		"sp": int(row.get("skillPoints", 0)),
		"statPoints": int(row.get("statPoints", 0)),
		"regionId": int(row.get("regionId", OpenSROConstants.PREVIEW_REGION_ID)),
		"deletePending": bool(row.get("deletePending", false)),
		"visualLoadout": vl,
		"world": row.get("world", {}),
	}


func _http(method: int, path: String, body = null, auth: = true, timeout_s: = 20.0) -> Dictionary:
	if http_hook.is_valid():
		return await http_hook.call(method, path, body, auth)
	var clean_path: = path.get_slice("?", 0)
	var bearer: = token if auth else ""

	if clean_path == "/api/v1/public/health":
		var b_r: = await _raw_http(HTTPClient.METHOD_GET, origin + "/api/title/build", null, "", timeout_s)
		return {"code": b_r.code, "body": {"ok": b_r.code == 200, "build": b_r.body}}

	if clean_path == "/api/v1/channels":
		var s_r: = await _raw_http(HTTPClient.METHOD_GET, origin + "/api/title/servers", null, "", timeout_s)
		if s_r.code == 200 and s_r.body is Array:
			var chs: Array = []
			for i in (s_r.body as Array).size():
				var row: Dictionary = s_r.body[i]
				chs.append({"id": i + 1, "name": str(row.get("name", "OpenSRO")), "online": int(row.get("onlinePlayers", 0)), "cap": int(row.get("capacity", 1000)), "operating": bool(row.get("operating", false))})
			return {"code": 200, "body": {"channels": chs}}
		return s_r

	if clean_path == "/api/v1/auth/login" and method == HTTPClient.METHOD_POST:
		var uid: = str(body.get("userId", "")) if body is Dictionary else ""
		var pw: = str(body.get("password", "")) if body is Dictionary else ""
		OpenSRORedactor.register_secret(pw)
		var srv_r: = await _raw_http(HTTPClient.METHOD_GET, origin + "/api/title/servers", null, "", timeout_s)
		if srv_r.code == 200 and srv_r.body is Array and (srv_r.body as Array).size() > 0:
			var first_s: Dictionary = srv_r.body[0]
			opensro_division_id = str(first_s.get("id", "global-official"))
			opensro_transport_url = str(first_s.get("transportUrl", "/shards/global-official"))
		var lr: = await _raw_http(HTTPClient.METHOD_POST, origin + "/api/title/login", {
			"id": uid, "password": pw, "serverId": opensro_division_id, "divisionId": opensro_division_id
		}, "", timeout_s)
		if lr.code == 200 and lr.body is Dictionary and bool(lr.body.get("ok", false)):
			var st: = str(lr.body.get("sessionToken", ""))
			OpenSRORedactor.register_secret(st)
			opensro_division_id = str(lr.body.get("divisionId", opensro_division_id))
			opensro_transport_url = str(lr.body.get("transportUrl", opensro_transport_url))
			return {"code": 200, "body": {"token": st, "sessionToken": st, "account": {"userId": uid, "divisionId": opensro_division_id, "levelCap": OpenSROConstants.MAX_LEVEL}}}
		var err_txt: = str(lr.body.get("message", lr.body.get("code", "login_refused"))) if lr.body is Dictionary else "login_refused"
		return {"code": 401, "body": {"error": err_txt, "code": str(lr.body.get("code", "")) if lr.body is Dictionary else ""}}

	if clean_path == "/api/v1/auth/session" and method == HTTPClient.METHOD_POST:
		var st_try: = str(body.get("sessionToken", session_token)) if body is Dictionary else session_token
		if st_try == "":
			return {"code": 401, "body": {"error": "no_session"}}
		var check: = await _raw_http(HTTPClient.METHOD_GET, origin + "/api/character/list", null, st_try, timeout_s)
		if check.code == 200 and check.body is Dictionary and int(check.body.get("nativeResult", 0)) == 1:
			return {"code": 200, "body": {"token": st_try, "sessionToken": st_try, "account": {"levelCap": OpenSROConstants.MAX_LEVEL}}}
		return {"code": 401, "body": {"error": "session_expired"}}

	if clean_path == "/api/v1/auth/me":
		if bearer == "":
			return {"code": 401, "body": {"error": "unauthorized"}}
		return {"code": 200, "body": {"isGm": false, "levelCap": OpenSROConstants.MAX_LEVEL, "divisionId": opensro_division_id}}

	if clean_path == "/api/v1/auth/logout":
		return await _raw_http(HTTPClient.METHOD_POST, origin + "/api/title/logout", {}, bearer, timeout_s)

	if clean_path == "/api/v1/characters" and method == HTTPClient.METHOD_GET:
		var cr: = await _raw_http(HTTPClient.METHOD_GET, origin + "/api/character/list", null, bearer, timeout_s)
		if cr.code == 200 and cr.body is Dictionary and int(cr.body.get("nativeResult", 0)) == 1:
			var out_chars: Array = []
			_opensro_roster_by_id.clear()
			for row in cr.body.get("characters", []):
				if row is Dictionary:
					var mapped := _opensro_translate_char(row)
					out_chars.append(mapped)
					_opensro_roster_by_id[str(mapped["id"])] = mapped
			return {"code": 200, "body": {"characters": out_chars, "levelCap": OpenSROConstants.MAX_LEVEL}}
		return cr

	if clean_path.begins_with("/api/v1/characters/") and clean_path.ends_with("/enter") and method == HTTPClient.METHOD_POST:
		var raw_id: = clean_path.trim_prefix("/api/v1/characters/").trim_suffix("/enter")
		var c_entry: Dictionary = _opensro_roster_by_id.get(raw_id, {})
		opensro_char_name = str(c_entry.get("name", raw_id))
		var sel: = await _raw_http(HTTPClient.METHOD_POST, origin + "/api/agent/packet", {
			"nativeOpcode": OpenSROConstants.OPCODE_SELECT_START_REQ,
			"characterName": opensro_char_name,
			"divisionId": opensro_division_id,
		}, bearer, timeout_s)
		if sel.code != 200 or not (sel.body is Dictionary) or int(sel.body.get("nativeResult", 0)) != 1:
			return {"code": 409, "body": {"error": "select_start_refused"}}
		var t_r: = await _raw_http(HTTPClient.METHOD_POST, origin + "/api/auth/transport-token", {}, bearer, timeout_s)
		if t_r.code != 200 or not (t_r.body is Dictionary) or not bool(t_r.body.get("ok", false)):
			return {"code": 503, "body": {"error": "transport_token_failed"}}
		opensro_adm_token = str(t_r.body.get("token", ""))
		OpenSRORedactor.register_secret(opensro_adm_token)
		var ew_r: = await _raw_http(HTTPClient.METHOD_POST, origin + "/api/auth/enterworld-token", {
			"characterName": opensro_char_name, "divisionId": opensro_division_id
		}, bearer, timeout_s)
		if ew_r.code != 200 or not (ew_r.body is Dictionary) or not bool(ew_r.body.get("ok", false)):
			return {"code": 503, "body": {"error": "enterworld_token_failed"}}
		opensro_ew_token = str(ew_r.body.get("token", ""))
		OpenSRORedactor.register_secret(opensro_ew_token)
		return {"code": 200, "body": {
			"wsUrl": OpenSROConstants.build_ws_url(origin, opensro_transport_url),
			"ticket": opensro_adm_token,
			"divisionId": opensro_division_id,
			"characterName": opensro_char_name,
			"levelCap": OpenSROConstants.MAX_LEVEL,
		}}

	if clean_path.begins_with("/api/v1/"):
		return {"code": 501, "body": {"error": "unsupported_on_opensro_p35", "path": clean_path}}

	return await _raw_http(method, origin + path, body, bearer, timeout_s)

func load_saved_session() -> bool:
	if not FileAccess.file_exists(_p19l_sess()):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(_p19l_sess()))
	if d is Dictionary and str(d.get("sessionToken", "")) != "":
		session_token = d.sessionToken

		return true
	return false

func _save_session() -> void :
	var f: = FileAccess.open(_p19l_sess(), FileAccess.WRITE)
	var ch: = channel
	if ch == P20U_EVENT_CHANNEL:
		ch = int(get_meta("event_home_channel")) if has_meta("event_home_channel") else 1
	f.store_string(JSON.stringify({"sessionToken": session_token, "channel": ch}))

func forget_session() -> void :
	session_token = ""
	if FileAccess.file_exists(_p19l_sess()):
		DirAccess.remove_absolute(_p19l_sess())



func login(user_id: String, password: String, remember: = true) -> Dictionary:
	var ch0: = channel
	var r: = await _http(HTTPClient.METHOD_POST, "/api/v1/auth/login", 
		p_dg_body({"userId": user_id, "password": password, "remember": remember, "build": p20h_build(), "deviceKey": p333_device_key(), "device": p_device(), "caps": P_CAPS}), false)
	if int(r.code) == 200:
		p394_token_ch = ch0
	return _take_auth(r, remember)


func api(method: int, path: String, body = null, auth: = true) -> Dictionary:
	return await _http(method, path, body, auth)

func restore_session(forget: = true) -> Dictionary:
	var ch0: = channel
	var r: = await _http(HTTPClient.METHOD_POST, "/api/v1/auth/session", p_dg_body({"sessionToken": session_token, "build": p20h_build(), "deviceKey": p333_device_key(), "device": p_device(), "caps": P_CAPS}), false)
	if (r.code == 401 or r.code == 403) and forget:
		forget_session()
	var out: = _take_auth(r)
	if int(r.code) == 200:
		p394_token_ch = ch0
	return out

func _take_auth(r: Dictionary, persist: = true) -> Dictionary:
	if r.code == 200 and r.body is Dictionary and r.body.has("token"):
		token = r.body.token
		if str(r.body.get("sessionToken", "")) != "":
			session_token = r.body.sessionToken
			if persist:
				_save_session()
			elif FileAccess.file_exists(_p19l_sess()):
				DirAccess.remove_absolute(_p19l_sess())
		account = r.body.get("account", {})
		if r.body.has("oneri"):
			_p18q_hint = int(r.body.oneri)
	return r

func characters() -> Array:
	var r: = await _http(HTTPClient.METHOD_GET, "/api/v1/characters")
	if r.code == 200 and r.body is Dictionary:
		return r.body.get("characters", [])
	status.emit("characters: HTTP %d %s" % [r.code, str(r.body).left(120)])
	return []

var last_enter: = {}

func enter(char_id: String) -> Dictionary:
	last_enter = {}
	p_refused_moves = 0
	p394_went_home = false
	var p_lc: = p_last_channel(char_id)
	if not _p18q_explicit:
		await p18q_choose({})
		if not _p_oneri_seen and p_lc >= 1:
			channel = p_lc
			print("JOBSRO channel pick: no server suggestion - last channel of this character -> %d" % p_lc)
	var skipped: = {}
	var p394_resession: = true
	for attempt in 40:
		var from_ch: = channel
		await p394_session_here()
		var r: = await _http(HTTPClient.METHOD_POST, "/api/v1/characters/%s/enter" % char_id, {"build": p20h_build()})
		if p394_event_refused(r, from_ch):
			p394_go_home(r)
			continue
		if r.code == 200:
			print("JOBSRO channel enter ch %d (%s)" % [channel, _p18q_counts])
			p_set_last_channel(char_id, channel)
			if _p19r_hold(channel):
				_p19r_xfer = {}
			return r.body
		if _p18q_is_full(r) and _p19r_hold(from_ch) and from_ch == P20U_EVENT_CHANNEL:
			await get_tree().create_timer(1.5).timeout
			continue
		if _p18q_is_full(r) and _p19r_hold(from_ch):
			print("JOBSRO p9h74 transfer to ch %d refused full - moving on" % from_ch)
			_p19r_xfer = {}
		if _p18q_is_full(r):
			skipped[from_ch] = true
			var p_rd = r.body.get("redirect") if r.get("body") is Dictionary else null
			var nxt: = int(p_rd) if (p_rd is int or p_rd is float) and int(p_rd) >= 1 and not skipped.has(int(p_rd)) else -1
			if nxt >= 1:
				print("JOBSRO channel %d full - the server redirects to ch %d" % [from_ch, nxt])
				channel = nxt
			else:
				nxt = await p18q_choose(skipped)
			if nxt >= 1 and nxt != from_ch:
				_p18q_say(from_ch, nxt)
				continue
			channel = from_ch
			if r.code == 503 and r.body is Dictionary and r.body.has("queue"):
				var ms: = clampi(int(r.body.queue.get("retryMs", 3000)), 1000, 15000)
				var qw = r.body.queue.get("etaMs", r.body.queue.get("waitMs", 0))
				status.emit("server full, queue %s wait %d" % [_p19r_pos(r.body.queue.get("position")), int(float(qw if qw != null else 0))])
				await get_tree().create_timer(ms / 1000.0).timeout
				continue


		if r.code == 409 and r.body is Dictionary and (str(r.body.get("key", "")) in ["err.trade.channel1_goods", "err.job.channel1"] or str(r.body.get("error", "")) == "job_channel") and attempt < 30:
			var p_tch: int = p_named_channel(r.body)
			if p_tch >= 1 and p_tch != channel:
				print("JOBSRO enter: trade goods / transport held on ch %d - entering ch %d (was %d)" % [p_tch, p_tch, channel])
				channel = p_tch
				continue

		if r.code == 409 and r.body is Dictionary and str(r.body.get("key", "")) == "err.auth.previous_saving" and attempt < 30:
			status.emit("Previous session is being saved...")
			await get_tree().create_timer(clampf(float(r.body.get("retryMs", 2000)), 500.0, 10000.0) / 1000.0).timeout
			continue
		if r.code == 401 and r.body is Dictionary and (str(r.body.get("key", "")) == "err.auth.login_elsewhere" or str(r.body.get("error", "")) == "login_elsewhere"):
			last_enter = r
			return {}
		if r.code == 401 and p394_resession and session_token != "":
			p394_resession = false
			p394_token_ch = -1
			print("JOBSRO p394 enter 401 on ch %d - session again on this channel" % channel)
			continue
		var p21g_tries: = 8 if (bool(get_meta("p21g_switching", false)) or _p19r_hold(from_ch)) else 2
		if (attempt < p21g_tries or _p19r_hold(from_ch)) and (r.code == 409 or (r.body is Dictionary and str(r.body.get("error", "")) == "login_elsewhere")):
			await get_tree().create_timer(1.5).timeout
			continue
		if _p19r_hold(from_ch) and (r.code == 0 or r.code >= 500):
			await get_tree().create_timer(1.5).timeout
			continue
		if p_refused_moves < 3 and (r.code == 0 or r.code == 403 or r.code == 429 or r.code >= 500):
			p_refused_moves += 1
			skipped[from_ch] = true
			var nxt2: = await p18q_choose(skipped)
			if nxt2 >= 1 and nxt2 != from_ch:
				print("JOBSRO p9h74 ch %d refused the enter (HTTP %d %s) - moving to ch %d" % [from_ch, r.code, str(r.body).left(80), nxt2])
				_p18q_say(from_ch, nxt2)
				continue
		status.emit("enter: HTTP %d %s" % [r.code, str(r.body).left(160)])
		last_enter = r
		return {}
	last_enter = {"code": 503, "body": {"error": "server_full"}}
	return {}


var _ticket: = ""
var resume_token: = ""

func open_ws(ws_url: String, ticket: String) -> void :
	_ticket = ticket
	_ws_url = _p19j_ws(ws_url)
	_auth = {"ticket": ticket}
	intentional = false
	_resuming = false
	_open()

func _open() -> void :
	if ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		ws.close()
	ws = WebSocketPeer.new()
	_peer_setup(ws)
	_was_open = false
	_connecting = true
	opensro_hello_sent = false
	opensro_welcomed = false
	opensro_enter_sent = false
	var url: = _ws_url if _ws_url != "" else OpenSROConstants.build_ws_url(origin, opensro_transport_url)
	var e: = ws.connect_to_url(url, TLSOptions.client())
	status.emit("OpenSRO WSS connect %s -> %d" % [url, e])

func _peer_setup(p: WebSocketPeer) -> void :
	p.inbound_buffer_size = 16 * 1024 * 1024
	p.outbound_buffer_size = 1024 * 1024
	p.max_queued_packets = 8192

















signal resume_state(state: String)

var intentional: = false
var resumed_init_pending: = false
var resume_delay_s: = 1.0
var restart_first_s: = 3.0
var restart_poll_s: = 2.0
var restart_up_ms: = 2000.0
var restart_give_up_s: = 180.0
var http_hook: = Callable()
var reenter_hook: = Callable()
var self_name: = ""
var in_world: = false
var _ws_url: = ""
var _auth: = {}
var _resuming: = false
var _connecting: = false
var _restart_busy: = false

func consume_resumed_init() -> bool:
	var r: = resumed_init_pending
	resumed_init_pending = false
	return r


func disconnect_ws(code: = 1000, reason: = "") -> void :
	intentional = true
	if ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		ws.close(code, reason)

func _on_ws_closed(code: int) -> void :
	_p20j("socket closed %d (in world %s, intentional %s)" % [code, str(in_world), str(intentional)])
	if in_world and not intentional and not bridge_mode:
		p_diag_snap(code)
	var was_world: = in_world
	in_world = false
	if bridge_mode:
		return
	if code == P20K_CLOSE_ELSEWHERE or code == P335_CLOSE_DEVICE or _p20k_elsewhere:
		_p20k_elsewhere = false
		p20k_logged_elsewhere("close %d" % code)
		return
	if code == P20R_CLOSE_RESET:
		p20r_to_select("Your character was reset. Choose your character to continue.")
		return
	if intentional or has_meta("mm_logged_out"):
		_rc_busy = false
		if _kicked and was_world:
			_kicked = false
			resume_state.emit("lost")
		return
	if code == 4012:
		server_restart()
		return
	if code == P20H_CLOSE_OUTDATED:
		status.emit("server: this client is outdated (%d) - updating" % code)
		p20h_update_required.call_deferred("ws close %d" % code)
		return
	if code == 4007:
		status.emit("server requires another game version (4007)")
		resume_state.emit("lost")
		return
	if code == 1000:
		return
	if _rc_busy:
		_resuming = false
		return
	if was_world or resume_token != "":
		var tok: = resume_token
		resume_token = ""


		var ur = UiRoot.instance
		if ur != null and ur.has_method("on_link_lost"):
			ur.on_link_lost()
		_auto_reconnect(tok)
		return
	if p212_reenter_on_close(code):
		return
	if _resuming:
		_resuming = false
		resume_state.emit("lost")

func _resume_failed() -> void :
	_resuming = false
	resumed_init_pending = false
	if _rc_busy:
		return
	resume_state.emit("lost")








const RC_STEPS: = [1.0, 2.0, 4.0, 8.0, 16.0, 32.0, 60.0]
const PROBE_IDLE_MS: = 5000
const PROBE_WAIT_MS: = 15000
const RC_GIVE_UP_S: = 600.0
const RC_RESUME_MS: = 14000

func retry_now() -> void :
	_p20j("retry pressed (reconnect busy %s)" % str(_rc_busy))
	if _rc_busy:
		_rc_now = true
	else:
		reenter_same_character()

func _auto_reconnect(tok: String) -> void :
	if _rc_busy:
		return
	_rc_busy = true
	_rc_now = false
	_rc_tok = tok
	_rc_drop_ms = Time.get_ticks_msec()
	rc_attempt = 0
	while _rc_busy:
		var wait_s: float = RC_STEPS[mini(rc_attempt, RC_STEPS.size() - 1)]
		rc_attempt += 1
		rc_next_ms = Time.get_ticks_msec() + int(wait_s * 1000.0)
		resume_state.emit("reconnecting")
		while Time.get_ticks_msec() < rc_next_ms and not _rc_now:
			await get_tree().create_timer(0.25).timeout
			if not _rc_busy:
				return
		_rc_now = false
		rc_next_ms = 0
		if Time.get_ticks_msec() - _rc_drop_ms > RC_GIVE_UP_S * 1000.0:
			break
		while _p18l_bg and _rc_busy:
			_p18l_wait_fg = true
			await get_tree().create_timer(0.25).timeout
		_p18l_wait_fg = false
		if not _rc_busy:
			return
		var r: = await _http(HTTPClient.METHOD_GET, "/api/v1/public/health", null, false, 3.0)
		if not _rc_busy:
			return
		if not (int(r.get("code", 0)) == 200 and r.get("body") is Dictionary and str(r.body.get("status", "")) == "ok"):
			status.emit("reconnect %d: no server yet (%d)" % [rc_attempt, int(r.get("code", 0))])
			continue


		if _rc_tok != "" and Time.get_ticks_msec() - _rc_drop_ms < RC_RESUME_MS:
			var t2: = _rc_tok
			_rc_tok = ""
			resumed_init_pending = true
			_resuming = true
			_p18l_resume_ms = Time.get_ticks_msec()
			_auth = {"resumeToken": t2}
			status.emit("reconnect %d: resume" % rc_attempt)
			_open()
			var t0: = Time.get_ticks_msec()
			while _resuming and Time.get_ticks_msec() - t0 < 8000:
				await get_tree().create_timer(0.25).timeout
			if not _resuming and in_world:
				_rc_busy = false
				status.emit("reconnect %d: resumed in world" % rc_attempt)
				return
			_resuming = false
			resumed_init_pending = false
		_rc_tok = ""
		status.emit("reconnect %d: re-enter" % rc_attempt)
		_rc_busy = false
		reenter_same_character()
		return
	_rc_busy = false
	resume_state.emit("lost")


func server_restart() -> void :
	if _restart_busy:
		return
	_p20j("server restart: waiting for the server")
	_restart_busy = true
	_resuming = false
	resume_token = ""
	resume_state.emit("restarting")
	var t0: = Time.get_ticks_msec()
	var up_since: = 0
	await get_tree().create_timer(restart_first_s).timeout
	while true:
		if Time.get_ticks_msec() - t0 > restart_give_up_s * 1000.0:
			_restart_busy = false
			resume_state.emit("lost")
			return
		var r: = await _http(HTTPClient.METHOD_GET, "/api/v1/public/health", null, false)
		var ok: bool = int(r.get("code", 0)) == 200 and r.get("body") is Dictionary and str(r.body.get("status", "")) == "ok"
		if ok:
			if up_since == 0:
				up_since = Time.get_ticks_msec()
			if Time.get_ticks_msec() - up_since >= restart_up_ms:
				break
		else:
			up_since = 0
		await get_tree().create_timer(restart_poll_s).timeout
	_restart_busy = false
	reenter_same_character()


func reenter_same_character() -> void :
	_p20j("re-enter same character - the main scene is reloaded")
	resume_state.emit("reentering")
	if has_meta("event_home_channel"):
		channel = int(get_meta("event_home_channel"))
		remove_meta("event_home_channel")
	var nm: = self_name
	if nm == "" and has_meta("login_char") and get_meta("login_char") is Dictionary:
		nm = str(get_meta("login_char").get("name", ""))
	var lf_path: = "res://scripts/ui/login/login_flow.gd"
	if ResourceLoader.exists(lf_path):
		load(lf_path).mark_switching(channel, nm)
	if reenter_hook.is_valid():
		reenter_hook.call(channel, nm)
		return
	p212_reload_scene()

func send(t: String, d = {}) -> void :
	if bridge_mode:
		if overlay:
			overlay.send_frame(JSON.stringify({"t": t, "d": d}))
		return
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN or not opensro_welcomed:
		return
	if t == "move.click" and d is Dictionary:
		opensro_move_seq += 1
		var body_7738: = OpenSROCodec.encode_move_destination_body(
			opensro_region_id, float(d.get("x", 960.0)), float(d.get("y", 0.0)), float(d.get("z", 960.0)))
		ws.send(OpenSROCodec.encode_predicted_move(opensro_move_seq, body_7738), WebSocketPeer.WRITE_MODE_BINARY)
		return
	if t == "move.stop":
		ws.send(OpenSROCodec.encode_frame(OpenSROConstants.OP_STOP_REQ), WebSocketPeer.WRITE_MODE_BINARY)
		return
	if t == "world.ready":
		return
	print("OPENSRO net: unsupported outgoing action '%s' (no verified Protocol 35 mapping yet)" % t)

var _sent: = {}
func request_of(q) -> String:
	if q == null:
		return "?"
	var r = _sent.get(int(q) % 64)
	return "%s %s" % [r[1], JSON.stringify(r[2])] if r is Array and int(r[0]) == int(q) else "?"



func server_now() -> float:
	return server_time0 + (Time.get_ticks_msec() - local_time0)

func _process(dt: float) -> void :
	p212_switch_tick()
	p_fl_tick()
	if bridge_mode:
		return
	ws.poll()
	var st: = ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		_was_open = true
		if not opensro_hello_sent:
			opensro_hello_sent = true
			var h_frame: = OpenSROCodec.encode_hello(opensro_adm_token)
			opensro_adm_token = ""
			ws.send(h_frame, WebSocketPeer.WRITE_MODE_BINARY)
			print("OPENSRO ws TX OP_HELLO (0x0001)")
		while ws.get_available_packet_count() > 0:
			var pkt: = ws.get_packet()
			bytes_in += pkt.size()
			if not ws.was_string_packet():
				_opensro_handle_frame(pkt)
		if connected:
			_ping_t += dt
			if _ping_t >= 5.0:
				_ping_t = 0.0
				var pb: = PackedByteArray()
				pb.resize(4)
				pb.encode_u32(0, Time.get_ticks_msec())
				ws.send(OpenSROCodec.encode_frame(OpenSROConstants.OP_PING, pb), WebSocketPeer.WRITE_MODE_BINARY)
	elif st == WebSocketPeer.STATE_CLOSED and _was_open:
		p_rx_drain(true)
		_was_open = false
		_connecting = false
		connected = false
		_probe_ms = 0
		var code: = ws.get_close_code()
		status.emit("reconnect trigger: socket closed code %d reason '%s'" % [code, ws.get_close_reason()])
		closed.emit(code, ws.get_close_reason())
		_on_ws_closed(code)
	elif st == WebSocketPeer.STATE_CLOSED and _connecting:
		_connecting = false
		if _resuming:
			_resume_failed()

func _dispatch(msg: Dictionary) -> void :
	if p_netlag_ms > 0 and not _p_netlag_now:
		p_netlag_hold(msg)
		return
	var t: String = str(msg.get("t", ""))
	if t == "batch":
		for f in msg.get("d", []):
			if f is Dictionary:
				_dispatch(f)
		return
	frames_in += 1
	if t == "entity.move":
		p_rx_last_move = msg
	if _rx_trace > 0:
		_rx_trace -= 1
		print("JOBSRO rx %s" % t)
	var d = msg.get("d", {})
	if t == P20H_ERR_FRAME and d is Dictionary and p20h_outdated(0, d):
		p20h_update_required.call_deferred("ws err")
	match t:
		"hello":
			if d is Dictionary and d.has("serverTime"):
				server_time0 = float(d.serverTime)
				local_time0 = Time.get_ticks_msec()
			if not bridge_mode:
				var a: = _auth.duplicate() if not _auth.is_empty() else {"ticket": _ticket}
				a["version"] = VERSION
				a["proto"] = PROTO
				a["client"] = "godot"
				a["build"] = p20h_build()
				a["caps"] = P_CAPS
				send("auth", a)
		"auth.ok":
			p212_sock += 1
			connected = true
			_rx_ms = Time.get_ticks_msec()
			_rx_trace = 60
			resume_token = str(d.get("resumeToken", ""))
		"kick":



			if str(d.get("reason", "")) == P20K_KICK_ELSEWHERE:
				_p20k_elsewhere = true
			if str(d.get("reason", "")) == P335_KICK_DEVICE:
				_p20k_elsewhere = true
				p335_limit = true
			if str(d.get("reason", "")) not in ["shutdown", "restart"]:
				intentional = true
				_kicked = str(d.get("reason", "")) != "event_end"
		"pong":
			if not bridge_mode:
				rtt_ms = float(p_rx_now if p_rx_now > 0 else Time.get_ticks_msec()) - float(d.get("t", 0))
				if p_ping_log and is_dev():
					print("JOBSRO ping game %d ms | PURE %.1f ms (median %.1f, %d B/sample) | frame %.0f ms | pong waited up to %d ms since the previous poll | flush %s" % [
						int(rtt_ms), float(get("p_rtt_pure")), float(call("p_pp_ms")), int(get("p_pp_last_bytes")), get_process_delta_time() * 1000.0, 
						maxi(0, (p_rx_now if p_rx_now > 0 else Time.get_ticks_msec()) - p_poll_prev), "on" if p_late_on else "off"])
			if d.has("serverTime"):
				server_time0 = float(d.serverTime) + rtt_ms * 0.5
				local_time0 = Time.get_ticks_msec()
		"zone.init":
			if d.has("serverTime"):
				server_time0 = float(d.serverTime)
				local_time0 = Time.get_ticks_msec()
			in_world = true
			if d.get("self") is Dictionary and d.self.get("name") != null:
				self_name = str(d.self.name)
			if _resuming:
				_resuming = false
				resume_state.emit("resumed")
			if not p_diag.is_empty():
				p_diag_send.call_deferred()
	_p18k_ingest(t, d)
	if t == "combat.event" and d is Dictionary:
		p30_dsthp(d)
	p39_frame(t, d)
	p_slot_gone(t, d)
	p46_frame(t, d)
	if d is Dictionary and (t == "zone.init" or t == "auth.ok"):
		p73_in(t, d)
	frame.emit(t, d)






var _kicked: = false
var _rx_ms: = 0
var _rx_trace: = 0
var _rc_busy: = false
var _rc_now: = false
var _rc_tok: = ""
var _rc_drop_ms: = 0
var rc_attempt: = 0
var rc_next_ms: = 0
var _probe_ms: = 0
var soft_move: = true
var pos_provider: = Callable()
const EVENT_CHANNEL_MIN: = 10



var _p18k_guild: = {}

func p18k_has(id: int) -> bool:
	return _p18k_guild.has(id)

func p18k_get(id: int):
	return _p18k_guild.get(id, null)

func _p18k_note(id: int, g) -> void :
	if id < 0:
		return
	if g == null:
		_p18k_guild[id] = null
	elif g is Dictionary:
		var n: = str(g.get("name", "")).strip_edges()
		_p18k_guild[id] = null if n == "" else n
	else:
		var s: = str(g).strip_edges()
		_p18k_guild[id] = null if s == "" else s
	_p18k_push(id)

func _p18k_push(id: int) -> void :
	var tree: = get_tree()
	if tree == null:
		return
	var main = tree.current_scene
	if main == null or not (main.get("ents") is Dictionary) or not main.ents.has(id):
		return
	var e = main.ents[id]
	if e.has_method("_p18k_set_guild"):
		e._p18k_set_guild(_p18k_guild[id])

func _p18k_ingest(t: String, d) -> void :
	if not (d is Dictionary):
		return
	if t == "entity.guild":
		_p18k_note(int(d.get("id", -1)), d.get("guild") if d.has("guild") else null)
	elif t == "zone.init":
		for e in d.get("entities", []):
			if e is Dictionary and e.has("guild"):
				_p18k_note(int(e.get("id", -1)), e.get("guild"))
	elif t == "state.delta":
		for a in d.get("add", []):
			if a is Dictionary and a.has("guild"):
				_p18k_note(int(a.get("id", -1)), a.get("guild"))


var _p18l_bg: = false
var _p18l_wait_fg: = false
var _p18l_resume_ms: = 0

func _notification(what: int) -> void :
	if what == NOTIFICATION_APPLICATION_PAUSED or (what == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("mobile")):
		_p18l_bg = true
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_p18l_bg = false



var _p18q_explicit: = false
var _p18q_hint: = 0
var _p18q_counts: = ""

func p18q_explicit(ch: int) -> void :
	channel = ch
	_p18q_explicit = true

func p18q_choose(skip: Dictionary) -> int:
	var r: = await _http(HTTPClient.METHOD_GET, "/api/v1/channels", null, token != "")
	if int(r.get("code", 0)) != 200 or not (r.get("body") is Dictionary):
		print("JOBSRO channel pick: channels HTTP %d, staying on %d" % [int(r.get("code", 0)), channel])
		return channel
	var info: Dictionary = r.body
	var p22e_pc: int = p22e_party_channel(info, skip)
	if p22e_pc >= 1:
		return p22e_pc
	var list: Array = info.get("kanallar", []) if info.get("kanallar") is Array else []
	var oneri: = int(info.get("oneri", _p18q_hint))
	_p_oneri_seen = info.has("oneri") or _p18q_hint > 0
	var oneri_ok: = false
	var best_id: = -1
	var best_pop: = 1 << 30
	var p_open: Array = []
	var parts: = PackedStringArray()
	for k in list:
		if not (k is Dictionary):
			continue
		var id: = int(k.get("id", 0))
		var pop: = int(k.get("population", 0))
		parts.append("%d:%d%s" % [id, pop, " full" if bool(k.get("full", false)) else ""])
		if skip.has(id) or not _p18q_ok(k):
			if id == oneri:
				oneri_ok = false
			continue
		if id == oneri:
			oneri_ok = true
		p_open.append([id, pop])
		if pop < best_pop:
			best_pop = pop
			best_id = id
	if not oneri_ok and p_open.size() > 1:
		var lim: = maxi(best_pop + 2, int(ceil(best_pop * 1.1)))
		var pool: Array = p_open.filter( func(e): return int(e[1]) <= lim)
		best_id = int(pool[randi() % pool.size()][0])
	var chosen: = oneri if oneri_ok else best_id
	_p18q_counts = " ".join(parts)
	if chosen < 1:
		if not _p21e_lenient:
			_p21e_lenient = true
			var again: int = await p18q_choose(skip)
			_p21e_lenient = false
			return again
		print("JOBSRO channel pick: oneri %d counts %s -> none, staying on %d" % [oneri, _p18q_counts, channel])
		return -1
	channel = chosen
	print("JOBSRO channel pick: oneri %d counts %s -> %d" % [oneri, _p18q_counts, chosen])
	return chosen

func _p18q_ok(k: Dictionary) -> bool:
	var id: = int(k.get("id", 0))
	if id < 1 or id == P20U_EVENT_CHANNEL or str(k.get("kind", "")) == "event":
		return false
	if bool(k.get("full", false)):
		return false
	if k.has("ok") and not bool(k.ok) and not _p21e_lenient:
		return false
	if k.has("canli") and not bool(k.canli) and not _p21e_lenient:
		return false
	return true

func _p18q_is_full(r: Dictionary) -> bool:
	if not (r.get("body") is Dictionary):
		return false
	var b: Dictionary = r.body
	var err: = str(b.get("error", b.get("code", "")))
	if err == "ERR_CHANNEL_FULL" or err == "server_full":
		return true
	if b.get("full") == true:
		return true
	return int(r.get("code", 0)) == 503 and b.has("queue")

func _p18q_say(n: int, m: int) -> void :
	var msg: = "Channel %d is full - you were moved to channel %d" % [n, m]
	print("JOBSRO " + msg)
	status.emit(msg)
	var ui: = get_tree().root.find_child("UiRoot", true, false) if get_tree() != null else null
	if ui != null and ui.has_method("toast"):
		ui.toast(msg)





const P19J_FILE: = "user://server.cfg"
var origin: = BASE

func _p19j_load_origin() -> void :
	var o: = str(ProjectSettings.get_setting("opensro/server/origin", BASE))
	o = o.strip_edges().trim_suffix("/")
	if not (o.begins_with("https://") or o.begins_with("http://")):
		o = BASE
	if not p163_origin_ours(o):
		print("OPENSRO server origin override IGNORED (not an OpenSRO host): ", o.left(80))
		o = BASE
	origin = o
	print("OPENSRO server origin ", origin, " (v1.150, maxLv=", OpenSROConstants.MAX_LEVEL, ", protocol=", PROTO, ")")

func is_dev() -> bool:
	return origin != BASE and not p399_is_live_host(origin)


func _p19j_ws(u: String) -> String:
	if not is_dev():
		return u
	var q: = ""
	var qi: = u.find("?")
	if qi >= 0:
		q = u.substr(qi)
	var host: = origin.replace("https://", "wss://").replace("http://", "ws://")
	return host + "/ws" + q


func _p19l_sess() -> String:
	if not is_dev():
		return SESSION_FILE
	var h: = origin.replace("https://", "").replace("http://", "").replace(":", "_").replace("/", "_")
	return "user://session_%s.json" % h





var _p19r_xfer: = {}

func p19r_transfer(ch: int) -> void :
	_p19r_xfer = {"ch": ch, "until": Time.get_ticks_msec() + 90000}
	print("JOBSRO transfer hold ch %d (90 s)" % ch)

func _p19r_hold(ch: int) -> bool:
	return not _p19r_xfer.is_empty() and int(_p19r_xfer.ch) == ch and Time.get_ticks_msec() < int(_p19r_xfer.until)

static func _p19r_pos(v) -> String:
	if v == null or not str(v).is_valid_float():
		return "?"
	return "%d" % int(float(v))





const P20H_HTTP_OUTDATED: = 426
const P20H_CLOSE_OUTDATED: = 4026
const P20H_ERR_CODE: = "ERR_VERSION"
const P20H_ERR_KEY: = "err.update_required"
const P20H_ERR_FRAME: = "err"


func p20h_build() -> String:
	var v: = str(Engine.get_meta(&"jobsro_version", ""))
	if v.contains(" s"):
		v = v.substr(0, v.rfind(" s"))
	if v == "" or v == "?":
		var p: = "user://packs/current.json"
		if FileAccess.file_exists(p):
			var m = JSON.parse_string(FileAccess.get_file_as_string(p))
			if m is Dictionary:
				v = str(m.get("version", ""))
	return v if v != "" else "unknown"

static func p20h_outdated(http_code: int, body) -> bool:
	if http_code == P20H_HTTP_OUTDATED:
		return true
	if body is Dictionary:
		var e = body.get("error") if body.get("error") is Dictionary else body
		if e is Dictionary and (str(e.get("code", "")) == P20H_ERR_CODE or str(e.get("key", "")) == P20H_ERR_KEY):
			return true
	return false

func p20h_update_required(src: String) -> void :
	print("JOBSRO update required by the server (%s), build %s" % [src, p20h_build()])
	Engine.set_meta(&"jobsro_update_check", {"ok": false, "required": true, "at": Time.get_unix_time_from_system()})
	load("res://scripts/update_guard.gd").open(get_tree(), "update_required")


func _p20j(text: String) -> void :
	var b = get_node_or_null("/root/Bench")
	if b != null and b.has_method("p20j_event"):
		b.p20j_event(text)




const P20K_KICK_ELSEWHERE: = "login_elsewhere"
const P20K_CLOSE_ELSEWHERE: = 4009
var _p20k_elsewhere: = false

func p20k_logged_elsewhere(src: String) -> void :
	_p20j("logged in from another device (%s) - login screen, no re-enter" % src)
	intentional = true
	_rc_busy = false
	_resuming = false
	resume_token = ""
	_kicked = false
	forget_session()
	token = ""
	set_meta("mm_logged_out", true)
	Engine.set_meta(&"p20k_notice", P335_TEXT if p335_limit else "Logged in from another device.")
	if ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		ws.close(1000, "login elsewhere")
	p_swap_to.call_deferred("res://scenes/boot.tscn")




const P20R_CLOSE_RESET: = 4027
var _p20r_leaving: = false

func p20r_to_select(msg: String) -> void :
	if _p20r_leaving:
		return
	_p20r_leaving = true
	_p20j("reset scroll: back to character select")
	intentional = true
	_rc_busy = false
	_resuming = false
	resume_token = ""
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		send("world.logout", {})
	set_meta("mm_logged_out", true)
	Engine.set_meta(&"p20r_select_info", msg)
	if ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		ws.close(1000, "reset relog")
	p_swap_to.call_deferred("res://scenes/boot.tscn")
	( func(): _p20r_leaving = false).call_deferred()


const P20U_EVENT_CHANNEL: = 10




var _p21e_lenient: = false






func p22e_party_channel(info: Dictionary, skip: Dictionary) -> int:
	var pc = info.get("partyChannel")
	if not (pc is Dictionary) or pc.get("channel") == null:
		return -1
	var ch: = int(pc.channel)
	if ch < 1 or skip.has(ch):
		print("JOBSRO channel pick: partyChannel %d skipped (%s)" % [ch, "refused this login" if skip.has(ch) else "invalid"])
		return -1
	for pk in (info.get("kanallar", []) if info.get("kanallar") is Array else []):
		if pk is Dictionary and int(pk.get("id", 0)) == ch:
			var pcap: = float(pk.get("hardCap", 0))
			if not _p18q_ok(pk) or (pcap > 0.0 and float(pk.get("population", 0)) >= pcap * 0.9):
				print("JOBSRO channel pick: partyChannel %d skipped (crowded / closed: %s/%s) - fair pick" % [ch, str(pk.get("population")), str(pk.get("hardCap"))])
				return -1
	channel = ch
	print("JOBSRO channel pick: partyChannel %d (party %s, until %s, oneri %s)" % [ch, str(pc.get("partyId")), str(pc.get("until")), str(info.get("oneri"))])
	return ch








var _p26_until: = 0.0
var _p26_group: = ""
var _p26_held = null
var _p26_armed: = false

func p26_multi(group: String, until_ms: float) -> void :
	_p26_group = group
	_p26_until = until_ms
	_p26_arm()

func p26_hold(d: Dictionary) -> bool:
	if float(Time.get_ticks_msec()) >= _p26_until or str(d.get("groupId", "")) == _p26_group:
		return false
	if _p26_held != null:
		print("JOBSRO p26b replace held %s by %s" % [str(_p26_held.get("groupId", "")), str(d.get("groupId", ""))])
	_p26_held = d.duplicate()
	print("JOBSRO p26b hold %s during %s (%d ms left)" % [str(d.get("groupId", "")), _p26_group, int(_p26_until - float(Time.get_ticks_msec()))])
	_p26_arm()
	return true

func p26_release(why: = "") -> void :
	_p26_until = 0.0
	if _p26_held == null:
		return
	var d: Dictionary = _p26_held
	_p26_held = null
	print("JOBSRO p26b send held %s (%s)" % [str(d.get("groupId", "")), why])
	send("skill.cast", d)

func p26_clear() -> void :
	_p26_until = 0.0
	_p26_held = null

func _p26_arm() -> void :
	if _p26_armed or _p26_held == null:
		return
	var left: = _p26_until - float(Time.get_ticks_msec())
	if left <= 0.0:
		p26_release("last piece")
		return
	_p26_armed = true
	get_tree().create_timer(left / 1000.0).timeout.connect( func():
		_p26_armed = false
		if float(Time.get_ticks_msec()) >= _p26_until:
			p26_release("last piece")
		else:
			_p26_arm())












var p28_state_fn: Callable
var p28_refuse_fn: Callable
var _p28_wait = null
var _p28_swap: Array = []
var _p28_armed: = false
var _p28_sending: = false

func _p28_st() -> Dictionary:
	if p28_state_fn.is_valid():
		var s = p28_state_fn.call()
		if s is Dictionary:
			return s
	return {}

func _p28_until(s: Dictionary) -> float:
	return maxf(float(s.get("cast", 0.0)), float(s.get("swing", 0.0)))

func p28_waiting() -> bool:
	return _p28_wait != null

func p28_queue(d: Dictionary) -> bool:
	if _p28_sending:
		return false
	var s: = _p28_st()
	if s.is_empty():
		return false
	var now: = float(Time.get_ticks_msec())
	var casting: = now < float(s.get("cast", 0.0))
	if not casting and now >= float(s.get("swing", 0.0)):
		return false
	var g: = str(d.get("groupId", ""))
	if casting and g == str(s.get("group", "")):
		print("JOBSRO p28 ignore %s (it is the running skill)" % g)
		return true
	if p28b_imbue_now(d):
		return false
	if p28_refuse_fn.is_valid() and bool(p28_refuse_fn.call(g)):
		print("JOBSRO p28 drop %s (would be refused)" % g)
		return true
	if _p28_wait != null:
		print("JOBSRO p28 replace %s by %s" % [str(_p28_wait.get("groupId", "")), g])
	_p28_wait = d.duplicate()
	_p47_nb = p47_ready_at(d)
	print("JOBSRO p28 wait %s (%s, %d ms left)" % [g, "skill" if casting else "swing", int(_p28_until(s) - now)])
	_p28_arm()
	return true


func p28_kick(why: = "") -> void :
	if p28_waiting():
		print("JOBSRO p28 kick (%s)" % why)
		_p28_release()

func p28_clear() -> void :
	_p28_wait = null

func _p28_arm() -> void :
	if _p28_armed or not p28_waiting():
		return
	var left: = p47_until() - float(Time.get_ticks_msec())
	if left <= 0.0:
		_p28_release()
		return
	_p28_armed = true
	get_tree().create_timer(left / 1000.0).timeout.connect( func():
		_p28_armed = false
		if float(Time.get_ticks_msec()) >= p47_until():
			_p28_release()
		else:
			_p28_arm())

func _p28_release() -> void :
	_p28_sending = true
	if _p28_wait != null and p39_target_gone(_p28_wait):
		print("JOBSRO p39 drop %s (its target is dead / gone)" % str(_p28_wait.get("groupId", "")))
		_p28_wait = null
	if _p28_wait != null:
		var d: Dictionary = _p28_wait
		_p28_wait = null
		print("JOBSRO p28 send %s" % str(d.get("groupId", "")))
		send("skill.cast", d)
	_p28_sending = false




var p28_imbue_fn: Callable
var _p28b_sent: = {}
var _p28b_hooked: = false

func p28b_imbue_now(d: Dictionary) -> bool:
	if not (p28_imbue_fn.is_valid() and bool(p28_imbue_fn.call(str(d.get("groupId", ""))))):
		return false
	if not _p28b_hooked:
		frame.connect(_p28b_frame)
		_p28b_hooked = true
	_p28b_sent[_q + 1] = d.duplicate()
	if _p28b_sent.size() > 16:
		var ks: = _p28b_sent.keys()
		ks.sort()
		_p28b_sent.erase(ks[0])
	print("JOBSRO p28b imbue %s at once (during a skill / swing)" % str(d.get("groupId", "")))
	return true

func _p28b_frame(t: String, d) -> void :
	if t != "err" or not (d is Dictionary) or d.get("q") == null:
		return
	var q: = int(d.q)
	if not _p28b_sent.has(q):
		return
	var p: Dictionary = _p28b_sent[q]
	_p28b_sent.erase(q)
	if str(d.get("code", "")) != "ERR_BUSY":
		return
	var s: = _p28_st()
	if s.is_empty() or float(Time.get_ticks_msec()) >= _p28_until(s):
		print("JOBSRO p28b imbue %s busy - sent again" % str(p.get("groupId", "")))
		_p28_sending = true
		send("skill.cast", p)
		_p28_sending = false
		return
	if _p28_wait != null:
		print("JOBSRO p28 replace %s by %s" % [str(_p28_wait.get("groupId", "")), str(p.get("groupId", ""))])
	_p28_wait = p
	print("JOBSRO p28b imbue %s busy - waits like a buff" % str(p.get("groupId", "")))
	_p28_arm()






func p30_dsthp(d: Dictionary) -> void :
	var v = d.get("dstHp")
	if v != null and (v is float or v is int) and float(v) < 0.0:
		d.erase("dstHp")
		if _p30_logged < 5:
			_p30_logged += 1
			print("JOBSRO p30 dstHp %s ignored (src %s dst %s kind %s)" % [str(v), str(d.get("src")), str(d.get("dst")), str(d.get("kind"))])

var _p30_logged: = 0







var p39_gone_fn: Callable

func p39_target_gone(d: Dictionary) -> bool:
	if d.get("targetId") == null:
		return false
	return p39_gone_fn.is_valid() and bool(p39_gone_fn.call(int(d.targetId)))

func p39_frame(t: String, d) -> void :
	if _p28_wait == null or _p28_wait.get("targetId") == null or not (d is Dictionary):
		return
	var tid: = int(_p28_wait.targetId)
	var gone: = false
	match t:
		"combat.event":
			var hp = d.get("dstHp")
			gone = int(d.get("dst", -1)) == tid and ((hp != null and (hp is float or hp is int) and float(hp) <= 0.0) or bool(d.get("lethal", false)))
		"combat.death":
			gone = int(d.get("id", -1)) == tid
		"state.delta":
			for id in d.get("rem", []):
				if int(id) == tid:
					gone = true
	if gone:
		print("JOBSRO p39 drop %s (target %d %s)" % [str(_p28_wait.get("groupId", "")), tid, "left" if t == "state.delta" else "died"])
		_p28_wait = null


var p42_cast_fn: Callable














const P46_GAP_MS: = 80.0
const P46_SKILL_WAIT_MS: = 600.0
const P46_ATTACK_WAIT_MS: = 300.0
const P46_ATTACK_REPEAT_MS: = 1500.0
const P46_NEXT_KEYS: Array = []
var p46_sent_now: = false
var p46_self_id: = -1
var p46_next_allowed: = 0.0
var _p46_pending: = {}
var _p46_last_send: = -1000000000.0
var _p46_slot: Array = []
var _p46_armed: = false
var _p46_sending: = false
var _p46_atk: = {}
var p46_stats: = {"sent": 0, "held": 0, "replaced": 0, "dropped": 0, "rate": 0, "timeouts": 0}

func p46_gate(t: String, d: Dictionary) -> bool:
	if _p46_sending:
		return false
	var now: = float(Time.get_ticks_msec())
	if t == "combat.attack" and not _p46_atk.is_empty() and int(d.get("id", -1)) == int(_p46_atk.id)\
	and now - float(_p46_atk.at) < P46_ATTACK_REPEAT_MS and (_p46_slot.is_empty() or str(_p46_slot[0]) != "skill.cast"):
		p46_stats.dropped += 1
		return true
	var w: = p47_gap_left(now) if p47_never_held(t, d) else p46_wait_left(now)
	if t == "combat.attack":
		w = maxf(w, _p28_until(_p28_st()) - now)
	if w <= 0.0:
		return false
	if not _p46_slot.is_empty():
		p46_stats.replaced += 1
	_p46_slot = [t, d.duplicate()]
	p46_stats.held += 1
	_p46_arm(w)
	return true

func p46_wait_left(now: float) -> float:
	var w: = maxf(0.0, _p46_last_send + P46_GAP_MS - now)
	if p49d_held:
		if now - _p49e_held_at > P49E_HELD_MAX_MS:
			p49d_held = false
		else:
			w = maxf(w, 50.0)
	w = maxf(w, p46_next_allowed - now)
	if not _p46_pending.is_empty():
		if now < float(_p46_pending.until):
			w = maxf(w, float(_p46_pending.until) - now)
		else:
			_p46_pending = {}
			p46_stats.timeouts += 1
	return w

func p46_after_send(t: String, d: Dictionary, q: int) -> void :
	var now: = float(Time.get_ticks_msec())
	p46_sent_now = true
	p46_stats.sent += 1
	_p46_last_send = now
	if p47_never_held(t, d):
		return
	_p46_pending = {"q": q, "t": t, "until": now + (P46_SKILL_WAIT_MS if t == "skill.cast" else P46_ATTACK_WAIT_MS)}
	if t == "combat.attack":
		_p46_atk = {"id": int(d.get("id", -1)), "at": now}

func _p46_arm(w: float) -> void :
	if _p46_armed:
		return
	_p46_armed = true
	get_tree().create_timer(maxf(1.0, w) / 1000.0).timeout.connect( func():
		_p46_armed = false
		_p46_release())

func _p46_release() -> void :
	if _p46_slot.is_empty():
		return
	var left: = p46_wait_left(float(Time.get_ticks_msec()))
	if left > 0.0:
		_p46_arm(left)
		return
	if p_slot_dead():
		print("JOBSRO p39 slot drop %s at release (target gone)" % str(_p46_slot[0]))
		_p46_slot = []
		return
	var s: Array = _p46_slot
	_p46_slot = []
	_p46_sending = true
	send(str(s[0]), s[1])
	_p46_sending = false

func p46_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	var done: = false
	match t:
		"err":
			if d.get("q") != null:
				var req: = request_of(d.q)
				if str(d.get("code", "")) == "ERR_RATE" and (req.begins_with("skill.cast") or req.begins_with("combat.attack")):
					p46_stats.rate += 1
					print("JOBSRO p46 ERR_RATE on %s" % req.left(80))
				if not _p46_pending.is_empty() and int(d.q) == int(_p46_pending.q):
					if str(_p46_pending.t) == "combat.attack":
						_p46_atk = {}
					done = true
				p81_err_held(d)
		"cast.ok", "cast.queued":
			done = str(_p46_pending.get("t", "")) == "skill.cast"
			p46_read_next(d)
			p49d_answer(t, d)
		"cast.start", "skill.fire":
			done = str(_p46_pending.get("t", "")) == "skill.cast" and d.get("id") != null and int(d.id) == p46_self_id
			if done:
				p46_read_next(d)
		"auto.windup":
			done = str(_p46_pending.get("t", "")) == "combat.attack" and d.get("id") != null and int(d.id) == p46_self_id
	if done:
		_p46_pending = {}
		if not _p46_slot.is_empty():
			_p46_release()

func p46_read_next(d: Dictionary) -> void :
	for k in P46_NEXT_KEYS:
		if d.get(k) != null:
			p46_next_allowed = maxf(p46_next_allowed, float(Time.get_ticks_msec()) + (float(d[k]) - server_now()))
			return

func p46_line() -> String:
	return "JOBSRO p46 %s slot %s pending %s" % [JSON.stringify(p46_stats), str(_p46_slot.size()), str( not _p46_pending.is_empty())]











const P47_NEVER_HELD: = ["buff", "heal", "cure", "revive", "dance", "imbue"]
const P47_CD_HOLD_MS: = 1500.0
var p47_kind_fn: Callable
var p47_cd_fn: Callable
var _p47_nb: = 0.0

func p47_kind(g: String) -> String:
	return str(p47_kind_fn.call(g)) if p47_kind_fn.is_valid() else ""

func p47_never_held(t: String, d: Dictionary) -> bool:
	return t == "skill.cast" and p47_kind(str(d.get("groupId", ""))) in P47_NEVER_HELD

func p47_gap_left(now: float) -> float:
	return maxf(0.0, _p46_last_send + P46_GAP_MS - now)

func p47_bypass_p28(d: Dictionary) -> bool:
	var g: = str(d.get("groupId", ""))
	if p47_kind(g) in P47_NEVER_HELD:
		return true
	if g.contains("_chain_"):
		var s: = _p28_st()
		return not s.is_empty() and float(Time.get_ticks_msec()) >= float(s.get("bar", 0.0))
	return false

func p47_cd_left(g: String) -> float:
	return float(p47_cd_fn.call(g)) if p47_cd_fn.is_valid() else 0.0

func p47_ready_at(d: Dictionary) -> float:
	var left: = p47_cd_left(str(d.get("groupId", "")))
	return float(Time.get_ticks_msec()) + left if left > 0.0 else 0.0

func p47_cd_hold(d: Dictionary) -> bool:
	if _p28_sending:
		return false
	var g: = str(d.get("groupId", ""))
	if p47_kind(g) in P47_NEVER_HELD:
		return false
	var left: = p47_cd_left(g)
	if left <= 0.0 or left > P47_CD_HOLD_MS:
		return false
	if _p28_wait != null:
		print("JOBSRO p28 replace %s by %s" % [str(_p28_wait.get("groupId", "")), g])
	_p28_wait = d.duplicate()
	_p47_nb = float(Time.get_ticks_msec()) + left
	print("JOBSRO p47 wait %s for its readyAt (%d ms)" % [g, int(left)])
	_p28_arm()
	return true

func p47_until() -> float:
	var u: = _p28_until(_p28_st())
	if _p28_wait != null:
		u = maxf(u, _p47_nb)
	return u


var p49c_no_target_fn: Callable





var p49d_held: = false

func p49d_answer(t: String, d: Dictionary) -> void :
	if t == "cast.queued":
		var qs: = str(d.get("state", ""))
		if qs == "queued" or qs == "started":
			p49d_held = true
			_p49e_held_at = float(Time.get_ticks_msec())
			_p81_held_q = int(d.q) if d.get("q") != null else -1
		else:
			p49d_held = false
			if str(d.get("reason", "")).to_lower().contains("weapon") or str(d.get("reason", "")).to_lower().contains("equip"):
				p69_drop_waiting("cast.queued dropped (weapon)")
				var uri = load("res://scripts/ui/ui_root.gd").instance
				if uri != null and uri.has_method("toast"):
					uri.toast(P69_WRONG_WEAPON)
			if not _p46_slot.is_empty():
				_p46_release.call_deferred()
		print("JOBSRO p49d queued %s %s %s" % [str(d.get("groupId", "")), str(d.get("state", "")), str(d.get("reason", ""))])
	else:
		p49d_held = false
		if not _p46_slot.is_empty():
			_p46_release.call_deferred()
		var lu = d.get("lockUntil")
		print("JOBSRO p49d ok %s lock in %s ms" % [str(d.get("groupId", "")), str(int(float(lu) - server_now())) if lu != null else "-"])







const P49E_HELD_MAX_MS: = 3000.0
var _p49e_held_at: = 0.0






static func p59_weapon_slot_move(t: String, d: Dictionary) -> bool:
	if t != "inv.move":
		return false
	for side in ["from", "to"]:
		var x = d.get(side)
		if x is Dictionary and str(x.get("c", "")) == "equip" and int(x.get("i", -1)) == 0:
			return true
	return false



const P69_WRONG_WEAPON: = "You wear equipment which prohibits you from using the selected skill."

func p69_drop_waiting(why: String) -> void :
	if _p28_wait != null:
		print("JOBSRO p69 %s drops the waiting %s" % [why, str(_p28_wait.get("groupId", ""))])
	_p28_wait = null









var p73_dir_fn: Callable
var k8_active: = false
var _k8_char: = ""
var _k8_settings_due: = 0.0
const P73_PARTS: = {"hotbar.save": "hotbar", "macro.save": "macro", "autopotion.save": "autoPotion", "settings.save": "settings"}

func p73_out(t: String, d: Dictionary) -> void :
	if t == "skill.cast" and d.get("dir") == null and p73_dir_fn.is_valid() and p47_kind_fn.is_valid()\
	and str(p47_kind_fn.call(str(d.get("groupId", "")))) == "teleport":
		var dr = p73_dir_fn.call()
		if dr != null:
			d["dir"] = snappedf(float(dr), 0.0001)
	if P73_PARTS.has(t):
		load("res://scripts/net/save_shapes.gd").fix(t, d)
		if d.get("rev") == null:
			d["rev"] = int(Time.get_unix_time_from_system() * 1000.0)
		_k8_keep(str(P73_PARTS[t]), d)

func _k8_path(cid: String) -> String:
	return "user://k8_%s.json" % cid.validate_filename()

func _k8_load(cid: String) -> Dictionary:
	if cid == "" or not FileAccess.file_exists(_k8_path(cid)):
		return {}
	var j = JSON.parse_string(FileAccess.get_file_as_string(_k8_path(cid)))
	return j if j is Dictionary else {}

func _k8_keep(part: String, d: Dictionary) -> void :
	if _k8_char == "":
		return
	var b: = _k8_load(_k8_char)
	b[part] = {"rev": d.get("rev", 0), "data": d.duplicate(true)}
	var f: = FileAccess.open(_k8_path(_k8_char), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(b))

func p73_in(t: String, d: Dictionary) -> void :
	if t == "auth.ok":
		if d.get("charId") != null:
			_k8_char = str(d.charId)
		return
	var me = d.get("self")
	if not (me is Dictionary):
		return
	if me.get("charId") != null:
		_k8_char = str(me.charId)
	k8_active = me.get("uiRev") is Dictionary
	if not k8_active:
		return
	var rev: Dictionary = me.uiRev
	var b: = _k8_load(_k8_char)
	var resend: Array = []
	for t2 in P73_PARTS:
		var part: = str(P73_PARTS[t2])
		var loc = b.get(part)
		if not (loc is Dictionary) or not (loc.get("data") is Dictionary):
			continue
		if float(loc.get("rev", 0)) > float(rev.get(part, 0)):
			var data: Dictionary = loc.data
			me[part] = data.get("data", data) if part == "settings" else data
			resend.append([t2, data.duplicate(true)])
			print("JOBSRO p73 K8 %s: the phone copy is newer (rev %s > %s) - used and sent again" % [part, str(loc.get("rev")), str(rev.get(part, 0))])
	for r in resend:
		send.call_deferred(str(r[0]), r[1])


func p73_settings_changed(data: Dictionary) -> void :
	_k8_settings_due = float(Time.get_ticks_msec()) + 2000.0
	var due: = _k8_settings_due
	get_tree().create_timer(2.05).timeout.connect( func():
		if float(Time.get_ticks_msec()) >= due and absf(_k8_settings_due - due) < 1.0:
			send("settings.save", {"v": 1, "data": data}))






var _p81_held_q: = -1

func p81_err_held(d: Dictionary) -> void :
	if not p49d_held or d.get("q") == null or int(d.q) != _p81_held_q:
		return
	p49d_held = false
	_p81_held_q = -1
	print("JOBSRO p81 held press refused at its turn (%s) - hold ended" % str(d.get("code", "")))
	if not _p46_slot.is_empty():
		_p46_release.call_deferred()


var p212_cast_ms: = 0
var p212_sock: = 0






var p212_switch: = {}

func p212_switch_watch(ch: int) -> void :
	p212_switch = {"ch": ch, "until": Time.get_ticks_msec() + 6000}

func p212_switch_done() -> void :
	p212_switch = {}

func p212_switch_tick() -> void :
	if p212_switch.is_empty() or Time.get_ticks_msec() < int(p212_switch.until):
		return
	var ch: = int(p212_switch.ch)
	p212_switch = {}
	print("JOBSRO switch channel -> %d: no reload after 6 s - forcing it" % ch)
	channel = ch
	intentional = true
	reenter_same_character()

func p212_reenter_on_close(code: int) -> bool:
	if in_world or intentional or code == 1000 or _p19r_xfer.is_empty() or Time.get_ticks_msec() >= int(_p19r_xfer.until):
		return false
	if session_token == "" and not FileAccess.file_exists(_p19l_sess()):
		return false
	var ch: = int(_p19r_xfer.ch)
	if ch == P20U_EVENT_CHANNEL and code in [4001, 4003]:
		ch = p394_home_channel()
		_p19r_xfer = {}
	print("JOBSRO socket closed %d during entry with a transfer hold - re-entering on ch %d" % [code, ch])
	channel = ch
	p212_switch = {}
	reenter_same_character.call_deferred()
	return true



func p212_reload_scene() -> void :
	var tree: = get_tree()
	var cs: = tree.current_scene


	var t0: = Time.get_ticks_msec()
	if p_main_ps != null:
		await tree.process_frame
		cs = tree.current_scene
	while cs != null and is_instance_valid(cs) and Time.get_ticks_msec() - t0 < 15000:
		var tr = cs.get("terrain")
		var busy: bool = tr != null and is_instance_valid(tr) and tr.has_method("p23q_jobs_done") and not tr.p23q_jobs_done()
		var nt = cs.get("_nav_task")
		if nt != null and int(nt) >= 0 and not WorkerThreadPool.is_task_completed(int(nt)):
			busy = true
		if not busy:
			break
		await tree.process_frame
	if Time.get_ticks_msec() - t0 > 50:
		print("JOBSRO scene reload waited %d ms for terrain / nav jobs" % (Time.get_ticks_msec() - t0))
	cs = tree.current_scene



	p_reload_crumb("RELOAD change scene (%s)" % ("kept scene" if p_main_ps != null else "load from disk"))
	var err: = OK
	if p_main_ps != null:
		p_swap_scene()
	else:
		err = tree.reload_current_scene()
	p_reload_crumb("RELOAD scene changed %d" % err)
	print("JOBSRO scene reload -> %d (current %s)" % [err, str(cs.scene_file_path) if cs != null else "none"])
	if err != OK:
		tree.change_scene_to_file.call_deferred("res://scenes/main.tscn")





var p333_key: = ""

func p333_device_key() -> String:
	if p333_key != "":
		return p333_key
	var raw: = OS.get_unique_id()
	if OS.get_name() != "Windows" and raw.strip_edges().to_lower() in P346_BAD_IDS:
		raw = ""
	if OS.get_name() == "Windows":
		raw = p341_win_id()
	if raw == "":
		var f: = "user://device_key.txt"
		if FileAccess.file_exists(f):
			raw = FileAccess.get_file_as_string(f).strip_edges()
		if raw == "":
			var c: = Crypto.new()
			raw = "rnd-" + c.generate_random_bytes(16).hex_encode()
			var w: = FileAccess.open(f, FileAccess.WRITE)
			if w != null:
				w.store_string(raw)
	p333_key = ("jobsro|" + raw).sha256_text()
	return p333_key





const P335_KICK_DEVICE: = "device_limit"
const P335_CLOSE_DEVICE: = 4013
const P335_TEXT: = "Hardware limit reached on this device."
var p335_limit: = false







const P341_CACHE: = "user://p341_machine_id.txt"

func p341_win_id() -> String:
	if FileAccess.file_exists(P341_CACHE):
		var c: = FileAccess.get_file_as_string(P341_CACHE).strip_edges()
		if c != "":
			return c
	var out: Array = []
	var code: = OS.execute("reg", ["query", "HKLM\\SOFTWARE\\Microsoft\\Cryptography", "/v", "MachineGuid"], out, true)
	var guid: = ""
	if code == 0 and not out.is_empty():
		var m: = RegEx.create_from_string("[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}").search(str(out[0]))
		if m != null:
			guid = "win-machine|" + m.get_string().to_lower()
	if guid != "":
		var w: = FileAccess.open(P341_CACHE, FileAccess.WRITE)
		if w != null:
			w.store_string(guid)
	return guid



const P346_BAD_IDS: = ["", "0000000000000000", "9774d56d682e549c", "unknown", "null", "0"]






var p394_token_ch: = -1
var p394_home: = 0
var p394_went_home: = false

func p394_session_here() -> void :
	if session_token == "" or p394_token_ch == channel:
		return
	var from: = p394_token_ch
	var r: = await restore_session( not p400_switching())
	print("JOBSRO p394 session for ch %d (token was ch %d) -> %d" % [channel, from, int(r.get("code", 0))])

static func p394_refusal_key(r: Dictionary) -> String:
	var b = r.get("body")
	if not (b is Dictionary):
		return ""
	return ("%s|%s|%s" % [str(b.get("error", "")), str(b.get("code", "")), str(b.get("key", ""))]).to_lower()

func p394_event_refused(r: Dictionary, ch: int) -> bool:
	if ch != P20U_EVENT_CHANNEL or int(r.get("code", 0)) == 200:
		return false
	var k: = p394_refusal_key(r)
	return int(r.get("code", 0)) == 403 or k.contains("event_only") or k.contains("not_in_match") or k.contains("err.event")

func p394_home_channel() -> int:
	if has_meta("event_home_channel") and int(get_meta("event_home_channel")) >= 1 and int(get_meta("event_home_channel")) != P20U_EVENT_CHANNEL:
		return int(get_meta("event_home_channel"))
	if p394_home >= 1 and p394_home != P20U_EVENT_CHANNEL:
		return p394_home
	return 1

func p394_go_home(r: Dictionary) -> void :
	var home: = p394_home_channel()
	print("JOBSRO p394 ch %d refused the enter (HTTP %d %s) - home channel %d" % [channel, int(r.get("code", 0)), p394_refusal_key(r), home])
	_p19r_xfer = {}
	if has_meta("event_home_channel"):
		remove_meta("event_home_channel")
	p394_home = 0
	channel = home
	p394_went_home = true
	_p18q_explicit = true




var _p394_use_ms: = -100000

func p394_crumb_ok(t: String) -> bool:
	if t != "inv.use":
		return true
	var now: = Time.get_ticks_msec()
	if now - _p394_use_ms < 5000:
		return false
	_p394_use_ms = now
	return true





static func p399_is_live_host(o: String) -> bool:
	var s: = o.strip_edges().to_lower()
	var tls: = s.begins_with("https://")
	s = s.trim_prefix("https://").trim_prefix("http://")
	s = s.get_slice("/", 0).get_slice("?", 0)
	if s.contains("@"):
		s = s.get_slice("@", s.get_slice_count("@") - 1)
	var host: = s.get_slice(":", 0).trim_suffix(".")
	var port: = s.get_slice(":", 1) if s.contains(":") else ("443" if tls else "80")
	return host == BASE.trim_prefix("https://") and port in ["443", "80", ""]



func p400_switching() -> bool:
	return not _p19r_xfer.is_empty() or bool(get_meta("p21g_switching", false))








var p_dev_emu = null
var p_dev_why: = ""
var p_dev_thread: Thread = null

func p_dev_warm() -> void :
	if OS.get_name() != "Android" or p_dev_thread != null:
		return
	p_dev_thread = Thread.new()
	if p_dev_thread.start(_p_dev_scan) != OK:
		p_dev_thread = null

func _p_dev_scan() -> void :
	var out: = []
	OS.execute("/system/bin/getprop", [], out, true)
	_p_dev_done.call_deferred("\n".join(out))

func _p_dev_done(text: String) -> void :
	if p_dev_thread != null:
		p_dev_thread.wait_to_finish()
	var props: = {}
	for ln in text.split("\n"):
		var i: = ln.find("]: [")
		if ln.begins_with("[") and i > 1:
			props[ln.substr(1, i - 1)] = ln.substr(i + 4).trim_suffix("]").strip_edges().to_lower()
	var why: = ""
	if str(props.get("ro.kernel.qemu", "")) == "1" or str(props.get("ro.boot.qemu", "")) == "1":
		why = "qemu"
	for hk in ["ro.hardware", "ro.boot.hardware", "ro.product.board"]:
		for w in ["goldfish", "ranchu", "vbox", "ttvm", "nox", "andy"]:
			if why == "" and p_dev_tok(str(props.get(hk, "")), w):
				why = "%s=%s" % [hk, w]
	if why == "" and str(props.get("ro.product.cpu.abilist", "")).contains("x86") and not p_dev_chromebook(props):
		why = "x86 cpu"
	for mk in ["ro.product.model", "ro.product.manufacturer", "ro.product.brand", "ro.product.device", "ro.build.fingerprint"]:
		for w in ["sdk_gphone", "android sdk built for", "genymotion", "emulator", "bluestacks", "ldplayer", "mumu", "memu"]:
			if why == "" and str(props.get(mk, "")).contains(w):
				why = "%s~%s" % [mk, w]
	for k in props:
		if why == "" and (str(k).begins_with("ro.bst.") or str(k).begins_with("bst.") or p_dev_tok(str(k), "ldinit") or p_dev_tok(str(k), "nox")):
			why = "prop " + str(k)
	p_dev_emu = why != ""
	p_dev_why = why
	print("JOBSRO device emu=%s why=%s props=%d" % [str(p_dev_emu), why, props.size()])

func p_device() -> Dictionary:
	var kind: = "pc"
	match OS.get_name():
		"Android":
			kind = "cloud" if OS.has_feature("cloud") else "android"
		"iOS":
			kind = "ios"
	var emu: bool = bool(p_dev_emu) if p_dev_emu != null else false
	if OS.get_name() == "Windows" and p_dev_emu == null:
		var ad: = (RenderingServer.get_video_adapter_name() + " " + RenderingServer.get_video_adapter_vendor()).to_lower()
		for w in ["vmware", "virtualbox", "vbox", "parallels", "qemu", "virtio", "microsoft basic render", "llvmpipe", "swiftshader"]:
			if ad.contains(w):
				p_dev_why = "gpu " + w
		p_dev_emu = p_dev_why != ""
		emu = bool(p_dev_emu)
	var d: = {"id": p333_device_key(), "kind": kind, "emu": emu, "model": OS.get_model_name(), "os": "%s %s" % [OS.get_name(), OS.get_version()]}
	print("JOBSRO device id %s.. kind %s emu %s (%s) model %s os %s" % [str(d.id).left(12), kind, str(emu), p_dev_why, d.model, d.os])
	return d



const P_CAPS: = {"partyDelta": true}


var p_refused_moves: = 0



var p_main_ps: PackedScene = null

func p_reload_crumb(text: String) -> void :
	print("JOBSRO " + text)
	var b = get_node_or_null("/root/Bench")
	if b != null and b.has_method("p20zf_crumb"):
		b.p20zf_crumb(text)





var p_diag: = {}

func p_diag_snap(code: int) -> void :
	var b = get_node_or_null("/root/Bench")
	var fr: Dictionary = b.p_diag_frames() if b != null and b.has_method("p_diag_frames") else {}
	p_diag = {"kind": "reconnect", "closeCode": code, "sinceRxMs": Time.get_ticks_msec() - _rx_ms, 
		"foreground": not (b != null and bool(b.get("p_wd_paused"))), "net": "unknown", 
		"maxFrameMs": int(fr.get("max", -1)), "framesOver500": int(fr.get("over500", -1)), 
		"frameNowMs": int(get_process_delta_time() * 1000.0), 
		"bb": (b.p_bb_ring.duplicate() if b != null and b.get("p_bb_ring") is Array else []), 
		"dropAt": int(Time.get_unix_time_from_system() * 1000.0)}

func p_diag_send() -> void :
	if p_diag.is_empty() or not connected:
		return
	var d: = p_diag
	p_diag = {}
	d["backAfterMs"] = int(Time.get_unix_time_from_system() * 1000.0) - int(d.get("dropAt", 0))
	send("client.diag", d)
	print("JOBSRO client.diag reconnect sent (close %d, %d ms since the last frame, max frame %d ms)" % [int(d.closeCode), int(d.sinceRxMs), int(d.maxFrameMs)])



func p_swap_scene() -> void :
	var tree: = get_tree()
	var old: = tree.current_scene
	var nw: Node = p_main_ps.instantiate()
	if old != null and is_instance_valid(old):
		p_reload_crumb("RELOAD swap: old world out")
		var kids: Array = old.get_children()
		kids.reverse()
		for c in kids:
			var sc = c.get_script()
			p_reload_crumb("RELOAD exit %s (%s %s)" % [str(c.name), c.get_class(), sc.resource_path.get_file() if sc != null else "-"])
			old.remove_child(c)
		p_reload_crumb("RELOAD exit world root")
		tree.root.remove_child(old)
		for c in kids:
			if is_instance_valid(c):
				p_reload_crumb("RELOAD free %s" % str(c.name))
				c.free()
		p_free_stepwise(old)
	p_reload_crumb("RELOAD swap: old world freed, new world in")
	tree.root.add_child(nw)
	tree.current_scene = nw


func p_swap_to(path: String) -> void :
	var ps: = load(path) as PackedScene
	if ps == null:
		get_tree().change_scene_to_file(path)
		return
	var tree: = get_tree()
	var old: = tree.current_scene
	var nw: Node = ps.instantiate()
	if old != null and is_instance_valid(old):
		p_reload_crumb("SCENE swap to %s: old scene out" % path.get_file())
		tree.root.remove_child(old)
		old.free()
	tree.root.add_child(nw)
	tree.current_scene = nw


func p_free_stepwise(old: Node) -> void :
	for c in old.get_children():
		if is_instance_valid(c):
			var sc = c.get_script()
			p_reload_crumb("RELOAD free %s (%s %s, %d nodes)" % [str(c.name), c.get_class(), sc.resource_path.get_file() if sc != null else "-", c.get_child_count()])
			c.free()
	p_reload_crumb("RELOAD free world root")
	old.free()






const P_RX_BUDGET_US: = 8000
const P_RX_BEHIND_US: = 25000
const P_RX_BEHIND_N: = 200
var p_rxq: Array = []
var p_rxi: = 0
var p_rx_items: Array = []
var p_rx_ii: = 0
var p_rx_ws = null
var p_rx_stat: = {"frames": 0, "max_n": 0, "max_ms": 0.0, "max_left": 0, "split": 0, "t0": 0}

func p_rx_reset(w) -> void :
	p_rxq.clear()
	p_rxt.clear()
	p_lane_ref.clear()
	p_lane_hold = 0
	p_rxi = 0
	p_rx_items = []
	p_rx_ii = 0
	p_rx_ws = w

func p_rx_left() -> int:
	return (p_rxq.size() - p_rxi) + (p_rx_items.size() - p_rx_ii)

func p_rx_drain(all: bool) -> void :
	var t0: = Time.get_ticks_usec()
	var w = ws
	var budget: = P_RX_BEHIND_US if p_rx_left() > P_RX_BEHIND_N else P_RX_BUDGET_US
	var age: = p_rx_age()
	if age > P_RX_AGE_ALL_MS:
		all = true
	elif age > P_RX_AGE_MORE_MS:
		budget = maxi(budget, P_RX_MORE_US)
	var n: = 0
	while true:
		if not all and n > 0 and Time.get_ticks_usec() - t0 >= budget:
			break
		if ws != w:
			break
		if p_rx_ii < p_rx_items.size():
			p_rx_now = p_rx_items_t
			var f = p_rx_items[p_rx_ii]
			p_rx_ii += 1
			if f is Dictionary:
				p_rx_timed(f)
				p_lane_done(f)
			n += 1
			continue
		if p_rxi >= p_rxq.size():
			break
		var pkt = p_rxq[p_rxi]
		p_rx_now = int(p_rxt[p_rxi]) if p_rxi < p_rxt.size() else Time.get_ticks_msec()
		p_rxi += 1
		var msg = pkt if pkt is Dictionary else JSON.parse_string((pkt as PackedByteArray).get_string_from_utf8())
		if msg is Dictionary:
			if str(msg.get("t", "")) == "batch" and msg.get("d") is Array:
				p_rx_items_t = p_rx_now
				p_rx_items = msg.d
				p_rx_ii = 0
			else:
				p_rx_timed(msg)
				p_lane_done(msg)
				n += 1
	if p_rxi >= p_rxq.size():
		p_rxq.clear()
		p_rxt.clear()
		p_rxi = 0
	elif p_rxi > 256:
		p_rxq = p_rxq.slice(p_rxi)
		p_rxt = p_rxt.slice(p_rxi)
		p_rxi = 0
	p_rx_now = 0
	if p_rx_ii >= p_rx_items.size() and not p_rx_items.is_empty():
		p_rx_items = []
		p_rx_ii = 0
	var ms: = (Time.get_ticks_usec() - t0) / 1000.0
	var left: = p_rx_left()
	p_pb_rx(Time.get_ticks_usec() - t0, age, left)
	p_rx_stat.frames = int(p_rx_stat.frames) + n
	p_rx_stat.max_n = maxi(int(p_rx_stat.max_n), n)
	p_rx_stat.max_ms = maxf(float(p_rx_stat.max_ms), ms)
	p_rx_stat.max_left = maxi(int(p_rx_stat.max_left), left)
	if left > 0:
		p_rx_stat.split = int(p_rx_stat.split) + 1
	var now: = Time.get_ticks_msec()
	if now - int(p_rx_stat.t0) >= 10000:
		var pb = get_node_or_null("/root/Bench")
		if pb != null and bool(pb.get("p_verbose")) and in_world and int(p_rx_stat.t0) > 0:
			print("JOBSRO RX 10s: %d frames, busiest frame %d frames in %.1f ms, %d frames carried over (max backlog %d)" % [
				int(p_rx_stat.frames), int(p_rx_stat.max_n), float(p_rx_stat.max_ms), int(p_rx_stat.split), int(p_rx_stat.max_left)])
			p_rx_types_print()
		p_rx_types_last = p_rx_types.duplicate()
		p_rx_types.clear()
		p_rx_stat = {"frames": 0, "max_n": 0, "max_ms": 0.0, "max_left": 0, "split": 0, "t0": now}


var p_rx_last_move = null
func p_rx_burst(nb: int) -> void :
	if p_rx_last_move == null:
		print("JOBSRO rxburst: no entity.move seen yet")
		return
	var one: = JSON.stringify({"t": "batch", "d": [p_rx_last_move]}).to_utf8_buffer()
	for i in nb:
		p_rxq.append(one)
	print("JOBSRO rxburst: %d frames queued" % nb)


const P_RX_MORE_US: = 40000
const P_RX_AGE_MORE_MS: = 150
const P_RX_AGE_ALL_MS: = 400
const P_RX_URGENT: = ["{\"t\":\"pong\"", "{\"t\":\"ping\"", "{\"t\":\"kick\"", "{\"t\":\"auth", "{\"t\":\"err", "{\"t\":\"hello\""]
var p_rxt: Array = []
var p_rx_now: = 0
var p_rx_items_t: = 0

func p_rx_age() -> int:
	if p_rx_ii < p_rx_items.size() and p_rx_items_t > 0:
		return Time.get_ticks_msec() - p_rx_items_t
	if p_rxi < p_rxt.size():
		return Time.get_ticks_msec() - int(p_rxt[p_rxi])
	return 0

func p_rx_urgent(pkt: PackedByteArray) -> bool:
	if pkt.size() < 8:
		return false
	var head: = pkt.slice(0, 14).get_string_from_utf8()
	for u in P_RX_URGENT:
		if head.begins_with(u):
			var msg = JSON.parse_string(pkt.get_string_from_utf8())
			if msg is Dictionary:
				p_rx_now = _rx_ms
				_dispatch(msg)
				p_rx_now = 0
			return true
	return false


var p_rx_types: = {}

func p_rx_timed(f: Dictionary) -> void :
	var t1: = Time.get_ticks_usec()
	_dispatch(f)
	var us: = Time.get_ticks_usec() - t1
	var k: = str(f.get("t", ""))
	if k == "entity.move" and p_rx_now > 0 and f.get("d") is Dictionary:
		if p_pb_mv_wait.size() > 400:
			p_pb_mv_wait.clear()
		p_pb_mv_wait[int(f.d.get("id", -1))] = Time.get_ticks_msec() - p_rx_now
	var r = p_rx_types.get(k)
	if r == null:
		p_rx_types[k] = [1, us, us]
	else:
		r[0] += 1
		r[1] += us
		if us > r[2]:
			r[2] = us

func p_rx_types_print() -> void :
	var ks: Array = p_rx_types.keys()
	ks.sort_custom( func(a, b): return int(p_rx_types[a][1]) > int(p_rx_types[b][1]))
	var parts: Array = []
	for k in ks.slice(0, 6):
		var r: Array = p_rx_types[k]
		parts.append("%s %d / %.1f ms / max %.1f" % [k, int(r[0]), float(r[1]) / 1000.0, float(r[2]) / 1000.0])
	print("JOBSRO RX types 10s: " + " | ".join(parts) + " | lane moves %d" % int(get("p_lane_n") if get("p_lane_n") != null else 0))


var p_rx_types_last: = {}
var p_pb_mv_wait: = {}
var p_pb_acc: = {"us": 0, "frames": 0, "age": 0, "left": 0, "t0": 0}
var p_pb_last: = {"ms_per_frame": 0.0, "ms_max": 0.0, "age_max": 0, "left_max": 0, "frames": 0}
var p_pb_max_us: = 0

func p_pb_rx(us: int, age: int, left: int) -> void :
	var b = get_node_or_null("/root/Bench")
	if b != null and b.has_method("padd"):
		b.padd("net_rx", us)
	p_pb_acc.us = int(p_pb_acc.us) + us
	p_pb_acc.frames = int(p_pb_acc.frames) + 1
	p_pb_acc.age = maxi(int(p_pb_acc.age), age)
	p_pb_acc.left = maxi(int(p_pb_acc.left), left)
	p_pb_max_us = maxi(p_pb_max_us, us)
	var now: = Time.get_ticks_msec()
	if now - int(p_pb_acc.t0) >= 1000:
		var fr: = maxi(1, int(p_pb_acc.frames))
		p_pb_last = {"ms_per_frame": float(p_pb_acc.us) / 1000.0 / fr, "ms_max": p_pb_max_us / 1000.0, "age_max": int(p_pb_acc.age), 
			"left_max": int(p_pb_acc.left), "frames": int(p_pb_acc.frames)}
		p_pb_acc = {"us": 0, "frames": 0, "age": 0, "left": 0, "t0": now}
		p_pb_max_us = 0


const P_LANE_HOLD: = ["zone.init", "zone.transfer", "world.ready", "world.activate", "auth.ok", "hello", "kick"]
const P_LANE_KEYS: = ["id", "srcId", "dstId", "targetId", "casterId", "entityId", "ownerId"]
var p_lane_ref: = {}
var p_lane_hold: = 0
var p_lane_n: = 0

func p_lane_ids(f: Dictionary) -> Array:
	var out: Array = []
	var d = f.get("d")
	if not (d is Dictionary):
		return out
	for k in P_LANE_KEYS:
		var v = d.get(k)
		if v is float or v is int:
			out.append(int(v))
	if str(f.get("t", "")) == "state.delta":
		for a in d.get("add", []):
			if a is Dictionary and a.get("id") != null:
				out.append(int(a.id))
		for r in d.get("rem", []):
			if r is float or r is int:
				out.append(int(r))
	return out

func p_lane_queue(f: Dictionary) -> void :
	if str(f.get("t", "")) in P_LANE_HOLD:
		p_lane_hold += 1
	for id in p_lane_ids(f):
		p_lane_ref[id] = int(p_lane_ref.get(id, 0)) + 1

func p_lane_done(f: Dictionary) -> void :
	if str(f.get("t", "")) in P_LANE_HOLD:
		p_lane_hold = maxi(0, p_lane_hold - 1)
	for id in p_lane_ids(f):
		var c: = int(p_lane_ref.get(id, 0)) - 1
		if c <= 0:
			p_lane_ref.erase(id)
		else:
			p_lane_ref[id] = c

func p_lane_ok(f: Dictionary, self_id: int) -> bool:
	var t: = str(f.get("t", ""))
	if t != "entity.move" and t != "entity.stop":
		return false
	var d = f.get("d")
	if p_lane_hold > 0 or not (d is Dictionary) or d.get("id") == null:
		return false
	var id: = int(d.id)
	return id != self_id and not p_lane_ref.has(id)

func p_lane_apply(f: Dictionary) -> void :
	p_rx_now = _rx_ms
	p_rx_timed(f)
	p_rx_now = 0
	p_lane_n += 1

func p_lane_read(pkt: PackedByteArray) -> void :
	var msg = JSON.parse_string(pkt.get_string_from_utf8())
	if not (msg is Dictionary):
		p_rxq.append(pkt)
		p_rxt.append(_rx_ms)
		return
	var sc = get_tree().current_scene if get_tree() != null else null
	var sid: = int(sc.get("self_id")) if sc != null and sc.get("self_id") != null else -1
	if str(msg.get("t", "")) == "batch" and msg.get("d") is Array:
		var rest: Array = []
		for f in msg.d:
			if f is Dictionary and rest.is_empty() and p_lane_ok(f, sid):
				p_lane_apply(f)
			elif f is Dictionary and p_lane_ok(f, sid):
				p_lane_apply(f)
			else:
				rest.append(f)
				if f is Dictionary:
					p_lane_queue(f)
		if not rest.is_empty():
			p_rxq.append({"t": "batch", "d": rest})
			p_rxt.append(_rx_ms)
		return
	if p_lane_ok(msg, sid):
		p_lane_apply(msg)
		return
	p_lane_queue(msg)
	p_rxq.append(msg)
	p_rxt.append(_rx_ms)




func p_wire_in(pkt: PackedByteArray) -> void :
	var keep: = _rx_ms
	_rx_ms = Time.get_ticks_msec()
	if not p_rx_urgent(pkt):
		p_lane_read(pkt)
	_rx_ms = keep
	if ws == null or ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		p_rx_drain(false)





var p_fl_saved: Array = []
var p_fl_stats: = {}
var p_fl_next: = 0

func p_fl_label(cb: Callable) -> String:
	var o = cb.get_object()
	if o == null:
		return "?." + str(cb.get_method())
	var sc = o.get_script()
	var f: String = sc.resource_path.get_file() if sc != null else o.get_class()
	return "%s.%s" % [f, str(cb.get_method())]

func p_fl_profile(on: bool) -> void :
	if on and p_fl_saved.is_empty():
		var conns: Array = frame.get_connections()
		var flagged: = 0
		for c in conns:
			if int(c.flags) != 0:
				flagged += 1
		if flagged > 0:
			print("JOBSRO framelisten: %d connections with flags - not wrapped (the order would change)" % flagged)
			return
		for c in conns:
			var cb: Callable = c.callable
			var lab: = p_fl_label(cb)
			var w: = func(t, d) -> void :
				if not cb.is_valid():
					return
				var t0: = Time.get_ticks_usec()
				cb.call(t, d)
				var k: = lab + "|" + str(t)
				var r = p_fl_stats.get(k)
				if r == null:
					p_fl_stats[k] = [1, Time.get_ticks_usec() - t0]
				else:
					r[0] += 1
					r[1] += Time.get_ticks_usec() - t0
			p_fl_saved.append([cb, w])
		for s in p_fl_saved:
			frame.disconnect(s[0])
		for s in p_fl_saved:
			frame.connect(s[1])
		p_fl_next = Time.get_ticks_msec() + 10000
		print("JOBSRO framelisten on: %d listeners wrapped" % p_fl_saved.size())
	elif not on and not p_fl_saved.is_empty():
		for s in p_fl_saved:
			if frame.is_connected(s[1]):
				frame.disconnect(s[1])
		for s in p_fl_saved:
			if (s[0] as Callable).is_valid() and not frame.is_connected(s[0]):
				frame.connect(s[0])
		p_fl_saved.clear()
		print("JOBSRO framelisten off: originals back")

func p_fl_print() -> void :
	var rows: Array = []
	var tot: = 0
	for k in p_fl_stats:
		rows.append([k, int(p_fl_stats[k][0]), int(p_fl_stats[k][1])])
		tot += int(p_fl_stats[k][1])
	rows.sort_custom( func(a, b): return a[2] > b[2])
	var parts: Array = []
	for r in rows.slice(0, 18):
		parts.append("%s %d / %.1f ms" % [r[0], r[1], r[2] / 1000.0])
	print("JOBSRO FL 10s total %.1f ms: %s" % [tot / 1000.0, " | ".join(parts)])
	p_fl_stats.clear()

func p_fl_tick() -> void :
	if not p_fl_saved.is_empty() and Time.get_ticks_msec() >= p_fl_next:
		p_fl_next = Time.get_ticks_msec() + 10000
		p_fl_print()








var p_late_on: = true
var p_late_pk: Array = []
var p_poll_ms: = 0
var p_poll_prev: = 0
var p_ping_log: = true
var _p_late_node: Node = null

class PLatePoll extends Node:
	var net: Node
	func _ready() -> void :
		process_priority = 2147483000
		name = "NetLatePoll"
	func _process(_dt: float) -> void :
		net.p_late_poll()


func p_rx_one(pkt: PackedByteArray) -> void :
	if P_NETSIM.hold_in(pkt):
		return
	_rx_ms = Time.get_ticks_msec()
	bytes_in += pkt.size()
	if p_rx_urgent(pkt):
		return
	p_lane_read(pkt)

func p_late_poll() -> void :
	if _p_late_node == null or not is_instance_valid(_p_late_node):
		return
	if bridge_mode or not p_late_on or ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	ws.poll()
	p_poll_prev = p_poll_ms
	p_poll_ms = Time.get_ticks_msec()
	while ws.get_available_packet_count() > 0:
		var pkt: = ws.get_packet()
		if pkt.size() >= 11 and pkt.slice(0, 11).get_string_from_utf8() == "{\"t\":\"pong\"":
			p_rx_one(pkt)
		else:
			p_late_pk.append(pkt)

func p_late_ensure() -> void :
	if _p_late_node != null and is_instance_valid(_p_late_node):
		return
	_p_late_node = PLatePoll.new()
	_p_late_node.net = self
	add_child.call_deferred(_p_late_node)







var p_rtt_pure: = 0.0
var p_pp_samples: Array = []
var p_pp_last_bytes: = 0
var _p_pp_thread: Thread = null
var _p_pp_quit: = false
var _p_pp_mx: = Mutex.new()

func p_pp_start() -> void :
	if bridge_mode or _p_pp_thread != null:
		return
	_p_pp_thread = Thread.new()
	_p_pp_thread.start(_p_pp_run)
	tree_exiting.connect( func() -> void :
		_p_pp_quit = true
		if _p_pp_thread != null and _p_pp_thread.is_started():
			_p_pp_thread.wait_to_finish()
			_p_pp_thread = null)


func p_pp_ms() -> float:
	_p_pp_mx.lock()
	var a: Array = p_pp_samples.duplicate()
	_p_pp_mx.unlock()
	if a.is_empty():
		return 0.0
	a.sort()
	return float(a[a.size() / 2])

func _p_pp_run() -> void :




	var o: = str(origin)
	var tls: = o.begins_with("https")
	var hp: = o.split("://")[-1].split("/")[0]
	var host: = hp.split(":")[0]
	var port: = int(hp.split(":")[1]) if hp.contains(":") else (443 if tls else 80)
	var ip: = ""
	var next: = 0
	var fails: = 0
	while not _p_pp_quit:
		OS.delay_msec(100)
		if _p18l_bg or Time.get_ticks_msec() < next:
			continue
		next = Time.get_ticks_msec() + (30000 if fails >= 3 else 5000)
		if ip == "":
			ip = IP.resolve_hostname(host, IP.TYPE_IPV4)
			if ip == "":
				continue
		var c: = StreamPeerTCP.new()
		var t0: = Time.get_ticks_usec()
		var ok: = c.connect_to_host(ip, port) == OK
		while ok and c.get_status() == StreamPeerTCP.STATUS_CONNECTING and Time.get_ticks_usec() - t0 < 2000000 and not _p_pp_quit:
			c.poll()
			OS.delay_usec(100)
		var t1: = Time.get_ticks_usec()
		ok = ok and c.get_status() == StreamPeerTCP.STATUS_CONNECTED and t1 - t0 < 2000000
		c.disconnect_from_host()
		if not ok:
			fails += 1
			if fails >= 3:
				_p_pp_mx.lock()
				p_pp_samples.clear()
				p_rtt_pure = 0.0
				_p_pp_mx.unlock()
			continue
		fails = 0
		var ms: = (t1 - t0) / 1000.0
		_p_pp_mx.lock()
		p_rtt_pure = ms
		p_pp_last_bytes = 350
		p_pp_samples.append(ms)
		if p_pp_samples.size() > 5:
			p_pp_samples.pop_front()
		_p_pp_mx.unlock()


var p_prestop_fn: Callable


var p_netlag_ms: = 0
var _p_netlag_now: = false
var _p_netlag_q: Array = []

func p_netlag_hold(msg: Dictionary) -> void :
	_p_netlag_q.append([Time.get_ticks_msec() + p_netlag_ms, msg])
	if _p_netlag_q.size() == 1:
		p_netlag_flush.call_deferred()

func p_netlag_flush() -> void :
	while not _p_netlag_q.is_empty():
		var w: = int(_p_netlag_q[0][0]) - Time.get_ticks_msec()
		if w > 0 and p_netlag_ms > 0:
			await get_tree().create_timer(w / 1000.0).timeout
			continue
		var m: Dictionary = _p_netlag_q.pop_front()[1]
		_p_netlag_now = true
		_dispatch(m)
		_p_netlag_now = false





const P163_HOSTS: = ["sro.elsaidy.org"]

func _opensro_handle_frame(raw: PackedByteArray) -> void:
	var dec: = OpenSROCodec.decode_frame(raw)
	if not dec.get("ok", false):
		return
	var op: = int(dec["opcode"])
	var payload: PackedByteArray = dec["payload"]
	frames_in += 1
	_rx_ms = Time.get_ticks_msec()
	match op:
		OpenSROConstants.OP_WELCOME:
			var w: = OpenSROCodec.decode_welcome(payload)
			if not w.get("ok", false):
				status.emit("Bad OP_WELCOME")
				return
			opensro_welcomed = true
			connected = true
			p212_sock += 1
			ws.send(OpenSROCodec.encode_transport_report(OpenSROConstants.FALLBACK_NONE), WebSocketPeer.WRITE_MODE_BINARY)
			frame.emit("auth.ok", {"sessionId": str(w.get("session_id_hex", "")), "levelCap": OpenSROConstants.MAX_LEVEL})
			if not opensro_enter_sent and opensro_ew_token != "" and opensro_char_name != "":
				opensro_enter_sent = true
				var ew_f: = OpenSROCodec.encode_enter_world(opensro_division_id, opensro_char_name, opensro_ew_token)
				opensro_ew_token = ""
				ws.send(ew_f, WebSocketPeer.WRITE_MODE_BINARY)
				print("OPENSRO ws TX OP_ENTER_WORLD (0x0006) char=", opensro_char_name)
		OpenSROConstants.OP_PING:
			ws.send(OpenSROCodec.encode_pong(payload), WebSocketPeer.WRITE_MODE_BINARY)
		OpenSROConstants.OP_PONG:
			if payload.size() >= 4:
				rtt_ms = float(Time.get_ticks_msec() - payload.decode_u32(0))
		OpenSROConstants.OP_BYE:
			var reason: = payload.decode_u8(0) if payload.size() >= 1 else 255
			var rname: = OpenSROConstants.bye_reason_name(reason)
			intentional = true
			frame.emit("kick", {"reason": rname})
			closed.emit(reason, rname)
		OpenSROConstants.OP_ENTER_WORLD_RESULT:
			var res: = OpenSROCodec.decode_enter_world_result(payload)
			if not res.get("ok", false) or not bool(res.get("entered", false)):
				var code_hex: = "0x%X" % int(res.get("native_error_code", 0))
				frame.emit("err", {"error": "enter_world_refused", "code": code_hex})
				status.emit("OpenSRO refused EnterWorld: " + code_hex)
				return
			var dto: = OpenSROCodec.parse_enter_world_blob(res.get("blob", PackedByteArray()))
			var lpe: Dictionary = dto.get("localPlayerEntry", {}) if dto.get("localPlayerEntry") is Dictionary else {}
			var sp: Dictionary = lpe.get("startProfile", {}) if lpe.get("startProfile") is Dictionary else {}
			var ch: Dictionary = dto.get("character", {}) if dto.get("character") is Dictionary else {}
			opensro_local_gid = int(lpe.get("id", 0))
			opensro_region_id = int(sp.get("regionId", OpenSROConstants.PREVIEW_REGION_ID))
			opensro_level_cap = mini(OpenSROConstants.MAX_LEVEL, int(dto.get("levelCap", OpenSROConstants.MAX_LEVEL)))
			in_world = true
			self_name = str(ch.get("name", opensro_char_name))
			var z_init: = {
				"zoneId": OpenSROConstants.region_hex(opensro_region_id),
				"regionId": opensro_region_id,
				"levelCap": opensro_level_cap,
				"serverTime": Time.get_unix_time_from_system() * 1000.0,
				"self": {
					"id": opensro_local_gid,
					"name": self_name,
					"level": OpenSROConstants.clamp_level(int(ch.get("level", 1))),
					"hp": int(dto.get("hp", 100)),
					"maxHp": maxi(1, int(dto.get("maxHp", 100))),
					"mp": int(dto.get("mp", 100)),
					"maxMp": maxi(1, int(dto.get("maxMp", 100))),
					"x": float(sp.get("x", 960.0)),
					"y": float(sp.get("y", 0.0)),
					"z": float(sp.get("z", 960.0)),
					"speed": float(lpe.get("runSpeed", OpenSROConstants.DEFAULT_RUN_SPEED)),
				},
			}
			frame.emit("zone.init", z_init)
			frame.emit("world.ready", {"zoneId": z_init["zoneId"], "resumed": false, "transfer": false})
			frame.emit("world.activate", {"loadMs": 0})
		OpenSROConstants.OP_PREDICTED_MOVE_RESULT:
			var r: = OpenSROCodec.decode_predicted_move_result(payload)
			if r.get("ok", false) and bool(r.get("accepted", false)):
				var w_d: Dictionary = r.get("world", {}) if r.get("world") is Dictionary else {}
				var sp_d: Dictionary = w_d.get("spawn", {}) if w_d.get("spawn") is Dictionary else {}
				if not sp_d.is_empty():
					opensro_region_id = int(sp_d.get("regionId", opensro_region_id))
					frame.emit("entity.move", {
						"id": int(r.get("gid", opensro_local_gid)),
						"x": float(sp_d.get("x", 0.0)),
						"y": float(sp_d.get("y", 0.0)),
						"z": float(sp_d.get("z", 0.0)),
					})
		OpenSROConstants.OP_MOVE_ACK:
			var mv: = OpenSROCodec.decode_native_movement(payload)
			if mv.get("ok", false) and mv.has("to"):
				var to_d: Dictionary = mv["to"]
				frame.emit("entity.move", {
					"id": int(mv.get("gid", 0)),
					"x": float(to_d.get("x", 0.0)),
					"y": float(to_d.get("y", 0.0)),
					"z": float(to_d.get("z", 0.0)),
				})

static func p163_origin_ours(o: String) -> bool:
	var s: = o.strip_edges().to_lower()
	var tls: = s.begins_with("https://")
	s = s.trim_prefix("https://").trim_prefix("http://")
	s = s.get_slice("/", 0).get_slice("?", 0)
	if s.contains("@"):
		return false
	var host: = s.get_slice(":", 0).trim_suffix(".")
	if host in ["127.0.0.1", "localhost"]:
		return OS.has_feature("editor")
	return tls and host in P163_HOSTS




const P_DG: = "res://pc/pc_devguard.gd"

func p_dg_body(b: Dictionary) -> Dictionary:
	if OS.get_name() == "Windows" and ResourceLoader.exists(P_DG):
		b.merge(load(P_DG).fields(), true)
	return b






func p_dev_chromebook(props: Dictionary) -> bool:
	var dev: = str(props.get("ro.product.device", ""))
	var fp: = str(props.get("ro.build.fingerprint", ""))
	var hw: = str(props.get("ro.hardware", ""))
	var ok: = dev.ends_with("_cheets") and fp.contains(dev + ":") and hw in ["cheets", "bertha"]
	if ok:
		print("JOBSRO device chromebook (%s, %s): the x86 rule does not apply" % [dev, hw])
	return ok





static func p_dev_tok(s: String, w: String) -> bool:
	for part in RegEx.create_from_string("[^a-z0-9]+").sub(s.to_lower(), " ", true).split(" ", false):
		if str(part).begins_with(w):
			return true
	return false






const P_LASTCH_FILE: = "user://last_channel.cfg"

func p_last_channel(char_id: String) -> int:
	var cf: = ConfigFile.new()
	if cf.load(P_LASTCH_FILE) != OK:
		return -1
	return int(cf.get_value("chars", char_id, -1))

func p_set_last_channel(char_id: String, ch: int) -> void :
	if ch < 1 or ch == P20U_EVENT_CHANNEL:
		return
	var cf: = ConfigFile.new()
	cf.load(P_LASTCH_FILE)
	cf.set_value("chars", char_id, ch)
	cf.save(P_LASTCH_FILE)
var _p_oneri_seen: = false


func p_named_channel(b: Dictionary) -> int:
	for f in ["redirect", "channel"]:
		if (b.get(f) is int or b.get(f) is float) and int(b.get(f)) >= 1:
			return int(b.get(f))
	var pr = b.get("params")
	if pr is Dictionary and (pr.get("channel") is int or pr.get("channel") is float) and int(pr.channel) >= 1:
		return int(pr.channel)
	return 1




const P_AB_SENDS: = ["combat.attack", "skill.cast", "gpet.command"]

func p_ab_refuse(t: String, d: Dictionary) -> bool:
	var ab = load("res://scripts/events/arena_bases.gd")
	if not ab.active():
		return false
	var why: String = ab.refuse(t, d, get_tree().current_scene if get_tree() != null else null)
	if why == "":
		return false
	ab.note(why)
	print("JOBSRO arena base refused %s %s" % [t, JSON.stringify(d)])
	return true





func p_slot_gone(t: String, d) -> void :
	if _p46_slot.is_empty() or not (d is Dictionary):
		return
	var tid: = p_slot_tid()
	if tid < 0:
		return
	var gone: = false
	match t:
		"combat.event":
			var hp = d.get("dstHp")
			gone = int(d.get("dst", -1)) == tid and ((hp != null and (hp is float or hp is int) and float(hp) <= 0.0) or bool(d.get("lethal", false)))
		"combat.death":
			gone = int(d.get("id", -1)) == tid
		"state.delta":
			for id in (d.get("rem", []) if d.get("rem") is Array else []):
				if int(id) == tid:
					gone = true
	if gone:
		print("JOBSRO p39 slot drop %s (target %d gone)" % [str(_p46_slot[0]), tid])
		_p46_slot = []

func p_slot_tid() -> int:
	if _p46_slot.is_empty() or not (_p46_slot[1] is Dictionary):
		return -1
	var pd: Dictionary = _p46_slot[1]
	var v = pd.get("targetId") if str(_p46_slot[0]) == "skill.cast" else (pd.get("id") if str(_p46_slot[0]) == "combat.attack" else null)
	return int(v) if v != null else -1

func p_slot_dead() -> bool:
	var tid: = p_slot_tid()
	return tid >= 0 and p39_gone_fn.is_valid() and bool(p39_gone_fn.call(tid))


const P_NETSIM: = preload("res://scripts/movement/netsim.gd")

func p_ns_drain() -> void :
	if not P_NETSIM.busy():
		return
	for txt in P_NETSIM.due_out():
		ws.send_text(txt)
	for pkt in P_NETSIM.due_in():
		_rx_ms = Time.get_ticks_msec()
		bytes_in += pkt.size()
		if p_rx_urgent(pkt):
			continue
		p_lane_read(pkt)

var p_mv_act_fn: Callable


func p_finite_only(d: Dictionary) -> void :
	for k in d.keys():
		if d[k] is float and not is_finite(d[k]):
			d.erase(k)
