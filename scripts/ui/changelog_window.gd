extends Control


































signal closed

const Scroll: = preload("res://scripts/ui/mall_scroll.gd")
const BASE_URL: = "https://sro.elsaidy.org"
const LOCAL_DIR: = "res://assets/changelog/"
const CFG: = "user://settings.cfg"
const MAX_W: = 760.0
const MAX_H: = 620.0
const TITLE_H: = 40.0
const FS: = 12.0
const LH: = 18.6
const LINK: = Color("#7fb2ff")
const SHIELD: = Color(4.0 / 255.0, 6.0 / 255.0, 10.0 / 255.0, 0.38)

var root = null
var k: = 2.0
var selected = null
var sent_log: Array = []
var fetch_enabled: = true
static var entries = null
static var _index_state: = 0
static var _files: = {}
static var _file_loading: = {}
static var _auto_done: = false
static var cfg_path: = CFG
var _css: = Vector2(820, 360)
var _w: = MAX_W
var _h: = 348.0
var _win: = Rect2()
var _list_scroll: Scroll = Scroll.new()
var _pane_scroll: Scroll = Scroll.new()
var _list_view: Control
var _pane_view: Control
var _items: Array = []
var _doc: = {}
var _press: = {}
var _down: = ""

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_list_view = _clip_child()
	_pane_view = _clip_child()
	_list_view.draw.connect(_draw_list)
	_pane_view.draw.connect(_draw_pane)
	set_process(false)
	get_viewport().size_changed.connect(_relayout)

func _clip_child() -> Control:
	var c: = Control.new()
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func open(_arg = null) -> void :
	if visible:
		return
	visible = true
	_relayout()
	await load_index()
	if not visible or not (entries is Array):
		return
	if not entries.is_empty():
		if selected == null or not entries.any( func(e): return e is Dictionary and e.get("id") == selected):
			selected = entries[0].get("id")
		mark_seen(int(entries[0].get("id", 0)))
	_relayout()
	_load_selected()

func close() -> void :
	if not visible:
		return
	visible = false
	_press = {}
	_down = ""
	set_process(false)
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func hides_hud() -> Array:
	return ["chat"]

func _has_point(_pt: Vector2) -> bool:
	return visible

func on_frame(t: String, _d) -> void :
	if t == "zone.init" and not _auto_done:
		_auto_done = true
		auto_check.call_deferred()


func auto_check() -> void :


	var p_m = get_tree().current_scene
	var p_t0: = Time.get_ticks_msec()
	while p_m != null and is_instance_valid(p_m) and p_m.has_method("p_still_covered") and p_m.p_still_covered() and Time.get_ticks_msec() - p_t0 < 180000:
		await get_tree().create_timer(0.5).timeout
		if not is_inside_tree():
			return
	await get_tree().create_timer(P_AUTO_AFTER_S).timeout
	if not is_inside_tree():
		return
	await load_index()
	var newest: = int(entries[0].get("id", 0)) if entries is Array and not entries.is_empty() and entries[0] is Dictionary else 0
	if newest <= 0:
		return
	var cf: = ConfigFile.new()
	var had: = cf.load(cfg_path) == OK
	if not had:
		mark_seen(newest)
		return
	if newest > int(cf.get_value("ui", "changelog_seen", 0)):
		if root != null and root.has_method("open_window"):
			root.open_window("changelog")
		else:
			open()
		mark_seen(newest)

static func seen_id() -> int:
	var cf: = ConfigFile.new()
	if cf.load(cfg_path) != OK:
		return 0
	return int(cf.get_value("ui", "changelog_seen", 0))

static func mark_seen(id: int) -> void :
	var cf: = ConfigFile.new()
	cf.load(cfg_path)
	cf.set_value("ui", "changelog_seen", id)
	cf.save(cfg_path)


func load_index() -> void :
	if _index_state == 2:
		return
	if _index_state == 1:
		while _index_state == 1:
			await get_tree().process_frame
		return
	_index_state = 1
	var txt = null
	if fetch_enabled:
		txt = await _get_text("index.json")
	var j = JSON.parse_string(txt) if txt is String and txt != "" else null
	if not (j is Dictionary) and FileAccess.file_exists(LOCAL_DIR + "index.json"):
		j = JSON.parse_string(FileAccess.get_file_as_string(LOCAL_DIR + "index.json"))
	entries = j.entries if j is Dictionary and j.get("entries") is Array else []
	_index_state = 2

static func set_index(j) -> void :
	entries = j.entries if j is Dictionary and j.get("entries") is Array else []
	_index_state = 2

func entry(id) -> Dictionary:
	if entries is Array:
		for e in entries:
			if e is Dictionary and e.get("id") == id:
				return e
	return {}

static func file_of(e: Dictionary) -> String:
	var f = e.get("files")
	if f is Dictionary:
		return str(f.get("en", "")) if f.get("en") != null else ""
	return ""

static func title_of(e: Dictionary) -> String:
	var t = e.get("title")
	if t is Dictionary:
		return str(t.get("en", ""))
	return str(t) if t != null else ""

func _load_selected() -> void :
	var f: = file_of(entry(selected))
	if f == "" or _files.has(f) or _file_loading.has(f):
		return
	_file_loading[f] = true
	var txt = null
	if fetch_enabled:
		txt = await _get_text(f)
	if not (txt is String) and FileAccess.file_exists(LOCAL_DIR + f):
		txt = FileAccess.get_file_as_string(LOCAL_DIR + f)
	_files[f] = txt if txt is String else ""
	_file_loading.erase(f)
	if visible:
		_relayout()

func _get_text(name_s: String):
	if name_s.contains("/") or name_s.contains(".."):
		return null
	var req: = HTTPRequest.new()
	req.timeout = 8.0
	add_child(req)
	var net: = get_node_or_null("/root/Net")
	var base: String = str(net.origin) if net != null and net.get("origin") != null else BASE_URL
	if req.request(base + "/assets/changelog/" + name_s, PackedStringArray(["Cache-Control: no-cache"])) != OK:
		req.queue_free()
		return null
	var res: Array = await req.request_completed
	req.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS or int(res[1]) != 200:
		return null
	return (res[3] as PackedByteArray).get_string_from_utf8()

func select(id) -> void :
	if selected == id:
		return
	selected = id
	_pane_scroll.reset()
	_relayout()
	_load_selected()


func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	_css = get_viewport_rect().size / k
	_w = minf(MAX_W, _css.x * 0.96)
	_h = minf(MAX_H, _css.y - 12.0)
	var x: = maxf(4.0, roundf((_css.x - _w) * 0.5))
	var y: = maxf(4.0, roundf((_css.y - _h) * 0.5))
	_win = Rect2(x * k, y * k, _w * k, _h * k)
	var lr: = list_rect()
	var pr: = pane_rect()
	_list_view.position = _win.position + lr.position * k
	_list_view.size = lr.size * k
	_pane_view.position = _win.position + pr.position * k
	_pane_view.size = pr.size * k
	_layout_list(lr.size.x)
	_layout_doc(pr.size.x - 10.0)
	_list_scroll.set_extent(_items.back().y + _items.back().h + 4.0 if not _items.is_empty() else 0.0, lr.size.y)
	_pane_scroll.set_extent(float(_doc.get("h", 0.0)) + 8.0, pr.size.y)
	queue_redraw()
	_list_view.queue_redraw()
	_pane_view.queue_redraw()

func body_rect() -> Rect2:
	return Rect2(12.0, 6.0 + TITLE_H + 8.0, _w - 24.0, _h - (6.0 + TITLE_H + 8.0) - 10.0)

func list_rect() -> Rect2:
	var b: = body_rect()
	var lw: = maxf(130.0, b.size.x * 0.32)
	return Rect2(b.position, Vector2(lw - 8.0, b.size.y))

func pane_rect() -> Rect2:
	var b: = body_rect()
	var lw: = maxf(130.0, b.size.x * 0.32)
	return Rect2(b.position.x + lw + 12.0, b.position.y, b.size.x - lw - 12.0, b.size.y)

func close_rect() -> Rect2:
	return Rect2(_w - 8.0 - 38.0, 9.0, 38.0, 34.0)

func _layout_list(width: float) -> void :
	_items = []
	if not (entries is Array):
		return
	var y: = 0.0
	for e in entries:
		if not (e is Dictionary):
			continue
		var lines: = wrap_plain(title_of(e), 12.5, 500, width - 14.0)
		var h: = 5.0 + 14.0 + 1.0 + lines.size() * 16.0 + 5.0
		_items.append({"id": e.get("id"), "y": y, "h": h, "date": str(e.get("date", "")), "lines": lines})
		y += h + 2.0

func _layout_doc(width: float) -> void :
	var f: = file_of(entry(selected))
	var key: = "%s|%d|%s" % [f, int(width * 10.0), str(_files.has(f))]
	if _doc.get("key", "") == key:
		return
	_doc = {"key": key, "lines": [], "h": 0.0}
	if f == "" or not _files.has(f):
		return
	var lay: = layout_markdown(str(_files[f]), width)
	_doc.lines = lay.lines
	_doc.h = lay.h

func _hit(pos: Vector2) -> Dictionary:
	if p409_close_tap().has_point((pos - _win.position) / k):
		return {"id": "close"}
	if not _win.has_point(pos):
		return {"id": "backdrop"}
	var p: = (pos - _win.position) / k
	var lr: = list_rect()
	if lr.has_point(p):
		var q: = p.y - lr.position.y + _list_scroll.offset
		for it in _items:
			if q >= it.y and q < it.y + it.h:
				return {"id": "item", "arg": it.id, "area": "list"}
		return {"id": "", "area": "list"}
	if pane_rect().has_point(p):
		return {"id": "", "area": "pane"}
	return {"id": "panel"}



func layout_markdown(md: String, width: float) -> Dictionary:
	var blocks: = parse_blocks(md)
	var lines: Array = []
	var y: = 0.0
	var first: = true
	for b in blocks:
		var size: = FS
		var col: = UiTheme.TEXT
		var weight: = 400
		var mt: = 6.0
		var mb: = 6.0
		var indent: = 0.0
		var lh: = LH
		match str(b.type):
			"h":
				var lv: = int(b.level)
				size = 13.0 if lv <= 2 else 12.0
				col = UiTheme.TEXT if lv <= 2 else UiTheme.TEXT_DIM
				weight = 700
				mt = 12.0 if lv <= 2 else 10.0
				mb = 4.0 if lv <= 2 else 3.0
				lh = size * 1.55
			"li":
				indent = 18.0
				mt = 2.0
				mb = 2.0
				if bool(b.get("first", false)):
					mt = 4.0 + 2.0
				if bool(b.get("last", false)):
					mb = 8.0 + 2.0
			"hr":
				y += (0.0 if first else 6.0)
				lines.append({"y": y, "hr": true, "runs": []})
				y += 7.0
				first = false
				continue
		if first:
			mt = 0.0
		y += mt
		var runs: = parse_inline(str(b.text))
		var wl: = wrap_runs(runs, size, col, weight, width - indent)
		for li in wl.size():
			var line: Dictionary = {"y": y, "x0": indent, "runs": wl[li], "lh": lh, "size": size}
			if li == 0 and str(b.type) == "li":
				line["bullet"] = str(b.get("marker", "•"))
			lines.append(line)
			y += lh
		y += mb
		first = false
	return {"lines": lines, "h": y}

static func parse_blocks(md: String) -> Array:
	var out: Array = []
	var para: = ""
	var cur_li = null
	for raw in md.replace("\r\n", "\n").split("\n"):
		var line: String = raw
		var t: = line.strip_edges()
		var hm: = RegEx.create_from_string("^(#{1,6})\\s+(.*)$").search(t)
		var lm: = RegEx.create_from_string("^([-*+]|\\d+[.)])\\s+(.*)$").search(t)
		var is_hr: = RegEx.create_from_string("^(-{3,}|\\*{3,}|_{3,})$").search(t) != null
		if t == "":
			if para != "":
				out.append({"type": "p", "text": para});para = ""
			cur_li = null
			continue
		if hm != null and not (cur_li != null and line.begins_with("  ")):
			if para != "":
				out.append({"type": "p", "text": para});para = ""
			cur_li = null
			out.append({"type": "h", "level": hm.get_string(1).length(), "text": hm.get_string(2)})
			continue
		if is_hr and cur_li == null and para == "":
			out.append({"type": "hr", "text": ""})
			continue
		if lm != null:
			if para != "":
				out.append({"type": "p", "text": para});para = ""
			var mk: = lm.get_string(1)
			cur_li = {"type": "li", "text": lm.get_string(2), "marker": "•" if not mk[0].is_valid_int() else mk.replace(")", ".")}
			out.append(cur_li)
			continue
		if cur_li != null:
			cur_li.text = str(cur_li.text) + " " + t
			continue
		para = t if para == "" else para + " " + t
	if para != "":
		out.append({"type": "p", "text": para})

	for i in out.size():
		if out[i].type == "li":
			out[i]["first"] = i == 0 or out[i - 1].type != "li"
			out[i]["last"] = i == out.size() - 1 or out[i + 1].type != "li"
	return out


static func parse_inline(s: String) -> Array:
	var runs: Array = []
	var bold: = false
	var buf: = ""
	var i: = 0
	var n: = s.length()
	var flush: = func(r: Array, b: String, bo: bool) -> void :
		if b != "":
			r.append({"text": b, "bold": bo, "code": false, "link": false})
	while i < n:
		var c: = s[i]
		if c == "\\" and i + 1 < n:
			buf += s[i + 1];i += 2;continue
		if c == "*" and i + 1 < n and s[i + 1] == "*":
			flush.call(runs, buf, bold);buf = ""
			bold = not bold
			i += 2
			continue
		if c == "`":
			var j: = s.find("`", i + 1)
			if j > i:
				flush.call(runs, buf, bold);buf = ""
				runs.append({"text": s.substr(i + 1, j - i - 1), "bold": false, "code": true, "link": false})
				i = j + 1
				continue
		if c == "[":
			var m: = RegEx.create_from_string("^\\[([^\\]]*)\\]\\(([^)]*)\\)").search(s.substr(i))
			if m != null:
				flush.call(runs, buf, bold);buf = ""
				runs.append({"text": m.get_string(1), "bold": bold, "code": false, "link": true})
				i += m.get_string(0).length()
				continue
		if (c == "*" or c == "_") and (i == 0 or s[i - 1] == " " or i + 1 >= n or s[i + 1] == " " or s[i + 1] in ".,;:!?)"):

			var is_open: = i + 1 < n and s[i + 1] != " "
			var is_close: = i > 0 and s[i - 1] != " "
			if is_open or is_close:
				i += 1
				continue
		buf += c
		i += 1
	flush.call(runs, buf, bold)
	return runs


func wrap_runs(runs: Array, size: float, col: Color, weight: int, width: float) -> Array:
	var words: Array = []
	for r in runs:
		var parts: PackedStringArray = str(r.text).split(" ")
		for pi in parts.size():
			var sp: bool = pi > 0 or (str(r.text).begins_with(" "))
			if parts[pi] == "":
				if pi > 0 and not words.is_empty():
					words.back()[5] = true
				continue
			words.append([parts[pi], bool(r.bold), bool(r.code), bool(r.link), sp, false])
	var lines: Array = []
	var line: Array = []
	var x: = 0.0
	var space: = _tw(" ", size, weight)
	for wi in words.size():
		var w: Array = words[wi]
		var wt: = 700 if w[1] else weight
		var ww: = _tw(str(w[0]), size, wt) + (8.0 if w[2] else 0.0)
		var gap: = space if ( not line.is_empty() and (bool(w[4]) or bool(words[wi - 1][5]))) else 0.0
		if not line.is_empty() and x + gap + ww > width:
			lines.append(line)
			line = []
			x = 0.0
			gap = 0.0
		var c: Color = LINK if w[3] else (Color(1, 1, 1) if w[1] and col == UiTheme.TEXT else col)
		line.append([x + gap, str(w[0]), size, c, wt, bool(w[2])])
		x += gap + ww
	if not line.is_empty():
		lines.append(line)
	return lines

func wrap_plain(s: String, size: float, weight: int, width: float) -> Array:
	var out: Array = []
	var cur: = ""
	for word in s.split(" ", false):
		var t: = word if cur == "" else cur + " " + word
		if cur != "" and _tw(t, size, weight) > width:
			out.append(cur)
			cur = word
		else:
			cur = t
	if cur != "":
		out.append(cur)
	return out


func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouseButton:
		if ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var dy: = - LH * 3.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else LH * 3.0
			var p: Vector2 = (ev.position - _win.position) / k
			if list_rect().has_point(p):
				if _list_scroll.wheel(dy): _list_view.queue_redraw()
			elif _pane_scroll.wheel(dy):
				_pane_view.queue_redraw()
		accept_event()
		return
	if ev is InputEventMouse:
		accept_event()
		return
	if ev is InputEventScreenTouch:
		accept_event()
		if ev.pressed:
			if not _press.is_empty():
				return
			var h: = _hit(ev.position)
			_press = {"idx": ev.index, "hit": h, "area": str(h.get("area", ""))}
			_down = "%s|%s" % [h.id, str(h.get("arg", ""))]
			var sc = _scroller(_press.area)
			if sc != null:
				sc.press(ev.position.y / k)
			queue_redraw()
			_list_view.queue_redraw()
		elif not _press.is_empty() and int(_press.idx) == ev.index:
			var pr: = _press
			_press = {}
			_down = ""
			var sc = _scroller(pr.area)
			var scrolled: bool = sc != null and sc.dragging
			if sc != null:
				sc.release()
			set_process(_list_scroll.active() or _pane_scroll.active())
			queue_redraw()
			_list_view.queue_redraw()
			if scrolled:
				return
			var h: = _hit(ev.position)
			if h.id != pr.hit.id or str(h.get("arg", "")) != str(pr.hit.get("arg", "")):
				return
			match str(h.id):
				"backdrop", "close": close()
				"item": select(h.arg)
	elif ev is InputEventScreenDrag:
		accept_event()
		if _press.is_empty() or int(_press.idx) != ev.index:
			return
		var sc = _scroller(_press.area)
		if sc != null and sc.drag(ev.position.y / k):
			if _down != "":
				_down = ""
				_list_view.queue_redraw()
			set_process(true)
			(_list_view if _press.area == "list" else _pane_view).queue_redraw()

func _scroller(area: String):
	match area:
		"list": return _list_scroll
		"pane": return _pane_scroll
	return null

func _process(dt: float) -> void :
	if _list_scroll.step(dt): _list_view.queue_redraw()
	if _pane_scroll.step(dt): _pane_view.queue_redraw()
	if not (_list_scroll.active() or _pane_scroll.active()):
		set_process(false)

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


func _tw(s: String, size: float, weight: = 400) -> float:
	return UiTheme.text_w(s, size * k, weight) / k

func _txt(ci: CanvasItem, origin: Vector2, pos: Vector2, s: String, size: float, col: Color, weight: = 400, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(ci, origin + pos * k, s, size * k, col, weight, align, width * k if width > 0.0 else -1.0)

func _box(r: Rect2, radius: float, fill: Color, border: = Color(0, 0, 0, 0)) -> void :
	UiTheme.rrect(self, Rect2(_win.position + r.position * k, r.size * k), radius * k, fill, border, maxf(1.0, 0.5 * k) if border.a > 0.0 else 0.0)

func _draw() -> void :
	var o: = _win.position
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), SHIELD)
	if not load("res://scripts/ui/hd_ui.gd").panel_bg(self, Rect2(_win.position, Vector2(_w, _h) * k), k):
		_box(Rect2(0, 0, _w, _h), 10.0, UiTheme.BG, Color(1, 1, 1, 0.3))
	if load("res://scripts/ui/orig_skin.gd").tex("common/com_button") == null:
		_box(Rect2(8, 6, _w - 16.0, TITLE_H), 8.0, Color(0.04, 0.043, 0.05, 0.88), Color(1, 1, 1, 0.3))
	var ic: Texture2D = load("res://scripts/ui/orig_skin.gd").small("res://assets/ui/menu/changelog.png", int(round(20.0 * k)))
	if ic:
		draw_texture_rect(ic, Rect2(o + Vector2(18, 6 + (TITLE_H - 20.0) * 0.5) * k, Vector2(20, 20) * k), false)
	_txt(self, o, Vector2(46, 6 + TITLE_H * 0.5 + 14.0 * 0.36), "Changelog", 14.0, UiTheme.TEXT, 700)
	var cr: = close_rect()
	var cx: Texture2D = load("res://scripts/ui/orig_skin.gd").tex("common/com_windowclose_press" if _down == "close|" else "common/com_windowclose")
	if cx != null:
		var cs: = minf(cr.size.x, cr.size.y) * 0.66
		draw_texture_rect(cx, Rect2(o + (cr.position + cr.size * 0.5) * k - Vector2(cs, cs) * 0.5 * k, Vector2(cs, cs) * k), false)
	else:
		_box(cr, 4.0, Color(0.2, 0.2, 0.22, 0.95) if _down == "close|" else Color(0.1, 0.102, 0.11, 0.95), Color(1, 1, 1, 0.3))
		_txt(self, o, Vector2(cr.position.x, cr.position.y + cr.size.y * 0.5 + 15.0 * 0.36), "✕", 15.0, UiTheme.TEXT_DIM, 400, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
	if load("res://scripts/ui/orig_skin.gd").p409_debug:
		load("res://scripts/ui/orig_skin.gd").dash_rect(self, _r409(p409_close_tap()), k)
	var b: = body_rect()
	if entries == null or _index_state != 2:
		_txt(self, o, b.position + Vector2(2, 8.0 + 12.0), "Loading…", 12.0, UiTheme.TEXT_DIM)
		return
	if (entries as Array).is_empty():
		_txt(self, o, b.position + Vector2(2, 8.0 + 12.0), "Couldn't load the changelog.", 12.0, UiTheme.TEXT_DIM)
		return
	var lr: = list_rect()
	draw_rect(Rect2(o + Vector2(lr.end.x + 7.5, lr.position.y) * k, Vector2(maxf(1.0, 0.5 * k), lr.size.y * k)), UiTheme.LINE_SOFT)

func _draw_list() -> void :
	if not (entries is Array) or _index_state != 2:
		return
	var lr: = list_rect()
	var origin: = Vector2(0, - _list_scroll.offset * k)
	for it in _items:
		if it.y + it.h < _list_scroll.offset or it.y > _list_scroll.offset + lr.size.y:
			continue
		var on: bool = it.id == selected
		var dn: = _down == "item|%s" % str(it.id)
		if on or dn:
			load("res://scripts/ui/npc_talk.gd").bar(_list_view, Rect2(origin + Vector2(0, it.y) * k, Vector2(lr.size.x, it.h) * k), on)
		_txt(_list_view, origin, Vector2(7.0, it.y + 5.0 + 11.0), str(it.date), 11.0, UiTheme.TEXT_DIM)
		for li in (it.lines as Array).size():
			_txt(_list_view, origin, Vector2(7.0, it.y + 5.0 + 14.0 + 1.0 + li * 16.0 + 12.5), str(it.lines[li]), 12.5, UiTheme.TEXT if on else Color(UiTheme.TEXT, 0.9), 600 if on else 400)
	_thumb(_list_view, _list_scroll, lr.size)

func _draw_pane() -> void :
	if not (entries is Array) or _index_state != 2 or (entries as Array).is_empty():
		return
	var pr: = pane_rect()
	var f: = file_of(entry(selected))
	if f == "" or not _files.has(f):
		_txt(_pane_view, Vector2.ZERO, Vector2(2, 8.0 + 12.0), "Loading…", 12.0, UiTheme.TEXT_DIM)
		return
	var origin: = Vector2(2.0 * k, - _pane_scroll.offset * k)
	var top: = _pane_scroll.offset - 20.0
	var bottom: = _pane_scroll.offset + pr.size.y + 20.0
	for line in _doc.get("lines", []):
		var ly: float = line.y
		if ly < top or ly > bottom:
			continue
		if line.get("hr", false):
			_pane_view.draw_rect(Rect2(origin + Vector2(0, ly + 3.0) * k, Vector2((pr.size.x - 12.0) * k, maxf(1.0, 0.5 * k))), UiTheme.LINE_SOFT)
			continue
		var size: float = line.size
		var by: float = ly + float(line.lh) * 0.5 + size * 0.36
		var x0: float = line.x0
		if line.has("bullet"):
			var bl: = str(line.bullet)
			if bl == "•":
				_pane_view.draw_circle(origin + Vector2(x0 - 9.0, ly + float(line.lh) * 0.5) * k, 1.7 * k, UiTheme.TEXT_DIM)
			else:
				_txt(_pane_view, origin, Vector2(x0 - 4.0 - _tw(bl, size), by), bl, size, UiTheme.TEXT_DIM)
		for r in line.runs:
			var x: float = x0 + float(r[0])
			if r[5]:
				var cw: = _tw(str(r[1]), size, int(r[4])) + 8.0
				UiTheme.rrect(_pane_view, Rect2(origin + Vector2(x, ly + 2.0) * k, Vector2(cw, float(line.lh) - 4.0) * k), 3.0 * k, Color(1, 1, 1, 0.08))
				x += 4.0
			_txt(_pane_view, origin, Vector2(x, by), str(r[1]), size, r[3], int(r[4]))
	_thumb(_pane_view, _pane_scroll, pr.size)

func _thumb(ci: CanvasItem, sc, sz: Vector2) -> void :
	if not sc.can_scroll():
		return
	var track: float = sz.y - 6.0
	var th: float = maxf(16.0, track * sz.y / sc.content)
	var ty: float = 3.0 + (track - th) * (sc.offset / sc.max_offset())
	UiTheme.rrect(ci, Rect2(Vector2(sz.x - 3.0, ty) * k, Vector2(2.5, th) * k), 1.25 * k, Color(1, 1, 1, 0.28))




func p409_close_tap() -> Rect2:
	var cr: = close_rect()
	var cs: = minf(cr.size.x, cr.size.y) * 0.66
	var xr: = Rect2(cr.get_center() - Vector2(cs, cs) * 0.5, Vector2(cs, cs))
	return cr.grow(3.0).merge(load("res://scripts/ui/orig_skin.gd").close_tap(xr, 1.0))

func _r409(r: Rect2) -> Rect2:
	return Rect2(_win.position + r.position * k, r.size * k)

const P_AUTO_AFTER_S: = 12.0
