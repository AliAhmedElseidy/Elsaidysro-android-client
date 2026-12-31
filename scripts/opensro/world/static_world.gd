class_name OpenSROStaticWorld
extends RefCounted

## Builds instanced scenery from the locally converted native BSR/BMS resources.
const ROOT := "res://generated/jangan"

static func add_objects(parent: Node3D, region: Dictionary, directory: String) -> Dictionary:
	var templates: Dictionary = {}
	var batches: Dictionary = {}
	var missing := 0
	var count := 0
	for placement: Dictionary in region.get("placements", []):
		var id := int(placement.get("id", -1))
		if not templates.has(id):
			var path := directory + "/object-%d.glb" % id
			var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
			var parts: Array = []
			if scene != null:
				var model := scene.instantiate()
				_collect_parts(model, Transform3D.IDENTITY, parts)
				model.free()
			templates[id] = parts
		var pieces: Array = templates[id]
		if pieces.is_empty():
			missing += 1
			continue
		var p: Dictionary = placement["position"]
		var t := Transform3D(Basis(Vector3.UP, -float(placement.get("yaw", 0.0))),
			Vector3(float(p["x"]), float(p["y"]), float(p["z"])) * OpenSROConstants.WORLD_TO_GODOT)
		for part: Dictionary in pieces:
			var mesh: Mesh = part["mesh"]
			var key := mesh.get_instance_id()
			if not batches.has(key):
				batches[key] = {"mesh": mesh, "transforms": []}
			batches[key]["transforms"].append(t * (part["transform"] as Transform3D))
		count += 1
	for batch: Dictionary in batches.values():
		var transforms: Array = batch["transforms"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = batch["mesh"]
		mm.instance_count = transforms.size()
		for i in transforms.size():
			mm.set_instance_transform(i, transforms[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		parent.add_child(node)
	return {"placements": count, "missing": missing, "batches": batches.size()}

static func _collect_parts(node: Node, parent_transform: Transform3D, parts: Array) -> void:
	var transform_here := parent_transform
	if node is Node3D:
		transform_here = parent_transform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh != null:
			parts.append({"mesh": mesh_node.mesh, "transform": transform_here})
	for child in node.get_children():
		_collect_parts(child, transform_here, parts)
