extends Node





















signal changed(what: String)




const MSG: = {
	"c_list": "event.list", 
	"c_register": "event.register", 
	"c_flag": "event.flag", 
	"c_leave": "event.leave", 
	"c_gift": "event.gift", 
	"s_list": "event.list", 
	"s_queue": "event.queue", 
	"s_transfer": "event.transfer", 
	"s_match": "event.match", 
	"s_event": "event.event", 
	"s_end": "event.end", 
	"s_gift": "event.gift", 
	"s_error": "event.error", 
	"s_err": "err", 
}

const F: = {
	"events": "events", "offline": "offline", 
	"id": "id", "type": "type", "name": "name", "enabled": "enabled", "state": "state", 
	"starts_at": "startsAt", "next_at": "nextAt", "ends_at": "endsAt", 
	"registered": "registered", "registered_me": "registeredMe", 
	"entry": "entry", "min_level": "minLevel", "max_level": "maxLevel", "max_players": "maxPlayers", 
	"fee": "fee", "fee_type": "type", "fee_amount": "amount", "premium_only": "premiumOnly", "party": "party", 
	"match_sec": "matchSec", "captures_to_win": "capturesToWin", 
	"cancel": "cancel", "key": "key", "count": "count", 
	"channel": "channel", "reason": "reason", "event_id": "eventId", "room": "room", 
	"arena": "arena", "timer_ms": "timerMs", "you": "you", "char_id": "charId", "team": "team", 
	"carrying": "carrying", "lives": "lives", "eliminated": "eliminated", 
	"teams": "teams", "score": "score", "has_key": "hasKey", "helmet": "helmet", "members": "members", 
	"level": "level", "kills": "kills", "deaths": "deaths", "captures": "captures", "left": "left", 
	"scores": "scores", "flags": "flags", "carrier": "carrier", "x": "x", "z": "z", 
	"carry_ends_at": "carryEndsAt", "returns_at": "returnsAt", "pole": "pole", "attach": "attach", 
	"gates": "gates", "open": "open", "opened_by": "openedBy", "key_holder": "keyHolder", 
	"objects": "objects", "kind": "kind", "model": "model", "model_empty": "modelEmpty", 
	"model_with_flag": "modelWithFlag", "r": "r", "respawn_sec": "respawnSec", 
	"alive": "alive", "total": "total", "players": "players", "gate": "gate", "rank": "rank", 
	"at": "at", "carry_sec": "carrySec", "attach_sec": "attachSec", 
	"killer": "killer", "killer_name": "killerName", "victim": "victim", "victim_name": "victimName", 
	"result": "result", "winner": "winner", "cancelled": "cancelled", "flag_held_by": "flagHeldBy", 
	"stats": "stats", "returns": "returns", "reward": "reward", "items": "items", "item_id": "itemId", 
	"qty": "qty", "gold": "gold", "silk": "silk", "why": "why", "refund": "refund", 
	"ok": "ok", "tickets": "tickets", "need": "need", "have": "have", 
}
const TYPE_SOOK: = "sook_ctf"
const TYPE_CTF: = "ctf"
const TYPE_SURVIVAL: = "survival"
const TRANSFER_TO_EVENT: = "event"


const Plates: = preload("res://scripts/nameplates.gd")
const HUD_PATH: = "res://scripts/ui/event_hud.gd"
const ARENA_PATH: = "res://scripts/event_arena.gd"
const WINDOW_PATH: = "res://scripts/ui/event_window.gd"
const DATA_PATH: = "res://data/sook_ctf.json"
const FEED_MAX: = 5
const FEED_MS: = 6000.0

static var instance: Node = null
static var DATA: = {}

var root = null
var main: Node = null
var hud: Control = null
var arena: Node = null


var events: Array = []
var offline: = false
var in_arena: = false
var in_match: = false
var game: = {}
var result: = {}
var gift: = {}
var feed: Array = []
var my_char: = ""
var sent_log: Array = []
var _ent_char: = {}
var _char_team: = {}
var _char_name: = {}
var _name_team: = {}

static func data() -> Dictionary:
	if DATA.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		DATA = j if j is Dictionary else {"strings": {}}
	return DATA


static func text(id: String, args: Array = []) -> String:
	var s: = id.substr(1) if id.begins_with("=") else str(data().get("strings", {}).get(id, ""))
	for a in args:
		var at: = -1
		for tok in ["%s", "%d", "%u"]:
			var i: = s.find(tok)
			if i >= 0 and (at < 0 or i < at):
				at = i
		if at < 0:
			break
		s = s.substr(0, at) + str(a) + s.substr(at + 2)
	return s

static func event_text(kind: String, args: Array = []) -> String:
	return text(str(data().get("eventTexts", {}).get(kind, "")), args)

static func error_text(key: String, d: Dictionary = {}) -> String:
	if P19R_EVENT_TEXT.has(key):
		return str(P19R_EVENT_TEXT[key])
	if key == "err.event.macro_forbidden" and p_srv_text(d) != "":
		return p_srv_text(d)
	var id: = str(data().get("errorTexts", {}).get(key, ""))
	if id == "":
		return p_srv_text(d)
	var s: = text(id)
	if key == "err.event.gift_tickets" and d.get("need") != null:
		s += " (%d/%d)" % [int(d.get("have", 0)), int(d.get("need", 0))]
	return s

static func type_name(t: String) -> String:
	var id: = str(data().get("typeNames", {}).get(t, ""))
	return text(id) if id != "" else t

func _ready() -> void :
	instance = self
	_merge_runtime_data()
	var net: = get_node_or_null("/root/Net")
	if net:
		net.frame.connect(on_frame)
	if root != null:
		hud = load(HUD_PATH).new()
		hud.ctf = self
		root.add_child(hud)
		root.move_child(hud, 0)
		_register_window()
	arena = load(ARENA_PATH).new()
	arena.ctf = self
	arena.main = main
	add_child(arena)
	_list_poll = Timer.new()
	_list_poll.wait_time = 60.0
	_list_poll.timeout.connect( func():
		if not in_match and not in_arena and main != null and bool(main.get("online")):
			request_list())
	add_child(_list_poll)
	_list_poll.start()

func _exit_tree() -> void :
	if instance == self:
		instance = null
	Plates.TEAM.clear()



func _merge_runtime_data() -> void :
	var d: = data()
	var Ent = load("res://scripts/entity.gd")
	var mm: Dictionary = Ent.modelmap()
	for k in d.get("modelmap", {}):
		if not mm.has(k):
			mm[k] = d.modelmap[k]
	var Chr = load("res://scripts/character.gd")
	var defs: Dictionary = Chr.item_defs()
	var items: Dictionary = d.get("items", {})
	for k in items:
		if not defs.has(k):
			defs[k] = items[k]
	var al: Dictionary = d.get("itemAliases", {})
	for k in al:
		if not defs.has(k) and items.has(al[k]):
			defs[k] = items[al[k]]


func _register_window() -> void :
	if root.has_method("win") and root.win("event") != null:
		return
	var w: Control = load(WINDOW_PATH).new()
	w.set("root", root)
	root.add_child(w)
	root.windows["event"] = w
	if w.has_signal("closed") and root.has_method("_on_registry_closed"):
		w.closed.connect( func(): root._on_registry_closed("event"))

func open_window(arg = null) -> void :
	if root != null and root.has_method("open_window"):
		root.open_window("event", arg)


func event_by_id(id: String) -> Dictionary:
	for e in events:
		if str(e.id) == id:
			return e
	return {}

func match_type() -> String:
	return str(game.get("type", ""))

func my_team() -> String:
	return str(game.get("you", {}).get("team", ""))

func carrying() -> bool:
	return in_match and bool(game.get("you", {}).get("carrying", false))

func team_games() -> bool:
	return match_type() in [TYPE_SOOK, TYPE_CTF, P216_TYPE] or p_score()

func team_of_char(cid: String) -> String:
	return str(_char_team.get(cid, ""))

func name_of_char(cid: String) -> String:
	return str(_char_name.get(cid, cid))


func team_of_entity(id: int) -> String:
	if main != null and id == int(main.self_id):
		return my_team()
	if p_ent_team.has(id) and str(p_ent_team[id]) != "":
		return str(p_ent_team[id])
	var cid: = str(_ent_char.get(id, ""))
	if cid != "" and _char_team.has(cid):
		return str(_char_team[cid])
	if main != null and main.ents.has(id):
		return str(_name_team.get(str(main.ents[id].ename), ""))
	return ""


func entity_of_char(cid: String) -> int:
	if cid == "" or main == null:
		return -1
	if cid == my_char:
		return int(main.self_id)
	for id in _ent_char:
		if str(_ent_char[id]) == cid and main.ents.has(id):
			return int(id)
	var nm: = str(_char_name.get(cid, ""))
	if nm != "":
		for id in main.ents:
			if main.ents[id].kind == "player" and str(main.ents[id].ename) == nm:
				return int(id)
	return -1

func self_level() -> int:
	if main != null and main.get("hud") != null:
		return int(main.hud.level)
	return 0

func ticket_count() -> int:
	if main == null or not main.has_method("_item_count"):
		return 0
	return int(main._item_count(str(data().get("tickets", {}).get("ticket", "sook_ticket"))))

func now_ms() -> float:
	var net: = get_node_or_null("/root/Net")
	if net != null and float(net.server_now()) > 1000000000000.0:
		return float(net.server_now())
	return Time.get_unix_time_from_system() * 1000.0


func timer_left() -> float:
	return maxf(0.0, float(game.get("timer_until", 0.0)) - Time.get_ticks_msec())



static func is_sook_npc(npc_id: String, model_key: String = "") -> bool:
	var s: Dictionary = data().get("sook", {})
	var ids: Array = s.get("npcIds", [])
	if npc_id != "" and (npc_id in ids or npc_id.to_lower() in ids):
		return true
	return model_key != "" and model_key == str(s.get("modelKey", "-"))


func _send(t: String, d: Dictionary) -> void :
	sent_log.append([t, d])
	if sent_log.size() > 64:
		sent_log.pop_front()
	var net: = get_node_or_null("/root/Net")
	if net:
		net.send(t, d)

func request_list() -> void :
	_send(MSG.c_list, {})

func register(event_id: String, cancel: = false) -> void :
	_send(MSG.c_register, {F.id: event_id, F.cancel: cancel})

func take_flag() -> void :
	if arena != null and arena.has_method("p213_press"):
		arena.p213_press()
		return
	if arena != null and arena.has_method("flag_action") and arena.flag_action() == P213_KEY_LABEL:
		_send("event.key", {})
		return

	_send(MSG.c_flag, {})

func leave_match() -> void :
	_send(MSG.c_leave, {})

func ask_gift(event_id: String) -> void :
	gift = {}
	_send(MSG.c_gift, {F.id: event_id})


func on_frame(t: String, d) -> void :
	if not (d is Dictionary):
		return
	load("res://scripts/events/arena_bases.gd").take(t, d)
	_p19r_announce(t, d)
	if t == "event.revive" or t == "protect.update":
		_p20zn_frame(t, d)
	elif t == "zone.init" or (t == "combat.death" and main != null and int(d.get("id", -1)) == int(main.get("self_id"))):
		p20zn_revive = {}
	elif t == "err" and str(d.get("key", "")).begins_with("err.event.revive"):
		_p20zw_refusal(d)
	if t == "notice.broadcast" or t == "sys.notice" or t == "event.winners":
		p20zx_take(t, d)
		changed.emit("match")
	match t:
		"zone.init":
			_on_zone_init(d)
			return
		"event.zone":
			ev_zone = d
			in_arena = bool(d.get("inEvent", d.has("mode")))
			if not in_arena:
				_clear_match()
			changed.emit("match")
			return
		"state.delta":
			var adds: Array = d.get("add", []) if d.get("add") is Array else []
			for a in adds:
				if a is Dictionary and a.get(F.char_id) != null:
					_ent_char[int(a.get("id", -1))] = cid_str(a.get(F.char_id))
				if a is Dictionary and a.get("eventTeam") != null:
					p_ent_team[int(a.get("id", -1))] = str(a.eventTeam)
			for id in d.get("rem", []):
				_ent_char.erase(int(id))
				p_ent_team.erase(int(id))
				Plates.TEAM.erase(int(id))
			if in_match and not adds.is_empty():
				refresh_plates()
			return
	if t == MSG.s_list:
		offline = bool(d.get(F.offline, false))
		events = []
		var p413_hid: Array = d.get("hidden") if d.get("hidden") is Array else []
		for e in d.get(F.events, []):
			if e is Dictionary:
				var ne: = _norm_event(e)
				if str(ne.id) in p413_hid:
					ne.hidden = true
				events.append(ne)
		changed.emit("list")
	elif t == MSG.s_queue:
		_on_queue(d)
	elif t == MSG.s_transfer:
		_on_transfer(d)
	elif t == MSG.s_match:
		_on_match(d)
	elif t == "tdefend.state":
		p218_state(d)
	elif t == "tdefend.result":
		p218_result = d
		changed.emit("match")
	elif t == "event.notice":
		p213_notice(d)
	elif t == MSG.s_event:
		p213_mute = p213_srv_notice
		p_score_event(d)
		_on_event(d)
		p213_mute = false
	elif t == MSG.s_end:
		p213_mute = p213_srv_notice
		_on_end(d)
		p213_mute = false
	elif t == MSG.s_gift:
		gift = {"ok": bool(d.get(F.ok, false)), "items": _items(d.get(F.items, [])), "gold": int(d.get(F.gold, 0)), 
			"silk": int(d.get(F.silk, 0)), "tickets": int(d.get(F.tickets, 0))}
		if gift.ok:
			banner(event_text("gift_ok"))
		changed.emit("gift")
	elif t == MSG.s_error or (t == MSG.s_err and str(d.get(F.key, "")).begins_with("err.event.")):
		var k: = str(d.get(F.key, ""))
		p213_local = {}
		if k in ["err.event.gift_tickets", "err.event.bag_full"]:
			gift = {"error": k, "need": d.get(F.need), "have": d.get(F.have)}
			changed.emit("gift")
		banner(error_text(k, d))

static func _num(v) -> float:
	return float(v) if v != null and (v is float or v is int) else 0.0

func _items(a) -> Array:
	var out: Array = []
	if a is Array:
		for r in a:
			if r is Dictionary:
				out.append({"item_id": str(r.get(F.item_id, "")), "qty": int(r.get(F.qty, 1))})
	return out

func _norm_event(e: Dictionary) -> Dictionary:
	var en: Dictionary = e.get(F.entry) if e.get(F.entry) is Dictionary else {}
	var fee: Dictionary = en.get(F.fee) if en.get(F.fee) is Dictionary else {}
	return {
		"id": str(e.get(F.id, "")), "type": str(e.get(F.type, "")), "name": str(e.get(F.name, "")) if e.get(F.name) != null else "", 
		"enabled": bool(e.get(F.enabled, true)), "state": str(e.get(F.state, "idle")), 
		"starts_at": _num(e.get(F.starts_at)), "next_at": _num(e.get(F.next_at)), 
		"count": int(e.get(F.registered, 0)) if e.get(F.registered) != null else 0, 
		"me": bool(e.get(F.registered_me, false)), 
		"min_level": int(e.get(F.min_level, en.get(F.min_level, 0))) if e.get(F.min_level, en.get(F.min_level)) != null else 0, 
		"max_level": int(e.get(F.max_level, en.get(F.max_level, 0))) if e.get(F.max_level, en.get(F.max_level)) != null else 0, 
		"max_players": int(en.get(F.max_players, 0)) if en.get(F.max_players) != null else 0, 
		"fee_type": str(fee.get(F.fee_type, "")), "fee_amount": int(fee.get(F.fee_amount, 0)) if fee.get(F.fee_amount) != null else 0, 
		"premium_only": bool(en.get(F.premium_only, false)), "party": str(en.get(F.party, "")) if en.get(F.party) != null else "", 
		"arena": str(en.get(F.arena, "")) if en.get(F.arena) != null else "", 
		"match_sec": int(e.get(F.match_sec, 0)) if e.get(F.match_sec) != null else 0, 
		"captures_to_win": int(e.get(F.captures_to_win, 0)) if e.get(F.captures_to_win) != null else 0, 
		"hidden": bool(e.get("hidden", false)) or e.get("listed") == false, 
		"reward": e.get("reward", e.get("rewardText", en.get("reward"))), 
		"desc": e.get("description", e.get("desc", e.get("details", e.get("lines")))), 
		"subtitle": e.get("subtitle"), "title": e.get("title"), "guildMode": bool(e.get("guildMode", false)), 
		"entry_text": en.get("text"), 
	}

func _on_queue(d: Dictionary) -> void :
	var id: = str(d.get(F.id, ""))
	var st: = str(d.get(F.state, ""))
	var e: = event_by_id(id)
	if e.is_empty() and id != "":
		e = _norm_event({F.id: id})
		events.append(e)
	if not e.is_empty():
		if st == "registered":
			e.me = true
		elif st == "unregistered":
			e.me = false
		if d.get(F.count) != null:
			e.count = int(d.get(F.count))
		if d.get(F.starts_at) != null:
			e.starts_at = _num(d.get(F.starts_at))
	match st:
		"registered":
			banner(event_text("registered"))
		"unregistered":
			banner(event_text("unregistered"))
		"refused":
			var s: = error_text(str(d.get(F.key, "")), d)
			banner(s if s != "" else str(d.get(F.key, "")))
	changed.emit("queue")
	changed.emit("list")

func _on_zone_init(d: Dictionary) -> void :
	var z: = str(d.get("zoneId", ""))
	var was: = in_arena
	in_arena = z in data().get("arena", {}).get("zones", ["sook_ctf", "ctf_arena"]) or z == "survival_colosseum"
	var s = d.get("self")
	if s is Dictionary and s.get(F.char_id) != null:
		my_char = cid_str(s.get(F.char_id))
	_ent_char.clear()
	p_ent_team.clear()
	for e in d.get("entities", []):
		if e is Dictionary and e.get(F.char_id) != null:
			_ent_char[int(e.get("id", -1))] = cid_str(e.get(F.char_id))
		if e is Dictionary and e.get("eventTeam") != null:
			p_ent_team[int(e.get("id", -1))] = str(e.eventTeam)
	if was and not in_arena:
		_clear_match()
	elif in_match:
		refresh_plates()
	if not in_arena:
		request_list.call_deferred()
	changed.emit("match")

func _on_match(d: Dictionary) -> void :
	var tu: float = float(game.get("timer_until", 0.0))
	if d.get(F.timer_ms) != null:
		tu = Time.get_ticks_msec() + _num(d.get(F.timer_ms))
	var g: = {
		"room": d.get(F.room), "event_id": str(d.get(F.event_id, "")), "type": str(d.get(F.type, "")), 
		"arena": str(d.get(F.arena, "")) if d.get(F.arena) != null else "", "state": str(d.get(F.state, "")), 
		"timer_until": tu, "starts_at": _num(d.get(F.starts_at)), "ends_at": _num(d.get(F.ends_at)), 
		"captures_to_win": int(d.get(F.captures_to_win, 0)) if d.get(F.captures_to_win) != null else 0, 
		"respawn_sec": _num(d.get(F.respawn_sec)), 
		"alive": int(d.get(F.alive, 0)) if d.get(F.alive) != null else -1, 
		"total": int(d.get(F.total, 0)) if d.get(F.total) != null else -1, 
	}
	var y: Dictionary = d.get(F.you) if d.get(F.you) is Dictionary else {}
	if y.get("respawnInMs") != null:
		g["p_respawn_until"] = Time.get_ticks_msec() + _num(y.respawnInMs) if _num(y.respawnInMs) > 0.0 else 0.0
	g["you"] = {"char_id": cid_str(y.get(F.char_id, my_char)), "team": str(y.get(F.team, "")) if y.get(F.team) != null else "", 
		"carrying": bool(y.get(F.carrying, false)), "lives": int(y.get(F.lives, -1)) if y.get(F.lives) != null else -1, 
		"eliminated": bool(y.get(F.eliminated, false))}
	if str(g.you.char_id) != "":
		my_char = str(g.you.char_id)
	_char_team.clear()
	_char_name.clear()
	_name_team.clear()
	var teams: = {}
	for tm in d.get(F.teams, []):
		if not (tm is Dictionary):
			continue
		var side: = str(tm.get(F.team, ""))
		var mem: Array = []
		for m in tm.get(F.members, []):
			if m is Dictionary:
				var cid: = cid_str(m.get(F.char_id, m.get("id", "")))
				var nm: = str(m.get(F.name, ""))
				mem.append({"char_id": cid, "name": nm, "level": int(m.get(F.level, 0)), "kills": int(m.get(F.kills, 0)), 
					"deaths": int(m.get(F.deaths, 0)), "captures": int(m.get(F.captures, 0)), "left": bool(m.get(F.left, false)), 
					"score": int(m.get(F.score, m.get(F.kills, 0)))})
				_char_team[cid] = side
				_char_name[cid] = nm
				_name_team[nm] = side
		var hm: Dictionary = tm.get(F.helmet) if tm.get(F.helmet) is Dictionary else {}
		teams[side] = {"name": str(tm.get(F.name, side)), "score": int(tm.get(F.score, 0)), "has_key": bool(tm.get(F.has_key, false)), 
			"helmet": {"m": str(hm.get("m", "")), "w": str(hm.get("w", ""))}, "members": mem}
	g["teams"] = teams
	if str(g.you.char_id) == "":
		p_you_by_name(g, teams)
	var sc: Dictionary = d.get(F.scores) if d.get(F.scores) is Dictionary else {}
	g["scores"] = {"red": int(sc.get("red", teams.get("red", {}).get("score", 0))), "blue": int(sc.get("blue", teams.get("blue", {}).get("score", 0)))}
	var fl: Array = []
	for f in d.get(F.flags, []):
		if f is Dictionary:
			var at: Dictionary = f.get(F.attach) if f.get(F.attach) is Dictionary else {}
			fl.append({"team": str(f.get(F.team, "")), "state": str(f.get(F.state, "")), 
				"carrier": str(f.get(F.carrier)) if f.get(F.carrier) != null else "", 
				"x": _num(f.get(F.x)), "z": _num(f.get(F.z)), "carry_ends_at": _num(f.get(F.carry_ends_at)), 
				"returns_at": _num(f.get(F.returns_at)), "pole": str(f.get(F.pole)) if f.get(F.pole) != null else "", 
				"attach_ends_at": _num(at.get(F.ends_at))})
	g["flags"] = fl
	var gs: Array = []
	for gt in d.get(F.gates, []):
		if gt is Dictionary:
			gs.append({"team": str(gt.get(F.team, "")), "id": str(gt.get(F.id, "")), "open": bool(gt.get(F.open, false)), 
				"opened_by": str(gt.get(F.opened_by)) if gt.get(F.opened_by) != null else "", 
				"x": _num(gt.get(F.x)), "z": _num(gt.get(F.z))})
	g["gates"] = gs
	var kh: Array = []
	for k in d.get(F.key_holder, []):
		kh.append(str(k))
	g["key_holder"] = kh
	var ob: Array = []
	for o in d.get(F.objects, []):
		if o is Dictionary:
			ob.append({"id": str(o.get(F.id, "")), "kind": str(o.get(F.kind, "")), "team": str(o.get(F.team, "")) if o.get(F.team) != null else "", 
				"x": _num(o.get(F.x)), "z": _num(o.get(F.z)), "r": _num(o.get(F.r)), 
				"model": str(o.get(F.model, "")) if o.get(F.model) != null else "", 
				"model_empty": str(o.get(F.model_empty, "")) if o.get(F.model_empty) != null else "", 
				"model_with_flag": str(o.get(F.model_with_flag, "")) if o.get(F.model_with_flag) != null else ""})
	g["objects"] = ob
	var pl: Array = []
	for p in d.get(F.players, []):
		if p is Dictionary:
			pl.append({"char_id": cid_str(p.get(F.char_id, "")), "name": str(p.get(F.name, "")), "kills": int(p.get(F.kills, 0)), 
				"lives": int(p.get(F.lives, 0)), "eliminated": bool(p.get(F.eliminated, false)), "rank": p.get(F.rank), "gate": str(p.get(F.gate, ""))})
			_char_name[str(p.get(F.char_id, ""))] = str(p.get(F.name, ""))
	g["players"] = pl
	g["towers"] = p216_towers(d)
	p218_match_extra(d, g)
	game = g
	in_match = str(g.state) != "ended"
	if in_match:
		result = {}
	refresh_plates()
	changed.emit("match")

func refresh_plates() -> void :
	Plates.TEAM.clear()
	Plates.p_team_icon.clear()
	if not in_match or not team_games() or main == null:
		return
	for id in main.ents:
		var e = main.ents[id]
		if is_instance_valid(e) and e.kind == "player":
			var t: = team_of_entity(int(id))
			if (t == "red" or t == "blue") and p_score():
				Plates.p_team_icon[int(id)] = t
			elif t == "red" or t == "blue":
				Plates.TEAM[int(id)] = t

func _feed(s: String, team: = "") -> void :
	feed.append({"text": s, "team": team, "until": Time.get_ticks_msec() + FEED_MS})
	while feed.size() > FEED_MAX:
		feed.pop_front()
	changed.emit("feed")

func _on_event(d: Dictionary) -> void :
	var ty: = str(d.get(F.type, ""))
	var nm: = str(d.get(F.name, "")) if d.get(F.name) != null else name_of_char(str(d.get(F.char_id, "")))
	var team: = str(d.get(F.team, "")) if d.get(F.team) != null else ""
	var mine: = my_team()
	match ty:
		"start":
			if d.get(F.ends_at) != null:
				game["ends_at"] = _num(d.get(F.ends_at))
			var sk: = "start_" + match_type()
			banner(event_text(sk if data().get("eventTexts", {}).has(sk) else "start"))
		"gate_open":
			banner(event_text("gate_open", [nm]))
			_feed("%s opened the gate" % nm, team)
		"flag_taken":

			var taker_team: = team_of_char(str(d.get(F.char_id, "")))
			var ours: = taker_team == mine if taker_team != "" else team != mine
			banner(event_text("flag_taken_ours", [nm]) if ours else event_text("flag_taken_theirs"))
			_feed("%s took the flag" % nm, taker_team)
		"flag_dropped":
			banner(event_text("flag_dropped"))
		"flag_returned":
			banner(event_text("flag_returned"))
		"capture":
			banner(event_text("capture_ours", [nm]) if team == mine else event_text("capture_theirs"))
			_feed("%s attached the flag" % nm, team)
		"reward_limit":
			banner(str(d.get("text", "You reached the maximum reward from this player in this match")))
		"kill":
			_feed("%s  ›  %s%s" % [load(HUD_PATH).hidden_nm(d.get(F.killer_name)), load(HUD_PATH).hidden_nm(d.get(F.victim_name)), "  (no reward)" if bool(d.get("limited", false)) else ""], team)
			if str(d.get(F.victim, "")) == my_char and team_games():
				banner(event_text("revive"))
		"sudden_death":
			if d.get(F.ends_at) != null:
				game["ends_at"] = _num(d.get(F.ends_at))
			banner(event_text("sudden_death"))
		"left":
			_feed("%s left" % nm, team)
		"attach_start":
			if str(d.get(F.char_id, "")) == my_char:
				banner(event_text("attach_start"))
		"attach_cancel":
			if str(d.get(F.char_id, "")) == my_char:
				p213_local = {}
				banner(event_text("attach_cancel"))
		"eliminated":
			if str(d.get(F.char_id, "")) == my_char:
				banner(event_text("eliminated", [str(d.get(F.rank, "?"))]))
			else:
				_feed("%s eliminated" % nm)
	changed.emit("match")

func _on_end(d: Dictionary) -> void :
	if d.get("arena") is Dictionary and (p_score() or p_styria_end()):
		d = p_score_end(d)
	var r: Dictionary = d.get(F.result) if d.get(F.result) is Dictionary else {}
	var st: Dictionary = d.get(F.stats) if d.get(F.stats) is Dictionary else {}
	var rw: Dictionary = d.get(F.reward) if d.get(F.reward) is Dictionary else {}
	var sc: Dictionary = r.get(F.scores) if r.get(F.scores) is Dictionary else game.get("scores", {})
	result = {"you": str(r.get(F.you, "")), "winner": str(r.get(F.winner, "")) if r.get(F.winner) != null else "", 
		"reason": str(r.get(F.reason, "")), "cancelled": bool(r.get(F.cancelled, false)), 
		"flag_held_by": str(r.get(F.flag_held_by, "")) if r.get(F.flag_held_by) != null else "", 
		"rank": r.get(F.rank), "scores": {"red": int(sc.get("red", 0)), "blue": int(sc.get("blue", 0))}, 
		"stats": {"kills": int(st.get(F.kills, 0)), "deaths": int(st.get(F.deaths, 0)), "captures": int(st.get(F.captures, 0)), "returns": int(st.get(F.returns, 0))}, 
		"items": _items(rw.get(F.items, [])), "gold": int(rw.get(F.gold, 0)), "silk": int(rw.get(F.silk, 0)), 
		"refund": d.get(F.refund), "type": match_type(), "team": my_team(), "to_chest": bool(rw.get("toChest", false)), 
		"home_at": Time.get_ticks_msec() + float(data().get("rules", {}).get("returnHomeSec", 10)) * 1000.0}
	var p413_gs = d.get("giftSilk", rw.get("giftSilk", r.get("giftSilk")))
	result["gift_silk"] = int(_num(p413_gs)) if p413_gs != null else 0
	if bool(r.get("guildMode", false)):
		result["guild_mode"] = true
		if r.get("guildRank") != null:
			result["rank"] = r.get("guildRank")
	in_match = false
	var you: = str(result.you)
	if you == "eliminated":
		banner(event_text(you, [str(result.rank)]))
	elif you in ["win", "loss", "draw", "cancelled", "left"] and not p_score() and not p_gb_end() and not p_styria_end():
		banner(event_text(you))
	Plates.TEAM.clear()
	changed.emit("result")
	changed.emit("match")
	if not p_arena_end(r, result) and not p_gb_end():
		open_window({"view": "result"})

func _clear_match() -> void :
	in_match = false
	game = {}
	feed.clear()
	Plates.TEAM.clear()
	_char_team.clear()
	_name_team.clear()
	changed.emit("match")





func _on_transfer(d: Dictionary) -> void :
	var net: = get_node_or_null("/root/Net")
	var ch: = int(d.get(F.channel, 0)) if d.get(F.channel) != null else 0
	print("JOBSRO event.transfer %s on ch %s" % [JSON.stringify(d), str(net.channel) if net != null else "?"])
	var forced: = bool(d.get("forced", false))
	if net == null or ch <= 0 or (ch == int(net.channel) and not forced):
		return
	var now: = Time.get_ticks_msec()
	if not forced and ch == _p19r_xfer_ch and now - _p19r_xfer_at < 3000:
		return
	_p19r_xfer_ch = ch
	_p19r_xfer_at = now
	if net.has_method("p19r_transfer"):
		net.p19r_transfer(ch)
	if str(d.get(F.reason, "")) == TRANSFER_TO_EVENT:
		net.set_meta("event_home_channel", int(net.channel))
		banner(event_text("transfer"))
	elif net.has_meta("event_home_channel"):
		net.remove_meta("event_home_channel")
	if root != null and root.has_method("_switch_channel"):
		root._switch_channel(ch)

func banner(s: String) -> void :
	if p213_mute:
		return
	if s != "" and load("res://scripts/ui/orig_notice.gd").say(s, "quest"):
		return
	if s != "" and hud != null and hud.has_method("push_banner"):
		hud.push_banner(s)







func dev(a: PackedStringArray) -> void :
	var now: = now_ms()
	var cmd: = a[0] if a.size() > 0 else "list"
	var arg: = a[1] if a.size() > 1 else ""
	var me_name: = str(main.hud.cname) if main != null and main.get("hud") != null else "p1"
	var me: = my_char if my_char != "" else "1001"
	var mine: = my_team() if my_team() != "" else "blue"
	var other: = "red" if mine == "blue" else "blue"
	var sk: = match_type() if match_type() != "" else TYPE_SOOK
	match cmd:
		"list":
			on_frame(MSG.s_list, {F.events: [
				{F.id: "sook_ctf", F.type: TYPE_SOOK, F.name: "Capture the Flag", F.enabled: true, F.state: "registration", 
					F.starts_at: now + 300000.0, F.next_at: now + 7500000.0, F.registered: 7, F.registered_me: false, 
					F.entry: {F.min_level: 20, F.max_level: 90, F.max_players: 32, F.fee: {F.fee_type: "gold", F.fee_amount: 0}, F.party: "allowed"}, 
					F.match_sec: 1200}, 
				{F.id: "ctf_default", F.type: TYPE_CTF, F.name: "Capture the Flag (Battle Arena)", F.enabled: true, F.state: "idle", 
					F.next_at: now + 5400000.0, F.registered: 0, F.registered_me: false, 
					F.entry: {F.min_level: 20, F.max_level: 90, F.arena: "S", F.max_players: 16, F.fee: {F.fee_type: "gold", F.fee_amount: 100000}}, 
					F.match_sec: 900, F.captures_to_win: 3}, 
				{F.id: "survival_default", F.type: TYPE_SURVIVAL, F.name: "Survival Arena", F.enabled: true, F.state: "idle", 
					F.registered: 0, F.entry: {F.min_level: 30, F.max_players: 12}}]})
		"reg":
			on_frame(MSG.s_queue, {F.id: "sook_ctf", F.state: "registered", F.count: 8, F.starts_at: now + 290000.0})
		"unreg":
			on_frame(MSG.s_queue, {F.id: "sook_ctf", F.state: "unregistered", F.count: 7})
		"refuse":
			on_frame(MSG.s_queue, {F.id: "sook_ctf", F.state: "refused", F.key: arg if arg != "" else "err.event.level"})
		"match", "run":
			var ty: = arg if cmd == "match" and arg != "" else sk
			var side: = (a[2] if a.size() > 2 else "blue") if cmd == "match" else mine
			var oth: = "red" if side == "blue" else "blue"
			_dev_char_ids()
			var st: = "camp" if cmd == "match" else "running"
			on_frame(MSG.s_match, _dev_match(ty, side, oth, st, "white" if ty == TYPE_SOOK else "home", "", false))
			if cmd == "run":
				on_frame(MSG.s_event, {F.type: "start", F.ends_at: now + 1200000.0})
		"take":
			on_frame(MSG.s_match, _dev_match(sk, mine, other, "running", "carried", me, true))
			on_frame(MSG.s_event, {F.type: "flag_taken", F.team: "neutral" if sk == TYPE_SOOK else other, F.char_id: me, F.name: me_name, F.carry_sec: 60})
		"drop":
			on_frame(MSG.s_match, _dev_match(sk, mine, other, "running", "dropped", "", false))
			on_frame(MSG.s_event, {F.type: "flag_dropped", F.team: "neutral", F.char_id: me, F.reason: "carrier_killed"})
		"pole":
			var pt: = arg if arg != "" else mine
			var gm: = _dev_match(sk, mine, other, "running", "pole", "", false)
			gm[F.flags][0][F.pole] = pt
			on_frame(MSG.s_match, gm)
			on_frame(MSG.s_event, {F.type: "capture", F.team: pt, F.char_id: me, F.name: me_name})
		"white":
			on_frame(MSG.s_match, _dev_match(sk, mine, other, "running", "white", "", false))
			on_frame(MSG.s_event, {F.type: "flag_returned", F.team: "neutral", F.reason: "return_timeout"})
		"gate":
			var gt: = arg if arg != "" else mine
			var gm2: = _dev_match(sk, mine, other, "running", "white", "", false)
			for g in gm2[F.gates]:
				if g[F.team] == gt:
					g[F.open] = true
			on_frame(MSG.s_match, gm2)
			on_frame(MSG.s_event, {F.type: "gate_open", F.gate: gt, F.team: gt, F.char_id: me, F.name: me_name})
		"kill":
			on_frame(MSG.s_event, {F.type: "kill", F.killer: me, F.killer_name: me_name, F.victim: "2002", F.victim_name: "p2", F.team: mine})
		"attach":
			on_frame(MSG.s_event, {F.type: "attach_start", F.char_id: me, F.attach_sec: 5})
		"err":
			on_frame(MSG.s_error, {F.key: arg if arg != "" else "err.event.gate_locked"})
		"gift":
			if arg == "few":
				on_frame(MSG.s_error, {F.key: "err.event.gift_tickets", F.need: 10, F.have: ticket_count()})
			elif arg == "full":
				on_frame(MSG.s_error, {F.key: "err.event.bag_full"})
			else:
				on_frame(MSG.s_gift, {F.ok: true, F.items: [{F.item_id: "arena_coin", F.qty: 20}], F.gold: 0, F.silk: 0, F.tickets: 10})
		"end":
			if p_score():
				var pres: = arg if arg != "" else "win"
				on_frame(MSG.s_end, {F.room: 3, F.event_id: "battle_arena_score", "arena": {"result": "lose" if pres == "loss" else pres, 
					"gold": 3000000, "arenaCoins": 20, "kills": 4, "deaths": 1, "score": 46, "scores": game.get("scores", {})}})
				print("JOBSRO ev end (score) ", pres)
				return
			var you: = arg if arg != "" else "win"
			on_frame(MSG.s_end, {F.room: 3, F.event_id: "sook_ctf", 
				F.result: {F.winner: mine if you == "win" else other, F.reason: "flag_held", F.cancelled: you == "cancelled", 
					F.scores: {"red": 0, "blue": 0}, F.you: you, F.flag_held_by: mine if you == "win" else other, F.rank: 3}, 
				F.stats: {F.kills: 2, F.deaths: 1, F.captures: 1, F.returns: 0}, 
				F.reward: {F.items: [{F.item_id: str(data().get("tickets", {}).get("ticket", "sook_ticket")), F.qty: 5}], F.gold: 0, F.silk: 0, F.why: ["win"]}, 
				F.refund: null})
		"scoreup":
			var su_t: Dictionary = game.get("teams", {}).get(mine, {})
			var su_m: Array = su_t.get("members", [])
			if not su_m.is_empty():
				var su_p: = int(arg) if arg != "" else 6
				var su_i: = mini(1, su_m.size() - 1)
				su_m[su_i]["score"] = int(su_m[su_i].get("score", 0)) + su_p
				su_t["score"] = int(su_t.get("score", 0)) + su_p
				game["scores"][mine] = int(game.get("scores", {}).get(mine, 0)) + su_p
				changed.emit("match")
		"clear":
			_clear_match()
			result = {}
			events = []
			changed.emit("list")
	print("JOBSRO ev ", cmd, " in_match ", in_match, " state ", game.get("state", "-"), " flags ", game.get("flags", []))

func _dev_char_ids() -> void :
	if main == null:
		return
	for id in main.ents:
		if main.ents[id].kind == "player" and int(id) != int(main.self_id):
			_ent_char[int(id)] = "d%d" % int(id)


func _dev_match(ty: String, side: String, oth: String, st: String, fstate: String, carrier: String, carrying_: bool) -> Dictionary:
	var me: = my_char if my_char != "" else "1001"
	var me_name: = str(main.hud.cname) if main != null and main.get("hud") != null else "p1"
	var mem: = {side: [{F.char_id: me, F.name: me_name, F.level: 45, F.kills: 0, F.deaths: 0, F.captures: 0, F.left: false}], oth: []}
	if main != null:
		var flip: = false
		for id in main.ents:
			var e = main.ents[id]
			if e.kind == "player" and int(id) != int(main.self_id):
				(mem[oth if flip else side] as Array).append({F.char_id: "d%d" % int(id), F.name: str(e.ename), F.level: 40})
				flip = not flip
	var teams: Array = []
	for t in [side, oth]:
		teams.append({F.team: t, F.name: t.capitalize() + " Team", F.score: 0, F.has_key: false, F.members: mem[t], 
			F.helmet: {"m": "e050526_m_%s_eghead" % t, "w": "e050526_w_%s_eghead" % t}})
	var m: = {F.room: 3, F.event_id: ty if ty != TYPE_CTF else "ctf_default", F.type: ty, F.state: st, F.timer_ms: 60000.0 if st == "camp" else 1200000.0, 
		F.you: {F.char_id: me, F.team: side if ty != TYPE_SURVIVAL else "ffa", F.carrying: carrying_, F.lives: 1}, 
		F.teams: teams, F.scores: {"red": 0, "blue": 0}, F.captures_to_win: 3 if ty == TYPE_CTF else 0}
	if ty == P216_TYPE:
		return p216_dev(m, teams, side, oth)
	if ty in P_SCORE_TYPES:
		return p_score_dev(m, teams)
	if ty == TYPE_SURVIVAL:
		m.erase(F.teams)
		m[F.alive] = 7
		m[F.total] = 12
		m[F.players] = [{F.char_id: me, F.name: me_name, F.gate: "A", F.kills: 0, F.lives: 1, F.eliminated: false}]
		for sp in [["9001", "SniperTurks", 4], ["9002", "XxASDxX", 3], ["9003", "Mohraga", 2], ["9004", "BMW", 1]]:
			m[F.players].append({F.char_id: sp[0], F.name: sp[1], F.gate: "B", F.kills: sp[2], F.lives: 1, F.eliminated: false})
		m[F.gates] = [{F.id: "A", F.x: -30.57, F.z: -0.09}, {F.id: "B", F.x: 318.46, F.z: 0.01}]
		return m
	var fx: = 143.95
	var fz: = -51.0
	m[F.flags] = [{F.team: "neutral", F.state: fstate, F.carrier: carrier if carrier != "" else null, F.x: fx, F.z: fz, 
		F.carry_ends_at: now_ms() + 60000.0 if fstate == "carried" else null, 
		F.returns_at: now_ms() + 30000.0 if fstate == "dropped" else null, F.pole: null}]
	m[F.gates] = [{F.team: "blue", F.open: false, F.opened_by: null}, {F.team: "red", F.open: false, F.opened_by: null}]
	m[F.key_holder] = []
	var gp: Array = data().get("arena", {}).get("gatePoints", [])
	var ob: Array = [
		{F.id: "flagpole_white", F.kind: "flagpole", F.team: "neutral", F.x: fx, F.z: fz, F.model: "npc_ctf_flap_flagpole_white", F.model_empty: "npc_ctf_flagpole_white"}, 
		{F.id: "flagpole_blue", F.kind: "flagpole", F.team: "blue", F.x: 92.95, F.z: 55.0, F.model: "npc_ctf_flagpole_blue", F.model_with_flag: "npc_ctf_flap_flagpole_blue"}, 
		{F.id: "flagpole_red", F.kind: "flagpole", F.team: "red", F.x: 194.95, F.z: 55.0, F.model: "npc_ctf_flagpole_red", F.model_with_flag: "npc_ctf_flap_flagpole_red"}, 
		{F.id: "camp_blue", F.kind: "camp", F.team: "blue", F.x: -30.57, F.z: -0.09, F.r: 10}, 
		{F.id: "camp_red", F.kind: "camp", F.team: "red", F.x: 318.46, F.z: 0.01, F.r: 10}]
	for i in gp.size():
		var p: Array = gp[i]
		var gteam: = "blue" if i < 2 else "red"
		ob.append({F.id: "gate_%s_%d" % [gteam, i % 2], F.kind: "gate", F.team: gteam, F.x: float(p[0]), F.z: float(p[2]), F.model: "npc_ctf_event_door"})
	m[F.objects] = ob
	return m



func hostile_player(id: int) -> bool:
	if not in_match or main == null or not main.ents.has(id) or id == int(main.self_id):
		return false
	if str(main.ents[id].kind) != "player" or bool(main.ents[id].dead):
		return false
	if not (str(game.get("state", "")) in ["running", "sudden_death"]):
		return false
	if match_type() == TYPE_SURVIVAL:
		return true
	var t: = team_of_entity(id)
	return t != "" and t != my_team()

func in_event_zone() -> bool:
	return in_arena or in_match

func nearest_hostile() -> int:
	if main == null or main.self_ent == null:
		return -1
	var best: = -1
	var bd: = INF
	for id in main.ents:
		if hostile_player(int(id)):
			var e = main.ents[id]
			var d: = Vector2(float(e.bx) - float(main.self_ent.bx), float(e.bz) - float(main.self_ent.bz)).length()
			if d < bd:
				bd = d
				best = int(id)
	return best

var _list_poll: Timer = null


static func cid_str(v) -> String:
	if v == null:
		return ""
	if v is float or v is int:
		return str(int(v))
	var s: = str(v)
	return s.substr(0, s.length() - 2) if s.ends_with(".0") and s.substr(0, s.length() - 2).is_valid_int() else s

var ev_zone: = {}


const P19R_EVENT_TEXT: = {
	"err.event.full": "The event is full.", 
	"err.event.closed": "Registration has closed.", 
	"err.event.wall_stuck": "You were stuck - moved back to the nearest gate.", 
	"err.event.base_into": "You cannot attack into a base.", 
	"err.event.base_closed": "You cannot enter the base.", 
	"arena_score.base_closed": "You cannot enter the base.", 
}
var _p19r_xfer_ch: = -1
var _p19r_xfer_at: = -100000
var _p19r_list_at: = -100000




func _p19r_announce(t: String, d: Dictionary) -> void :
	var is_ev: = t == "event.announce"
	if not is_ev and t in ["sys.notice", "chat.system", "notice", "chat.notice", "sys.broadcast"]:
		var s: = (str(d.get("key", "")) + " " + str(d.get("text", "")) + " " + str(d.get("params", ""))).to_lower()
		is_ev = s.contains("event") or s.contains("registration") or s.contains("capture the flag") or s.contains("survival")
	if not is_ev:
		return
	print("JOBSRO event announce %s %s" % [t, JSON.stringify(d).left(300)])
	var srcs: Array = []
	if d.get("events") is Array:
		srcs.append_array(d.events)
	if d.get("event") is Dictionary:
		srcs.append(d.event)
	elif d.get(F.id) != null and d.get(F.state) != null:
		srcs.append(d)
	var merged: = false
	for e in srcs:
		if not (e is Dictionary) or e.get(F.id) == null:
			continue
		var ne: = _norm_event(e)
		var found: = false
		for i in events.size():
			if str(events[i].get("id", "")) == str(ne.get("id", "")):
				events[i] = ne
				found = true
		if not found:
			events.append(ne)
		merged = true
	if merged:
		changed.emit("list")
	var now: = Time.get_ticks_msec()
	if now - _p19r_list_at > 2000:
		_p19r_list_at = now
		request_list()


var p20zn_revive: = {}
var p20zn_protect_until: = 0.0

func _p20zn_frame(t: String, d: Dictionary) -> void :
	if t == "event.revive":
		if bool(d.get("done", false)):
			p20zn_revive = {}
			p_revived_at = Time.get_ticks_msec()
			if d.get("protectedUntil") != null:
				p20zn_protect_until = float(d.protectedUntil)
		elif bool(d.get("ready", false)):

			p20zn_revive = {"ready": true, "where": str(d.get("where", "")), "offer": str(d.get("offer", "")) if d.get("offer") != null else "", 
				"min_ms": float(d.get("minMs", 400)), "next_ok": 0.0}
		else:
			p20zn_revive = {"ready": false, "at": Time.get_ticks_msec() + float(d.get("inMs", 0)), "where": str(d.get("where", ""))}
	elif t == "protect.update":
		var me = main.get("self_id") if main != null else null
		if me != null and int(d.get("id", -1)) == int(me):
			p20zn_protect_until = float(d.get("until", 0))
	changed.emit("match")


var p20zq_win: = {}


var p20zu_q: Array = []

func p20zu_push(text: String, ms: float, p307_type: = "") -> void :
	if text.strip_edges() == "" or p20zu_q.size() >= 6:
		return
	if p307_type != "" and load("res://scripts/ui/orig_notice.gd").say(text, p307_type):
		return
	p20zu_q.append({"text": text.strip_edges(), "ms": ms, "until": 0.0})
	changed.emit("match")

func p20zu_winners_text(top: Array) -> String:
	var s: = "Arena Winners: "
	for i in mini(4, top.size()):
		var n = top[i]
		var nm: = str(n.get("name", n)) if n is Dictionary else str(n)
		if nm.length() > 12:
			nm = nm.left(12) + ".."
		s += "  %d %s " % [i + 1, nm]
	return s.strip_edges()


func p20zv_unique_text(d: Dictionary) -> String:
	var ch: = ""
	var kind: = str(d.get("kind", ""))
	if kind == "unique_killed" and d.get("unique") != null:
		if d.get("killer") != null and str(d.killer) != "":
			return "%s killed Unique %s%s" % [str(d.killer), str(d.unique), ch]
		return "Unique %s was killed%s" % [str(d.unique), ch]
	if kind == "unique_spawned":
		if d.get("unique") != null and str(d.unique) != "":
			return "%s appeared%s" % [str(d.unique), ch]
		if d.get("uniques") is Array and not (d.uniques as Array).is_empty():
			var names: = PackedStringArray()
			for u in d.uniques:
				names.append(str(u.get("name", u)) if u is Dictionary else str(u))
			return "%s appeared%s" % [", ".join(names), ch]
	return str(d.get("text", d.get("message", "")))


func _p20zw_refusal(d: Dictionary) -> void :
	var key: = str(d.get("key", ""))
	var p: Dictionary = d.get("params") if d.get("params") is Dictionary else {}
	if key == "err.event.revive_too_fast" and bool(p20zn_revive.get("ready", false)):
		p20zn_revive["next_ok"] = Time.get_ticks_msec() + float(p.get("inMs", d.get("inMs", 500)))

	changed.emit("match")


func p20zw_press() -> void :
	if not bool(p20zn_revive.get("ready", false)) or str(p20zn_revive.get("offer", "")) == "":
		return
	var now: = float(Time.get_ticks_msec())
	if now < float(p20zn_revive.get("next_ok", 0.0)):
		return
	p20zn_revive["next_ok"] = now + float(p20zn_revive.get("min_ms", 400.0))
	_send("event.revive", {"offer": str(p20zn_revive.offer)})


var _p20zx_seen: = {}

static func p20zx_text_of(d: Dictionary) -> String:
	var s: = str(d.get("text", d.get("message", "")))
	if s == "" and d.get("key") != null:
		var fm = load("res://scripts/ui/chat_format.gd")
		s = str(fm.sys_text(d))
	return s


static func p20zx_cat(t: String, d: Dictionary) -> String:
	var kind: = str(d.get("kind", ""))
	if kind == "arena_winners" or kind == "event_winners" or t == "event.winners":
		return "winners"
	if kind == "unique_spawned" or kind == "unique_killed":
		return kind
	var s: = p20zx_text_of(d).to_lower()
	if s.contains("winner") and s.contains("arena"):
		return "winners"
	if s.contains("killed unique"):
		return "unique_killed"
	if s.contains("appeared") and s.contains("channel"):
		return "unique_spawned"
	return ""

func p20zx_take(t: String, d: Dictionary) -> bool:
	var cat: = p20zx_cat(t, d)
	if cat == "":
		return false
	var now: = float(Time.get_ticks_msec())
	var id: = str(d.get("id", "")) if d.get("id") != null else ""
	if (id != "" and now - float(_p20zx_seen.get("id:" + id, -1000000000000.0)) < 30000.0) or now - float(_p20zx_seen.get("cat:" + cat, -1000000000000.0)) < 4000.0:
		return true
	if id != "":
		_p20zx_seen["id:" + id] = now
	_p20zx_seen["cat:" + cat] = now
	var text: = ""
	if cat == "winners":
		var tp: Array = []
		if d.get("top") is Array:
			tp = (d.top as Array).duplicate()
			tp.sort_custom( func(a, b): return int(a.get("rank", 0)) < int(b.get("rank", 0)))
		else:
			for m2 in RegEx.create_from_string("([0-9]+)-([^ ]+)").search_all(p20zx_text_of(d)):
				tp.append({"name": m2.get_string(2)})
		text = p20zu_winners_text(tp) if not tp.is_empty() else p20zx_text_of(d)
		p20zu_push(text, 8000.0, "quest")
	else:
		text = p20zv_unique_text(d) if d.get("unique") != null or d.get("uniques") != null else p20zx_text_of(d)
		p20zu_push(text, 6000.0, "warning")
	return true




const P213_KEY_LABEL: = "Pick up the key"
var p213_srv_notice: = false
var p213_mute: = false

func p213_notice(d: Dictionary) -> void :
	p213_srv_notice = true
	var s: = str(d.get("text", ""))
	if s == "" and str(d.get("key", "")) != "":
		var nargs: Array = d.args if d.get("args") is Array else ([d.n] if d.get("n") != null else [])
		s = text(str(d.key), nargs)
		if s == "":
			s = str(P19R_EVENT_TEXT.get(str(d.key), ""))
	if s != "" and str(d.get("lane", "")) == "event" and load("res://scripts/ui/orig_notice.gd").say_event(s, float(d.get("durationMs", 3000.0))):
		return
	if s != "" and load("res://scripts/ui/orig_notice.gd").say(s, "quest"):
		return
	if s != "" and hud != null and hud.has_method("push_banner"):
		hud.push_banner(s)


func p213_my_channel() -> Dictionary:
	if not in_match:
		p213_local = {}
		return {}
	var net: = get_node_or_null("/root/Net")
	for c in game.get("channels", []):
		if c is Dictionary and cid_str(c.get("charId", "")) == str(my_char):
			var ends: = float(c.get("endsAt", 0.0))
			var left: = ends - (float(net.server_now()) if net != null and float(net.get("server_time0")) > 0.0 else now_ms())
			if left > 0.0:
				p213_local = {}
				return {"kind": str(c.get("kind", "")), "left": left, "sec": float(c.get("sec", 5.0))}
	return p213_local_channel()




const P213_CH_MS: = 5000.0
var p213_local: = {}

func p213_send(kind: String) -> void :
	if kind == "key":
		_send("event.key", {})
	else:
		_send(MSG.c_flag, {})
	p213_local = {"kind": kind, "t0": float(Time.get_ticks_msec()), "flag": p213_flag_sig()}

func p213_flag_sig() -> String:
	return JSON.stringify(game.get("flags", [])) + "|" + JSON.stringify(game.get("keys", []))

func p213_local_channel() -> Dictionary:
	if p213_local.is_empty():
		return {}
	var left: = P213_CH_MS - (float(Time.get_ticks_msec()) - float(p213_local.t0))
	var se = main.get("self_ent") if main != null else null
	if left <= 0.0 or (se != null and bool(se.dead)):
		p213_local = {}
		return {}
	if p213_flag_sig() != str(p213_local.flag) and left < P213_CH_MS - 600.0:
		p213_local = {}
		return {}
	return {"kind": str(p213_local.kind), "left": left, "sec": P213_CH_MS / 1000.0}




const P216_TYPE: = "defend_tower"

func p216_towers(d: Dictionary) -> Dictionary:
	var out: = {}
	var tw = d.get("towers")
	if tw is Array:
		for t in tw:
			if t is Dictionary and t.get("team") != null:
				out[str(t.team)] = {"hp": _num(t.get("hp")), "maxHp": maxf(1.0, _num(t.get("maxHp", 1)))}
	elif tw is Dictionary:
		for k in tw:
			if tw[k] is Dictionary:
				out[str(k)] = {"hp": _num(tw[k].get("hp")), "maxHp": maxf(1.0, _num(tw[k].get("maxHp", 1)))}
	return out

func p216_dev(m: Dictionary, teams: Array, side: String, oth: String) -> Dictionary:
	var names: = {"red": [["9101", "SniperTurks", 7], ["9102", "Mohraga", 3], ["9103", "BMW", 1]], 
		"blue": [["9201", "XxASDxX", 5], ["9202", "Kira", 4], ["9203", "Nemo", 0]]}
	for tm in teams:
		for r in names[str(tm[F.team])]:
			(tm[F.members] as Array).append({F.char_id: r[0], F.name: r[1], F.level: 80, F.kills: r[2], F.deaths: 0})
	m["kills"] = {"red": 11, "blue": 9}
	m["top"] = [{"name": "SniperTurks", "team": "red", "kills": 7}, {"name": "XxASDxX", "team": "blue", "kills": 5}, 
		{"name": "Kira", "team": "blue", "kills": 4}, {"name": "Mohraga", "team": "red", "kills": 3}, {"name": "BMW", "team": "red", "kills": 1}]
	m["towers"] = {"red": {"hp": 7600000, "maxHp": 12000000, "entityId": 901}, "blue": {"hp": 10200000, "maxHp": 12000000, "entityId": 902}}
	m[F.timer_ms] = 600000.0
	return m





var p218_result: = {}
static var p218_tower_team: = {}

func p218_match_extra(d: Dictionary, g: Dictionary) -> void :
	p221_take_grace(d)
	if d.get("kills") is Dictionary:
		g["scores"] = {"red": int(d.kills.get("red", 0)), "blue": int(d.kills.get("blue", 0))}
	if d.get("top") is Array:
		g["top"] = p218_top(d.top)
	p218_ids(d.get("towers"))

func p218_top(a: Array) -> Array:
	var out: Array = []
	for r in a:
		if r is Dictionary:
			out.append({"name": str(r.get("name", "")), "team": str(r.get("team", "")), "kills": int(r.get("kills", 0))})
	return out

func p218_ids(tw) -> void :
	if tw is Dictionary:
		for side in tw:
			if tw[side] is Dictionary and tw[side].get("entityId") != null:
				p218_tower_team[int(tw[side].entityId)] = str(side)

func p218_state(d: Dictionary) -> void :
	p218_ids(d.get("towers"))
	p221_take_grace(d)
	if game.is_empty():
		return
	var g: = game
	if d.get("towers") != null:
		g["towers"] = p216_towers(d)
	if d.get("kills") is Dictionary:
		g["scores"] = {"red": int(d.kills.get("red", 0)), "blue": int(d.kills.get("blue", 0))}
	if d.get("top") is Array:
		g["top"] = p218_top(d.top)
	if d.get("phase") != null:
		g["state"] = str(d.phase)
	if d.get("timerMs") != null:
		g["timer_until"] = Time.get_ticks_msec() + _num(d.timerMs)
	if d.get("myTeam") != null and g.get("you") is Dictionary:
		g.you["team"] = str(d.myTeam)
	if d.get("you") is Dictionary:
		g["p218_you"] = d.you
	changed.emit("match")



var p221_grace_until: = 0.0

func p221_take_grace(d: Dictionary) -> void :
	if d.has("graceUntil"):
		p221_grace_until = _num(d.get("graceUntil"))

func p221_grace_on() -> bool:
	if not in_match or match_type() != P216_TYPE:
		return false
	return now_ms() < p221_grace_until or str(game.get("state", "")) == "camp"





func p_arena_end(r: Dictionary, res: Dictionary) -> bool:
	var aw = load("res://scripts/ui/arena_window.gd").instance
	if aw == null or not is_instance_valid(aw):
		return false
	if str(aw.get("state")) == "result" and not (aw.get("p_pending") as Dictionary).is_empty():
		return true
	if p_score() or str(res.get("type", "")) in P_SCORE_TYPES:
		return false
	if not (bool(aw.get("in_arena")) or str(match_type()).contains("arena") or str(game.get("id", "")) == "arena_1v1" or aw.p_in_room()):
		return false
	var d: Dictionary = r.duplicate()
	d["you"] = str(res.get("you", ""))
	d["reason"] = str(res.get("reason", ""))
	if res.get("rank") != null:
		d["rank"] = res.rank
	aw.p_result(d)
	return true




const P_SCORE_TYPES: = ["arena_score", "score", "battle_arena_score"]

func p_score() -> bool:
	return match_type() in P_SCORE_TYPES

func p_score_dev(m: Dictionary, teams: Array) -> Dictionary:
	var pts: = [12, 9, 7, 5, 4, 3, 2, 1]
	var tot: = {}
	for t in teams:
		var s: = 0
		var i: = 0
		for mem in t[F.members]:
			mem[F.score] = pts[i % pts.size()] + (3 if str(t[F.team]) == "blue" else 0)
			s += int(mem[F.score])
			i += 1
		t[F.score] = s
		tot[str(t[F.team])] = s
	m[F.scores] = {"red": int(tot.get("red", 0)), "blue": int(tot.get("blue", 0))}
	m[F.arena] = "S"
	return m


var p_ent_team: = {}

func p_you_by_name(g: Dictionary, teams: Dictionary) -> void :
	var mn: = str(main.hud.cname) if main != null and main.get("hud") != null else ""
	if mn == "" and main != null and main.get("self_ent") != null:
		mn = str(main.self_ent.ename)
	if mn == "":
		return
	for side in teams:
		for m in teams[side].get("members", []):
			if str(m.get("name", "")) == mn and str(m.get("char_id", "")) != "":
				g.you["char_id"] = str(m.char_id)
				my_char = str(m.char_id)
				if str(g.you.get("team", "")) == "":
					g.you["team"] = str(side)
				return

func p_score_end(d: Dictionary) -> Dictionary:
	var ar: Dictionary = d.arena
	var res: = str(ar.get("result", ""))
	var you: = "loss" if res == "lose" else res
	var sc: Dictionary = ar.get("scores") if ar.get("scores") is Dictionary else game.get("scores", {})
	var mine: = my_team()
	var other: = "red" if mine == "blue" else "blue"
	var out: = d.duplicate()
	out[F.result] = {F.you: you, F.winner: (mine if you == "win" else (other if you == "loss" else null)), F.reason: "score", 
		F.scores: {"red": int(sc.get("red", 0)), "blue": int(sc.get("blue", 0))}}
	out[F.stats] = {F.kills: int(ar.get("kills", 0)), F.deaths: int(ar.get("deaths", 0))}
	var items: Array = []
	if int(ar.get("arenaCoins", 0)) > 0:
		items.append({F.item_id: "arena_coin", F.qty: int(ar.arenaCoins)})
	out[F.reward] = {F.items: items, F.gold: int(ar.get("gold", 0)), F.silk: 0}
	return out


func p_score_revive_sec() -> float:
	for k in ["reviveDelaySec", "reviveSec", "delaySec", "delay", "respawnSec"]:
		if ev_zone.get(k) != null:
			var v: = float(ev_zone.get(k))
			return v / 1000.0 if v > 1000.0 else v
	var rs: = float(game.get("respawn_sec", 0.0))
	return rs if rs > 0.0 else 20.0


func p_score_respawn_left(dead_since: float) -> float:
	var now: = float(Time.get_ticks_msec())
	if not bool(p20zn_revive.get("ready", true)) and float(p20zn_revive.get("at", 0.0)) > 0.0:
		return float(p20zn_revive.at) - now
	if float(game.get("p_respawn_until", 0.0)) > 0.0:
		return float(game.p_respawn_until) - now
	return p_score_revive_sec() * 1000.0 - (now - dead_since)






var p_my_gain: = {}

func p_score_event(d: Dictionary) -> void :
	if str(d.get(F.type, "")) != "score":
		return
	var sc = d.get(F.scores)
	if sc is Dictionary:
		var old: Dictionary = game.get("scores", {}) if game.get("scores") is Dictionary else {}
		game["scores"] = {"red": int(sc.get("red", old.get("red", 0))), "blue": int(sc.get("blue", old.get("blue", 0)))}
	var cid: = cid_str(d.get(F.char_id, ""))
	var pts: = int(d.get("points", 0))
	if cid == "" or pts == 0:
		return
	var teams: Dictionary = game.get("teams", {}) if game.get("teams") is Dictionary else {}
	for side in teams:
		for m in (teams[side].get("members", []) as Array):
			if str(m.get("char_id", "")) == cid:
				m["score"] = int(m.get("score", 0)) + pts
	var me: = my_char if my_char != "" else str(game.get("you", {}).get("char_id", "")) if game.get("you") is Dictionary else ""
	if me != "" and cid == me:
		p_my_gain = {"pts": pts, "until": Time.get_ticks_msec() + 3000}





var p_revived_at: = -1000000000000.0

static func p_srv_text(d: Dictionary) -> String:
	var pp: Dictionary = d.get("params") if d.get("params") is Dictionary else {}
	for src in [pp, d]:
		for f in ["text", "msg", "message"]:
			var s: = str(src.get(f, "")).strip_edges()
			if s != "" and s != "<null>":
				return s
	return ""





func p_gb_end() -> bool:
	return match_type() == "guild_boss"



func p_styria_end() -> bool:
	return match_type() == "styria_clash"
