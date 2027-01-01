extends Node

var failures := 0
func _ready() -> void:
	call_deferred("run")
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)
func run() -> void:
	var world := OpenSROWorldScene.new()
	world.configure(null, {"regionId":0x62a8, "x":900, "z":900,
		"modelCodename":"CHAR_CH_MAN_ADVENTURER", "name":"HUD Probe", "level":42,
		"hp":123, "maxHp":456, "mp":789, "maxMp":987,
		"items":[{"refObjId":395},{"refObjId":71}]}, true)
	get_tree().root.add_child(world)
	await get_tree().process_frame
	check(world._has_real_terrain, "native terrain loaded")
	check(world._player._model != null and world._player._body != null,
		"player GLB and skeleton attached in the world")
	check(world._player._animation != null, "player animation player attached in the world")
	check(world._player._equipment.size() == 2, "equipment attached")
	check(world._game_hud != null, "HUD created")
	check(world._original_top_hud != null, "original JOBSRO top HUD created")
	check(world._original_top_hud.get("cname") == "HUD Probe" and world._original_top_hud.get("level") == 42,
		"original top HUD receives player identity")
	check(world._original_top_hud.get("hp") == 123.0 and world._original_top_hud.get("mp") == 789.0,
		"original top HUD receives current vitals")
	world._on_vitals({"base":true, "maxHp":654, "maxMp":876})
	check(world._original_top_hud.get("max_hp") == 654.0 and world._original_top_hud.get("max_mp") == 876.0,
		"original top HUD refreshes maximum vitals")
	var packet := PackedByteArray()
	packet.resize(24)
	packet.encode_u32(0, 2023)
	packet.encode_u32(4, 123)
	packet.encode_u16(8, 0x62a8)
	packet.encode_float(10, 900.0)
	packet.encode_float(14, 0.0)
	packet.encode_float(18, 900.0)
	var npc := OpenSROCodec.decode_entity_position(packet, "spawn")
	world._npcs.spawn(npc)
	check(world._npcs._actors.has(123), "native NPC spawn")
	var move := PackedByteArray()
	move.resize(20)
	move.encode_u16(0, 0x62a8)
	move.encode_float(2, 910.0)
	move.encode_float(6, 0.0)
	move.encode_float(10, 900.0)
	move.encode_u32(16, 123)
	world._npcs.move(OpenSROCodec.decode_entity_position(move, "move"), true)
	check(absf(world._npcs._actors[123]["node"].position.x - 91.0) < 0.01, "NPC correction")
	world._npcs.remove(123)
	check(not world._npcs._actors.has(123), "NPC despawn")
	world._game_hud._toggle("character")
	check(world._game_hud._panel == "character", "character panel")
	world._game_hud._toggle("inventory")
	check(world._game_hud._panel == "inventory", "inventory panel")
	world._advance_position(1100, 0)
	check(world._region_id == 0x62a9, "region transition")
	check(world._has_real_terrain, "neighbor terrain loaded")
	world.queue_free()
	await get_tree().process_frame
	print("Jangan scene smoke failures=", failures)
	get_tree().quit(1 if failures else 0)
