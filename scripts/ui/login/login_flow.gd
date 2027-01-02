extends Node






































signal entered(c: Dictionary)

const Txt: = preload("res://scripts/ui/login/login_text.gd")
const LoginScreen: = preload("res://scripts/ui/login/login_screen.gd")
const CharSelect: = preload("res://scripts/ui/login/char_select.gd")
const CharCreate: = preload("res://scripts/ui/login/char_create.gd")
const CharPreview: = preload("res://scripts/ui/login/char_preview.gd")

static var SWITCH_FILE: = "user://switching.cfg"
static var AUTOLOGIN_FILE: = "user://autologin.cfg"
static var PREFS_FILE: = "user://login.cfg"
const SWITCH_TTL_S: = 120.0
const GET: = HTTPClient.METHOD_GET
const POST: = HTTPClient.METHOD_POST
const DELETE: = HTTPClient.METHOD_DELETE

var net = null
var main = null
var hide_world: = true
var retry_s: = 3.0
var world_timeout_s: = 45.0
var state: = "idle"
var chars: Array = []
var layer: CanvasLayer
var login: Control
var select: Control
var create: Control
var preview: Node
var stage: Node = null
var use_stage: = true
var _switch: = {}
var _entering_c: = {}
var log_steps: Array = []

func _ready() -> void :
	if net == null:
		net = get_node_or_null("/root/Net")
	layer = CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	preview = CharPreview.new()
	add_child(preview)
	login = LoginScreen.new()
	select = CharSelect.new()
	create = CharCreate.new()
	for s in [login, select, create]:
		layer.add_child(s)
	select.attach_preview(preview)
	create.attach_preview(preview)
	if use_stage and main != null and not hide_world_only_tests():
		stage = load("res://scripts/ui/login/char_stage_orig.gd").new()
		add_child(stage)
		select.attach_stage(stage)
		p213_scene = load("res://scripts/ui/login/login_scene.gd").new()
		add_child(p213_scene)
		p213_create = load("res://scripts/ui/login/create_scene.gd").new()
		add_child(p213_create)
		create.set("p213_bg_node", p213_create)
		p213_create.set("screen", create)
		create.set("p213_on_race", p213_race)
	login.login_requested.connect(_on_login)
	login.register_requested.connect(_on_register)
	login.question_requested.connect(_on_question)
	login.reset_requested.connect(_on_reset)
	login.mode_changed.connect(_on_login_mode)
	login.forgot_email_requested.connect(p_forgot_email)
	login.captcha_requested.connect(p_captcha)
	select.enter_requested.connect(enter_world)
	select.create_requested.connect(_show_create)
	select.delete_requested.connect(_on_delete)
	select.logout_requested.connect(logout)
	create.create_submitted.connect(_on_create)
	create.back_requested.connect( func(): _show_select())
	create.logout_requested.connect(logout)
	if net != null:
		if net.has_signal("frame"):
			net.frame.connect(_on_frame)
		if net.has_signal("closed"):
			net.closed.connect(_on_closed)
		if net.has_signal("status"):
			net.status.connect(_on_status)


func start() -> void :
	_step("start")
	_probe_start()
	await _p20h_gate("start")
	_switch = read_switching()
	p394_take_switch()
	if not _switch.is_empty() and net.has_method("p18q_explicit"):
		net.p18q_explicit(int(_switch.get("ch", 1)))
	var have: bool = str(net.session_token) != "" or bool(net.load_saved_session())
	if not _switch.is_empty() and have:
		_show_select()
		select.set_cover(Txt.t("cs.switching") % int(_switch.get("ch", 1)))
	elif have:
		_show_select()
		select.set_loading(true)
		if Engine.has_meta(&"p20r_select_info"):
			select.set_info(str(Engine.get_meta(&"p20r_select_info")))
			Engine.remove_meta(&"p20r_select_info")
	if not have:
		_switch = {}
		_show_login()
		if Engine.has_meta(&"p20k_notice"):
			login.set_error(str(Engine.get_meta(&"p20k_notice")))
			Engine.remove_meta(&"p20k_notice")
		return
	state = "restoring"
	var r: = {}
	if not _switch.is_empty():
		r = await p400_switch_session()
	for attempt in (0 if not _switch.is_empty() else 6):
		r = await net.restore_session()
		_step("POST /api/v1/auth/session -> %d" % int(r.get("code", 0)))
		var code: = int(r.get("code", 0))
		if code == 200 or code == 401 or code == 403 or code == 400:
			break
		if code == 429 and p_limit_refusal(r):
			break
		if attempt < 5:
			await get_tree().create_timer(retry_s).timeout
	if int(r.get("code", 0)) != 200:
		if not _switch.is_empty():
			p400_login_home()
		_switch = {}
		select.set_cover("")
		_show_login()
		login.set_error(Txt.error_of(r, "session"))
		return
	await _load_chars(true)


func _load_chars(auto: = false, select_id: = "") -> bool:
	var r: = await _authed(GET, "/api/v1/characters")
	if int(r.get("code", 0)) != 200 or not (r.get("body") is Dictionary):
		_switch = {}
		select.set_cover("")
		_show_login()
		login.set_error(Txt.error_of(r, "chars"))
		return false
	chars = r.body.get("characters", [])
	if chars == null:
		chars = []
	_fetch_gm()
	if auto:
		var want: = ""
		if not _switch.is_empty():
			want = str(_switch.get("name", ""))
		elif not bool(net.get_meta("mm_logged_out", false)):
			want = autologin_char()
		var pick: = _by_name(want)
		if not pick.is_empty():
			_step("auto-enter " + want)
			_show_select(str(pick.get("id", "")))
			enter_world(pick)
			return true
		_switch = {}
		select.set_cover("")
	if chars.is_empty():
		_show_create(false)
	else:
		_show_select(select_id if select_id != "" else last_char())
	return true

func _fetch_gm() -> void :
	var r: = await _authed(GET, "/api/v1/auth/me")
	if int(r.get("code", 0)) == 200 and r.get("body") is Dictionary:
		net.set_meta("is_gm", bool(r.body.get("isGm", false)))

func _by_name(n: String) -> Dictionary:
	if n == "":
		return {}
	for c in chars:
		if c is Dictionary and str(c.get("name", "")) == n:
			return c
	return {}


func hide_world_only_tests() -> bool:
	return main == null or not main.has_method("_zone_begin")

func _has_charsel_stage() -> bool:
	return FileAccess.file_exists("res://zones/charsel_select/heights.bin")

func _has_create_stage() -> bool:
	return FileAccess.file_exists("res://zones/charsel_create_ch/heights.bin")

func _show(s: Control) -> void :
	_step("show %s" % ("login" if s == login else ("select" if s == select else "create")))
	layer.visible = true
	for o in [login, select, create]:
		if o != s:
			o.close()
	s.open()
	if s != create and is_instance_valid(p213_create):
		p213_create.stop()
	if s == select and not p394_switching():
		if stage != null and _has_charsel_stage():
			p213_leave()
			if main != null and main.has_method("p217_mem_step"):
				main.p217_mem_step("free login done")
			select.set("p213_roc_bg", false)
			get_viewport().disable_3d = false
			stage.start(main)
		else:
			if stage != null:
				stage.stop()
			get_viewport().disable_3d = false
			if p213_scene != null:
				if not bool(p213_scene.active):
					p213_scene.start(main)
				login.set("p213_scene", false)
				select.set("p213_roc_bg", bool(p213_scene.active))
			else:
				select.set("p213_roc_bg", false)
			if preview != null:
				preview.live = true
	elif s == login and p213_scene != null:
		if stage != null:
			stage.stop()
		if preview != null:
			preview.live = false
		get_viewport().disable_3d = false
		p213_scene.start(main)
		login.set("p213_scene", bool(p213_scene.active))
	elif s == create:
		if is_instance_valid(p213_create) and _has_create_stage():
			p213_leave()
			if stage != null:
				stage.stop()
			create.set("p213_roc_bg", false)
			get_viewport().disable_3d = false
			p213_create.start(main, str(create.get("race")))
		else:
			if stage != null:
				stage.stop()
			get_viewport().disable_3d = false
			if p213_scene != null:
				if not bool(p213_scene.active):
					p213_scene.start(main)
				login.set("p213_scene", false)
				create.set("p213_roc_bg", bool(p213_scene.active))
			else:
				create.set("p213_roc_bg", false)
			if preview != null:
				preview.live = true
	else:
		p213_leave()
		if stage != null:
			stage.stop()
		_world_3d(false)

func _show_login() -> void :
	state = "login"
	login.set_busy(false)
	_show(login)

func _show_select(select_id: = "") -> void :
	state = "select"
	select.set_busy(false)
	select.close_delete()
	_show(select)
	if not chars.is_empty() or select_id != "":
		select.set_chars(chars, select_id if select_id != "" else str(select.selected().get("id", "")))

func _show_create(has_chars: = true) -> void :
	state = "create"
	var p213_pick: = str(select.get("p213_race_pick")) if select.get("p213_race_pick") != null else ""
	if p213_pick != "":
		create.race = p213_pick
		select.set("p213_race_pick", "")
	create.start(has_chars and not chars.is_empty())
	_show(create)




var _probe_n: = 0
func _probe_start() -> void :
	print("JOBSRO loginprobe gpu %s | etc2 %s astc %s s3tc %s | os %s %s | screen %s scale %.2f dpi %d | window %s" % [
		RenderingServer.get_video_adapter_name(), OS.has_feature("etc2"), OS.has_feature("astc"), OS.has_feature("s3tc"), 
		OS.get_name(), OS.get_version(), DisplayServer.screen_get_size(), DisplayServer.screen_get_scale(), 
		DisplayServer.screen_get_dpi(), DisplayServer.window_get_size()])
	var t: = Timer.new()
	t.wait_time = 1.0
	add_child(t)
	t.timeout.connect( func():
		_probe_n += 1
		var vp: = get_viewport()
		var scr: Control = login if login != null and login.visible else (select if select != null and select.visible else create)
		print("JOBSRO loginprobe %d state=%s layer=%s(%s) screen=%s vis=%s pos=%s size=%s k=%.2f lift=%.1f kb=%.1f 3d_off=%s vp=%s win=%s safe=%s cutouts=%d orient=%d" % [
			_probe_n, state, layer.visible if layer != null else "-", layer.layer if layer != null else -1, 
			scr.name if scr != null else "-", scr.visible if scr != null else "-", scr.position if scr != null else "-", 
			scr.size if scr != null else "-", float(scr.get("k")) if scr != null else 0.0, float(scr.get("_lift")) if scr != null else 0.0, 
			float(scr.get("_kb")) if scr != null else 0.0, vp.disable_3d, vp.get_visible_rect().size, DisplayServer.window_get_size(), 
			DisplayServer.get_display_safe_area(), DisplayServer.get_display_cutouts().size(), DisplayServer.screen_get_orientation()])
		if _probe_n >= 12:
			t.queue_free())
	t.start()

func _world_3d(on: bool) -> void :
	if hide_world and is_inside_tree():
		get_viewport().disable_3d = not on


func _on_login(user: String, password: String, remember: bool) -> void :
	login.set_busy(true)
	login.set_info(Txt.t("login.signing_in"))
	var r: Dictionary = await net.login(user, password, remember)
	_step("POST /api/v1/auth/login remember=%s -> %d" % [str(remember), int(r.get("code", 0))])
	login.set_busy(false)
	if int(r.get("code", 0)) != 200:
		login.set_error(Txt.error_of(r, "login"))
		return
	login.set_info("")
	login.clear_passwords()
	if net.has_meta("mm_logged_out"):
		net.remove_meta("mm_logged_out")
	await _load_chars(false)

func _on_login_mode(m: String) -> void :
	if m == "forgot":
		p_captcha()
		return
	if p316_secret_code or m != "register" or not login.questions.is_empty():
		return
	var r: = await _api(GET, "/api/v1/public/security-questions", null, false)
	if int(r.get("code", 0)) == 200 and r.get("body") is Dictionary:
		var qs = r.body.get("questions", [])
		if qs is Array:
			login.set_questions(qs)

func _on_register(data: Dictionary) -> void :
	login.set_busy(true)
	data["deviceKey"] = net.p333_device_key()
	if net.has_method("p_device"):
		data["device"] = net.p_device()
	var r: = await _api(POST, "/api/v1/auth/register", data, false)
	login.set_busy(false)
	if int(r.get("code", 0)) != 200:
		login.set_error(Txt.p_acc_err(r))
		return
	login.set_mode("login")
	login.set_info(Txt.t("login.registered"))

func _on_question(user: String) -> void :
	if p406_forgot_wait():
		return
	login.set_busy(true)
	var r: = await _api(POST, "/api/v1/auth/forgot/question", {"userId": user}, false)
	login.set_busy(false)
	if int(r.get("code", 0)) != 200 or not (r.get("body") is Dictionary):
		p406_forgot_note(r)
		login.set_error(Txt.error_of(r, "reset"))
		return
	login.set_question(r.body)

func _on_reset(user: String, answer: String, new_password: String) -> void :
	if p406_forgot_wait():
		return
	login.set_busy(true)
	var r: Dictionary = {}
	if p316_secret_code:

		for p316_try in 5:
			r = await _api(POST, "/api/v1/auth/forgot/reset", {"identifier": user, "secretCode": answer, "newPassword": new_password}, false)
			var p316_b: Dictionary = r.get("body") if r.get("body") is Dictionary else {}
			if int(r.get("code", 0)) != 503 or str(p316_b.get("error", p316_b.get("key", ""))) != "err.forgot.busy":
				break
			await get_tree().create_timer(maxf(0.5, float(p316_b.get("retryMs", 2000)) / 1000.0)).timeout
	else:
		r = await _api(POST, "/api/v1/auth/forgot/reset", {"userId": user, "answer": answer, "newPassword": new_password}, false)
	login.set_busy(false)
	if int(r.get("code", 0)) != 200:
		p406_forgot_note(r)
		login.set_error(Txt.error_of(r, "password"))
		return
	login.set_mode("login")
	login.set_info(Txt.t("login.pw_changed"))


func _on_create(body: Dictionary) -> void :
	create.set_busy(true)
	var r: = await _authed(POST, "/api/v1/characters", body)
	create.set_busy(false)
	if int(r.get("code", 0)) != 200:
		create.set_error(Txt.error_of(r, "create"))
		return
	var lr: = await _authed(GET, "/api/v1/characters")
	if int(lr.get("code", 0)) == 200 and lr.get("body") is Dictionary:
		chars = lr.body.get("characters", [])
	var made: = _by_name(str(body.get("name", "")))
	_show_select(str(made.get("id", "")))

func _on_delete(c: Dictionary, typed: String) -> void :
	select.set_busy(true)
	var r: = await _authed(DELETE, "/api/v1/characters/%s" % str(c.get("id", "")), {"confirmName": typed})
	if int(r.get("code", 0)) != 200:
		select.set_delete_error(Txt.error_of(r, "delete"))
		return
	var lr: = await _authed(GET, "/api/v1/characters")
	if int(lr.get("code", 0)) == 200 and lr.get("body") is Dictionary:
		chars = lr.body.get("characters", [])
	select.set_busy(false)
	if chars.is_empty():
		select.close_delete()
		_show_create(false)
	else:
		_show_select(str(chars[0].get("id", "")))

func logout() -> void :
	_step("logout")
	var st: = str(net.session_token)
	if st != "":
		_api(POST, "/api/v1/auth/logout", {"sessionToken": st}, true)
	net.forget_session()
	net.token = ""
	chars = []
	preview.clear()
	login.set_mode("login")
	_show_login()


func enter_world(c: Dictionary) -> void :
	if state == "entering" or c.is_empty():
		return
	if not _p20h_ok():
		await _p20h_gate("enter")
	state = "entering"
	_entering_c = c
	select.set_busy(true)
	select.set_error("")
	if _switch.is_empty():
		select.set_info(Txt.t("cs.entering"))
	net.set_meta("p21g_switching", not _switch.is_empty())
	var r: Dictionary = await net.enter(str(c.get("id", "")))
	if r.is_empty():
		var le = net.get("last_enter") if "last_enter" in net else null
		if _p21g_elsewhere(le):
			_step("enter refused: the account is in use on another device - login screen")
			select.set_info("")
			net.p20k_logged_elsewhere("enter %d" % int(le.get("code", 0)))
			return
		if le is Dictionary and int(le.get("code", 0)) == 401 and await _refresh():
			r = await net.enter(str(c.get("id", "")))
			le = net.get("last_enter") if "last_enter" in net else null
		if r.is_empty() and await p394_retry_home(c, le):
			r = await net.enter(str(c.get("id", "")))
			le = net.get("last_enter") if "last_enter" in net else null
		if r.is_empty():
			_step("enter failed")
			var p394_was_switch: = not _switch.is_empty()
			_switch = {}
			state = "select"
			select.set_cover("")
			select.set_busy(false)
			select.set_info("")
			if p394_was_switch:
				_show_select(str(c.get("id", "")))
			select.set_error(Txt.error_of(le, "enter") if le is Dictionary else Txt.GENERIC)
			return
	_step("POST /api/v1/characters/%s/enter -> ok" % str(c.get("id", "")))
	save_last_char(str(c.get("id", "")))
	net.set_meta("login_char", {"id": str(c.get("id", "")), "name": str(c.get("name", ""))})
	if net.has_meta("mm_logged_out"):
		net.remove_meta("mm_logged_out")
	_switch = {}
	p213_leave(true)
	if is_instance_valid(select):
		select.set("p213_roc_bg", false)
	if is_instance_valid(create):
		create.set("p213_roc_bg", false)
	if preview != null:
		preview.live = false
	if stage != null:
		stage.stop()
	p217_free_previews()
	if p347_powervr():
		for _p347_i in P347_EXTRA_FRAMES:
			await get_tree().process_frame
	layer.visible = false
	for s in [login, select, create]:
		s.close()
	select.set_cover("")
	select.set_info("")
	_world_3d(true)
	entered.emit(c)
	if main != null and main.has_method("begin_world"):
		main.begin_world(c, r)
	_watch_world(_entering_c)


func _watch_world(c: Dictionary) -> void :
	await get_tree().create_timer(world_timeout_s).timeout
	if state == "entering" and _entering_c == c and is_instance_valid(layer) and not layer.visible:
		_back_to_select(Txt.t("cs.world_lost"))

func _on_status(m: String) -> void :
	if state == "entering" and m.begins_with("Channel ") and "is full, joining channel" in m:
		select.set_info(m)
		return
	if state == "entering" and m.begins_with("server full"):

		var rest: = m.get_slice("queue ", 1).strip_edges()
		var pos: = rest.get_slice(" ", 0)
		var wms: = float(rest.get_slice("wait ", 1)) if "wait " in rest else 0.0
		select.set_info("The server is full - you are #%s in the queue (about %s)." % [pos, Txt.wait_text(wms)])

func _on_frame(t: String, d) -> void :
	match t:
		"zone.init":
			if state == "entering":
				_step("in world")
				state = "world"
				_teardown()
		"kick", "err":
			if state == "entering" and not layer.visible:
				_back_to_select(Txt.t("cs.world_lost"))

func _on_closed(_code: int, _reason: String) -> void :
	if state == "entering" and not layer.visible:
		_back_to_select(Txt.t("cs.world_lost"))

func _back_to_select(err: String) -> void :
	_step("back to select: " + err)
	var ws = net.get("ws") if "ws" in net else null
	if ws is WebSocketPeer and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.close(1000, "enter failed")
	_show_select(str(_entering_c.get("id", "")))
	select.set_error(err)


func _teardown() -> void :
	if is_instance_valid(stage):
		stage.stop()
		stage.queue_free()
	stage = null
	if is_instance_valid(p213_scene):
		p213_scene.stop()
		p213_scene.music(false)
		p213_scene.queue_free()
	p213_scene = null
	if is_instance_valid(p213_create):
		p213_create.stop()
		p213_create.queue_free()
	p213_create = null
	_world_3d(true)
	if is_instance_valid(preview):
		preview.queue_free()
	load("res://scripts/ui/login/preset_body.gd").clear_cache()
	if is_instance_valid(layer):
		layer.queue_free()
	login = null
	select = null
	create = null
	preview = null


func _api(method: int, path: String, body = null, auth: = true) -> Dictionary:
	var r: Dictionary
	if net.has_method("api"):
		r = await net.api(method, path, body, auth)
	else:
		r = await net._http(method, path, body, auth)
	_step("%s %s -> %d" % [["GET", "HEAD", "POST", "PUT", "DELETE"][clampi(method, 0, 4)], path, int(r.get("code", 0))])
	return r

func _authed(method: int, path: String, body = null) -> Dictionary:
	var r: = await _api(method, path, body, true)
	for p21e_try in 20:
		if not _p21e_saving(r):
			break
		await _p21e_wait_saving(r)
		r = await _api(method, path, body, true)
	if _p21e_elsewhere(r):
		_step("%s -> 401 login_elsewhere: login screen" % path)
		net.p20k_logged_elsewhere("rest 401")
		return r
	if int(r.get("code", 0)) == 401 and await _refresh():
		r = await _api(method, path, body, true)
	return r

func _refresh() -> bool:
	if str(net.session_token) == "":
		return false
	var rr: Dictionary = await net.restore_session()
	_step("POST /api/v1/auth/session (refresh) -> %d" % int(rr.get("code", 0)))
	return int(rr.get("code", 0)) == 200

func _step(s: String) -> void :
	log_steps.append(s)
	print("JOBSRO login ", s)



static func mark_switching(ch: int, nm: = "") -> void :
	var ml = Engine.get_main_loop()
	var n = ml.root.get_node_or_null("Net") if ml is SceneTree else null
	if nm == "" and n != null and n.has_meta("login_char"):
		var lc = n.get_meta("login_char")
		if lc is Dictionary:
			nm = str(lc.get("name", ""))
	var cf: = ConfigFile.new()
	var at: = Time.get_unix_time_from_system()
	cf.set_value("switch", "ch", ch)
	cf.set_value("switch", "name", nm)
	cf.set_value("switch", "at", at)
	cf.set_value("switch", "home", p394_home_of(n, ch))
	cf.save(SWITCH_FILE)
	Engine.set_meta(&"p394_switch_at", at)


static func read_switching() -> Dictionary:
	if not FileAccess.file_exists(SWITCH_FILE):
		return {}
	var cf: = ConfigFile.new()
	var ok: = cf.load(SWITCH_FILE) == OK
	DirAccess.remove_absolute(SWITCH_FILE)
	if not ok:
		return {}
	var at: = float(cf.get_value("switch", "at", 0.0))
	var nm: = str(cf.get_value("switch", "name", ""))
	if nm == "" or absf(Time.get_unix_time_from_system() - at) > SWITCH_TTL_S:
		return {}
	var p394_cold: = not (Engine.has_meta(&"p394_switch_at") and absf(float(Engine.get_meta(&"p394_switch_at")) - at) < 0.001)
	if Engine.has_meta(&"p394_switch_at"):
		Engine.remove_meta(&"p394_switch_at")
	return {"ch": int(cf.get_value("switch", "ch", 1)), "name": nm, "at": at, "home": int(cf.get_value("switch", "home", 0)), "cold": p394_cold}

static func autologin_char() -> String:
	if not FileAccess.file_exists(AUTOLOGIN_FILE):
		return ""
	var cf: = ConfigFile.new()
	if cf.load(AUTOLOGIN_FILE) != OK:
		return ""
	return str(cf.get_value("test", "char", "")).strip_edges()

static func last_char() -> String:
	var cf: = ConfigFile.new()
	if cf.load(PREFS_FILE) != OK:
		return ""
	return str(cf.get_value("select", "last_char", ""))

static func save_last_char(id: String) -> void :
	var cf: = ConfigFile.new()
	cf.load(PREFS_FILE)
	cf.set_value("select", "last_char", id)
	cf.save(PREFS_FILE)




func _p20h_ok() -> bool:
	var m = Engine.get_meta(&"jobsro_update_check", {})
	return m is Dictionary and bool(m.get("ok", false))

func _p20h_gate(where: String) -> void :
	# The OpenSRO adapter uses Protocol 35 auth and does not use the legacy
	# JOBSRO updater. Keep this path from loading its updater screen/parser.
	if net != null and str(net.PROTO) == OpenSROConstants.RELEASE_PROTOCOL_VERSION:
		return
	if _p20h_ok():
		return
	_step("update check at %s (start-up check %s)" % [where, str(Engine.get_meta(&"jobsro_update_check", {}))])
	var g = load("res://scripts/update_guard.gd").open(get_tree(), "boot_failed")
	await g.finished


static func _p21e_body(r: Dictionary) -> Dictionary:
	return r.get("body") if r.get("body") is Dictionary else {}

static func _p21e_elsewhere(r: Dictionary) -> bool:
	var b: = _p21e_body(r)
	return int(r.get("code", 0)) == 401 and (str(b.get("key", "")) == "err.auth.login_elsewhere" or str(b.get("error", "")) == "login_elsewhere")

static func _p21e_saving(r: Dictionary) -> bool:
	var b: = _p21e_body(r)
	return int(r.get("code", 0)) == 409 and str(b.get("key", "")) == "err.auth.previous_saving"

func _p21e_wait_saving(r: Dictionary) -> void :
	var ms: = clampf(float(_p21e_body(r).get("retryMs", 2000)), 500.0, 10000.0)
	var msg: = "Previous session is being saved..."
	if select != null and is_instance_valid(select) and select.visible:
		select.set_cover(msg)
	elif login != null and is_instance_valid(login):
		login.set_error(msg)
	_step("409 previous_saving - retry in %d ms" % int(ms))
	await get_tree().create_timer(ms / 1000.0).timeout
	if select != null and is_instance_valid(select) and select.visible:
		select.set_cover("")





static func _p21g_elsewhere(le) -> bool:
	if not (le is Dictionary):
		return false
	var code: = int(le.get("code", 0))
	var b: Dictionary = le.get("body") if le.get("body") is Dictionary else {}
	var e: = str(b.get("error", b.get("code", "")))
	var key: = str(b.get("key", ""))
	var low: = (str(b.get("message", "")) + " " + e + " " + key).to_lower()
	if key == "err.auth.previous_saving":
		return false
	if code == 401:
		return key == "err.auth.login_elsewhere" or e == "login_elsewhere"
	if code == 409 or code == 403:
		return e in ["login_elsewhere", "already_logged_in", "account_in_use"] or key.contains("login_elsewhere")\
		or key.contains("already") or low.contains("logged in") or low.contains("elsewhere")
	return false


var p213_scene: Node = null


func p213_leave(music_off: = false) -> void :
	if not is_instance_valid(p213_scene):
		return
	p213_scene.stop()
	if is_instance_valid(login):
		login.set("p213_scene", false)
	if music_off:
		p213_scene.music(false)


var p213_create: Node = null

func p213_race(r: String) -> void :
	if is_instance_valid(p213_create):
		p213_create.set_race(r)





func p217_free_previews() -> void :
	if p347_powervr():
		if main != null and main.has_method("p217_mem_step"):
			main.p217_mem_step("free charsel skipped (PowerVR: models kept, the 1-5 min trims free them)")
		return
	load("res://scripts/ui/login/preset_body.gd").clear_cache()
	var n: int = load("res://scripts/character.gd").p21d_trim(0.0)
	if main != null and main.has_method("p217_mem_step"):
		main.p217_mem_step("free charsel done (%d cached models dropped)" % n)


const p316_secret_code: = true





const P347_EXTRA_FRAMES: = 12

static func p347_powervr() -> bool:
	return OS.get_name() == "Android" and RenderingServer.get_video_adapter_name().to_lower().contains("powervr")







const P394_EVENT_CH: = 10

static func p394_home_of(n, ch: int) -> int:
	if n != null and n.has_meta("event_home_channel"):
		return int(n.get_meta("event_home_channel"))
	if ch != P394_EVENT_CH:
		return ch
	return 0

func p394_take_switch() -> void :
	if _switch.is_empty():
		return
	var home: = int(_switch.get("home", 0))
	if home >= 1 and home != P394_EVENT_CH:
		net.set("p394_home", home)
	if int(_switch.get("ch", 1)) == P394_EVENT_CH and bool(_switch.get("cold", false)):
		var to: = home if home >= 1 and home != P394_EVENT_CH else 1
		_step("cold start on the event channel - entering home ch %d instead" % to)
		_switch.ch = to
		if net.has_meta("event_home_channel"):
			net.remove_meta("event_home_channel")

func p394_switching() -> bool:
	return not _switch.is_empty()


func p394_retry_home(c: Dictionary, le) -> bool:
	if _switch.is_empty() or bool(get_meta("p394_home_tried", false)):
		return false
	if le is Dictionary and _p21g_elsewhere(le):
		return false
	var home: = 0
	if net.has_method("p394_home_channel"):
		home = int(net.p394_home_channel())
	if home < 1 or home == int(net.channel):
		return false
	set_meta("p394_home_tried", true)
	_step("enter failed during a switch (HTTP %d) - the home channel %d" % [int(le.get("code", 0)) if le is Dictionary else 0, home])
	net.channel = home
	if net.has_method("p18q_explicit"):
		net.p18q_explicit(home)
	if select != null:
		select.set_cover(Txt.t("cs.switching") % home)
	return true







const P400_TRIES: = 12
var p400_wait_s: = 1.5

func p400_switch_session() -> Dictionary:
	var r: = {}
	for attempt in P400_TRIES:
		r = await net.restore_session(false)
		var code: = int(r.get("code", 0))
		_step("switch session ch %d try %d -> %d" % [int(net.channel), attempt + 1, code])
		if code == 200 or code == 400:
			return r
		await get_tree().create_timer(p400_wait_s).timeout
	var home: = int(net.p394_home_channel()) if net.has_method("p394_home_channel") else 1
	if home >= 1 and home != int(net.channel):
		_step("switch session refused on ch %d - the home channel %d" % [int(net.channel), home])
		p400_login_home()
		_switch.ch = home
		if select != null:
			select.set_cover(Txt.t("cs.switching") % home)
		for attempt in 4:
			r = await net.restore_session(attempt == 3)
			_step("home session ch %d try %d -> %d" % [home, attempt + 1, int(r.get("code", 0))])
			if int(r.get("code", 0)) == 200 or int(r.get("code", 0)) == 400:
				return r
			await get_tree().create_timer(p400_wait_s).timeout
	return r

func p400_login_home() -> void :
	var home: = int(net.p394_home_channel()) if net.has_method("p394_home_channel") else 1
	if net.has_meta("event_home_channel"):
		net.remove_meta("event_home_channel")
	if net.get("_p19r_xfer") is Dictionary:
		net.set("_p19r_xfer", {})
	net.channel = home
	if net.has_method("p18q_explicit"):
		net.p18q_explicit(home)




var p406_forgot_until: = 0

func p406_forgot_note(r: Dictionary) -> void :
	var b: Dictionary = r.get("body") if r.get("body") is Dictionary else {}
	if int(r.get("code", 0)) != 429 and str(b.get("code", b.get("key", b.get("error", "")))) != "err.forgot.slow_down":
		return
	var ms: = Txt._ms_of(r, b)
	p406_forgot_until = Time.get_ticks_msec() + int(maxf(ms, 1000.0))

func p406_forgot_wait() -> bool:
	var left: = p406_forgot_until - Time.get_ticks_msec()
	if left <= 0:
		return false
	if login != null:
		login.set_error("Too many attempts - try again in %s." % Txt.wait_text(float(left)))
	return true






func p_captcha() -> void :
	login.set_captcha("", null)
	var r: = await _api(GET, "/api/v1/auth/captcha", null, false)
	var b: Dictionary = r.get("body") if r.get("body") is Dictionary else {}
	if int(r.get("code", 0)) != 200 or b.get("id") == null:
		login.set_error(Txt.p_acc_err(r))
		return
	login.set_captcha(str(b.id), p_png_tex(str(b.get("image", ""))))

func p_png_tex(s: String) -> Texture2D:
	var i: = s.find("base64,")
	if i >= 0:
		s = s.substr(i + 7)
	var raw: = Marshalls.base64_to_raw(s.strip_edges())
	if raw.is_empty():
		return null
	var img: = Image.new()
	if img.load_png_from_buffer(raw) != OK:
		return null
	return ImageTexture.create_from_image(img)

func p_forgot_email(email: String, captcha_id: String, code: String) -> void :
	login.set_busy(true)
	var r: = await _api(POST, "/api/v1/auth/forgot/email", {"email": email, "captchaId": captcha_id, "captcha": code}, false)
	login.set_busy(false)
	var b: Dictionary = r.get("body") if r.get("body") is Dictionary else {}
	if int(r.get("code", 0)) == 200:
		login.set_mode("login")
		var m: = str(b.get("message", "")).strip_edges() if b.get("message") != null else ""
		login.set_info(m if m != "" else Txt.t("login.mail_sent"))
		return
	login.set_error(Txt.p_acc_err(r))
	p_captcha()




static func p_limit_refusal(r: Dictionary) -> bool:
	var b: Dictionary = r.get("body") if r.get("body") is Dictionary else {}
	for k in [str(b.get("code", "")), str(b.get("key", "")), str(b.get("error", ""))]:
		if k in ["err.limit.ip", "err.limit.device"]:
			return true
	return false
