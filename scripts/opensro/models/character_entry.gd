class_name CharacterEntry
extends RefCounted

var id: int = 0
var name: String = ""
var level: int = 1
var race_index: int = 0
var gender: int = 0
var current_hp: int = 0
var max_hp: int = 0
var current_mp: int = 0
var max_mp: int = 0
var skill_points: int = 0
var stat_points: int = 0
var region_id: int = -1
var delete_pending: bool = false
var model_codename: String = ""
var worn_item_count: int = 0
var avatar_count: int = 0
var raw_spawn: Dictionary = {}
var visual_items: Array = []
var experience_percent := -1.0


static func from_dict(d: Dictionary) -> CharacterEntry:
	var c := CharacterEntry.new()
	c.id = int(d.get("id", 0))
	c.name = str(d.get("name", ""))
	c.level = int(d.get("level", 1))
	c.race_index = int(d.get("raceIndex", 0))
	c.gender = int(d.get("gender", 0))
	c.max_hp = int(d.get("maxHp", 0))
	c.max_mp = int(d.get("maxMp", 0))
	c.current_hp = int(d.get("currentHp", c.max_hp))
	c.current_mp = int(d.get("currentMp", c.max_mp))
	c.experience_percent = float(d.get("experiencePercent", -1.0))
	c.skill_points = int(d.get("skillPoints", 0))
	c.stat_points = int(d.get("statPoints", 0))
	if d.has("regionId") and d["regionId"] != null:
		c.region_id = int(d["regionId"])
	c.delete_pending = bool(d.get("deletePending", false))
	var vl: Variant = d.get("visualLoadout", null)
	if typeof(vl) == TYPE_DICTIONARY:
		c.model_codename = str(vl.get("modelCodename", ""))
		var items: Variant = vl.get("items", [])
		if typeof(items) == TYPE_ARRAY:
			c.worn_item_count = items.size()
			c.visual_items = items
		var avatars: Variant = vl.get("avatars", [])
		if typeof(avatars) == TYPE_ARRAY:
			c.avatar_count = avatars.size()
	var w: Variant = d.get("world", null)
	if typeof(w) == TYPE_DICTIONARY:
		var sp: Variant = w.get("spawn", null)
		if typeof(sp) == TYPE_DICTIONARY:
			c.raw_spawn = sp
			if c.region_id < 0 and sp.has("regionId") and sp["regionId"] != null:
				c.region_id = int(sp["regionId"])
	return c


func race_label() -> String:
	return "Chinese" if race_index == 0 else "European"


func gender_label() -> String:
	return "Female" if gender == 0 else "Male"


func summary() -> String:
	var region_txt := "region 0x%X" % region_id if region_id >= 0 else "default spawn"
	var del_txt := " [DELETING]" if delete_pending else ""
	return "Lv.%d %s (%s %s) · HP %d/%d · MP %d/%d · %s%s" % [
		level, name, race_label(), gender_label(),
		current_hp, max_hp, current_mp, max_mp, region_txt, del_txt
	]
