class_name OpenSRORemoteNPCs
extends Node3D

## Only server-spawned NPC references present in the native catalog are rendered.
const DIR := "res://generated/jangan/npcs/"
var _catalog: Dictionary = {}
var _actors: Dictionary = {}
var origin_region := 0

func _ready() -> void:
	var file := FileAccess.open(DIR + "catalog.json", FileAccess.READ)
	if file != null:
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary: _catalog = parsed

func spawn(row: Dictionary) -> void:
	var id := int(row.get("gid", 0))
	var ref := str(row.get("ref", 0))
	if id == 0: return
	var item: Dictionary = {}
	var model: Node = null
	if OpenSROAssets.is_mounted():
		item = preload("res://scripts/opensro/assets/asset_catalog.gd").npc(int(ref))
		if not item.is_empty(): model = OpenSROAssets.model(str(item.path))
	else:
		if not _catalog.has(ref): return
		item = _catalog[ref]
		var path := DIR + str(item["file"])
		var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
		if scene != null: model = scene.instantiate()
	if model == null: return
	remove(id)
	var actor := Node3D.new()
	add_child(actor)
	model.scale = Vector3.ONE * OpenSROConstants.WORLD_TO_GODOT
	actor.add_child(model)
	var player := _find_animation(model)
	if player != null and player.has_animation("stand"):
		player.get_animation("stand").loop_mode = Animation.LOOP_LINEAR
		player.play("stand")
	var label := Label3D.new()
	label.text = str(row.get("name", item["code"]))
	if label.text.is_empty(): label.text = str(item["code"])
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.4
	label.font_size = 28
	label.pixel_size = 0.006
	label.outline_size = 6
	actor.add_child(label)
	_actors[id] = {"node":actor,"row":row,"target":Vector3.ZERO}
	_update_target(id, true)

func _find_animation(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer: return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation(child)
		if found != null: return found
	return null

func move(row: Dictionary, correction: bool) -> void:
	var id := int(row.get("gid", 0))
	if not _actors.has(id): return
	_actors[id]["row"] = row
	_update_target(id, correction)

func pick(camera: Camera3D, screen: Vector2) -> int:
	var best := 48.0
	var selected := 0
	for id in _actors:
		var actor: Node3D = _actors[id]["node"]
		if not actor.visible or camera.is_position_behind(actor.global_position): continue
		var point := camera.unproject_position(actor.global_position + Vector3.UP * 1.0)
		var distance := point.distance_to(screen)
		if distance < best:
			best = distance
			selected = int(id)
	return selected

func actor_name(id: int) -> String:
	if not _actors.has(id): return ""
	var row: Dictionary = _actors[id]["row"]
	return str(row.get("name", _catalog.get(str(row.get("ref",0)), {}).get("code","")))

func remove(id: int) -> void:
	if _actors.has(id):
		(_actors[id]["node"] as Node).queue_free()
		_actors.erase(id)

func _update_target(id: int, snap: bool) -> void:
	var entry: Dictionary = _actors[id]
	var row: Dictionary = entry["row"]
	var region := int(row.get("regionId", 0))
	var dx := OpenSROConstants.sector_x(region) - OpenSROConstants.sector_x(origin_region)
	var dz := OpenSROConstants.sector_y(region) - OpenSROConstants.sector_y(origin_region)
	var actor: Node3D = entry["node"]
	actor.visible = absi(dx) <= 1 and absi(dz) <= 1
	var target := Vector3(float(row.get("x",0)) + dx*1920.0, float(row.get("y",0)),
		float(row.get("z",0)) + dz*1920.0) * OpenSROConstants.WORLD_TO_GODOT
	entry["target"] = target
	if snap: actor.position = target
	actor.rotation.y = -OpenSROCodec.heading_word_to_radians(int(row.get("heading",0))) + PI*0.5

func set_origin(region: int) -> void:
	origin_region = region
	for id in _actors: _update_target(id, true)

func _process(delta: float) -> void:
	for entry: Dictionary in _actors.values():
		var actor: Node3D = entry["node"]
		actor.position = actor.position.move_toward(entry["target"], delta * 5.0)
