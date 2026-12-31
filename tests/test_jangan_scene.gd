extends SceneTree

var failures := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)
func run() -> void:
	var world := OpenSROWorldScene.new()
	world.configure(null, {"regionId":0x62a8, "x":900, "z":900,
		"modelCodename":"CHAR_CH_MAN_ADVENTURER", "items":[{"refObjId":395},{"refObjId":71}]}, true)
	root.add_child(world)
	await process_frame
	check(world._has_real_terrain, "native terrain loaded")
	check(world._player._equipment.size() == 2, "equipment attached")
	check(world._game_hud != null, "HUD created")
	world._game_hud._toggle("character")
	check(world._game_hud._panel == "character", "character panel")
	world._game_hud._toggle("inventory")
	check(world._game_hud._panel == "inventory", "inventory panel")
	world._advance_position(1100, 0)
	check(world._region_id == 0x62a9, "region transition")
	check(world._has_real_terrain, "neighbor terrain loaded")
	world.queue_free()
	await process_frame
	print("Jangan scene smoke failures=", failures)
	quit(1 if failures else 0)
