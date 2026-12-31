extends Control














































signal closed
signal _answered(r: Dictionary)

const Scroll: = preload("res://scripts/ui/mall_scroll.gd")
const Db: = preload("res://scripts/ui/item_db.gd")
const FALLBACK: = "res://data/mall_catalog.json"

const API: = "/api/v1/public/mall?client=godot"
const COIN: = "res://assets/icons/silk_gold.png"
const BASE_URL: = "https://sro.elsaidy.org"
const WARN: = Color("#ff9b6a")
const OKC: = Color("#5dbb63")
const ARM: = Color(0.62, 0.2, 0.16)
const MML_TYPE_LABEL: = {"petScroll": "Pet Summon Scroll", "growthPetFlute": "Growth Pet Summon", "statReset": "Reset Scroll", 
	"masteryReset": "Reset Scroll", "repairHammer": "Utility", "bagExpand": "Expansion", "storageExpand": "Expansion", 
	"carrierExpand": "Expansion", "professionScroll": "Profession Scroll", "auctioneer": "Service", "reviveScroll": "Resurrection"}
const SUB_LABEL: = {"avatarDress": "Dress", "avatarHat": "Hat", "avatarAttach": "Accessory"}

const TAB_ICONS: = {
	"avatars": "<path d=\"M12 3c-4 0-7 2.6-7 6.5V14l3 3.5h8L19 14V9.5C19 5.6 16 3 12 3z\"/><path d=\"M8.5 11h2.5M13 11h2.5M12 11v5\"/>", 
	"pets": "<circle cx=\"6.8\" cy=\"10\" r=\"1.7\"/><circle cx=\"10\" cy=\"6.5\" r=\"1.7\"/><circle cx=\"14\" cy=\"6.5\" r=\"1.7\"/><circle cx=\"17.2\" cy=\"10\" r=\"1.7\"/><path d=\"M12 11.5c-3 0-5.3 3-5.3 5.3 0 1.7 1.3 2.6 2.9 2.4 1-.1 1.5-.6 2.4-.6s1.4.5 2.4.6c1.6.2 2.9-.7 2.9-2.4 0-2.3-2.3-5.3-5.3-5.3z\"/>", 
	"premium": "<path d=\"M4 17 3 8l5 4 4-7 4 7 5-4-1 9z\"/><path d=\"M4 20h16\"/>", 
	"character": "<path d=\"M7 4h11a2 2 0 0 1 0 4H7\"/><path d=\"M7 4a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8\"/><path d=\"M9 12h6M9 15h4\"/>", 
	"economic": "<path d=\"M9 3.5h6L13.5 7h-3z\"/><path d=\"M10.5 7C6 9 4.5 13 5 16c.4 2.5 2.6 4 7 4s6.6-1.5 7-4c.5-3-1-7-5.5-9\"/><path d=\"M13.6 11.4h-2.3a1.3 1.3 0 0 0 0 2.6h1.4a1.3 1.3 0 0 1 0 2.6h-2.4M12 10.4v1M12 16.6v1\"/>", 
	"devil": "<path d=\"M6 4l2.5 4.5M18 4l-2.5 4.5\"/><path d=\"M12 21c-4 0-6.5-2.6-6.5-6.3C5.5 10.5 8.4 8 12 8s6.5 2.5 6.5 6.7C18.5 18.4 16 21 12 21z\"/><path d=\"M9.3 13.5l1.7.8M14.7 13.5l-1.7.8M10 17.3h4\"/>", 
	"chest": "<rect x=\"3\" y=\"9\" width=\"18\" height=\"11\" rx=\"1\"/><path d=\"M3 9l2-4h14l2 4M12 9v4M10.5 13h3\"/>", 
}

const EMBLEM_SVG: = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 64 64\" width=\"64\" height=\"64\"><defs><linearGradient id=\"g\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\"><stop offset=\"0\" stop-color=\"#ffffff\"/><stop offset=\".48\" stop-color=\"#c9cbd1\"/><stop offset=\"1\" stop-color=\"#6d7077\"/></linearGradient></defs><circle cx=\"32\" cy=\"32\" r=\"29.5\" fill=\"#0b0c0e\" stroke=\"url(#g)\" stroke-width=\"2.4\"/><circle cx=\"32\" cy=\"32\" r=\"25\" fill=\"none\" stroke=\"#55585e\" stroke-width=\"1\" stroke-dasharray=\"1.5 3\"/><path d=\"M11 38c4-9 12-15 22-16\" fill=\"none\" stroke=\"#45484e\" stroke-width=\"1.4\"/><path d=\"M53 26c-4 9-12 15-22 16\" fill=\"none\" stroke=\"#45484e\" stroke-width=\"1.4\"/><path d=\"M25 13h20l-5 5h-3v21c0 7.5-5.3 12.5-12.5 12.5-4.2 0-7.4-2-8.6-5.3l5.4-2.2c.9 2 2.1 3 3.9 3 3 0 5-2.2 5-6.3V18h-5z\" fill=\"url(#g)\"/><path d=\"M40 18l6-6\" stroke=\"#ffffff\" stroke-width=\"1.2\"/></svg>"

var root = null
var k: = 2.0

var tab: = 0
var sub: = "all"
var sel = null
var qty: = 1
var confirm_until: = 0.0
var busy: = ""
var cat = null
var _cat_at: = -1000000000000.0
var _fetching: = false
var _fallback = null
var units: = NAN
var me: = {"gender": "male", "premiumTier": null, "premiumExpiresAt": null, "name": ""}
var sent_log: Array = []
var toasts: Array = []
var fetch_enabled: = true
var _wait: = {}
var _wait_seq: = 0
var _toast: = ""
var _toast_kind: = ""
var _toast_seq: = 0

var _css: = Vector2(820, 360)
var _short: = true
var _narrow: = false
var R: = {}
var _tab_rects: Array = []
var _sub_rects: Array = []
var _cols: = 4
var _cw: = 120.0
var _ch: = 120.0
var _grid_scroll: Scroll = Scroll.new()
var _det_scroll: Scroll = Scroll.new()
var _tab_scroll: Scroll = Scroll.new()
var _det_hits: Array = []
var _det_content_h: = 0.0

var _press: = {}
var _down: = ""

var _tabs_view: Control
var _grid_view: Control
var _det_view: Control
static var _tex_cache: = {}
var _wrap_cache: = {}

func _ready() -> void :
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	for n in ["_tabs_view", "_grid_view", "_det_view"]:
		var c: = Control.new()
		c.clip_contents = true
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		set(n, c)
	_tabs_view.draw.connect(_draw_tabs)
	_grid_view.draw.connect(_draw_grid)
	_det_view.draw.connect(_draw_detail)
	set_process(false)
	get_viewport().size_changed.connect(_relayout)


func open(_arg = null) -> void :
	if visible:
		_redraw()
		return
	sel = null
	p190_gender = ""
	qty = 1
	confirm_until = 0.0
	_seed_from_main()
	visible = true
	_send("exch.open", {})
	p_pv_open()
	p350_retry(0)
	_fetch()
	_grid_scroll.reset()
	_det_scroll.reset()
	_relayout()

func close() -> void :
	if not visible:
		return
	visible = false
	confirm_until = 0.0
	_press = {}
	_down = ""
	set_process(false)
	p_pv_free()
	_send("exch.close", {})
	closed.emit()

func covers(_pos: Vector2) -> bool:
	return visible

func hides_hud() -> Array:
	return ["joy", "combat", "chat", "exp"]

func _has_point(_pt: Vector2) -> bool:
	return visible

func on_frame(t: String, d) -> void :
	match t:
		"exch.wallet":
			if d is Dictionary and p350_num(d.get("jadeUnits")) != null:
				units = float(p350_num(d.jadeUnits))
				_redraw()
			elif d is Dictionary and d.has("jadeLockedUnits") and not d.has("jadeUnits"):
				units = 0.0
				_redraw()
		"giftsilk.balance":
			_redraw()
		"sys.notice":
			if not _wait.is_empty() and d is Dictionary:
				var key: = str(d.get("key", ""))
				if (_wait.kind == "item" and key == "sys.mall.bought") or (_wait.kind == "premium" and key == "sys.premium.activated"):
					_done(true, d)
		"err":
			if not _wait.is_empty():
				_done(false, d if d is Dictionary else {})
		"premium.update":
			if d is Dictionary:
				me.premiumTier = d.get("tier")
				me.premiumExpiresAt = d.get("expiresAt")
				_redraw()
		"zone.init":
			if d is Dictionary and d.get("self") is Dictionary:
				_seed(d.self)

func _seed_from_main() -> void :
	var m = root.main if root != null and root.get("main") != null else null
	if m != null and m.get("self_info") is Dictionary and not (m.self_info as Dictionary).is_empty():
		_seed(m.self_info)

func _seed(s: Dictionary) -> void :
	me.gender = gender_of(s, str(me.gender))
	if s.get("name") != null:
		me.name = str(s.name)
	if s.has("premiumTier"):
		me.premiumTier = s.premiumTier
	if s.has("premiumExpiresAt"):
		me.premiumExpiresAt = s.premiumExpiresAt


static func gender_of(s: Dictionary, dflt: String) -> String:

	var ur0 = UiRoot.instance
	var se0 = ur0.main.get("self_ent") if ur0 != null and ur0.main != null else null
	if se0 != null and is_instance_valid(se0) and se0.get("chr") != null:
		return "female" if bool(se0.chr.female) else "male"
	if s.get("gender") != null and str(s.gender) != "":
		return str(s.gender)
	var st = s.get("style")
	if st == null and s.get("appearance") is Dictionary:
		st = s.appearance.get("style")
	if st != null and str(st) != "":
		return "female" if str(st).contains("woman") else "male"
	var ur = UiRoot.instance
	var se = ur.main.get("self_ent") if ur != null and ur.main != null else null
	if se != null and is_instance_valid(se) and se.get("chr") != null:
		return "female" if bool(se.chr.female) else "male"
	return dflt

func _other_gender(d: Dictionary) -> bool:
	var mine: = "female" if str(me.gender) == "female" else "male"
	if d.get("gender") != null and str(d.gender) != "":
		return str(d.gender) != mine
	if d.get("visuals") is Dictionary and not (d.visuals as Dictionary).is_empty():
		return not (d.visuals as Dictionary).has(mine)
	return false


func catalog() -> Dictionary:
	if cat is Dictionary:
		return cat
	if p180_cached():
		return cat
	if fetch_enabled and (_fetching or not _p180_failed):
		return P180_EMPTY
	if _fallback == null:
		_fallback = {"tabs": [], "defs": {}, "premium": [], "embedded": true}
		if FileAccess.file_exists(FALLBACK):
			var j = JSON.parse_string(FileAccess.get_file_as_string(FALLBACK))
			if j is Dictionary and j.get("tabs") is Array:
				_fallback = j
				_fallback["embedded"] = true
				p213_no_local_pets(_fallback)
				_p19h_split(_fallback)
	return _fallback



static func devil_hidden(item_id: String) -> bool:
	return item_id.begins_with("devil_spirit_") and (item_id.contains("_yellow_") or item_id.contains("_blue_") or item_id == "devil_spirit_extension")

func set_catalog(j: Dictionary) -> void :
	if j.get("tabs") is Array:
		for t in j.tabs:
			if t is Dictionary and t.get("items") is Array:
				t.items = (t.items as Array).filter( func(e): return not (e is Dictionary and devil_hidden(str(e.get("itemId", "")))))
		_p19h_split(j)
		cat = j
		_cat_at = Time.get_ticks_msec()
		p180_save(j)
		if visible:
			_relayout()

func _fetch() -> void :
	if not fetch_enabled or _fetching or Time.get_ticks_msec() - _cat_at < 15000.0:
		return
	_fetching = true
	var req: = HTTPRequest.new()
	req.timeout = 6.0
	add_child(req)
	var net: = get_node_or_null("/root/Net")
	var base: String = str(net.origin) if net != null and net.get("origin") != null else BASE_URL
	if req.request(base + API, PackedStringArray(["Accept: application/json", "Cache-Control: no-store"])) != OK:
		req.queue_free()
		_fetching = false
		return
	var res: Array = await req.request_completed
	req.queue_free()
	_fetching = false
	if int(res[0]) == HTTPRequest.RESULT_SUCCESS and int(res[1]) == 200:
		var j = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
		if j is Dictionary:
			set_catalog(j)
	if not (cat is Dictionary):
		_p180_failed = true
		if visible:
			_relayout()

func tabs() -> Array:
	var t = catalog().get("tabs")
	return t if t is Array else []

func cur_tab() -> Dictionary:
	var ts: = tabs()
	if tab >= ts.size():
		tab = 0
	return ts[tab] if tab < ts.size() and ts[tab] is Dictionary else {}


static func is_premium_tab(t: Dictionary) -> bool:
	var n: = str(t.get("name", "")).to_lower().strip_edges() if not t.is_empty() else ""
	if t.get("items") is Array and not (t.items as Array).is_empty():
		return false
	return n.begins_with("premium") and not n.contains("devil")

func mdef(item_id: String) -> Dictionary:
	var d: = Db.def(item_id)
	if not d.is_empty():
		if d.get("p183") is Dictionary and p190_view_gender().begins_with("f") and str(d.p183.get("nameF", "")) != "":
			d = d.duplicate()
			d["name"] = str(d.p183.nameF)
		return d
	var defs = catalog().get("defs")
	if defs is Dictionary and defs.get(item_id) is Dictionary:
		return defs[item_id]
	return {}

func subs(t: Dictionary) -> Array:
	var p188: = p188_degree_subs(t)
	if not p188.is_empty():
		return p188
	var seen: = {}
	for s in t.get("items", []):
		if not (s is Dictionary):
			continue
		var d: = mdef(str(s.get("itemId", "")))
		if str(d.get("type", "")) == "avatar" and SUB_LABEL.has(str(d.get("slot", ""))):
			seen[str(d.slot)] = true
	if seen.size() < 2:
		return []
	var out: Array = []
	for kk in ["avatarDress", "avatarHat", "avatarAttach"]:
		if seen.has(kk):
			out.append([kk, SUB_LABEL[kk]])
	if not seen.has(sub):
		sub = str(out[0][0])
	return out

func items() -> Array:
	var t: = cur_tab()
	subs(t)
	if is_premium_tab(t):
		return []
	var out: Array = []
	for s in t.get("items", []):
		if not (s is Dictionary):
			continue
		if sub.begins_with("srv:"):
			var p308_sub: = str(s.get("sub", "")) if s.get("sub") != null else ""
			var p308_first: bool = t.get("subTabs") is Array and not (t.subTabs as Array).is_empty() and str(t.subTabs[0]) == sub.substr(4)
			if p308_sub != sub.substr(4) and not (p308_sub == "" and p308_first):
				continue
		elif sub.begins_with("deg:"):
			if int(mdef(str(s.get("itemId", ""))).get("degree", 0)) != int(sub.substr(4)):
				continue
		elif sub != "all" and str(mdef(str(s.get("itemId", ""))).get("slot", "")) != sub:
			continue



		out.append({"itemId": str(s.get("itemId", "")), "jade": _num(s.get("jade"), 0.0), "qty": maxf(1.0, _num(s.get("qty"), 1.0))})
	return out

func tiers() -> Array:
	if not is_premium_tab(cur_tab()):
		return []
	var p = catalog().get("premium")
	return p if p is Array else []

func sel_item() -> Dictionary:
	if sel == null:
		return {}
	for s in items():
		if s.itemId == str(sel):
			return s
	return {}

func sel_tier() -> Dictionary:
	if sel == null:
		return {}
	for t in tiers():
		if t is Dictionary and str(t.get("tier", "")) == str(sel):
			return t
	return {}

static func max_qty(d: Dictionary, entry: Dictionary) -> int:
	return 10 if int(d.get("stackMax", 1)) > 1 or float(entry.get("qty", 1)) > 1.0 else 1

static func kind_label(d: Dictionary, item_id: String) -> String:
	if d.is_empty():
		return ""
	if MML_TYPE_LABEL.has(str(d.get("type", ""))):
		return MML_TYPE_LABEL[str(d.type)]
	return Db.kind(d, item_id)

static func desc(d: Dictionary, item_id: String) -> String:
	if d.is_empty():
		return "Item details are unavailable."
	var t: = str(d.get("type", ""))
	match t:
		"avatar":
			var slot: = str(d.get("slot", ""))
			var part: = "headwear" if slot == "avatarHat" else ("accessory" if slot == "avatarAttach" else "outfit")
			return "Cosmetic avatar %s. Worn in the avatar slot over your equipment; it changes your look, not your gear." % part
		"petScroll": return "Summons a pick-up pet that follows you and collects dropped items."
		"growthPetFlute": return "Summons a growth pet that fights at your side and grows with experience."
		"statReset": return "Returns all spent stat points so you can distribute them again."
		"masteryReset": return "Returns spent mastery points so you can rebuild your masteries."
		"repairHammer": return "Repairs damaged equipment without visiting a blacksmith."
		"bagExpand": return "Expands your inventory with additional slots."
		"storageExpand": return "Expands your storage with additional slots."
		"carrierExpand": return "Expands your carrier capacity."
		"auctioneer": return "Required to put an item up on the Auctions board; one is used per listing."
		"reviveScroll": return "Use while dead to be resurrected on the spot. Not in events or after a PvP death; a refused scroll is not used up."
		"professionScroll":
			var p: = str(d.get("professionId", ""))
			if p != "":
				p = p.substr(0, 1).to_upper() + p.substr(1)
			return "Teaches the %s profession." % (p if p != "" else "selected")
		"consumable":
			var out: Array = []
			if _num(d.get("restoreHp"), 0.0) != 0.0: out.append("%s HP" % Db.num(_num(d.restoreHp, 0.0)))
			if _num(d.get("restoreMp"), 0.0) != 0.0: out.append("%s MP" % Db.num(_num(d.restoreMp, 0.0)))
			if _num(d.get("restoreHpPct"), 0.0) != 0.0: out.append("%s%% HP" % _js_num(d.restoreHpPct))
			if _num(d.get("restoreMpPct"), 0.0) != 0.0: out.append("%s%% MP" % _js_num(d.restoreMpPct))
			return "Restores %s." % " and ".join(PackedStringArray(out)) if not out.is_empty() else "Consumable item. Use it from your inventory."
	var kl: = kind_label(d, item_id)
	return kl if kl != "" else "Item Mall item."

func premium_state() -> Dictionary:
	var tier = me.premiumTier
	var days: = 0
	if me.premiumExpiresAt != null and _num(me.premiumExpiresAt, 0.0) > 0.0:
		days = maxi(0, ceili((_num(me.premiumExpiresAt, 0.0) - _now_ms()) / 86400000.0))
	return {"tier": tier if days > 0 and tier != null else null, "days": days}

static func silk(u: float) -> String:
	if is_nan(u) or is_inf(u):
		return "…"
	var iu: = int(round(u))
	if iu % 100 != 0:
		return "%s%s.%02d" % ["-" if iu < 0 else "", Db.num(absi(iu) / 100), absi(iu) % 100]
	return Db.num(u / 100.0)

static func err_text(d: Dictionary) -> String:
	var code: = str(d.get("code", "")) if d.get("code") != null else ""
	var key: = str(d.get("key", "")) if d.get("key") != null else ""
	if key.contains("expand.max"):
		return "Your inventory is already at its maximum size"
	if code == "ERR_NO_JADE":
		return "Not enough Silk"
	if key == "err.bag.full_qty" or (code == "ERR_BAG_FULL" and d.get("qty") != null):
		var qn = d.get("qty")
		if qn == null and d.get("params") is Dictionary:
			qn = (d.params as Dictionary).get("qty")
		return "Not enough free inventory space for %s items" % str(qn) if qn != null else "Not enough free inventory space"
	if code == "ERR_BAG_FULL":
		return "Not enough free inventory space"
	if code == "ERR_BUSY":
		return "Busy, please try again"
	return "Purchase refused (%s)" % (key if key != "" else (code if code != "" else "error"))

static func _num(v, dflt: float) -> float:
	return float(v) if (v is int or v is float) else dflt

static func _js_num(v) -> String:
	var f: = _num(v, 0.0)
	return str(int(f)) if is_equal_approx(f, roundf(f)) else str(f)

static func _now_ms() -> float:
	return Time.get_unix_time_from_system() * 1000.0


func action(act: String, arg = null) -> void :
	if act == "close":
		close()
		return
	if p57_action(act, arg):
		return
	if busy != "":
		return
	match act:
		"tab":
			tab = int(arg)
			sub = "all";sel = null;qty = 1;confirm_until = 0.0
			_grid_scroll.reset()
			_det_scroll.reset()
			_relayout()
			return
		"sub":
			if str(arg).begins_with("gen:"):
				p190_gender = str(arg).substr(4)
				_relayout()
				return
			sub = str(arg)
			sel = null;confirm_until = 0.0
			_grid_scroll.reset()
			_relayout()
			return
		"pick", "quick":
			var id: = str(arg)
			if sel == null or str(sel) != id:
				qty = 1
				_det_scroll.reset()
			sel = id
			confirm_until = _now_ms() + 5000.0 if act == "quick" else 0.0
			if act == "quick":
				_disarm_later()
		"unsel":
			sel = null;confirm_until = 0.0
		"qty-":
			qty = maxi(1, qty - 1);confirm_until = 0.0
		"qty+":
			qty += 1;confirm_until = 0.0
		"cancel":
			confirm_until = 0.0
		"buy":
			if confirm_until > _now_ms():
				buy()
				return
			confirm_until = _now_ms() + 5000.0
			_disarm_later()
	_redraw()

func _disarm_later() -> void :
	if not is_inside_tree():
		return
	get_tree().create_timer(5.1).timeout.connect( func():
		if visible and confirm_until > 0.0 and confirm_until <= _now_ms():
			confirm_until = 0.0
			_redraw())

func armed() -> bool:
	return confirm_until > _now_ms()


func buy() -> void :
	if busy != "":
		return
	var t: = cur_tab()
	var ok: = 0
	var fail = null
	if is_premium_tab(t):
		var tier_d: = sel_tier()
		if tier_d.is_empty():
			return
		busy = "Activating…";confirm_until = 0.0
		_redraw()
		var r: Dictionary = await request("premium", {"tier": str(tier_d.get("tier", ""))})
		if r.ok:
			ok = 1
		else:
			fail = r.d
		busy = ""
		var lbl: = str(tier_d.get("label", tier_d.get("tier", "")))
		if ok:
			show_toast("%s activated" % lbl, "ok")
		else:
			show_toast(err_text(fail), "bad")
	else:
		var entry: = {}
		for s in t.get("items", []):
			if s is Dictionary and str(s.get("itemId", "")) == str(sel):
				entry = {"itemId": str(s.itemId), "jade": _num(s.get("jade"), 0.0), "qty": maxf(1.0, _num(s.get("qty"), 1.0))}
		if entry.is_empty():
			return
		var d: = mdef(entry.itemId)
		var n: = maxi(1, mini(qty, p208_max_qty()))
		confirm_until = 0.0
		busy = "Buying…"
		_redraw()
		var r: Dictionary = await request("item", {"itemId": entry.itemId, "qty": n})
		if r.ok:
			ok = n
		else:
			fail = r.d
		busy = ""
		var iname: = p57_name(str(entry.itemId), str(d.get("name", entry.itemId)) if not d.is_empty() else str(entry.itemId))
		if ok > 0:
			var msg: = "Purchased %s ×%s" % [iname, Db.num(ok * float(entry.qty))]
			if fail != null:
				msg += " - stopped: %s" % err_text(fail)
			show_toast(msg, "bad" if fail != null else "ok")
		else:
			show_toast(err_text(fail if fail is Dictionary else {}), "bad")
		qty = 1
	_send("exch.open", {})
	_redraw()


func request(kind: String, payload: Dictionary) -> Dictionary:
	_wait_seq += 1
	var my: = _wait_seq
	_wait = {"kind": kind, "seq": my}
	if kind != "premium":
		payload["purchaseId"] = purchase_id()
	_send("premium.buy" if kind == "premium" else "mall.buy", payload)
	if is_inside_tree():
		get_tree().create_timer(8.0).timeout.connect( func():
			if not _wait.is_empty() and int(_wait.seq) == my:
				_done(false, {"code": "timeout", "key": "no answer"}))
	var r: Dictionary = await _answered
	return r

func _done(ok: bool, d: Dictionary) -> void :
	if _wait.is_empty():
		return
	_wait = {}
	_answered.emit({"ok": ok, "d": d})


static func purchase_id() -> String:
	const DIG: = "0123456789abcdefghijklmnopqrstuvwxyz"
	var n: = int(_now_ms())
	var s: = ""
	while n > 0:
		s = DIG[n % 36] + s
		n /= 36
	for i in 8:
		s += DIG[randi() % 36]
	return s

func _send(t: String, d: Dictionary) -> void :
	sent_log.append([t, d.duplicate()])
	if sent_log.size() > 64:
		sent_log.pop_front()
	var net: = get_node_or_null("/root/Net")
	if net:
		net.send(t, d)

func show_toast(text: String, kind: = "") -> void :
	toasts.append([text, kind])
	if not visible:
		if root != null and root.has_method("toast"):
			root.toast(text, 2.6)
		return
	_toast = text
	_toast_kind = kind
	_toast_seq += 1
	var my: = _toast_seq
	queue_redraw()
	if is_inside_tree():
		get_tree().create_timer(2.6).timeout.connect( func():
			if _toast_seq == my:
				_toast = ""
				queue_redraw())


func _relayout() -> void :
	if not visible:
		return
	k = UiTheme.k(get_viewport())
	_wrap_cache.clear()
	var vs: = get_viewport_rect().size
	_css = vs / k
	var ins: = UiTheme.p_ins_span(get_viewport(), 0.0, _css.y)
	var l: = maxf(8.0, ins.position.x)
	var tp: = maxf(6.0, ins.position.y)
	var rr: = maxf(8.0, ins.size.x)
	var bt: = maxf(6.0, ins.size.y)
	var vh: = _css.y / 100.0
	_short = _css.y <= 380.0
	_narrow = _css.x <= 560.0 or _css.y > _css.x
	var F: = Rect2(l, tp, _css.x - l - rr, _css.y - tp - bt)
	R.frame = F
	p57_layout(F)

func _layout_tabs() -> void :

	_tab_rects = []
	var ts: = tabs()
	var nat: Array = []
	var total: = 0.0
	for t in ts:
		var nm: = str(t.get("name", "")) if t is Dictionary else ""
		var w: = 12.0 + 18.0 + 8.0 + _tw(nm, 13.0, 600) + 12.0
		if t is Dictionary and not is_premium_tab(t):
			w += 8.0 + _tw(str((t.get("items", []) as Array).size()), 10.5, 600) + 12.0
		w = maxf(100.0, w)
		nat.append(w)
		total += w
	var avail: float = R.tabs.size.x - 16.0 - 6.0 * maxf(0.0, ts.size() - 1.0)
	var extra: = maxf(0.0, avail - total) / maxf(1.0, ts.size())
	var x: = 8.0
	for i in ts.size():
		var w: float = nat[i] + extra
		_tab_rects.append(Rect2(x, 4.0, w, R.tab_h))
		x += w + 6.0
	_tab_scroll.set_extent(x - 6.0 + 8.0, R.tabs.size.x)

func card_rect(i: int) -> Rect2:
	return Rect2(8.0 + (i % _cols) * (_cw + 8.0), 8.0 + (i / _cols) * (_ch + 8.0), _cw, _ch)

func card_buy_rect(i: int) -> Rect2:
	return p57_buy_rect(i)


func _hit(p: Vector2) -> Dictionary:
	if not _p57_confirm.is_empty():
		return p57_confirm_hit(p)
	if p57_silk_url() != "" and (R.get("silkbuy", Rect2()) as Rect2).has_point(p):
		return {"id": "p57silk"}
	var p_pvh: = p_pv_hit(p)
	if not p_pvh.is_empty():
		return p_pvh
	if p409_close_tap().has_point(p):
		return {"id": "close"}
	if (R.tabs as Rect2).has_point(p):
		var q: = p - (R.tabs as Rect2).position + Vector2(0, _tab_scroll.offset)
		for i in _tab_rects.size():
			if (_tab_rects[i] as Rect2).has_point(q):
				return {"id": "tab", "arg": i, "area": "tabs"}
		return {"id": "", "area": "tabs"}
	var sheet: = _narrow and sel != null
	if ( not _narrow or sheet) and (R.detail as Rect2).has_point(p):
		for hi in range(_det_hits.size() - 1, -1, -1):
			var h: Array = _det_hits[hi]
			if (h[1] as Rect2).has_point(p):
				return {"id": h[0], "area": "detail"}
		return {"id": "", "area": "detail"}
	for s in _sub_rects:
		if (s[1] as Rect2).has_point(p):
			return {"id": "sub", "arg": s[0]}
	if (R.grid as Rect2).has_point(p):
		var q: = p - (R.grid as Rect2).position + Vector2(0, _grid_scroll.offset)
		var prem: = is_premium_tab(cur_tab())
		var list: = tiers() if prem else items()
		for i in list.size():
			if card_rect(i).has_point(q):
				if prem:
					return {"id": "pick", "arg": str(list[i].get("tier", "")), "area": "grid"}
				if card_buy_rect(i).grow(2.0).has_point(q):
					return {"id": "quick", "arg": list[i].itemId, "area": "grid"}
				if p_pv_can(str(list[i].itemId)) and p_pv_prev_rect(i).grow(2.0).has_point(q):
					return {"id": "pvprev", "arg": list[i].itemId, "area": "grid"}
				return {"id": "pick", "arg": list[i].itemId, "area": "grid"}
		return {"id": "", "area": "grid"}
	return {"id": ""}


func _gui_input(ev: InputEvent) -> void :
	if ev is InputEventMouseButton:
		if ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var dy: = -40.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 40.0
			var p: Vector2 = ev.position / k
			if (R.detail as Rect2).has_point(p) and ( not _narrow or sel != null):
				if _det_scroll.wheel(dy): _det_view.queue_redraw()
			elif _grid_scroll.wheel(dy):
				_grid_view.queue_redraw()
		accept_event()
		return
	if ev is InputEventMouse:
		accept_event()
		return
	if ev is InputEventScreenTouch:
		accept_event()
		var p: Vector2 = ev.position / k
		if ev.pressed:
			if not _press.is_empty():
				return
			var h: = _hit(p)
			_press = {"idx": ev.index, "pos": p, "hit": h, "area": str(h.get("area", ""))}
			_down = _hit_key(h)
			var sc = _scroller(_press.area)
			if sc != null:
				sc.press(p.y)
			_redraw()
		elif not _press.is_empty() and int(_press.idx) == ev.index:
			var pr: = _press
			_press = {}
			_down = ""
			var sc = _scroller(pr.area)
			var scrolled: bool = sc != null and sc.dragging
			if sc != null:
				sc.release()
			set_process(_any_active())
			if not scrolled:
				var h: = _hit(p)
				if _hit_key(h) == _hit_key(pr.hit) and str(h.get("id", "")) != "" and _enabled(h):
					action(str(h.id), h.get("arg"))
					return
			_redraw()
	elif ev is InputEventScreenDrag:
		accept_event()
		if _press.is_empty() or int(_press.idx) != ev.index:
			return
		var p: Vector2 = ev.position / k
		if str(_press.get("area", "")) == "pv":
			p_pv_turn((ev as InputEventScreenDrag).relative.x / k)
			return
		var sc = _scroller(_press.area)
		if sc != null and sc.drag(p.y):
			if _down != "":
				_down = ""
				queue_redraw()
			set_process(true)
			_view_of(_press.area).queue_redraw()

func _scroller(area: String):
	match area:
		"grid": return _grid_scroll
		"detail": return _det_scroll
		"tabs": return _tab_scroll
	return null

func _view_of(area: String) -> Control:
	match area:
		"detail": return _det_view
		"tabs": return _tabs_view
	return _grid_view

func _any_active() -> bool:
	return _grid_scroll.active() or _det_scroll.active() or _tab_scroll.active()

func _process(dt: float) -> void :
	if _grid_scroll.step(dt): _grid_view.queue_redraw()
	if _det_scroll.step(dt): _det_view.queue_redraw()
	if _tab_scroll.step(dt): _tabs_view.queue_redraw()
	if not _any_active():
		set_process(false)

static func _hit_key(h: Dictionary) -> String:
	return "%s|%s" % [str(h.get("id", "")), str(h.get("arg", ""))]

func _enabled(h: Dictionary) -> bool:
	var id: = str(h.get("id", ""))
	if id == "close":
		return true
	if busy != "":
		return false
	if id == "qty-":
		return qty > 1
	if id == "qty+":
		var e: = sel_item()
		return not e.is_empty() and qty < max_qty(mdef(e.itemId), e)
	return true

func _unhandled_key_input(ev: InputEvent) -> void :
	if visible and ev is InputEventKey and ev.pressed and not ev.echo and (ev.keycode == KEY_ESCAPE or ev.keycode == KEY_F10):
		close()
		get_viewport().set_input_as_handled()


func _redraw() -> void :
	if not visible:
		return
	queue_redraw()
	_tabs_view.queue_redraw()
	_grid_view.queue_redraw()
	_det_view.queue_redraw()

func _tw(s: String, size: float, weight: = 400) -> float:
	return UiTheme.text_w(s, size * k, weight) / k

func _t(ci: CanvasItem, off: Vector2, pos: Vector2, s: String, size: float, col: Color, weight: = 400, align: = HORIZONTAL_ALIGNMENT_LEFT, width: = -1.0) -> void :
	UiTheme.text(ci, (pos - off) * k, s, size * k, col, weight, align, width * k if width > 0.0 else -1.0)

func _spaced(ci: CanvasItem, off: Vector2, pos: Vector2, s: String, size: float, col: Color, weight: int, em: float) -> float:
	var x: = pos.x
	for ch in s:
		_t(ci, off, Vector2(x, pos.y), ch, size, col, weight)
		x += _tw(ch, size, weight) + em * size
	return x - pos.x - em * size

func _spaced_w(s: String, size: float, weight: int, em: float) -> float:
	var w: = 0.0
	for ch in s:
		w += _tw(ch, size, weight) + em * size
	return w - em * size if s != "" else 0.0

func _box(ci: CanvasItem, off: Vector2, r: Rect2, radius: float, fill: Color, border: = Color(0, 0, 0, 0), bw: = 1.0) -> void :
	UiTheme.rrect(ci, Rect2((r.position - off) * k, r.size * k), radius * k, fill, border, maxf(1.0, bw * k * 0.5) if border.a > 0.0 else 0.0)

func _hl(ci: CanvasItem, off: Vector2, x: float, y: float, w: float, col: = UiTheme.LINE_SOFT) -> void :
	ci.draw_rect(Rect2((Vector2(x, y) - off) * k, Vector2(w * k, maxf(1.0, 0.5 * k))), col)

func _tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = Db.art(path)
	_tex_cache[path] = t
	return t

func _coin(ci: CanvasItem, off: Vector2, pos: Vector2, px: float) -> void :
	var t: = _tex(COIN)
	if t:
		ci.draw_texture_rect(t, Rect2((pos - off) * k, Vector2(px, px) * k), false)

func _svg_tex(key: String, svg: String, px: float) -> Texture2D:
	var ck: = "%s|%d" % [key, int(px * k)]
	if _tex_cache.has(ck):
		return _tex_cache[ck]
	var img: = Image.new()
	var tex: Texture2D = null
	if img.load_svg_from_string(svg, maxf(0.1, px * k / 64.0 if key == "emblem" else px * k / 24.0)) == OK:
		tex = ImageTexture.create_from_image(img)
	_tex_cache[ck] = tex
	return tex



func _emblem(ci: CanvasItem, off: Vector2, r: Rect2, alpha: = 1.0) -> void :
	var t: = _svg_tex("emblem", EMBLEM_SVG, r.size.x)
	if t:
		ci.draw_texture_rect(t, Rect2((r.position - off) * k, r.size * k), false, Color(1, 1, 1, alpha))

func _item_icon(item_id: String) -> Texture2D:
	var g: = "female" if p190_view_gender() == "female" else "male"
	var d: = Db.def(item_id)
	if not d.is_empty():
		return Db.icon_tex(item_id, g)
	var cd = catalog().get("defs", {}).get(item_id) if catalog().get("defs") is Dictionary else null
	var icon: = item_id
	if cd is Dictionary:
		var vis = cd.get("visuals")
		var v = null
		if vis is Dictionary:
			v = vis.get(g, vis.get("male", vis.get("female")))
		if v is Dictionary and str(v.get("icon", "")) != "":
			icon = str(v.icon)
		elif cd.get("icon") != null and str(cd.icon) != "":
			icon = str(cd.icon)
	var hi: Texture2D = load("res://scripts/ui/hd_ui.gd").icon(icon)
	return hi if hi != null else _tex("res://assets/icons/%s.png" % icon)

func wrap_text(s: String, size: float, weight: int, width: float) -> Array:
	var ck: = "%s|%s|%d|%d" % [s, str(size), weight, int(width)]
	if _wrap_cache.has(ck):
		return _wrap_cache[ck]
	var lines: Array = []
	var cur: = ""
	for word in s.split(" ", false):
		var tryl: = word if cur == "" else cur + " " + word
		if cur != "" and _tw(tryl, size, weight) > width:
			lines.append(cur)
			cur = word
		else:
			cur = tryl
	if cur != "":
		lines.append(cur)
	_wrap_cache[ck] = lines
	return lines

func _ellipsize(s: String, size: float, weight: int, width: float) -> String:
	if _tw(s, size, weight) <= width:
		return s
	var t: = s
	while t.length() > 1 and _tw(t + "…", size, weight) > width:
		t = t.substr(0, t.length() - 1)
	return t.strip_edges() + "…"


func _draw() -> void :
	p57_draw()
	if P57_OSKIN.p409_debug:
		var p409_r: = p409_close_tap()
		P57_OSKIN.dash_rect(self, Rect2(p409_r.position * k, p409_r.size * k), k)

func _draw_head() -> void :
	var z: = Vector2.ZERO
	var H: Rect2 = R.head
	UiTheme.vgrad_bar(self, Rect2(H.position * k + Vector2(1, 1), H.size * k - Vector2(2, 1)), Color(0.085, 0.088, 0.098), Color(0.04, 0.042, 0.048), 0.0)
	_hl(self, z, H.position.x, H.end.y - 0.5, H.size.x, UiTheme.LINE_SOFT)
	_hl(self, z, H.position.x + H.size.x * 0.08, H.end.y - 0.5, H.size.x * 0.84, Color(1, 1, 1, 0.5))
	var em: float = R.emblem
	var ex: = H.position.x + 10.0
	var ey: = H.position.y + (H.size.y - em) * 0.5
	_emblem(self, z, Rect2(ex, ey, em, em))
	var tx: = ex + em + 10.0
	var ts: = clampf(4.6 * _css.y / 100.0, 16.0, 23.0)
	if _short:
		_spaced(self, z, Vector2(tx, H.position.y + H.size.y * 0.5 + ts * 0.36), "ITEM MALL", ts, UiTheme.TEXT, 700, 0.16)
	else:
		_spaced(self, z, Vector2(tx, H.position.y + H.size.y * 0.5 - 2.0), "ITEM MALL", ts, UiTheme.TEXT, 700, 0.16)
		_spaced(self, z, Vector2(tx, H.position.y + H.size.y * 0.5 + 12.0), "JOB SRO MOBILE · SILK ROAD", 10.0, UiTheme.TEXT_DIM, 500, 0.24)

	var amount: = silk(units)
	var ph: = clampf(8.5 * _css.y / 100.0, 32.0, 40.0)
	var coin: = clampf(6.0 * _css.y / 100.0, 22.0, 28.0)
	var aw: = _tw(amount, 14.0, 700)
	var lw: = _spaced_w("SILK", 11.0, 600, 0.14)
	var pw: = 5.0 + coin + 8.0 + lw + 8.0 + aw + 14.0
	var pr: = Rect2((R.close as Rect2).position.x - 12.0 - pw, H.position.y + (H.size.y - ph) * 0.5, pw, ph)
	R.silk = pr
	_box(self, z, pr, ph * 0.5, Color(0.075, 0.078, 0.088), Color(1, 1, 1, 0.42), 2.0)
	_coin(self, z, Vector2(pr.position.x + 5.0, pr.position.y + (ph - coin) * 0.5), coin)
	var by: = pr.position.y + ph * 0.5 + 11.0 * 0.36
	_spaced(self, z, Vector2(pr.position.x + 5.0 + coin + 8.0, by), "SILK", 11.0, UiTheme.TEXT_DIM, 600, 0.14)
	_t(self, z, Vector2(pr.end.x - 14.0 - aw, pr.position.y + ph * 0.5 + 14.0 * 0.36), amount, 14.0, UiTheme.TEXT, 700)

	var cr: Rect2 = R.close
	_box(self, z, cr, 3.0, Color(0.2, 0.2, 0.22) if _down == "close|" else Color(0.09, 0.093, 0.1), UiTheme.LINE_SOFT, 2.0)
	_x_mark(self, z, cr.get_center(), 6.5, UiTheme.TEXT_DIM)

func _x_mark(ci: CanvasItem, off: Vector2, c: Vector2, a: float, col: Color) -> void :
	var p: = (c - off) * k
	var t: = maxf(1.5, 1.7 * k * 0.8)
	ci.draw_line(p + Vector2( - a, - a) * k, p + Vector2(a, a) * k, col, t, true)
	ci.draw_line(p + Vector2(a, - a) * k, p + Vector2( - a, a) * k, col, t, true)


func _draw_tabs() -> void :
	p57_draw_tabs()


func _draw_grid() -> void :
	var G: Rect2 = R.grid
	var o: = Vector2(0, _grid_scroll.offset)
	var prem: = is_premium_tab(cur_tab())
	var list: = tiers() if prem else items()
	if list.is_empty():
		var hint: = ("No premium plans are on sale." if prem else "Nothing on sale here yet.")
		_t(_grid_view, Vector2.ZERO, Vector2(0, 30.0 + 13.0), hint, 13.0, UiTheme.TEXT_DIM, 500, HORIZONTAL_ALIGNMENT_CENTER, G.size.x)
		return
	var first: = maxi(0, int(floor((_grid_scroll.offset - 8.0) / (_ch + 8.0)))) * _cols
	var last: = mini(list.size() - 1, (int(floor((_grid_scroll.offset + G.size.y) / (_ch + 8.0))) + 1) * _cols - 1)
	for i in range(first, last + 1):
		if prem:
			_draw_tier_card(i, list[i], o)
		else:
			_draw_card(i, list[i], o)

	if _grid_scroll.can_scroll():
		var track: = G.size.y - 8.0
		var th: = maxf(18.0, track * G.size.y / _grid_scroll.content)
		var ty: = 4.0 + (track - th) * (_grid_scroll.offset / _grid_scroll.max_offset())
		_box(_grid_view, Vector2.ZERO, Rect2(G.size.x - 4.0, ty, 2.5, th), 1.25, Color(1, 1, 1, 0.28))

func _draw_card(i: int, s: Dictionary, o: Vector2) -> void :
	p57_draw_card(i, s, o)

func _draw_tier_card(i: int, t, o: Vector2) -> void :
	if not (t is Dictionary):
		return
	var ci: = _grid_view
	var r: = card_rect(i)
	var tc: = Color.from_string(str(t.get("borderColor", "")), Color("#c9a24f")) if t.get("borderColor") != null else Color("#c9a24f")
	var is_sel: bool = sel != null and str(sel) == str(t.get("tier", ""))
	var base: = Color(0.045, 0.047, 0.053)
	_box(ci, o, r, 3.0, base.lerp(tc, 0.14 if not is_sel else 0.2), tc if is_sel else base.lerp(tc, 0.55), 2.0 if not is_sel else 2.6)
	var x: = r.position.x + 12.0
	var y: = r.position.y + 10.0
	_t(ci, o, Vector2(x, y + 14.0), str(t.get("label", t.get("tier", ""))), 14.0, tc, 700)
	y += 18.0 + 6.0
	_coin(ci, o, Vector2(x, y), 15.0)
	var pv: = Db.num(_num(t.get("priceJade"), 0.0))
	_t(ci, o, Vector2(x + 19.0, y + 12.5), pv, 13.0, UiTheme.TEXT, 700)
	_t(ci, o, Vector2(x + 19.0 + _tw(pv, 13.0, 700), y + 12.5), " / %s days" % Db.num(_num(t.get("durationDays"), 0.0)), 11.0, UiTheme.TEXT_DIM, 500)
	y += 16.0 + 6.0
	var feats: Array = t.get("features", []) if t.get("features") is Array else []
	for fi in mini(4, feats.size()):
		ci.draw_circle((Vector2(x + 5.0, y + fi * 16.7 + 8.0) - o) * k, 1.6 * k, UiTheme.TEXT_DIM)
		_t(ci, o, Vector2(x + 14.0, y + fi * 16.7 + 12.0), _ellipsize(str(feats[fi]), 11.5, 500, r.size.x - 38.0), 11.5, UiTheme.TEXT, 500)


func _draw_detail() -> void :
	_det_hits = []
	var D: Rect2 = R.detail
	var ci: = _det_view
	if _narrow and sel == null:
		return
	var prem: = is_premium_tab(cur_tab())
	var e: = {} if prem else sel_item()
	var tier_d: = sel_tier() if prem else {}
	var pad: = Vector2(10.0, 8.0) if _short else Vector2(12.0, 10.0)
	var W: = D.size.x - pad.x * 2.0
	if e.is_empty() and tier_d.is_empty():
		var h: = 64.0 + 8.0 + 16.0 + 8.0 + 15.0
		var y0: = (D.size.y - h) * 0.5
		_emblem(ci, Vector2.ZERO, Rect2((D.size.x - 64.0) * 0.5, y0, 64.0, 64.0), 0.35)
		_t(ci, Vector2.ZERO, Vector2(0, y0 + 64.0 + 8.0 + 13.5), "Choose a premium plan" if prem else "Select an item", 13.5, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, D.size.x)
		_t(ci, Vector2.ZERO, Vector2(0, y0 + 64.0 + 8.0 + 16.0 + 8.0 + 12.0), "Your balance: %s Silk" % silk(units), 12.0, UiTheme.TEXT_DIM, 500, HORIZONTAL_ALIGNMENT_CENTER, D.size.x)
		return

	var total: = 0.0
	var label: = ""
	if prem:
		total = _num(tier_d.get("priceJade"), 0.0)
		label = "Activate"
	else:
		var d0: = mdef(e.itemId)
		qty = mini(qty, max_qty(d0, e))
		total = float(e.jade) * qty
		label = "Buy"
	var go_h: = clampf(10.5 * _css.y / 100.0, 40.0, 50.0)
	var arm: = busy == "" and not is_nan(units) and units >= total * 100.0 and armed()
	var act_h: = 8.0 + go_h + (6.0 + 30.0 if arm else 0.0) + 10.0
	var act_y: = D.size.y - act_h

	var o: = Vector2(0, _det_scroll.offset)
	var y: = pad.y
	if _narrow:
		var xr: = Rect2(D.size.x - 40.0, 6.0, 34.0, 34.0)
		_box(ci, Vector2.ZERO, xr, 3.0, Color(0.07, 0.073, 0.08), UiTheme.LINE_SOFT, 2.0)
		_x_mark(ci, Vector2.ZERO, xr.get_center(), 5.5, UiTheme.TEXT_DIM)
		_det_hits.append(["unsel", Rect2(D.position + xr.position, xr.size)])
	if prem:
		y = _detail_tier(ci, o, tier_d, pad, W, y)
	else:
		y = _detail_item(ci, o, e, pad, W, y)

	_hl(ci, o, pad.x, y, W)
	y += 4.0
	var rh: = 27.0 if _short else 30.0
	_row_label(ci, o, pad.x, y, rh, "Total")
	var tv: = Db.num(total) + " Silk"
	var tw: = _tw(tv, 14.0, 700)
	_t(ci, o, Vector2(pad.x + W - tw, y + rh * 0.5 + 14.0 * 0.36), tv, 14.0, UiTheme.TEXT, 700)
	_coin(ci, o, Vector2(pad.x + W - tw - 5.0 - 15.0, y + rh * 0.5 - 7.5), 15.0)
	y += rh + 6.0
	_det_content_h = y
	_det_scroll.set_extent(y, act_y)

	UiTheme.vgrad_bar(ci, Rect2(0, (act_y - 10.0) * k, D.size.x * k, 10.0 * k), Color(0.035, 0.037, 0.043, 0.0), Color(0.035, 0.037, 0.043, 1.0), 0.0)
	ci.draw_rect(Rect2(0, act_y * k, D.size.x * k, act_h * k), Color(0.035, 0.037, 0.043, 1.0) if not (_narrow) else Color(0.05, 0.053, 0.06, 1.0))
	var gr: = Rect2(pad.x, act_y + 8.0, W, go_h)
	_draw_go(ci, gr, total, label)
	if arm:
		var cr: = Rect2(pad.x, gr.end.y + 6.0, W, 30.0)
		var dn: = _down == "cancel|"
		_box(ci, Vector2.ZERO, cr, 3.0, Color(0.14, 0.145, 0.16) if dn else Color(0.06, 0.063, 0.07), UiTheme.LINE_SOFT, 2.0)
		_t(ci, Vector2.ZERO, Vector2(cr.position.x, cr.position.y + 15.0 + 12.0 * 0.36), "Cancel", 12.0, UiTheme.TEXT_DIM, 600, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
		_det_hits.append(["cancel", Rect2(D.position + cr.position, cr.size)])

	if _det_scroll.can_scroll():
		var track: = act_y - 8.0
		var th: = maxf(16.0, track * act_y / _det_scroll.content)
		var ty: = 4.0 + (track - th) * (_det_scroll.offset / _det_scroll.max_offset())
		_box(ci, Vector2.ZERO, Rect2(D.size.x - 4.0, ty, 2.5, th), 1.25, Color(1, 1, 1, 0.28))


func go_state(total: float) -> Dictionary:
	if busy != "":
		return {"text": busy, "enabled": false}
	if is_nan(units):
		return {"text": "Loading balance…", "enabled": false}
	if units < total * 100.0:
		return {"text": "Not enough Silk", "enabled": false}
	if armed():
		return {"text": "Confirm · %s Silk" % Db.num(total), "enabled": true, "arm": true}
	return {"text": "", "enabled": true}

func _draw_go(ci: CanvasItem, gr: Rect2, total: float, label: String) -> void :
	var D: Rect2 = R.detail
	var st: = go_state(total)
	var dn: = _down == "buy|"
	if not st.enabled:
		_box(ci, Vector2.ZERO, gr, 3.0, Color(0.07, 0.073, 0.08), UiTheme.LINE_SOFT, 2.0)
		_t(ci, Vector2.ZERO, Vector2(gr.position.x, gr.position.y + gr.size.y * 0.5 + 14.0 * 0.36), str(st.text), 14.0, UiTheme.TEXT_DIM, 700, HORIZONTAL_ALIGNMENT_CENTER, gr.size.x)
		return
	_det_hits.append(["buy", Rect2(D.position + gr.position, gr.size)])
	if st.get("arm", false):
		_box(ci, Vector2.ZERO, gr, 3.0, ARM.lightened(0.12) if dn else ARM, Color(1, 0.78, 0.72, 0.85), 2.0)
		_t(ci, Vector2.ZERO, Vector2(gr.position.x, gr.position.y + gr.size.y * 0.5 + 14.0 * 0.36), str(st.text), 14.0, Color(1, 0.97, 0.94), 800, HORIZONTAL_ALIGNMENT_CENTER, gr.size.x)
		return
	_box(ci, Vector2.ZERO, gr, 3.0, Color(1, 1, 1) if dn else Color(0.88, 0.885, 0.9), Color(1, 1, 1, 0.95), 2.0)
	var fs: = clampf(3.8 * _css.y / 100.0, 14.0, 17.0)
	var up: = label.to_upper()
	var w: = _spaced_w(up, fs, 800, 0.2)
	_spaced(ci, Vector2.ZERO, Vector2(gr.position.x + (gr.size.x - w) * 0.5, gr.position.y + gr.size.y * 0.5 + fs * 0.36), up, fs, Color(0.06, 0.065, 0.075), 800, 0.2)

func _row_label(ci: CanvasItem, o: Vector2, x: float, y: float, rh: float, s: String) -> void :
	_t(ci, o, Vector2(x, y + rh * 0.5 + 12.5 * 0.36), s, 12.5, UiTheme.TEXT_DIM, 500)

func _detail_item(ci: CanvasItem, o: Vector2, e: Dictionary, pad: Vector2, W: float, y: float) -> float:
	var D: Rect2 = R.detail
	var d: = mdef(e.itemId)
	var mx: = max_qty(d, e)

	var ic: = clampf(minf(14.0 * _css.y / 100.0, 7.5 * _css.x / 100.0), 52.0, 80.0)
	var ir: = Rect2(pad.x, y, ic, ic)
	_box(ci, o, ir, 3.0, Color(0.03, 0.032, 0.037), Color(1, 1, 1, 0.3), 2.0)
	var tex: = _item_icon(e.itemId)
	if tex:
		ci.draw_texture_rect(tex, Rect2((ir.position + ir.size * 0.06 - o) * k, ir.size * 0.88 * k), false)
	var nx: = pad.x + ic + 10.0
	var nw: = W - ic - 10.0 - (36.0 if _narrow else 0.0)
	var nm: = p57_name(str(e.itemId), str(d.get("name", e.itemId)) if not d.is_empty() else str(e.itemId))
	var nl: = wrap_text(nm, 15.0, 700, nw)
	var kd: = kind_label(d, e.itemId)
	var th: = nl.size() * 18.75 + (3.0 + 14.0 if kd != "" else 0.0)
	var ty: = y + maxf(0.0, (ic - th) * 0.5)
	for li in nl.size():
		_t(ci, o, Vector2(nx, ty + 15.0 + li * 18.75 - 1.0), str(nl[li]), 15.0, UiTheme.TEXT, 700)
	if kd != "":
		_t(ci, o, Vector2(nx, ty + nl.size() * 18.75 + 3.0 + 11.5), kd, 11.5, UiTheme.TEXT_DIM, 500)
	y += maxf(ic, th) + 8.0
	_hl(ci, o, pad.x, y, W)
	y += 2.0 + 2.0

	for line in wrap_text(desc(d, e.itemId), 12.5, 500, W):
		_t(ci, o, Vector2(pad.x, y + 12.5 + 1.0), str(line), 12.5, UiTheme.TEXT, 500)
		y += 18.1
	y += 6.0
	_hl(ci, o, pad.x, y, W)
	y += 4.0
	var rh: = 27.0 if _short else 30.0

	_row_label(ci, o, pad.x, y, rh, "Price")
	var per: = (" per %s" % Db.num(float(e.qty))) if float(e.qty) > 1.0 else ""
	var pv: = Db.num(float(e.jade)) + " Silk"
	var pw: = _tw(pv, 12.5, 700) + (_tw(per, 11.0, 500) if per != "" else 0.0)
	var px: = pad.x + W - pw
	_coin(ci, o, Vector2(px - 5.0 - 15.0, y + rh * 0.5 - 7.5), 15.0)
	_t(ci, o, Vector2(px, y + rh * 0.5 + 12.5 * 0.36), pv, 12.5, UiTheme.TEXT, 700)
	if per != "":
		_t(ci, o, Vector2(px + _tw(pv, 12.5, 700), y + rh * 0.5 + 12.5 * 0.36), per, 11.0, UiTheme.TEXT_DIM, 500)
	y += rh + 4.0

	if mx > 1:
		var sh: = 32.0
		var srow: = maxf(rh, sh + 2.0)
		_row_label(ci, o, pad.x, y, srow, "Quantity")
		var sw: = 34.0 + 42.0 + 34.0
		var sr: = Rect2(pad.x + W - sw, y + (srow - sh) * 0.5, sw, sh)
		_box(ci, o, sr, 3.0, Color(0.05, 0.053, 0.06), Color(1, 1, 1, 0.42), 2.0)
		for bi in 2:
			var id: = "qty-" if bi == 0 else "qty+"
			var br: = Rect2(sr.position.x + (0.0 if bi == 0 else 76.0), sr.position.y, 34.0, sh)
			var en: = qty > 1 if bi == 0 else qty < mx
			var dn: = _down == "%s|" % id
			ci.draw_rect(Rect2((br.position - o) * k, br.size * k), Color(0.2, 0.205, 0.22) if dn and en else Color(0.11, 0.115, 0.125))
			var col: = UiTheme.TEXT if en else Color(UiTheme.TEXT, 0.35)
			_t(ci, o, Vector2(br.position.x, br.position.y + sh * 0.5 + 18.0 * 0.36), "−" if bi == 0 else "+", 18.0, col, 700, HORIZONTAL_ALIGNMENT_CENTER, 34.0)
			if en:
				_det_hits.append([id, Rect2(D.position + br.position - o, br.size)])
		_t(ci, o, Vector2(sr.position.x + 34.0, sr.position.y + sh * 0.5 + 14.0 * 0.36), str(qty), 14.0, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, 42.0)
		y += srow + 4.0

	if float(e.qty) > 1.0 or qty > 1:
		_row_label(ci, o, pad.x, y, rh, "You receive")
		var rv: = "×" + Db.num(float(e.qty) * qty)
		_t(ci, o, Vector2(pad.x, y + rh * 0.5 + 12.5 * 0.36), rv, 12.5, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_RIGHT, W)
		y += rh + 4.0
	return y

func _detail_tier(ci: CanvasItem, o: Vector2, t: Dictionary, pad: Vector2, W: float, y: float) -> float:
	var p: = premium_state()
	var nc_s: = str(t.get("nameColor", "")) if t.get("nameColor") != null else ""
	if nc_s == "":
		nc_s = str(t.get("borderColor", "")) if t.get("borderColor") != null else ""
	var nc: = Color.from_string(nc_s, UiTheme.TEXT) if nc_s != "" else UiTheme.TEXT
	var nm: = str(t.get("label", t.get("tier", "")))
	_t(ci, o, Vector2(pad.x, y + 15.0), nm, 15.0, nc, 700)
	y += 18.75 + 8.0
	_hl(ci, o, pad.x, y, W)
	y += 6.0
	var feats: Array = t.get("features", []) if t.get("features") is Array else []
	for f in feats:
		var lines: = wrap_text(str(f), 11.5, 500, W - 16.0)
		ci.draw_circle((Vector2(pad.x + 6.0, y + 8.0) - o) * k, 1.6 * k, UiTheme.TEXT_DIM)
		for li in lines.size():
			_t(ci, o, Vector2(pad.x + 16.0, y + 12.0), str(lines[li]), 11.5, UiTheme.TEXT, 500)
			y += 16.7
	y += 4.0
	var rh: = 27.0 if _short else 30.0
	_row_label(ci, o, pad.x, y, rh, "Duration")
	_t(ci, o, Vector2(pad.x, y + rh * 0.5 + 12.5 * 0.36), "%s days" % Db.num(_num(t.get("durationDays"), 0.0)), 12.5, UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_RIGHT, W)
	y += rh + 4.0
	var tier: = str(t.get("tier", ""))
	if p.tier != null and str(p.tier) == tier:
		for line in wrap_text("Buying again extends your current plan.", 11.5, 500, W):
			_t(ci, o, Vector2(pad.x, y + 11.5), str(line), 11.5, UiTheme.TEXT_DIM, 500)
			y += 15.5
		y += 4.0
	elif p.tier != null:
		var s: = "Your active %s plan (%d day%s left) will be replaced." % [str(p.tier), int(p.days), "" if int(p.days) == 1 else "s"]
		for line in wrap_text(s, 11.5, 500, W):
			_t(ci, o, Vector2(pad.x, y + 11.5), str(line), 11.5, WARN, 500)
			y += 15.5
		y += 4.0
	return y




static func _p19h_split(j: Dictionary) -> void :
	if not (j.get("tabs") is Array):
		return
	var tabs_in: Array = j.tabs
	var out: Array = []
	var moved: Array = []
	for t in tabs_in:
		out.append(t)
		if t is Dictionary and is_premium_tab(t) and t.get("items") is Array and not (t.items as Array).is_empty():
			moved.append_array((t.items as Array).duplicate())
	if not moved.is_empty():
		var ch = null
		for t in out:
			if t is Dictionary and str(t.get("name", "")) == "Character":
				ch = t
		if ch == null:
			ch = {"name": "Character", "items": []}
			out.append(ch)
		var have: = {}
		for it in (ch.get("items", []) as Array):
			if it is Dictionary:
				have[str(it.get("itemId", ""))] = true
		var items: Array = (ch.get("items", []) as Array).duplicate()
		for it in moved:
			if it is Dictionary and not have.has(str(it.get("itemId", ""))):
				items.append(it)
		ch.items = items
	j.tabs = out








const P57_DIR: = "res://assets/ui/mall/"
const P57_TAB_ICON: = {"avatar": "mall_avatar_icon", "pet": "mall_pet_icon", "premium": "mall_premium_icon", "character": "mall_equip_icon", 
	"economic": "mall_consum_icon", "devil": "mall_hot_icon", "chest": "mall_bundle_icon", "alchemy": "mall_alchemy_icon", "vip": "mall_vip_icon", 
	"boost": "mall_event_icon", "silk": "mall_silk_icon"}
const P57_OSKIN: = preload("res://scripts/ui/orig_skin.gd")
var _p57_confirm: = {}
var _p57_ov: Control = null

func p57_t(n: String) -> Texture2D:
	return _tex(P57_DIR + n + ".png")

func _p57_mobile() -> bool:
	return false

func p57_touch() -> float:
	if not _p57_mobile():
		return 32.0 * P_SC
	return maxf(38.0, 48.0 * float(load("res://scripts/orbit_cam.gd").dp_scale()) / k)

func _p57_fs(base: float) -> float:
	return base * (1.25 if _p57_mobile() else P_SC)

func p57_layout(F: Rect2) -> void :
	var th: = p57_touch()
	var head_h: = maxf(52.0 * P_SC, th + 14.0 * P_SC)
	R.head = Rect2(F.position, Vector2(F.size.x, head_h))
	var cl: = maxf(th, 30.0 * P_SC)
	R.close = Rect2(F.end.x - 10.0 - cl, F.position.y + (head_h - cl) * 0.5, cl, cl)
	var sbw: = maxf(96.0 * P_SC, th * 2.6)
	R.silkbuy = Rect2((R.close as Rect2).position.x - 12.0 - sbw, F.position.y + (head_h - th) * 0.5, sbw, th)
	R.emblem = 0.0
	var B: = Rect2(F.position.x, F.position.y + head_h, F.size.x, F.size.y - head_h)
	R.body = B
	var lw: = clampf(F.size.x * 0.22 * P_SC, 170.0 * P_SC, 240.0 * P_SC)
	R.tab_h = maxf(th + 6.0 * P_SC, 42.0 * P_SC)
	R.tabs = Rect2(B.position.x + 8.0, B.position.y + 4.0, lw, B.size.y - 12.0)
	R.detail = Rect2()
	var mx: float = (R.tabs as Rect2).end.x + 8.0
	R.main = Rect2(mx, B.position.y + 4.0, F.end.x - 10.0 - mx - p_pv_w(F) - 8.0, B.size.y - 12.0)
	_narrow = false
	_tab_rects = []
	var y: = 0.0
	for i in tabs().size():
		_tab_rects.append(Rect2(0, y, lw, R.tab_h))
		y += R.tab_h + 6.0
	_tab_scroll.set_extent(y, (R.tabs as Rect2).size.y)
	var M: Rect2 = R.main
	var gy: = M.position.y
	var t: = cur_tab()
	var prem: = is_premium_tab(t)
	var sb: = [] if prem else subs(t)
	if not sb.any( func(q): return q[0] == sub):
		sub = "all"
	_sub_rects = []
	if not sb.is_empty():
		var sx: = M.position.x + 8.0
		var sh: = maxf(30.0 * P_SC, th * 0.85)
		for q in sb:
			var w: = _tw(p188_label(str(q[0])), _p57_fs(12.5), 600) + 34.0 * P_SC
			_sub_rects.append([q[0], Rect2(sx, gy + 6.0, w, sh)])
			sx += w + 8.0
		if p190_avatar_tab(t):
			var gw: = maxf(44.0 * P_SC, sh * 1.3)
			_sub_rects.append(["gen:female", Rect2(M.end.x - 8.0 - gw, gy + 6.0, gw, sh)])
			_sub_rects.append(["gen:male", Rect2(M.end.x - 8.0 - gw * 2.0 - 6.0, gy + 6.0, gw, sh)])
		gy += sh + 10.0
	if prem:
		R.prem_state = Rect2(M.position.x + 12.0, gy + 6.0, M.size.x - 24.0, 14.0)
		gy += 24.0
	R.grid = Rect2(M.position.x, gy, M.size.x, M.end.y - gy)
	var iw: float = (R.grid as Rect2).size.x - 16.0
	var cmin: = 300.0 if prem else 250.0
	_cols = maxi(1, int(floor((iw + 8.0) / (cmin + 8.0)))) if prem else 2
	_cw = (iw - 8.0 * (_cols - 1)) / _cols
	if prem:
		var nf: = 0
		for tv in tiers():
			if tv is Dictionary:
				nf = maxi(nf, mini(4, (tv.get("features", []) as Array).size()))
		_ch = 12.0 + 20.0 + 8.0 + 18.0 + 6.0 + nf * _p57_fs(17.0) + 12.0 + th
		R.icon = 0.0
	else:
		_ch = 8.0 * P_SC + _p57_fs(15.0) * 2.0 + 4.0 * P_SC + 6.0 * P_SC + th + 8.0 * P_SC
		R.icon = minf(64.0 * P_SC, _ch - 24.0 * P_SC)
	var n: = tiers().size() if prem else items().size()
	var rows: = int(ceil(float(n) / _cols))
	_grid_scroll.set_extent(8.0 + rows * _ch + maxf(0.0, rows - 1.0) * 8.0 + 8.0 if n > 0 else 0.0, (R.grid as Rect2).size.y)
	_tabs_view.position = (R.tabs as Rect2).position * k
	_tabs_view.size = (R.tabs as Rect2).size * k
	_grid_view.position = (R.grid as Rect2).position * k
	_grid_view.size = (R.grid as Rect2).size * k
	_det_view.position = Vector2.ZERO
	_det_view.size = Vector2.ZERO
	p_pv_layout(F)
	_p57_overlay()
	_redraw()

func p57_buy_rect(i: int) -> Rect2:
	var c: = card_rect(i)
	var th: = p57_touch()
	var bw: = maxf(84.0 * P_SC, th * 2.2)
	return Rect2(c.end.x - 8.0 * P_SC - bw, c.end.y - 8.0 * P_SC - th, bw, th)

func _p57_overlay() -> void :
	if _p57_ov != null:
		move_child(_p57_ov, -1)
		_p57_ov.queue_redraw()
		return
	_p57_ov = Control.new()
	_p57_ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	_p57_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_p57_ov)
	_p57_ov.draw.connect(p57_draw_overlay)

func _p57_art(ci: CanvasItem, n: String, r: Rect2, mod: = Color.WHITE) -> void :
	var tx: = p57_t(n)
	if tx != null:
		ci.draw_texture_rect(tx, Rect2(r.position * k, r.size * k), false, mod)

func _p57_face() -> Texture2D:
	var ur = UiRoot.instance
	if ur != null and ur.top != null and ur.top.portrait != null:
		return ur.top.portrait
	if ur != null and ur.main != null and ur.main.get("self_ent") != null and ur.main.self_ent.get("chr") != null:
		var key: = UiRoot.p52_face(str(ur.main.self_ent.chr.style))
		if key != "":
			return UiTheme.circle_tex("res://assets/icons/%s.png" % key)
	return null

func p57_draw() -> void :
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0.02, 0.02, 0.022))
	var F: Rect2 = R.frame
	load("res://scripts/ui/hd_ui.gd").panel_bg(self, Rect2(F.position * k, F.size * k), k)
	var H: Rect2 = R.head
	var x: = H.position.x + 14.0
	var mp: = p57_t("mall_mainpic")
	if mp != null:
		var bh: = H.size.y - 8.0
		var bw: = bh * mp.get_size().x / mp.get_size().y
		draw_texture_rect(mp, Rect2(Vector2(x, H.position.y + 4.0) * k, Vector2(bw, bh) * k), false)
		x += bw + 16.0

	var fs: = H.size.y - 10.0
	var ft: = _p57_face()
	_p57_art(self, "mall_faceframe", Rect2(x, H.position.y + 5.0, fs, fs))
	if ft != null:
		draw_texture_rect(ft, Rect2(Vector2(x + fs * 0.12, H.position.y + 5.0 + fs * 0.12) * k, Vector2(fs * 0.76, fs * 0.76) * k), false)
	x += fs + 10.0
	_t(self, Vector2.ZERO, Vector2(x, H.position.y + H.size.y * 0.5 - 3.0), str(me.get("name", "")), _p57_fs(14.0), UiTheme.TEXT, 700)
	var sy: = H.position.y + H.size.y * 0.5 + 3.0 * P_SC
	_p57_silk(self, Rect2(x, sy, 15 * P_SC, 15 * P_SC))
	var p350_s: = silk(units) + " Silk"
	p350_fit(x, p350_s)
	_t(self, Vector2.ZERO, Vector2(x + 20.0 * P_SC, sy + 13.0 * P_SC), p350_s, p350_fs, Color(1.0, 0.9, 0.55), 700)
	p288_gift_line(x + 20.0 * P_SC + _tw(p350_s, p350_fs, 700) + p350_gap, sy)

	var sb: Rect2 = R.silkbuy
	if sb.size.x > 0.0 and p57_silk_url() != "":
		_p57_art(self, "mall_big_button_press" if _down == "p57silk|" else "mall_big_button", sb)
		_t(self, Vector2.ZERO, Vector2(sb.position.x, sb.position.y + sb.size.y * 0.5 + _p57_fs(12.5) * 0.36), "Buy Silk", _p57_fs(12.5), UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, sb.size.x)
	var cr: Rect2 = R.close
	var ct: Texture2D = P57_OSKIN.tex("common/com_windowclose_press" if _down == "close|" else "common/com_windowclose")
	if ct != null:
		draw_texture_rect(ct, Rect2(cr.position * k, cr.size * k), false)
	_p57_frames()
	_p57_art(self, "mall_back_wnd", R.main)
	p_pv_draw()
	for q in _sub_rects:
		var on: bool = q[0] == sub or str(q[0]) == "gen:" + p190_view_gender()
		var r: Rect2 = q[1]
		_p57_art(self, "mall_sub_tab_on" if on else "mall_sub_tab_off", r)
		_t(self, Vector2.ZERO, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + _p57_fs(12.5) * 0.36), p188_label(str(q[0])), 
			_p57_fs(12.5), UiTheme.TEXT if on else UiTheme.TEXT_DIM, 600, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if is_premium_tab(cur_tab()):
		var ps: = premium_state()
		var line: = ("Active: %s - %d day%s left" % [str(ps.tier).capitalize(), int(ps.days), "" if int(ps.days) == 1 else "s"]) if ps.tier != null else "No premium plan active"
		_t(self, Vector2.ZERO, Vector2(R.prem_state.position.x, R.prem_state.position.y + 12.0), line, _p57_fs(12.5), UiTheme.TEXT_DIM, 500)
	_p57_overlay()

func _p57_tab_icon_name(nm: String) -> String:
	var l: = nm.to_lower()
	if l.contains("devil"):
		return P57_TAB_ICON["devil"]
	for key in P57_TAB_ICON:
		if l.contains(key):
			return P57_TAB_ICON[key]
	return "mall_bundle_icon"

func p57_draw_tabs() -> void :
	var ts: = tabs()
	var o: = Vector2(0, _tab_scroll.offset)
	for i in mini(ts.size(), _tab_rects.size()):
		var t: Dictionary = ts[i] if ts[i] is Dictionary else {}
		var r: Rect2 = _tab_rects[i]
		var on: = i == tab
		var rr: = Rect2(r.position - o, r.size)
		_p57_art(_tabs_view, "mall_item_tab_on" if on else "mall_tab_off", rr, Color(1.15, 1.15, 1.15) if _down == "tab|%d" % i else Color.WHITE)
		var isz: = r.size.y * 0.72
		_p57_art(_tabs_view, _p57_tab_icon_name(str(t.get("name", ""))), Rect2(rr.position.x + r.size.y * 0.14, rr.position.y + r.size.y * 0.14, isz, isz))
		_t(_tabs_view, Vector2.ZERO, Vector2(rr.position.x + r.size.y * 0.14 + isz + 10.0, rr.position.y + r.size.y * 0.5 + _p57_fs(14.0) * 0.36), 
			_ellipsize(str(t.get("name", "")).trim_prefix("Premium - "), _p57_fs(14.0), 700, r.size.x - isz - 24.0), _p57_fs(14.0), UiTheme.TEXT if on else Color(0.86, 0.86, 0.88), 700)
	if _tab_scroll.can_scroll():
		var T: Rect2 = R.tabs
		var th: = maxf(18.0, T.size.y * T.size.y / _tab_scroll.content)
		var ty: = (T.size.y - th) * (_tab_scroll.offset / _tab_scroll.max_offset())
		_tabs_view.draw_rect(Rect2(Vector2(T.size.x - 3.0, ty) * k, Vector2(2.5, th) * k), Color(1, 1, 1, 0.3))

func p57_draw_card(i: int, s: Dictionary, o: Vector2) -> void :
	var ci: = _grid_view
	var r: = card_rect(i)
	var rr: = Rect2(r.position - o, r.size)
	var is_sel: bool = sel != null and str(sel) == s.itemId
	var dn: = _down == "pick|%s" % s.itemId
	p186_card(ci, "mall_item_wnd_focus" if is_sel or dn else "mall_item_wnd", rr)
	var ir: = p186_slot(rr)
	_p57_art(ci, "mall_icon_frame", ir)
	var tex: = _item_icon(s.itemId)
	if tex:
		ci.draw_texture_rect(tex, Rect2((ir.position + ir.size * 0.1) * k, ir.size * 0.8 * k), false)
	if float(s.qty) > 1.0:
		var q: = "x" + Db.num(float(s.qty))
		_t(ci, Vector2.ZERO, Vector2(ir.end.x - 2.0 - _tw(q, 11.0, 700), ir.end.y - 4.0), q, 11.0, Color.WHITE, 700)
	var d: = mdef(s.itemId)
	var nm: = p57_name(str(s.itemId), str(d.get("name", s.itemId)) if not d.is_empty() else str(s.itemId))
	var nx: = ir.end.x + 10.0 * P_SC
	var nw: = rr.end.x - nx - 8.0 * P_SC
	var p168_fs: = _p57_fs(15.0)
	while p168_fs > _p57_fs(10.5) and _tw(nm, p168_fs, 700) > nw:
		p168_fs -= 0.5
	var ny: = rr.position.y + 8.0 * P_SC + _p57_fs(15.0)
	_t(ci, Vector2.ZERO, Vector2(nx, ny), _ellipsize(nm, p168_fs, 700, nw), p168_fs, UiTheme.TEXT, 700)
	var br: = card_buy_rect(i)
	var brr: = Rect2(br.position - o, br.size)
	var py: = ny + 4.0 * P_SC + _p57_fs(15.0) * 0.6
	var sz: = 14.0 * P_SC
	_p57_silk(ci, Rect2(nx, py - sz * 0.5, sz, sz))
	_t(ci, Vector2.ZERO, Vector2(nx + sz + 5.0 * P_SC, py + _p57_fs(15.0) * 0.36), Db.num(float(s.jade)), _p57_fs(15.0), Color(1.0, 0.9, 0.55), 700)
	p_pv_draw_prev(ci, i, str(s.itemId), o)
	py = brr.position.y + brr.size.y * 0.5
	_p57_art(ci, "mall_button_press" if _down == "quick|%s" % s.itemId else "mall_button", brr)
	_t(ci, Vector2.ZERO, Vector2(brr.position.x, py + _p57_fs(13.5) * 0.36), "BUY", _p57_fs(13.5), UiTheme.TEXT, 800, HORIZONTAL_ALIGNMENT_CENTER, brr.size.x)


func p57_action(act: String, arg) -> bool:
	match act:
		"quick":
			_p57_open_confirm(str(arg), false)
			return true
		"pvprev":
			p_pv_try(str(arg))
			_redraw()
			return true
		"pvturn":
			return true
		"pick":
			if is_premium_tab(cur_tab()):
				_p57_open_confirm(str(arg), true)
				return true
		"p57ok":
			if _p57_confirm.is_empty():
				return true
			sel = _p57_confirm.id
			qty = clampi(qty, 1, p208_max_qty())
			_p57_confirm = {}
			confirm_until = 0.0
			buy()
			_redraw()
			return true
		"p57cancel":
			_p57_confirm = {}
			qty = 1
			_redraw()
			return true
		"p208q":
			var mx: = p208_max_qty()
			match str(arg):
				"qmin": qty = 1
				"qdec": qty = maxi(1, qty - 1)
				"qinc": qty = mini(mx, qty + 1)
				"qmax": qty = mx
			_redraw()
			return true
		"p57silk":
			p57_buy_silk()
			return true
	return false

func _p57_open_confirm(id: String, prem: bool) -> void :
	if busy != "":
		return
	sel = id
	qty = 1
	var nm: = id
	var price: = 0.0
	if prem:
		var td: = sel_tier()
		nm = str(td.get("label", td.get("tier", id)))
		price = _num(td.get("priceJade"), 0.0)
	else:
		var e: = sel_item()
		var d: = mdef(id)
		nm = p57_name(id, str(d.get("name", id)) if not d.is_empty() else id)
		price = float(e.get("jade", 0.0)) if not e.is_empty() else 0.0
	_p57_confirm = {"id": id, "prem": prem, "name": nm, "price": price}
	_redraw()

func _p57_box_rect(h: float) -> Rect2:
	var w: = minf(_css.x - 40.0, 330.0 * (1.2 if _p57_mobile() else 1.0))
	return Rect2((_css.x - w) * 0.5, (_css.y - h) * 0.5, w, h)

func _p57_confirm_layout() -> Dictionary:
	var th: = p57_touch()
	var qh: = (th + 30.0) if p208_has_qty() else 0.0
	var B: = _p57_box_rect(40.0 + 64.0 + 16.0 + qh + th + 18.0)
	var bw: = (B.size.x - 3.0 * 16.0) * 0.5
	var by: = B.end.y - 16.0 - th
	var L: = {"box": B, "ok": Rect2(B.position.x + 16.0, by, bw, th), "cancel": Rect2(B.position.x + 32.0 + bw, by, bw, th)}
	if qh > 0.0:
		var qy: = B.position.y + 40.0 + 64.0 + 14.0
		var sb: = th
		var lw: = 84.0
		var x: = B.position.x + (B.size.x - (sb * 4.0 + 6.0 * 4.0 + lw)) * 0.5
		L["qmin"] = Rect2(x, qy, sb, sb)
		L["qdec"] = Rect2(x + sb + 6.0, qy, sb, sb)
		L["qlabel"] = Rect2(x + sb * 2.0 + 12.0, qy, lw, sb)
		L["qinc"] = Rect2(x + sb * 2.0 + 18.0 + lw, qy, sb, sb)
		L["qmax"] = Rect2(x + sb * 3.0 + 24.0 + lw, qy, sb, sb)
		L["total_y"] = qy + sb + 20.0
	return L

func p57_confirm_hit(p: Vector2) -> Dictionary:
	var L: = _p57_confirm_layout()
	for q in ["qmin", "qdec", "qinc", "qmax"]:
		if L.has(q) and (L[q] as Rect2).has_point(p):
			return {"id": "p208q", "arg": q}
	if (L.ok as Rect2).has_point(p):
		return {"id": "p57ok"}
	if (L.cancel as Rect2).has_point(p) or not (L.box as Rect2).has_point(p):
		return {"id": "p57cancel"}
	return {"id": ""}

func _p57_msgbox(ci: CanvasItem, B: Rect2, title: String) -> void :
	ci.draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0, 0, 0, 0.45))
	ci.draw_rect(Rect2((B.position + Vector2(6, 6)) * k, (B.size - Vector2(12, 12)) * k), Color(0.05, 0.05, 0.05, 0.96))
	P57_OSKIN.frame9(ci, Rect2(B.position * k, B.size * k), "frame/msgbox2_window_", 1.0 * k)
	var band: = P57_OSKIN.top_h("frame/msgbox2_window_", 1.0 * k) / k
	_t(ci, Vector2.ZERO, Vector2(B.position.x, B.position.y + band * 0.5 + _p57_fs(13.0) * 0.36), title, _p57_fs(13.0), UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, B.size.x)

func p57_draw_overlay() -> void :
	var ci: = _p57_ov
	if not _p57_confirm.is_empty():
		var L: = _p57_confirm_layout()
		var B: Rect2 = L.box
		_p57_msgbox(ci, B, "Buy this item?" if not bool(_p57_confirm.prem) else "Activate this plan?")
		var y: = B.position.y + 44.0
		var ir: = Rect2(B.position.x + 18.0, y, 64.0, 64.0)
		_p57_art(ci, "mall_icon_frame", ir)
		if not bool(_p57_confirm.prem):
			var tex: = _item_icon(str(_p57_confirm.id))
			if tex:
				ci.draw_texture_rect(tex, Rect2((ir.position + ir.size * 0.1) * k, ir.size * 0.8 * k), false)
		else:
			_p57_art(ci, "mall_premium_icon", ir.grow(-12.0))
		var nx: = ir.end.x + 12.0
		_t(ci, Vector2.ZERO, Vector2(nx, y + 24.0), _ellipsize(str(_p57_confirm.name), _p57_fs(15.0), 700, B.end.x - nx - 14.0), _p57_fs(15.0), UiTheme.TEXT, 700)
		_p57_silk(ci, Rect2(nx, y + 38.0, 18, 18))
		_t(ci, Vector2.ZERO, Vector2(nx + 23.0, y + 52.0), Db.num(float(_p57_confirm.price)) + " Silk", _p57_fs(15.0), Color(1.0, 0.9, 0.55), 700)
		if L.has("qlabel"):
			p208_draw_qty(ci, L)
		for b in [["ok", "OK"], ["cancel", "Cancel"]]:
			var r: Rect2 = L[b[0]]
			P57_OSKIN.button(ci, Rect2(r.position * k, r.size * k), b[1], "press" if _down == "p57%s|" % b[0] else "", _p57_fs(14.0) * k)
	elif busy != "" or _toast != "":
		var text: = busy if busy != "" else _toast
		var th: = p57_touch()
		var B: = _p57_box_rect(40.0 + 34.0 + 10.0)
		_p57_msgbox(ci, B, "Item Mall")
		_t(ci, Vector2.ZERO, Vector2(B.position.x + 12.0, B.position.y + 40.0 + 20.0), _ellipsize(text, _p57_fs(13.5), 600, B.size.x - 24.0), _p57_fs(13.5), 
			Color(1, 0.6, 0.55) if _toast_kind == "bad" and busy == "" else UiTheme.TEXT, 600, HORIZONTAL_ALIGNMENT_CENTER, B.size.x - 24.0)

func _p57_silk(ci: CanvasItem, r: Rect2) -> void :
	var t: = _tex(COIN)
	if t != null:
		ci.draw_texture_rect(t, Rect2(r.position * k, r.size * k), false)


func p57_name(id: String, nm: String) -> String:
	if id.begins_with("devil_spirit_") or id.begins_with("gift_devil_spirit_"):
		nm = Db.p_no_time(nm)
	var p168_defs = catalog().get("defs")
	var go: = str((p168_defs.get(id, {}) as Dictionary).get("genderOnly", "")) if p168_defs is Dictionary and p168_defs.get(id) is Dictionary else ""
	if go != "" and not nm.ends_with("(" + go + ")"):
		nm = "%s (%s)" % [nm, go]
	if id.ends_with("2") and id.length() > 1:
		var b: = mdef(id.substr(0, id.length() - 1))
		if not b.is_empty() and str(b.get("name", "")) == nm:
			return nm + " II"
	return nm



func _p57_frames() -> void :
	var B: Rect2 = (R.body as Rect2).grow(-3.0)
	P57_OSKIN.frame9(self, Rect2(B.position * k, B.size * k), "mall/mall_sub_wnd_", k * 0.5)
	var T: Rect2 = (R.tabs as Rect2).grow(3.0)
	P57_OSKIN.frame9(self, Rect2(T.position * k, T.size * k), "mall/mall_ava_wnd_", k * 0.5)




func p57_silk_url() -> String:
	if load("res://scripts/store_policy.gd").hide_real_money():
		return ""


	var ur = UiRoot.instance
	var u = null
	if ur != null and ur.main != null and ur.main.has_method("p21e_flag"):
		u = ur.main.p21e_flag("silkContactUrl", "")
	var s: = "" if u == null else str(u).strip_edges()
	return s if s.begins_with("https://") else ""

func p57_buy_silk() -> void :
	var u: = p57_silk_url()
	if u == "":
		return
	var txt: = "Hi, I want to buy Silk. Character: %s" % str(me.get("name", ""))
	var full: = u + ("&" if u.contains("?") else "?") + "text=" + txt.uri_encode()
	print("JOBSRO mall buy silk -> ", u)
	OS.shell_open(full)





const P180_FILE: = "user://mall_live.json"
const P180_EMPTY: = {"tabs": [], "defs": {}, "premium": [], "loading": true}
var _p180_failed: = false
var _p180_tried: = false

func p180_cached() -> bool:
	if _p180_tried:
		return cat is Dictionary
	_p180_tried = true
	if not FileAccess.file_exists(P180_FILE):
		return false
	var j = JSON.parse_string(FileAccess.get_file_as_string(P180_FILE))
	if not (j is Dictionary) or not (j.get("tabs") is Array):
		return false
	for t in j.tabs:
		if t is Dictionary and t.get("items") is Array:
			t.items = (t.items as Array).filter( func(e): return not (e is Dictionary and devil_hidden(str(e.get("itemId", "")))))
	cat = j
	return true

func p180_save(j: Dictionary) -> void :
	var f: = FileAccess.open(P180_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(j))
		f.close()





const P186_W: = 200.0
const P186_H: = 84.0
const P186_SPLIT: = 61.0

func p186_slot(rr: Rect2) -> Rect2:
	var sc: = rr.size.y / P186_H
	return Rect2(rr.position + Vector2(6.0, 6.0) * sc, Vector2(49.0, 49.0) * sc)

func p186_card(ci: CanvasItem, n: String, rr: Rect2) -> void :
	var tx: = p57_t(n)
	if tx == null:
		return
	var sc: = rr.size.y / P186_H
	var tw: = float(tx.get_width())
	var th: = float(tx.get_height())
	var fx: = tw / P186_W
	var lw: = minf(P186_SPLIT * sc, rr.size.x)
	ci.draw_texture_rect_region(tx, Rect2(rr.position * k, Vector2(lw, rr.size.y) * k), Rect2(0, 0, P186_SPLIT * fx, th))
	ci.draw_texture_rect_region(tx, Rect2((rr.position + Vector2(lw, 0)) * k, Vector2(rr.size.x - lw, rr.size.y) * k), Rect2(P186_SPLIT * fx, 0, tw - P186_SPLIT * fx, th))




func p188_degree_subs(t: Dictionary) -> Array:
	if t.get("subTabs") is Array and not (t.subTabs as Array).is_empty():
		var so: Array = []
		for x in t.subTabs:
			so.append(["srv:" + str(x), str(x)])
		if not sub.begins_with("srv:") or not (t.subTabs as Array).has(sub.substr(4)):
			sub = str(so[0][0])
		return so
	var degs: = {}
	for s2 in t.get("items", []):
		if not (s2 is Dictionary):
			continue
		var d: = mdef(str(s2.get("itemId", "")))
		if str(d.get("type", "")) != "magicstone" or int(d.get("degree", 0)) <= 0:
			return []
		degs[int(d.degree)] = true
	if degs.size() < 2:
		return []
	var ks: = degs.keys()
	ks.sort()
	var out: Array = []
	for dg in ks:
		out.append(["deg:%d" % int(dg), "D%d" % int(dg)])
	if not sub.begins_with("deg:") or not degs.has(int(sub.substr(4))):
		sub = str(out[0][0])
	return out


func p188_label(key: String) -> String:
	if key.begins_with("srv:"):
		return key.substr(4)
	if key.begins_with("deg:"):
		return "D" + key.substr(4)
	if key.begins_with("gen:"):
		return "M" if key == "gen:male" else "F"
	return str(SUB_LABEL.get(key, "All"))




var p190_gender: = ""

func p190_view_gender() -> String:
	if p190_gender != "":
		return p190_gender
	return "female" if str(me.get("gender", "")) == "female" else "male"

func p190_avatar_tab(_t: Dictionary) -> bool:
	return false





func p208_has_qty() -> bool:
	return not _p57_confirm.is_empty() and not bool(_p57_confirm.get("prem", false))

func p208_max_qty() -> int:
	var e: = sel_item()
	if e.is_empty():
		return 1
	for s2 in cur_tab().get("items", []):
		if s2 is Dictionary and str(s2.get("itemId", "")) == str(e.itemId) and _num(s2.get("maxQty"), 0.0) >= 1.0:
			return int(s2.maxQty)
	var d: = mdef(str(e.itemId))
	return 50 if int(d.get("stackMax", 1)) > 1 or float(e.get("qty", 1)) > 1.0 else 10

func p208_draw_qty(ci: CanvasItem, L: Dictionary) -> void :
	var mx: = p208_max_qty()
	for b in [["qmin", "«", qty > 1], ["qdec", "−", qty > 1], ["qinc", "+", qty < mx], ["qmax", "»", qty < mx]]:
		var r: Rect2 = L[b[0]]
		var st: = "disable" if not bool(b[2]) else ("press" if _down == "p208q|%s" % b[0] else "")
		P57_OSKIN.button(ci, Rect2(r.position * k, r.size * k), b[1], st, _p57_fs(16.0) * k)
	var lr: Rect2 = L.qlabel
	ci.draw_rect(Rect2(lr.position * k, lr.size * k), Color(0, 0, 0, 0.55))
	ci.draw_rect(Rect2(lr.position * k, lr.size * k), Color(0.72, 0.62, 0.38, 0.8), false, maxf(1.0, k * 0.5))
	_t(ci, Vector2.ZERO, Vector2(lr.position.x, lr.position.y + lr.size.y * 0.5 + _p57_fs(15.0) * 0.36), str(qty), _p57_fs(15.0), UiTheme.TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER, lr.size.x)
	var B: Rect2 = L.box
	var tot: = float(_p57_confirm.price) * qty
	var txt: = "Total  " + Db.num(tot) + " Silk"
	_t(ci, Vector2.ZERO, Vector2(B.position.x, float(L.total_y)), txt, _p57_fs(14.0), Color(1.0, 0.9, 0.55) if (is_nan(units) or units / 100.0 >= tot) else Color(1, 0.55, 0.5), 700, HORIZONTAL_ALIGNMENT_CENTER, B.size.x)





static func p213_no_local_pets(c: Dictionary) -> void :
	for t in c.get("tabs", []):
		if t is Dictionary and t.get("items") is Array:
			t.items = (t.items as Array).filter( func(e):
				var iid: = str(e.get("itemId", "")) if e is Dictionary else ""
				return not (iid.begins_with("pet_") or iid.contains("_flute") or iid.contains("pet2_") or iid.contains("_pet_")))



func p288_gift_line(gx: float, sy: float) -> void :
	var ur = UiRoot.instance
	var g: int = int(ur.p288_gift) if ur != null else -1
	if g < 0:
		return
	var s: = Db.num(g) + " Gift Silk"
	var sb: Rect2 = R.get("silkbuy", Rect2())
	if gx + 20.0 + _tw(s, p350_fs, 700) > p350_right() + 1.0:
		return
	var p289_t: = _tex(P289_GIFT_ICON)
	if p289_t != null:
		draw_texture_rect(p289_t, Rect2(Vector2(gx, sy) * k, Vector2(15, 15) * P_SC * k), false)
	_t(self, Vector2.ZERO, Vector2(gx + 20.0 * P_SC, sy + 13.0 * P_SC), s, p350_fs, Color(1.0, 0.9, 0.55), 700)



const P289_GIFT_ICON: = "res://assets/icons/jade.png"







var p350_fs: = 13.0
var p350_gap: = 40.0

static func p350_num(v):
	if v is int or v is float:
		return float(v)
	if v is String and (v as String).strip_edges().is_valid_float():
		return (v as String).strip_edges().to_float()
	return null

func p350_retry(n: int) -> void :
	if not is_inside_tree():
		return
	get_tree().create_timer(3.0 if n < 5 else 15.0).timeout.connect( func():
		if visible and is_nan(units):
			_send("exch.open", {})
			p350_retry(n + 1))

func p350_right() -> float:
	var sb: Rect2 = R.get("silkbuy", Rect2())
	if sb.size.x > 0.0 and p57_silk_url() != "":
		return sb.position.x - 8.0
	var cr: Rect2 = R.get("close", Rect2())
	return cr.position.x - 8.0 if cr.size.x > 0.0 else 1000000000.0

func p350_fit(x: float, silk_s: String) -> void :
	var ur = UiRoot.instance
	var g: int = int(ur.p288_gift) if ur != null else -1
	var gift_s: = (Db.num(g) + " Gift Silk") if g >= 0 else ""
	var room: = p350_right() - x
	p350_fs = _p57_fs(13.0)
	p350_gap = 40.0
	while true:
		var need: = 20.0 + _tw(silk_s, p350_fs, 700)
		if gift_s != "":
			need += p350_gap + 20.0 + _tw(gift_s, p350_fs, 700)
		if need <= room or p350_fs <= 9.0:
			return
		if p350_gap > 16.0:
			p350_gap = maxf(16.0, p350_gap - 8.0)
		else:
			p350_fs = maxf(9.0, p350_fs - 0.5)




func p409_close_tap() -> Rect2:
	var cr: Rect2 = R.get("close", Rect2())
	if cr.size.x <= 0.0:
		return Rect2()
	return cr.grow(3.0).merge(P57_OSKIN.close_tap(cr, 1.0))







const P_PV_TRY: = preload("res://scripts/ui/mall_try_on.gd")
var p_pv: Node = null
var p_pv_img: Control = null

func p_pv_w(F: Rect2) -> float:
	var colh: = F.size.y - maxf(52.0 * P_SC, p57_touch() + 14.0 * P_SC) - 12.0
	return clampf(minf(F.size.x * 224.0 / 800.0, colh * 224.0 / 372.0), 150.0, 300.0)

func p_pv_layout(F: Rect2) -> void :
	var B: Rect2 = R.body
	var w: = p_pv_w(F)
	var x: = F.end.x - 10.0 - w
	var top: = B.position.y + 4.0
	var colh: = B.end.y - 8.0 - top
	var s: = minf(w / 224.0, colh / 372.0)
	var fw: = 224.0 * s
	var fx: = x + (w - fw) * 0.5
	R.pv_col = Rect2(x, top, w, colh)
	R.pv_frame = Rect2(fx, top, fw, 372.0 * s)
	R.pv = Rect2(fx + 3.0 * s, top + 4.0 * s, 215.0 * s, 364.0 * s)
	var rest: = colh - 372.0 * s
	R.pv_wnd = Rect2(fx, top + 372.0 * s, fw, rest) if rest > 12.0 else Rect2()
	if p_pv_img != null:
		p_pv_img.position = (R.pv as Rect2).position * k
		p_pv_img.size = (R.pv as Rect2).size * k
	if p_pv != null:
		p_pv.set_render_size(p_pv_px())

func p_pv_px() -> Vector2i:
	var r: Rect2 = R.get("pv", Rect2(0, 0, 215, 332))
	var vr: = get_viewport().get_visible_rect().size
	var ws: = Vector2(DisplayServer.window_get_size())
	var phys: = maxf(1.0, ws.x / maxf(1.0, vr.x)) if ws.x > 0.0 else 1.0
	return Vector2i(int(r.size.x * k * phys), int(r.size.y * k * phys))

func p_pv_open() -> void :
	if p_pv_img == null:
		p_pv_img = Control.new()
		p_pv_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p_pv_img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(p_pv_img)
		p_pv_img.draw.connect( func():
			if p_pv != null and p_pv.has_image:
				p_pv_img.draw_texture_rect(p_pv.texture(), Rect2(Vector2.ZERO, p_pv_img.size), false))
	p_pv_img.visible = true
	if p_pv == null:
		p_pv = P_PV_TRY.new()
		p_pv.warm_frames = 8
		p_pv.yaw_deg = 0.0
		p_pv.fill_v = 0.66
		p_pv.p306_hat_top = true
		add_child(p_pv)
		if p_pv.vp != null:
			p_pv.vp.scaling_3d_scale = 1.0
		var ur = UiRoot.instance
		var m = ur.main if ur != null else null
		p_pv.p285_match_world(m)
		p_pv.rendered.connect( func(): if p_pv_img != null: p_pv_img.queue_redraw())
		p_pv.set_render_size(p_pv_px())
		var p_fr: = p57_t("mall_charac_frame")
		if p_fr != null:
			var p_fk: = Vector2(p_fr.get_size()) / Vector2(224.0, 372.0)
			p_pv.set_backdrop(p_fr, Rect2(Vector2(3.0, 4.0) * p_fk, Vector2(215.0, 364.0) * p_fk))
		if p_pv.setup_from(m):
			p_pv.refresh()

func p_pv_free() -> void :
	if p_pv != null:
		p_pv.queue_free()
		p_pv = null
	if p_pv_img != null:
		p_pv_img.visible = false

func p_pv_try(id: String) -> void :
	if p_pv != null and id != "":
		p_pv.try_item(id, mdef(id))

func p_pv_turn(dx: float) -> void :
	if p_pv != null:
		p_pv.turn(dx * 0.9)

func p_pv_hit(p: Vector2) -> Dictionary:
	if not R.has("pv_col"):
		return {}
	if (R.pv_col as Rect2).has_point(p):
		return {"id": "pvturn", "area": "pv"}
	return {}

func p_pv_draw() -> void :
	if not R.has("pv_frame"):
		return
	_p57_art(self, "mall_charac_frame", R.pv_frame)
	if (R.pv_wnd as Rect2).size.y > 0.0:
		_p57_art(self, "mall_charac_wnd", R.pv_wnd)
	if p_pv_img != null:
		p_pv_img.queue_redraw()





const P_SC: = 0.72

func p_pv_can(id: String) -> bool:
	return P_PV_TRY.kind_of(mdef(id)) != ""

func p_pv_prev_rect(i: int) -> Rect2:
	var b: = p57_buy_rect(i)
	return Rect2(b.position.x - 6.0 * P_SC - b.size.x, b.position.y, b.size.x, b.size.y)

func p_pv_draw_prev(ci: CanvasItem, i: int, id: String, o: Vector2) -> void :
	if not p_pv_can(id):
		return
	var r: = p_pv_prev_rect(i)
	var rr: = Rect2(r.position - o, r.size)
	_p57_art(ci, "mall_avata_button_press" if _down == "pvprev|%s" % id else "mall_avata_button", rr)
	var fs: = _p57_fs(13.5)
	_t(ci, Vector2.ZERO, Vector2(rr.position.x, rr.position.y + rr.size.y * 0.5 + fs * 0.36), "Preview", fs, Color(0.98, 0.95, 0.85), 700, 
		HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)
