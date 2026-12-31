extends Node

var failures := 0
var loaded := false

func _ready() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func _run() -> void:
	var chat := OpenSROCodec.encode_all_chat("Aب")
	check(chat == PackedByteArray([0x67,0x73,1,255,2,0,65,0,40,6]), "UTF-16 chat frame")
	var line := OpenSROCodec.decode_chat_line(PackedByteArray([6,3,0,65,100,97,2,0,65,0,40,6]))
	check(line.get("sender") == "Ada" and line.get("text") == "Aب", "chat broadcast")
	var vitals := OpenSROCodec.decode_vitals(PackedByteArray([1,0,0,0,0,0,3,10,0,0,0,20,0,0,0]))
	check(vitals.get("gid") == 1 and vitals.get("hp") == 10 and vitals.get("mp") == 20, "vitals")
	check(not OpenSROCodec.decode_vitals(PackedByteArray([1,2])).get("ok",false), "truncated vitals")
	var loader := OpenSRORegionLoader.new()
	get_tree().root.add_child(loader)
	loader.region_mesh_ready.connect(func(rid: int, node: Node3D, meta: Dictionary):
		loaded = true
		check(rid == 0x62a8, "correct region")
		check(int(meta.get("vertices", 0)) == 9409, "terrain vertices")
		check(int(meta.get("scenery", {}).get("placements", 0)) == 469, "native placements")
		check(int(meta.get("scenery", {}).get("missing", -1)) == 0, "all scenery available")
		get_tree().root.add_child(node)
		node.queue_free()
	)
	loader.region_load_failed.connect(func(_id: int, reason: String): check(false, reason))
	loader.load_region(0x62a8)
	check(loaded, "local region loaded")
	var avatar := OpenSROEntityAvatar.new("Test", 1)
	get_tree().root.add_child(avatar)
	check(avatar.set_model("CHAR_CH_MAN_ADVENTURER"), "native character loaded")
	avatar.set_equipment([{"refObjId":395},{"refObjId":71}], "CHAR_CH_MAN_ADVENTURER")
	check(avatar._equipment.size() == 2, "native armor and weapon")
	avatar._sync_equipment()
	check(avatar._animation != null, "character animation player")
	if avatar._animation != null:
		var clips := avatar._animation.get_animation_list()
		for clip in ["stand", "walk", "run"]:
			check(clips.has(clip), "missing " + clip)
		avatar.is_moving = true
		avatar._play_state()
		check(avatar._last_clip == "run", "run transition")
		avatar.is_running = false
		avatar._play_state()
		check(avatar._last_clip == "walk", "walk transition")
	avatar.queue_free()
	await get_tree().process_frame
	print("Jangan smoke test failures=", failures)
	get_tree().quit(1 if failures else 0)
