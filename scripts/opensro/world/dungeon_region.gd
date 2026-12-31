extends RefCounted
## Native dungeon object geometry is embedded in the dungeon bundle.
const Native := preload("res://scripts/opensro/world/native_region.gd")

static func build(parent: Node3D, bundle: Dictionary) -> int:
	var objects: Dictionary = bundle.get("objects", {})
	var resources: Dictionary = objects.get("resources", {})
	var definitions: Dictionary = {}
	var meshes: Dictionary = {}
	var materials: Dictionary = {}
	for row: Dictionary in resources.get("bsr", []):
		definitions[int(row.get("objectId",-1))] = row
	for row: Dictionary in resources.get("meshes", []):
		meshes[str(row.sourcePath).to_lower()] = row
	for row: Dictionary in resources.get("materialSets", []):
		materials[str(row.sourcePath).to_lower()] = row.get("materials",[])
	var templates: Dictionary = {}
	var batches: Dictionary = {}
	var count := 0
	for placement: Dictionary in objects.get("placements", []):
		var id := int(placement.get("objectId",-1))
		if not templates.has(id):
			var def: Dictionary = definitions.get(id,{})
			var mats: Dictionary = {}
			for path: String in def.get("materialPaths",[]):
				for mat: Dictionary in materials.get(path.to_lower(),[]):
					mats[str(mat.name).to_lower()] = mat
			var parts: Array = []
			for path: String in def.get("meshPaths",[]):
				var data: Dictionary = meshes.get(path.to_lower(),{})
				var name := str(data.get("metadata",{}).get("materialName","")).to_lower()
				if data.is_empty() or not mats.has(name): continue
				var mesh: Mesh = Native._mesh_data(data,mats[name])
				if mesh != null: parts.append(mesh)
			templates[id] = parts
		var pos: Dictionary = placement.get("position",{})
		var transform := Transform3D(Basis(Vector3.UP,-float(placement.get("yaw",0))),
			Vector3(float(pos.get("x",0)),float(pos.get("y",0)),float(pos.get("z",0))) * OpenSROConstants.WORLD_TO_GODOT)
		for mesh: Mesh in templates[id]:
			var key := mesh.get_instance_id()
			if not batches.has(key): batches[key] = {"mesh":mesh,"transforms":[]}
			batches[key].transforms.append(transform)
		count += 1
	for batch: Dictionary in batches.values():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = batch.mesh
		mm.instance_count = batch.transforms.size()
		for i in mm.instance_count: mm.set_instance_transform(i,batch.transforms[i])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = mm
		parent.add_child(instance)
	return count
