class_name OpenSROEntityAvatar
extends Node3D

## Native-derived, skinned v1.150 character GLBs. Unknown models remain unloaded.
const ROOT := "res://generated/jangan/"
var is_moving := false
var is_running := true
var _animation: AnimationPlayer
var _label: Label3D
var _last_clip := ""
var _model: Node
var _body: Skeleton3D
var _equipment: Array = []

func _init(display_name: String = "Player", level: int = 1, is_local: bool = true) -> void:
	process_priority = 100
	name = "Avatar_" + display_name
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position = Vector3(0, 2.4, 0)
	_label.pixel_size = 0.008
	_label.font_size = 34
	_label.outline_size = 8
	_label.modulate = Color(0.86, 0.68, 0.28) if is_local else Color.WHITE
	_label.text = "%s [Lv.%d]" % [display_name, OpenSROConstants.clamp_level(level)]
	add_child(_label)

func set_model(codename: String) -> bool:
	if OpenSROAssets.is_mounted():
		var catalog := preload("res://scripts/opensro/assets/asset_catalog.gd")
		var path: String = catalog.character(codename)
		if path.is_empty():
			if OS.is_debug_build(): push_warning("Avatar catalog lookup failed for " + codename)
			return false
		var model := OpenSROAssets.model(path)
		if model == null and OS.is_debug_build():
			push_warning("Avatar GLB load failed: " + path)
		if model == null: return false
		model.scale = Vector3.ONE * OpenSROConstants.WORLD_TO_GODOT
		add_child(model)
		_model = model
		_body = _find_skeleton(model)
		_animation = _find_animation(model)
		_play_state()
		if OS.is_debug_build():
			var stats := {"meshes":0, "skins":0, "surfaces":0}
			_model_stats(model, stats)
			print("Avatar model=", path, " stats=", stats,
				" bones=", _body.get_bone_count() if _body != null else 0,
				" animation=", _animation != null)
		return _body != null
	var file := FileAccess.open(ROOT + "characters.json", FileAccess.READ)
	if file == null: return false
	var catalog: Variant = JSON.parse_string(file.get_as_text())
	if not catalog is Dictionary or not catalog.has(codename.to_upper()):
		return false
	var path := ROOT + str(catalog[codename.to_upper()])
	var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if scene == null: return false
	var model := scene.instantiate()
	model.scale = Vector3.ONE * OpenSROConstants.WORLD_TO_GODOT
	add_child(model)
	_model = model
	_body = _find_skeleton(model)
	_animation = _find_animation(model)
	_play_state()
	return true

func _model_stats(node: Node, stats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		stats.meshes += 1
		if mesh_node.skin != null: stats.skins += 1
		if mesh_node.mesh != null: stats.surfaces += mesh_node.mesh.get_surface_count()
	for child in node.get_children():
		_model_stats(child, stats)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D: return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null: return found
	return null

func set_equipment(items: Array, codename: String) -> void:
	if _model == null or _body == null: return
	var body_key := ""
	var code := codename.to_upper()
	if code.begins_with("CHAR_CH_MAN_"): body_key = "CH_M"
	elif code.begins_with("CHAR_CH_WOMAN_"): body_key = "CH_W"
	elif code.begins_with("CHAR_EU_MAN_"): body_key = "EU_M"
	elif code.begins_with("CHAR_EU_WOMAN_"): body_key = "EU_W"
	if body_key.is_empty(): return
	var dir := ROOT + "equipment/"
	var catalog: Variant = {}
	if not OpenSROAssets.is_mounted():
		if not FileAccess.file_exists(dir + "catalog.json"): return
		catalog = JSON.parse_string(FileAccess.get_file_as_string(dir + "catalog.json"))
	if not catalog is Dictionary: return
	var base_children := _model.get_children()
	var hidden: Dictionary = {}
	var used: Dictionary = {}
	for item: Variant in items:
		if not item is Dictionary: continue
		var body: Dictionary = {}
		var part: Node = null
		var path := ""
		if OpenSROAssets.is_mounted():
			body = preload("res://scripts/opensro/assets/asset_catalog.gd").equipment(int(item.get("refObjId",0)),body_key)
			path = str(body.get("path",""))
			if not path.is_empty() and not used.has(path): part = OpenSROAssets.model(path)
		else:
			var entry: Variant = catalog.get(str(item.get("refObjId", 0)), {})
			if not entry is Dictionary or not entry.has(body_key): continue
			body = entry[body_key]
			path = dir + str(body.get("file", ""))
			if not used.has(path) and ResourceLoader.exists(path):
				var scene := load(path) as PackedScene
				if scene != null: part = scene.instantiate()
		if part == null: continue
		_model.add_child(part)
		var skeleton := _find_skeleton(part)
		if skeleton == null:
			part.queue_free()
			continue
		var pairs: Array[Vector2i] = []
		for i in skeleton.get_bone_count():
			var source := _body.find_bone(skeleton.get_bone_name(i))
			if source >= 0: pairs.append(Vector2i(i, source))
		_equipment.append({"skeleton": skeleton, "pairs": pairs})
		used[path] = true
		for index in body.get("covers", []): hidden[int(index)] = true
	for mesh in base_children:
		_hide_covered(mesh, hidden)
	_sync_equipment()
	if OS.is_debug_build():
		var matched := 0
		for item: Dictionary in _equipment:
			matched += (item.pairs as Array).size()
		print("Avatar equipment parts=", _equipment.size(), " matched_bones=", matched)

func _hide_covered(node: Node, hidden: Dictionary) -> void:
	if node is MeshInstance3D and str(node.name).begins_with("prim"):
		var suffix := str(node.name).trim_prefix("prim")
		if suffix.is_valid_int() and hidden.has(int(suffix)):
			(node as MeshInstance3D).visible = false
	for child in node.get_children():
		_hide_covered(child, hidden)

func _sync_equipment() -> void:
	if _body == null: return
	for item: Dictionary in _equipment:
		var target: Skeleton3D = item["skeleton"]
		for pair: Vector2i in item["pairs"]:
			target.set_bone_pose_position(pair.x, _body.get_bone_pose_position(pair.y))
			target.set_bone_pose_rotation(pair.x, _body.get_bone_pose_rotation(pair.y))
			target.set_bone_pose_scale(pair.x, _body.get_bone_pose_scale(pair.y))

func _find_animation(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer: return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation(child)
		if found != null: return found
	return null

func set_character_label(display_name: String, level: int) -> void:
	_label.text = "%s [Lv.%d]" % [display_name, OpenSROConstants.clamp_level(level)]

func _play_state() -> void:
	if _animation == null: return
	var desired := "run" if is_moving and is_running else ("walk" if is_moving else "stand")
	if desired == _last_clip: return
	for clip in _animation.get_animation_list():
		var leaf := str(clip).split("/")[-1].to_lower()
		if leaf == desired:
			var anim := _animation.get_animation(clip)
			anim.loop_mode = Animation.LOOP_LINEAR
			_animation.play(clip, 0.15)
			_last_clip = desired
			return

func _process(_delta: float) -> void:
	_play_state()
	_sync_equipment()
