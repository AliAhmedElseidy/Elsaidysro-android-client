extends Node

# Uses the locally mounted game assets. Set AVATAR_PROBE_OUTPUT for a screenshot.
func _ready() -> void:
	var manifest := OpenSROAssets.manifest()
	if not OpenSROAssets.mount(manifest.get("packs", []), manifest.get("loose", [])):
		printerr("AVATAR WORLD FAIL: asset mount")
		get_tree().quit(1)
		return
	var world := OpenSROWorldScene.new()
	world.configure(null, {
		"name":"Visual test", "level":1, "regionId":0x61a8,
		"x":960.0, "y":0.0, "z":960.0, "angle":0,
		"modelCodename":"CHAR_CH_MAN_ADVENTURER", "items":[]
	}, true)
	add_child(world)
	var height := world._region_loader.sample_height_sro(0x61a8, 960.0, 960.0) * OpenSROConstants.WORLD_TO_GODOT
	var ok := world._has_real_terrain and world._player._model != null and world._player._body != null and absf(height - (-3.26089)) < 0.05
	print("AVATAR WORLD height=", height, " terrain=", world._has_real_terrain,
		" model=", world._player._model != null, " skeleton=", world._player._body != null,
		" result=", "PASS" if ok else "FAIL")
	var output := OS.get_environment("AVATAR_PROBE_OUTPUT")
	if not output.is_empty() and DisplayServer.get_name() != "headless":
		for frame in 12:
			await RenderingServer.frame_post_draw
		if get_viewport().get_texture().get_image().save_png(output) != OK:
			ok = false
	get_tree().quit(0 if ok else 1)
