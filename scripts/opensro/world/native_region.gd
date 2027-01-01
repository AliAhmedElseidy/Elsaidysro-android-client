extends RefCounted
## Builds outdoor sectors from OpenSRO's authored terrain and BMS resources.
const Catalog := preload("res://scripts/opensro/assets/asset_catalog.gd")
static var _objects: Dictionary = {}
static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}
const SURFACE_CELL := 16.0
const MAX_SURFACE_RISE := 3.0
static var _surface_cells: Dictionary = {}
static var _surface_faces: Dictionary = {}

# Index scenery in world space so height queries only inspect nearby meshes.
static func _index_surface(cells: Dictionary, mesh: Mesh, transform: Transform3D) -> void:
	var bounds: AABB = transform * mesh.get_aabb()
	var entry := {"mesh":mesh, "inverse":transform.affine_inverse(), "transform":transform, "bounds":bounds}
	var lo := Vector2i(floori(bounds.position.x / SURFACE_CELL), floori(bounds.position.z / SURFACE_CELL))
	var hi := Vector2i(floori(bounds.end.x / SURFACE_CELL), floori(bounds.end.z / SURFACE_CELL))
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var key := Vector2i(x, z)
			if not cells.has(key): cells[key] = []
			cells[key].append(entry)

static func surface_height(region_id: int, x: float, z: float, terrain_y: float) -> float:
	var cells: Dictionary = _surface_cells.get(region_id, {})
	var key := Vector2i(floori(x / SURFACE_CELL), floori(z / SURFACE_CELL))
	var start := Vector3(x, terrain_y + MAX_SURFACE_RISE, z)
	var end := Vector3(x, terrain_y - 0.05, z)
	var result := terrain_y
	for entry: Dictionary in cells.get(key, []):
		var bounds: AABB = entry.bounds
		if bounds.intersects_segment(start, end) == null: continue
		var mesh: Mesh = entry.mesh
		var mesh_id := mesh.get_instance_id()
		if not _surface_faces.has(mesh_id):
			_surface_faces[mesh_id] = {"mesh":mesh, "faces":mesh.get_faces()}
		var faces: PackedVector3Array = _surface_faces[mesh_id].faces
		var inv: Transform3D = entry.inverse
		var transform: Transform3D = entry.transform
		var a: Vector3 = inv * start
		var b: Vector3 = inv * end
		for i in range(0, faces.size() - 2, 3):
			var normal := (faces[i+1] - faces[i]).cross(faces[i+2] - faces[i]).normalized()
			if (transform.basis.inverse().transposed() * normal).normalized().y < 0.7: continue
			var hit: Variant = Geometry3D.segment_intersects_triangle(a, b, faces[i], faces[i+1], faces[i+2])
			if hit != null:
				var point: Vector3 = transform * (hit as Vector3)
				result = maxf(result, point.y)
	return result

static func _resources() -> bool:
	if not _objects.is_empty(): return true
	var d: Variant = OpenSROAssets.read_json("/assets/world/outdoor/object-resources.json")
	if not d is Dictionary: return false
	for row: Dictionary in d.get("bsr", []):
		if row.has("objectId"): _objects[int(row.objectId)] = row
	for row: Dictionary in d.get("meshFiles", []):
		_meshes[str(row.sourcePath).to_lower()] = str(row.publicPath)
	for row: Dictionary in d.get("materialSets", []):
		_materials[str(row.sourcePath).to_lower()] = row.get("materials", [])
	return not _objects.is_empty()

static func has_region(id: int) -> bool:
	return not Catalog.region_path(id).is_empty()

static func atlas(bundle: Dictionary) -> Texture2D:
	return preload("res://scripts/opensro/world/terrain_atlas.gd").build(bundle)

static func _num(value: Variant) -> float:
	return float(value) if value != null else 0.0

static func _mesh(path: String, material: Dictionary) -> Mesh:
	var d: Variant = OpenSROAssets.read_json(path)
	if not d is Dictionary: return null
	return _mesh_data(d.get("mesh", {}), material)

static func _mesh_data(m: Dictionary, material: Dictionary) -> Mesh:
	var pos: Array = m.get("positions", [])
	var norm: Array = m.get("normals", [])
	var uv: Array = m.get("uvs", [])
	var ix: Array = m.get("indices", [])
	if pos.size() < 3 or ix.is_empty(): return null
	var count := int(pos.size()/3)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	vertices.resize(count); normals.resize(count); uvs.resize(count)
	for i in count:
		vertices[i] = Vector3(_num(pos[i*3]),_num(pos[i*3+1]),_num(pos[i*3+2]))*0.1
		normals[i] = Vector3(_num(norm[i*3]),_num(norm[i*3+1]),_num(norm[i*3+2])) if norm.size() == count*3 else Vector3.UP
		uvs[i] = Vector2(_num(uv[i*2]),_num(uv[i*2+1])) if uv.size() == count*2 else Vector2.ZERO
	for i: Variant in ix: indices.append(int(i))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	var color: Array = material.get("colors", {}).get("diffuse",[1,1,1,1])
	mat.albedo_color = Color(color[0],color[1],color[2],color[3])
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tex_path := str(material.get("texturePublicPath",""))
	if not tex_path.is_empty(): mat.albedo_texture = OpenSROAssets.texture(tex_path)
	if int(material.get("alphaRef",0)) != 0 or "alpha" in str(material.get("name","")).to_lower():
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mesh.surface_set_material(0,mat)
	return mesh

static func scenery(parent: Node3D, bundle: Dictionary, id: int) -> int:
	# Only one outdoor region is active at a time.
	_surface_cells.clear()
	_surface_faces.clear()
	var surface_cells: Dictionary = {}
	_surface_cells[id] = surface_cells
	if not _resources(): return 0
	var templates: Dictionary = {}
	var batches: Dictionary = {}
	var count := 0
	for sector: Dictionary in bundle.get("objects", {}).get("sectors", []):
		for p: Dictionary in sector.get("placements", []):
			if str(p.get("regionId","")).to_lower() != "0x%04x" % id: continue
			var oid := int(p.get("objectId",0))
			if not templates.has(oid):
				var ref: Dictionary = _objects.get(oid, {})
				var mats: Dictionary = {}
				for mp: String in ref.get("materialPaths", []):
					for m: Dictionary in _materials.get(mp.to_lower(), []):
						mats[str(m.name).to_lower()] = m
				var pieces: Array = []
				for path: String in ref.get("meshPaths", []):
					var public := str(_meshes.get(path.to_lower(),""))
					if public.is_empty(): continue
					var source: Variant = OpenSROAssets.read_json(public)
					if not source is Dictionary: continue
					var name := str(source.get("mesh",{}).get("metadata",{}).get("materialName","")).to_lower()
					if not mats.has(name): continue
					var mesh := _mesh(public,mats[name])
					if mesh != null: pieces.append(mesh)
				templates[oid] = pieces
			var position: Dictionary = p.get("position", {})
			var transform := Transform3D(Basis(Vector3.UP,-float(p.get("yaw",0))),
				Vector3(position.get("x",0),position.get("y",0),position.get("z",0))*OpenSROConstants.WORLD_TO_GODOT)
			for mesh: Mesh in templates[oid]:
				var key := mesh.get_instance_id()
				if not batches.has(key): batches[key] = {"mesh":mesh,"transforms":[]}
				batches[key].transforms.append(transform)
			count += 1
	for batch: Dictionary in batches.values():
		var indexed: Dictionary = {}
		for transform: Transform3D in batch.transforms:
			if not indexed.has(transform):
				_index_surface(surface_cells, batch.mesh, transform)
				indexed[transform] = true
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = batch.mesh
		mm.instance_count = batch.transforms.size()
		for i in mm.instance_count: mm.set_instance_transform(i,batch.transforms[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		parent.add_child(node)
	return count
