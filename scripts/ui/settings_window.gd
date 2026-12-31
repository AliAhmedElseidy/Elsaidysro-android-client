extends Control























signal closed

const STORE_PATH: = "res://scripts/settings_store.gd"
const TABS: = [["general", "General"], ["graphics", "Graphics"], ["sound", "Sound"], ["interface", "Interface"]]
const TITLE_H: = 36.0
const TAB_H: = 34.0
const CONTENT_Y: = TITLE_H + TAB_H
const PADX: = 14.0
const ROW_H: = 44.0
const GAP: = 12.0

var root
var store: Node = null
var k: = 2.0
var tab: = "graphics"
var panel: Control
var body: Control
var _css: = Vector2(820, 360)
var _pr: = Rect2()
var _items: Array = []
var _hits: Array = []
var _content_h: = 0.0
var _scroll: = {}
var _press: = {}
var _down: = ""
var _drag: = {}
var _version: = ""

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	panel = Control.new()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.draw.connect(_draw_panel)
	panel.gui_input.connect(_panel_input)
	add_child(panel)
	body = Control.new()
	body.clip_contents = true
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.draw.connect(_draw_body)
	panel.add_child(body)
	get_viewport().size_changed.connect(_relayout)

func _bind() -> void :
	if store != null and is_instance_valid(store):
		return
	var m: Node = root.get("main") if root != null else null
	store = load(STORE_PATH).ensure(m)
	if store.get_parent() == null:
		add_child(store)
	if not store.changed.is_connected(_on_store):
		store.changed.connect(_on_store)


func open(arg = null) -> void :
	_bind()
	if arg is String and arg != "":
		for t in TABS:
			if t[0] == arg:
				tab = arg
	else:
		tab = "graphics"
	_press = {}
	_drag = {}
	_down = ""
	_version = _read_version()
	visible = true
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	_press = {}
	_drag = {}
	_items = []
	_hits = []
	closed.emit()

func covers(pos: Vector2) -> bool:
	return visible and panel != null and (panel.get_global_rect().has_point(pos) or _p409_covers(pos))


func hides_hud() -> Array:
	return ["chat", "combat"]

func _read_version() -> String:
	var p: = "user://packs/current.json"
	if FileAccess.file_exists(p):
		var m = JSON.parse_string(FileAccess.get_file_as_string(p))
		if m is Dictionary and m.get("version") != null:
			return "v" + str(m.version)
	return ""

func _on_store(_key: String) -> void :
	if visible and _press.get("mode", "") != "slider":
		_rebuild()


func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	var vs: = get_viewport_rect().size
	_css = vs / k
	var ins: = UiTheme.p_ins_span(get_viewport(), 6.0, _css.y - 6.0)
	var mx: = maxf(10.0, maxf(ins.position.x, ins.size.x))
	var w: = minf(_css.x - 2.0 * mx, 560.0)
	var h: = _css.y - 12.0
	_pr = Rect2((_css.x - w) * 0.5, 6.0, w, h)
	panel.position = _pr.position * k
	panel.size = _pr.size * k
	body.position = Vector2(0, CONTENT_Y * k)
	body.size = Vector2(_pr.size.x, _view_h()) * k
	_p409_sync()
	_rebuild()

func _view_h() -> float:
	return _pr.size.y - CONTENT_Y

func _rebuild() -> void :
	_items = []
	_hits = []
	var y: = 4.0
	match tab:
		"general": y = _build_general(y)
		"graphics": y = _build_graphics(y)
		"sound": y = _build_sound(y)
		"interface": y = _build_interface(y)
	_content_h = y + 10.0
	_scroll[tab] = clampf(float(_scroll.get(tab, 0.0)), 0.0, maxf(0.0, _content_h - _view_h()))
	panel.queue_redraw()
	body.queue_redraw()


func _wrap(s: String, size: float, width: float, weight: = 400) -> Array:
	var out: Array = []
	var line: = ""
	for word in s.split(" "):
		var t: = word if line == "" else line + " " + word
		if line != "" and UiTheme.text_w(t, size * k, weight) / k > width:
			out.append(line)
			line = word
		else:
			line = t
	if line != "":
		out.append(line)
	return out

func _tw(s: String, size: float, weight: = 400) -> float:
	return UiTheme.text_w(s, size * k, weight) / k


func _row(y: float, label: String, sub: String, cw: float, dis: = false) -> Rect2:
	var W: = _pr.size.x
	var lw: = W - PADX * 2.0 - cw - GAP
	var ll: = _wrap(label, 13.0, lw, 600)
	var sl: = _wrap(sub, 10.5, lw) if sub != "" else []
	var h: = maxf(ROW_H, 14.0 + ll.size() * 16.0 + sl.size() * 13.0)
	var r: = Rect2(0, y, W, h)
	_items.append({"k": "row", "r": r, "ll": ll, "sl": sl, "dis": dis})
	return r

func _ctrl_rect(row: Rect2, cw: float, ch: float) -> Rect2:
	return Rect2(_pr.size.x - PADX - cw, row.position.y + (row.size.y - ch) * 0.5, cw, ch)

func _chips_w(labels: Array) -> float:
	var w: = 0.0
	for s in labels:
		w += maxf(34.0, _tw(str(s), 12.0, 700) + 16.0) + 4.0
	return w - 4.0

func _chips(y: float, key: String, label: String, sub: String, labels: Array, cur: int, dis: = false) -> float:
	var cw: = _chips_w(labels)
	var row: = _row(y, label, sub, cw, dis)
	var cr: = _ctrl_rect(row, cw, 30.0)
	var x: = cr.position.x
	var rects: Array = []
	for i in labels.size():
		var w: = maxf(34.0, _tw(str(labels[i]), 12.0, 700) + 16.0)
		var r: = Rect2(x, cr.position.y, w, 30.0)
		rects.append(r)
		if not dis:
			_hits.append([r.grow(2.0), "chip:%s:%d" % [key, i]])
		x += w + 4.0
	_items.append({"k": "chips", "rects": rects, "labels": labels, "cur": cur, "key": key, "dis": dis})
	return row.size.y

func _stepper(y: float, key: String, label: String, sub: String, text: String, can_l: bool, can_r: bool) -> float:
	var cw: = 190.0
	var row: = _row(y, label, sub, cw)
	var cr: = _ctrl_rect(row, cw, 32.0)
	var lr: = Rect2(cr.position, Vector2(36.0, 32.0))
	var rr: = Rect2(cr.end.x - 36.0, cr.position.y, 36.0, 32.0)
	if can_l:
		_hits.append([lr.grow(3.0), "step:%s:-1" % key])
	if can_r:
		_hits.append([rr.grow(3.0), "step:%s:1" % key])
	_items.append({"k": "stepper", "r": cr, "l": lr, "rr": rr, "text": text, "key": key, "cl": can_l, "cr": can_r})
	return row.size.y

func _slider(y: float, key: String, label: String, sub: String, val: float, lo: float, hi: float, step: float, fmt: Callable, dis: = false) -> float:
	var cw: = 220.0
	var row: = _row(y, label, sub, cw, dis)
	var cr: = _ctrl_rect(row, cw, 28.0)
	var sr: = Rect2(cr.position, Vector2(cw - 54.0, 28.0))
	var id: = "sl:" + key
	var cur: = float(_drag.v) if _drag.get("id", "") == id else val
	if not dis:
		_hits.append([sr.grow(8.0), id])
	_items.append({"k": "slider", "r": sr, "id": id, "key": key, "v": cur, "min": lo, "max": hi, "step": step, 
		"txt": fmt.call(cur), "tr": Rect2(sr.end.x + 6.0, cr.position.y, 48.0, 28.0), "dis": dis})
	return row.size.y

func _switch(y: float, key: String, label: String, sub: String, on: bool, dis: = false) -> float:
	var cw: = 44.0
	var row: = _row(y, label, sub, cw, dis)
	var cr: = _ctrl_rect(row, cw, 24.0)
	if not dis:
		_hits.append([row, "sw:" + key])
	_items.append({"k": "switch", "r": cr, "on": on, "dis": dis, "id": "sw:" + key})
	return row.size.y

func _note(y: float, s: String) -> float:
	var lines: = _wrap(s, 10.5, _pr.size.x - PADX * 2.0)
	_items.append({"k": "note", "p": Vector2(PADX, y + 8.0), "lines": lines})
	return 12.0 + lines.size() * 14.0

func _sep(y: float) -> void :
	_items.append({"k": "sep", "y": y})

func _add_rows(y: float, rows: Array) -> float:
	for i in rows.size():
		if i > 0:
			_sep(y)
		y += (rows[i] as Callable).call(y)
	return y


func _build_general(y: float) -> float:
	var lim: Vector2 = store.cam_limits()
	return _add_rows(y, [
		func(yy): return _slider(yy, "cam_zoom_step", "Camera zoom speed", "Pinch and mouse-wheel step", float(store.get_value("cam_zoom_step")), 
			0.5, 4.0, 0.25, func(x): return "%d%%" % int(round(x / 1.5 * 100.0))), 
		func(yy): return _slider(yy, "cam_radius", "Camera distance", "Pinch zoom changes it too", clampf(float(store.get_value("cam_radius")), lim.x, lim.y), 
			lim.x, lim.y, 1.0, func(x): return "%du" % int(round(x))), 
		func(yy): return _p19r_client(yy), 
		func(yy): return _p317_row(yy), 
	])

func _build_graphics(y: float) -> float:
	var idx: = int(store.get_value("preset_index"))
	var rs: = float(store.get_value("render_scale"))
	var pair: Array = store.RES_PRESETS[idx]
	var buf: Vector2i = store.buffer_for(idx, rs, store.window_px(), store.dpr())
	var rs_labels: Array = []
	var rs_cur: = 0
	for i in store.RENDER_SCALES.size():
		rs_labels.append("%d%%" % int(round(store.RENDER_SCALES[i] * 100.0)))
		if absf(store.RENDER_SCALES[i] - rs) < 0.001:
			rs_cur = i
	y = _add_rows(y, [
		func(yy): return _stepper(yy, "preset_index", "Resolution", "3D buffer %d × %d on this screen" % [buf.x, buf.y], 
			"%d × %d" % [pair[0], pair[1]], idx > 0, idx < store.RES_PRESETS.size() - 1), 
		func(yy): return _chips(yy, "render_scale", "3D render scale", "", rs_labels, rs_cur), 
		func(yy): return _chips(yy, "fps_cap", "FPS limit", "Lower = cooler phone, longer battery", 
			["20", "30", "60", "Unlimited"], maxi(0, store.FPS_CAPS.find(int(store.get_value("fps_cap"))))), 
		func(yy): return _slider(yy, "show_players", "Show players", "Nearby players shown · lower = higher FPS", 
			float(store.get_value("show_players")), 3.0, float(store.PLAYERS_MAX), 1.0, func(x): return str(int(x))), 
		func(yy): return _chips(yy, "lighting", "Lighting", ["The light before the October 18 update (lighter, no glow)", "Day and night, glow, sun flare, building lights"][int(store.get_value("lighting"))], 
			["Classic", "High Effect"], int(store.get_value("lighting"))), 
		func(yy): return _chips(yy, "town_life", "Town life", ["On when the phone holds 45 FPS", "Swaying grass and trees, animals, fires, town sounds", "Still towns"][int(store.get_value("town_life"))], 
			["Auto", "On", "Off"], int(store.get_value("town_life"))), 
		func(yy): return _switch(yy, "img_enhance", "Image enhancement", "Antialiasing (FXAA)", bool(store.get_value("img_enhance"))), 
		func(yy): return _switch(yy, "fx_fidelity", "Full particle detail", "", bool(store.get_value("fx_fidelity"))), 
	])
	y = _p23g_effects(y)
	return y

func _build_sound(y: float) -> float:
	var pct: = func(x): return "%d%%" % int(round(x * 100.0))
	y = _add_rows(y, [
		func(yy): return _slider(yy, "master", "Master volume", "", float(store.get_value("master")), 0.0, 1.0, 0.01, pct), 
		func(yy): return _slider(yy, "sfx", "Effect sounds", "", float(store.get_value("sfx")), 0.0, 1.0, 0.01, pct), 
		func(yy): return _slider(yy, "footsteps", "Footsteps", "", float(store.get_value("footsteps")), 0.0, 1.0, 0.01, pct), 
		func(yy): return _slider(yy, "music", "Music", "", float(store.get_value("music")), 0.0, 1.0, 0.01, pct), 
	])
	return y

func _build_interface(y: float) -> float:
	var zz: Array = []
	for z in store.MINIMAP_ZZ:
		zz.append(str(z))
	y = _add_rows(y, [

		( func(yy): return _switch(yy, "pc_fullscreen", "Full screen", "Borderless full screen on this monitor (F11 / Alt+Enter)", bool(store.get_value("pc_fullscreen")))) if get_node_or_null("/root/PcLayer") != null and OS.get_name() == "Windows" else null, 
		func(yy): return _switch(yy, "sc_target_enemy", "Target Enemy", "HUD button: the next player you may attack (nearest first)", bool(store.get_value("sc_target_enemy"))), 
		func(yy): return _switch(yy, "sc_target_support", "Target Support", "HUD button: your party master's current target", bool(store.get_value("sc_target_support"))), 
		func(yy): return _switch(yy, "short_bar", "Short bar", "A free bar of 5 slots for skills or bag items - drag it anywhere", bool(store.get_value("short_bar"))), 
		func(yy): return _switch(yy, "refuse_party", "Refuse all party invites", "Every party invite is refused at once (no window)", bool(store.get_value("refuse_party"))), 

		( func(yy): return _switch(yy, "perf_box", "Performance details", "Shows FPS, network and movement details for support", bool(store.get_value("perf_box")))) if ResourceLoader.exists("res://scripts/ui/perf_live.gd") else null, 
		func(yy): return _chips(yy, "minimap_zoom", "Minimap zoom", "Visible radius in world units", zz, int(store.get_value("minimap_zoom"))), 
		func(yy): return _switch(yy, "hide_chat", "Hide Chat", "Hides the chat box for now - it is back after a restart or a relog", p_phc_on()), 
	].filter( func(r): return r != null))
	y += _note(y, "Unique timer bar, skill tray and window positions are not in the native client yet.")
	return y


func _txt(ci: CanvasItem, p: Vector2, s: String, size: float, col: Color, weight: = 400, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(ci, p * k, s, size * k, col, weight, align, width * k if width > 0.0 else -1.0)

func _box(ci: CanvasItem, r: Rect2, radius: float, fill: Color, border: = Color(0, 0, 0, 0), bw: = 1.0) -> void :
	UiTheme.rrect(ci, Rect2(r.position * k, r.size * k), radius * k, fill, border, bw * k if border.a > 0.0 else 0.0)

func _hair() -> float:
	return maxf(1.0, k * 0.5)

func _draw_panel() -> void :
	var ci: = panel
	var W: = _pr.size.x
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(ci, Rect2(Vector2.ZERO, _pr.size * k), k):
		_box(ci, Rect2(Vector2.ZERO, _pr.size), 10.0, UiTheme.BG, UiTheme.LINE_SOFT, 1.0)

	var bw: = maxf(1.0, round(k))
	var hb: = StyleBoxFlat.new()
	hb.bg_color = UiTheme.BG_HEAD
	hb.corner_radius_top_left = int(round(9.0 * k))
	hb.corner_radius_top_right = int(round(9.0 * k))
	hb.corner_detail = 8
	hb.anti_aliasing = true
	if _p169() == null:
		hb.draw(ci.get_canvas_item(), Rect2(bw, bw, W * k - bw * 2.0, TITLE_H * k - bw))
	_txt(ci, Vector2(14.0, UiTheme.baseline(0.0, TITLE_H, 15.0)), "Settings", 15.0, UiTheme.TEXT, 700)
	var cr: = _close_rect()
	if _version != "":
		var vw: = _tw(_version, 10.0)
		_txt(ci, Vector2(cr.position.x - 10.0 - vw, UiTheme.baseline(0.0, TITLE_H, 10.0)), _version, 10.0, UiTheme.TEXT_OFF)
	if _p169() != null:
		var cs: = minf(cr.size.x, cr.size.y) * 0.62
		_p169().art_button(ci, Rect2((cr.get_center() - Vector2(cs, cs) * 0.5) * k, Vector2(cs, cs) * k), "common/com_windowclose", _down == "close")
	else:
		_box(ci, cr, 8.0, Color(0.2, 0.2, 0.22, 0.95) if _down == "close" else Color(0.1, 0.102, 0.11, 0.95), Color(1, 1, 1, 0.3))
		_txt(ci, Vector2(cr.position.x, UiTheme.baseline(cr.position.y, cr.size.y, 15.0)), "✕", 15.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
	ci.draw_rect(Rect2(0, TITLE_H * k - _hair(), W * k, _hair()), UiTheme.LINE_SOFT)
	if _P409_OSK.p409_debug:
		_P409_OSK.dash_rect(ci, Rect2(_p409_close_css().position * k, _p409_close_css().size * k), k)

	var tw: = W / TABS.size()
	for i in TABS.size():
		var on: bool = TABS[i][0] == tab
		var lbl: String = str(TABS[i][1]).to_upper()
		if _p169_tab(ci, Rect2((i * tw + 6.0) * k, (TITLE_H + 3.0) * k, (tw - 12.0) * k, (TAB_H - 5.0) * k), on, _down == "tab:" + str(TABS[i][0])):
			_txt(ci, Vector2(i * tw, UiTheme.baseline(TITLE_H, TAB_H, 11.5)), lbl, 11.5, Color.WHITE if on else Color(0.82, 0.82, 0.85), 700, HORIZONTAL_ALIGNMENT_CENTER, tw)
			continue
		if _down == "tab:" + str(TABS[i][0]):
			ci.draw_rect(Rect2(i * tw * k, TITLE_H * k, tw * k, TAB_H * k), Color(1, 1, 1, 0.06))
		_txt(ci, Vector2(i * tw, UiTheme.baseline(TITLE_H, TAB_H, 11.5)), lbl, 11.5, UiTheme.TEXT if on else UiTheme.TEXT_OFF, 700, HORIZONTAL_ALIGNMENT_CENTER, tw)
		if on:
			ci.draw_rect(Rect2((i * tw + 14.0) * k, (CONTENT_Y - 2.5) * k, (tw - 28.0) * k, 2.5 * k), UiTheme.LINE_STRONG)
	ci.draw_rect(Rect2(0, CONTENT_Y * k - _hair(), W * k, _hair()), UiTheme.LINE_SOFT)

	var vh: = _view_h()
	if _content_h > vh + 1.0:
		var sh: = maxf(18.0, vh * vh / _content_h)
		var sy: = CONTENT_Y + (vh - sh) * (float(_scroll.get(tab, 0.0)) / maxf(1.0, _content_h - vh))
		_box(ci, Rect2(W - 5.0, sy + 2.0, 2.5, sh - 4.0), 1.25, Color(1, 1, 1, 0.28))

func _close_rect() -> Rect2:
	return Rect2(_pr.size.x - 40.0, 4.0, 32.0, 28.0)

func _draw_body() -> void :
	var ci: = body
	var off: = Vector2(0, - float(_scroll.get(tab, 0.0)))
	var vh: = _view_h()
	var W: = _pr.size.x
	for it in _items:
		match str(it.k):
			"sep":
				var y: float = it.y + off.y
				if y > -2.0 and y < vh + 2.0:
					ci.draw_rect(Rect2(PADX * k, y * k, (W - PADX * 2.0) * k, _hair()), Color(1, 1, 1, 0.08))
			"row":
				var r: Rect2 = it.r
				if r.end.y + off.y < 0.0 or r.position.y + off.y > vh:
					continue
				var ll: Array = it.ll
				var sl: Array = it.sl
				var th: = ll.size() * 16.0 + sl.size() * 13.0
				var ty: = r.position.y + off.y + (r.size.y - th) * 0.5
				var dis: = bool(it.dis)
				for i in ll.size():
					_txt(ci, Vector2(PADX, ty + 12.5 + i * 16.0), str(ll[i]), 13.0, UiTheme.TEXT_OFF if dis else UiTheme.TEXT, 600)
				for i in sl.size():
					_txt(ci, Vector2(PADX, ty + ll.size() * 16.0 + 10.5 + i * 13.0), str(sl[i]), 10.5, UiTheme.TEXT_OFF if dis else UiTheme.TEXT_DIM)
			"chips":
				_draw_chips(ci, it, off)
			"stepper":
				_draw_stepper(ci, it, off)
			"slider":
				_draw_slider(ci, it, off)
			"switch":
				_draw_switch(ci, it, off)
			"p19r_btn":
				_p19r_draw_btn(ci, it, off)
			"note":
				var p: Vector2 = it.p + off
				for i in (it.lines as Array).size():
					_txt(ci, Vector2(p.x, p.y + 10.5 + i * 14.0), str(it.lines[i]), 10.5, UiTheme.TEXT_OFF)

func _draw_chips(ci: CanvasItem, it: Dictionary, off: Vector2) -> void :
	var dis: = bool(it.dis)
	for i in (it.rects as Array).size():
		var r: Rect2 = it.rects[i]
		r.position += off
		var on: = i == int(it.cur)
		var dn: = _down == "chip:%s:%d" % [it.key, i]
		var fill: = Color(1, 1, 1, 0.2) if on else (Color(1, 1, 1, 0.1) if dn else UiTheme.BG_BTN)
		var border: = UiTheme.LINE_STRONG if on else UiTheme.LINE_SOFT
		if not _p169_tab(ci, Rect2(r.position * k, r.size * k), on, dn):
			_box(ci, r, 7.0, fill, border, 1.0)
		var col: = UiTheme.TEXT if on else UiTheme.TEXT_DIM
		if dis:
			col = UiTheme.TEXT_OFF
		_txt(ci, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 12.0)), str(it.labels[i]), 12.0, col, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _draw_stepper(ci: CanvasItem, it: Dictionary, off: Vector2) -> void :
	var r: Rect2 = it.r
	r.position += off
	if _p169() != null:
		load("res://scripts/ui/npc_talk.gd").bar(ci, Rect2(r.position * k, r.size * k), false)
	else:
		_box(ci, r, 8.0, UiTheme.BG_BTN, UiTheme.LINE_SOFT, 1.0)
	for side in [["l", "‹", "cl", -1], ["rr", "›", "cr", 1]]:
		var b: Rect2 = it[side[0]]
		b.position += off
		var en: = bool(it[side[2]])
		if _down == "step:%s:%d" % [it.key, side[3]]:
			_box(ci, b, 8.0, Color(1, 1, 1, 0.12))
		_txt(ci, Vector2(b.position.x, UiTheme.baseline(b.position.y, b.size.y, 20.0) - 1.0), str(side[1]), 20.0, 
			UiTheme.TEXT if en else Color(1, 1, 1, 0.18), 700, HORIZONTAL_ALIGNMENT_CENTER, b.size.x)
	var lx: float = (it.l as Rect2).end.x
	var rx: float = (it.rr as Rect2).position.x
	ci.draw_rect(Rect2(lx * k, (r.position.y + 6.0) * k, _hair(), (r.size.y - 12.0) * k), UiTheme.LINE_SOFT)
	ci.draw_rect(Rect2(rx * k, (r.position.y + 6.0) * k, _hair(), (r.size.y - 12.0) * k), UiTheme.LINE_SOFT)
	_txt(ci, Vector2(lx, UiTheme.baseline(r.position.y, r.size.y, 13.0)), str(it.text), 13.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, rx - lx)

func _draw_slider(ci: CanvasItem, it: Dictionary, off: Vector2) -> void :
	var r: Rect2 = it.r
	r.position += off
	var dis: = bool(it.dis)
	var t: = clampf((float(it.v) - float(it.min)) / maxf(0.0001, float(it.max) - float(it.min)), 0.0, 1.0)
	var kr: = 8.0
	var x0: = r.position.x + kr
	var x1: = r.end.x - kr
	var cy: = r.position.y + r.size.y * 0.5
	_box(ci, Rect2(x0, cy - 2.0, x1 - x0, 4.0), 2.0, Color(1, 1, 1, 0.14))
	var kx: = lerpf(x0, x1, t)
	if kx - x0 > 0.5:
		_box(ci, Rect2(x0, cy - 2.0, kx - x0, 4.0), 2.0, Color(1, 1, 1, 0.3 if dis else 0.85))
	var active: bool = _drag.get("id", "") == str(it.id)
	if active:
		ci.draw_circle(Vector2(kx, cy) * k, (kr + 5.0) * k, Color(1, 1, 1, 0.12))
	ci.draw_circle(Vector2(kx, cy) * k, kr * k, Color(0.45, 0.46, 0.48) if dis else UiTheme.TEXT)
	var tr: Rect2 = it.tr
	tr.position += off
	var s: = str(it.txt)
	_txt(ci, Vector2(tr.end.x - _tw(s, 12.5, 700), UiTheme.baseline(tr.position.y, tr.size.y, 12.5)), s, 12.5, UiTheme.TEXT_OFF if dis else UiTheme.TEXT, 700)

func _draw_switch(ci: CanvasItem, it: Dictionary, off: Vector2) -> void :
	var r: Rect2 = it.r
	r.position += off
	var on: = bool(it.on)
	var dis: = bool(it.dis)
	var a: = 0.4 if dis else 1.0
	var cbt: Texture2D = _p169().tex("orig2/com_checkbutton_" + ("on" if on else "off")) if _p169() != null else null
	if cbt != null:
		var cbs: = r.size.y * 1.1
		ci.draw_texture_rect(cbt, Rect2(Vector2(r.end.x - cbs, r.position.y + (r.size.y - cbs) * 0.5) * k, Vector2(cbs, cbs) * k), false, Color(1, 1, 1, a))
		return
	if on:
		_box(ci, r, r.size.y * 0.5, Color(0.85, 0.86, 0.88, 0.9 * a))
		ci.draw_circle(Vector2(r.end.x - r.size.y * 0.5, r.position.y + r.size.y * 0.5) * k, (r.size.y * 0.5 - 3.0) * k, Color(0.06, 0.065, 0.075, a))
	else:
		_box(ci, r, r.size.y * 0.5, Color(0.07, 0.074, 0.084, 0.95), Color(1, 1, 1, 0.45 * a), 1.0)
		ci.draw_circle(Vector2(r.position.x + r.size.y * 0.5, r.position.y + r.size.y * 0.5) * k, (r.size.y * 0.5 - 4.0) * k, Color(0.72, 0.73, 0.76, a))


func _local(pos: Vector2) -> Vector2:
	return pos / k

func _hit(pos: Vector2) -> Dictionary:
	var p: = _local(pos)
	if _p409_close_css().has_point(p):
		return {"kind": "close", "id": "close"}
	if p.x < 0.0 or p.y < 0.0 or p.x > _pr.size.x or p.y > _pr.size.y:
		return {"kind": "out"}
	if p.y < TITLE_H:
		return {"kind": "title"}
	if p.y < CONTENT_Y:
		var i: = clampi(int(p.x / (_pr.size.x / TABS.size())), 0, TABS.size() - 1)
		return {"kind": "tab", "id": "tab:" + str(TABS[i][0])}
	var cp: = Vector2(p.x, p.y - CONTENT_Y + float(_scroll.get(tab, 0.0)))
	for i in range(_hits.size() - 1, -1, -1):
		var h: Array = _hits[i]
		if (h[0] as Rect2).has_point(cp):
			return {"kind": str(h[1]).get_slice(":", 0), "id": str(h[1]), "cp": cp}
	return {"kind": "content"}

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()

func _panel_input(ev: InputEvent) -> void :
	if ev is InputEventMouseButton:
		if ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_scroll_by(-40.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 40.0)
		panel.accept_event()
		return
	if ev is InputEventMouse:
		panel.accept_event()
		return
	if ev is InputEventScreenTouch:
		panel.accept_event()
		if ev.pressed:
			if not _press.is_empty():
				return
			var h: = _hit(ev.position)
			_press = {"idx": ev.index, "pos": ev.position, "hit": h, "mode": "tap", "scroll0": float(_scroll.get(tab, 0.0))}
			if h.kind == "sl":
				_press.mode = "slider"
				_slide(str(h.id), _local(ev.position).x)
			_down = str(h.get("id", ""))
			panel.queue_redraw()
			body.queue_redraw()
		elif not _press.is_empty() and int(_press.idx) == ev.index:
			_release(ev.position)
	elif ev is InputEventScreenDrag:
		panel.accept_event()
		if _press.is_empty() or int(_press.idx) != ev.index:
			return
		_move(ev.position)

func _move(pos: Vector2) -> void :
	var p: = _press
	var d: Vector2 = pos - p.pos
	match str(p.mode):
		"slider":
			_slide(str(p.hit.id), _local(pos).x)
		"scroll":
			_scroll[tab] = clampf(float(p.scroll0) - d.y / k, 0.0, maxf(0.0, _content_h - _view_h()))
			body.queue_redraw()
			panel.queue_redraw()
		"tap":
			if d.length() > 10.0 * k:
				var hk: = str(p.hit.kind)
				p.mode = "none" if hk in ["close", "tab", "title", "out"] else "scroll"
				_down = ""
				body.queue_redraw()
				panel.queue_redraw()

func _slider_item(id: String) -> Dictionary:
	for it in _items:
		if str(it.k) == "slider" and str(it.id) == id:
			return it
	return {}


func _slide(id: String, css_x: float) -> void :
	var it: = _slider_item(id)
	if it.is_empty():
		return
	var r: Rect2 = it.r
	var t: = clampf((css_x - (r.position.x + 8.0)) / maxf(1.0, r.size.x - 16.0), 0.0, 1.0)
	var lo: = float(it.min)
	var hi: = float(it.max)
	var st: = float(it.step)
	var nv: = clampf(lo + round((hi - lo) * t / st) * st, lo, hi)
	if _drag.get("id", "") == id and is_equal_approx(float(_drag.v), nv):
		return
	_drag = {"id": id, "v": nv}
	var key: = id.substr(3)
	if key != "show_players":
		store.set_value(key, nv, false)
	_rebuild()

func _release(pos: Vector2) -> void :
	var p: = _press
	_press = {}
	_down = ""
	if p.mode == "slider":
		var id: = str(_drag.get("id", ""))
		if id != "":
			store.set_value(id.substr(3), float(_drag.v), true)
		_drag = {}
		_rebuild()
		return
	if p.mode == "tap":
		var h: = _hit(pos)
		if h.get("id") != null and str(h.get("id", "")) == str(p.hit.get("id", "")):
			_tap(str(h.id))
	panel.queue_redraw()
	body.queue_redraw()

func _tap(id: String) -> void :
	if id == "close":
		close()
		return
	if id.begins_with("tab:"):
		tab = id.substr(4)
		_rebuild()
		return
	var parts: = id.split(":")
	match parts[0]:
		"chip":
			var i: = int(parts[2])
			match parts[1]:
				"render_scale": store.set_value("render_scale", store.RENDER_SCALES[i])
				"fps_cap": store.set_value("fps_cap", store.FPS_CAPS[i])
				"p23g_adv": _p23g_open = i == 1
				_: store.set_value(parts[1], i)
		"step":
			store.set_value(parts[1], int(store.get_value(parts[1])) + int(parts[2]))
		"upd":
			_p19r_upd_tap()
			return
		"p317":
			p_account_site()
			return
		"sw":
			if parts[1] == "hide_chat":
				p_phc_set( not p_phc_on())
			else:
				store.set_value(parts[1], not bool(store.get_value(parts[1])))
	_rebuild()

func _scroll_by(dy: float) -> void :
	_scroll[tab] = clampf(float(_scroll.get(tab, 0.0)) + dy, 0.0, maxf(0.0, _content_h - _view_h()))
	body.queue_redraw()
	panel.queue_redraw()






const P19R_BOOT_CFG: = "user://updater.cfg"
var _p19r_upd: = {"state": "", "text": ""}
var _p19r_req: HTTPRequest = null

func _p19r_channel() -> Array:
	var ch: = "staging" if (OS.is_debug_build() or OS.has_feature("staging")) else "production"
	var base: = "https://sro.elsaidy.org"
	var cf: = ConfigFile.new()
	if cf.load(P19R_BOOT_CFG) == OK:
		ch = str(cf.get_value("updater", "channel", ch))
		base = str(cf.get_value("updater", "base", base))
	return [ch, base, "%s/godot/%s/manifest.json" % [base, ch]]

func _p19r_current() -> Dictionary:
	var p: = "user://packs/current.json"
	if FileAccess.file_exists(p):
		var m = JSON.parse_string(FileAccess.get_file_as_string(p))
		if m is Dictionary:
			return m
	return {}

func _p19r_client(y: float) -> float:
	var c: = _p19r_channel()
	var cur: = _p19r_current()
	var net = get_node_or_null("/root/Net")
	var ver: = str(cur.get("version", "")) if cur.get("version") != null else "-"
	var rows: = []
	var y0: = y
	for i in rows.size():
		if i > 0:
			_sep(y)
		y += _row(y, str(rows[i][0]), str(rows[i][1]), 0.0).size.y
	_sep(y)
	var cw: = 150.0
	var st: = str(_p19r_upd.state)
	var sub: = str(_p19r_upd.text) if str(_p19r_upd.text) != "" else "Looks for a newer version now"
	var row: = _row(y, "Updates", sub, cw)
	var br: = _ctrl_rect(row, cw, 34.0)
	var lbl: = "Checking…" if st == "busy" else ("Restart to update" if st == "ready" else "Check for updates now")
	_items.append({"k": "p19r_btn", "r": br, "label": lbl, "id": "upd:now", "dis": st == "busy", "hot": st == "ready"})
	if st != "busy":
		_hits.append([br, "upd:now"])
	y += row.size.y
	return y - y0

func _p19r_draw_btn(ci: CanvasItem, it: Dictionary, off: Vector2) -> void :
	var r: Rect2 = it.r
	r.position += off
	var dn: = _down == str(it.id)
	var fill: = Color(0.92, 0.92, 0.94) if bool(it.hot) else (Color(1, 1, 1, 0.14) if dn else UiTheme.BG_BTN)
	if _p169() != null and _p169().button(ci, Rect2(r.position * k, r.size * k), str(it.label), "disable" if bool(it.dis) else ("press" if dn else ""), 11.0 * k):
		return
	_box(ci, r, 7.0, fill, UiTheme.LINE_STRONG if bool(it.hot) else UiTheme.LINE_SOFT, 1.0)
	var col: = Color(0.06, 0.065, 0.075) if bool(it.hot) else (UiTheme.TEXT_OFF if bool(it.dis) else UiTheme.TEXT)
	_txt(ci, Vector2(r.position.x, UiTheme.baseline(r.position.y, r.size.y, 11.0)), str(it.label), 11.0, col, 700, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _p19r_upd_tap() -> void :
	match str(_p19r_upd.state):
		"busy":
			return
		"ready":
			_p19r_restart()
			return
	_p19r_upd = {"state": "busy", "text": "Checking…"}
	_rebuild()
	if _p19r_req == null:
		_p19r_req = HTTPRequest.new()
		_p19r_req.timeout = 15.0
		add_child(_p19r_req)
		_p19r_req.request_completed.connect(_p19r_done)
	var url: = "%s?t=%d" % [str(_p19r_channel()[2]), int(Time.get_unix_time_from_system())]
	if _p19r_req.request(url) != OK:
		_p19r_upd = {"state": "error", "text": "Could not reach the update server."}
		_rebuild()

func _p19r_done(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void :
	var m = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
	if not (m is Dictionary) or not (m.get("packs") is Array):
		_p19r_upd = {"state": "error", "text": "Could not reach the update server (HTTP %d)." % code}
		_rebuild()
		return
	var cur: = _p19r_current()
	var have: Array = []
	for p in (cur.get("packs", []) if cur.get("packs") is Array else []):
		if p is Dictionary:
			have.append(str(p.get("sha256", "")))
	var want: Array = []
	for p in m.packs:
		if p is Dictionary:
			want.append(str(p.get("sha256", "")))
	if want == have:
		_p19r_upd = {"state": "latest", "text": "Up to date (%s)." % str(m.get("version", "?"))}
	else:
		_p19r_upd = {"state": "ready", "text": "Version %s is available - the game restarts to install it." % str(m.get("version", "?"))}
	print("JOBSRO update check: server %s (%d packs), installed %s (%d packs) -> %s" % [str(m.get("version", "?")), want.size(), 
		str(cur.get("version", "?")), have.size(), str(_p19r_upd.state)])
	_rebuild()


func _p19r_restart() -> void :
	var p90_b = get_node_or_null("/root/Bench")
	if p90_b != null and p90_b.has_method("p20zf_crumb"):
		p90_b.p20zf_crumb("EXIT update restart (settings)")
	var net = get_node_or_null("/root/Net")
	if net != null:
		net.intentional = true
		if net.get("ws") != null:
			net.ws.close(1000, "update")
	await get_tree().create_timer(0.4).timeout
	if OS.get_name() == "Android":
		if Engine.has_singleton("SroDisplay"):
			Engine.get_singleton("SroDisplay").relaunch()
			return
	var p20j_b = get_node_or_null("/root/Bench")
	if p20j_b != null and p20j_b.has_method("p20j_event"):
		p20j_b.p20j_event("settings restart for an update")
	if OS.get_name() == "Windows" and p20j_b != null and p20j_b.has_method("p20k_exit"):
		p20j_b.p20k_exit(true)
		return
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	if p20j_b != null and p20j_b.has_method("p_quit"):
		p20j_b.p_quit()
	else:
		get_tree().quit()


var _p23g_open: = false

func _p23g_effects(y: float) -> float:
	y += _note(y, "Effects")
	var q: = int(store.get_value("fx_quality"))
	var sub: String = ["Low", "Medium", "High", "Custom"][clampi(q, 0, 3)]
	var rows: Array = [
		func(yy): return _chips(yy, "fx_quality", "Quality", sub, ["Low", "Medium", "High"], q if q < 3 else -1), 
		func(yy): return _chips(yy, "p23g_adv", "Advanced", "", ["Hide", "Show"], 1 if _p23g_open else 0), 
	]
	if _p23g_open:
		rows.append_array([
			func(yy): return _switch(yy, "world_fx", "World effects", "Town lamps, fires, fountains, waterfalls", bool(store.get_value("world_fx"))), 
			func(yy): return _switch(yy, "weather", "Weather", "Rain and snow", bool(store.get_value("weather"))), 
			func(yy): return _switch(yy, "ground_shadow", "Character shadows", "", bool(store.get_value("ground_shadow"))), 
			func(yy): return _chips(yy, "skill_fx", "Skill effects", "Mine = yours, your target's and whoever hits you", ["None", "Mine", "All"], int(store.get_value("skill_fx"))), 
			func(yy): return _switch(yy, "progress_fx", "EXP / SP gain effect", "", bool(store.get_value("progress_fx"))), 
			func(yy): return _switch(yy, "glow_exact", "Original glow", "Exact gamma blending of effects", bool(store.get_value("glow_exact"))), 
		])
	return _add_rows(y, rows)




func _p169():
	var OSk = load("res://scripts/ui/orig_skin.gd")
	return OSk if OSk.tex("common/com_button") != null else null

func _p169_tab(ci: CanvasItem, rpx: Rect2, on: bool, down: bool) -> bool:
	if _p169() == null:
		return false
	var t: Texture2D = _p169().tex("common/com_short_tab_on" if on else "common/com_short_tab_off")
	if t == null:
		return false
	return _p169().nine(ci, rpx, t, Rect2(8, 6, 8, 6), rpx.size.y / 24.0, Color(1.15, 1.15, 1.15) if down else Color.WHITE)


func _p317_row(y: float) -> float:
	var cw: = 150.0
	var row: = _row(y, "Account", "Change your password or e-mail on the account website.", cw)
	var br: = _ctrl_rect(row, cw, 34.0)
	_items.append({"k": "p19r_btn", "r": br, "label": "Account Website", "id": "p317:code", "dis": false, "hot": false})
	_hits.append([br, "p317:code"])
	return row.size.y






const _P409_OSK: = preload("res://scripts/ui/orig_skin.gd")
var _p409_catch: Control = null

func _p409_close_css() -> Rect2:
	var cr: = _close_rect()
	var cs: = minf(cr.size.x, cr.size.y) * 0.62
	var tap: Rect2 = _P409_OSK.close_tap(Rect2(cr.get_center() - Vector2(cs, cs) * 0.5, Vector2(cs, cs)), 1.0)
	var r: = cr.grow(4.0).merge(tap)
	return Rect2(r.position, Vector2(r.size.x, minf(r.end.y, TITLE_H) - r.position.y))

func _p409_sync() -> void :
	if panel == null:
		return
	if _p409_catch == null:
		_p409_catch = Control.new()
		_p409_catch.mouse_filter = Control.MOUSE_FILTER_STOP
		_p409_catch.gui_input.connect( func(ev: InputEvent): _panel_input(ev.xformed_by(Transform2D(0.0, _p409_catch.position))))
		panel.add_child(_p409_catch)
	var r: = _p409_close_css()
	_p409_catch.position = r.position * k
	_p409_catch.size = r.size * k

func _p409_covers(pos: Vector2) -> bool:
	return _p409_catch != null and _p409_catch.get_global_rect().has_point(pos)





func _p_phc_root():
	return root if root != null else UiRoot.instance

func _p_phc_hud():
	var r = _p_phc_root()
	var m = r.get("main") if r != null else null
	return m.get("hud") if m != null else null

func p_phc_on() -> bool:
	var h = _p_phc_hud()
	return h != null and not bool(h.get("chat_visible"))

func p_phc_set(on: bool) -> void :
	var h = _p_phc_hud()
	if h == null:
		return
	h.chat_visible = not on
	h.queue_redraw()
	if on:
		var r = _p_phc_root()
		var cw = r.windows.get("chat") if r != null and r.get("windows") is Dictionary else null
		if cw != null and is_instance_valid(cw) and cw.visible:
			cw.close()




func p_account_site() -> void :
	var net: = get_node_or_null("/root/Net")
	var o: = str(net.get("origin")) if net != null and net.get("origin") != null else ""
	if o == "" or o == "<null>":
		o = "https://sro.elsaidy.org"
	OS.shell_open(o.trim_suffix("/") + "/account")
