class_name OpenSRORegionLoader
extends Node

const ScenerySurface := preload("res://scripts/opensro/world/native_region.gd")

## Runtime OpenSRO v1.150 region catalog & heightfield terrain loader.
## Fetches real v1.150 terrain heightmaps directly from https://sro.elsaidy.org/assets/world/...
## Zero proprietary assets are bundled or committed to git. Cached locally in user://cache/regions/.

signal region_mesh_ready(region_id: int, root_node: Node3D, meta: Dictionary)
signal region_load_failed(region_id: int, reason: String)

const CACHE_DIR := "user://cache/regions"
const BLOCKS_PER_AXIS := 6
const VERTS_PER_BLOCK_AXIS := 17
const FULL_VERTS_AXIS := BLOCKS_PER_AXIS * (VERTS_PER_BLOCK_AXIS - 1) + 1 # 97 vertices
const CELL_UNITS := 20.0 # 96 * 20 = 1920 SRO units

var base_url: String = OpenSROConstants.DEFAULT_BASE_URL
var logger: OpenSROLogger = null

var _catalog: Dictionary = {} # "0x61a8" -> Array of rows
var _catalog_loaded: bool = false
var _catalog_loading: bool = false
var _loaded_heights: Dictionary = {} # region_id -> PackedFloat32Array (97*97)


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)


func ensure_catalog() -> bool:
	if _catalog_loaded:
		return true
	if _catalog_loading:
		return false
	_catalog_loading = true

	var cache_path := CACHE_DIR + "/world-region-catalog.json"
	if FileAccess.file_exists(cache_path):
		var cached := FileAccess.get_file_as_string(cache_path)
		if _parse_catalog(cached):
			_catalog_loading = false
			return true

	var url := OpenSROConstants.build_asset_url(base_url, OpenSROConstants.ASSET_REGION_CATALOG)
	if logger != null:
		logger.info("WORLD", "Fetching v1.150 region catalog: %s" % url)
	var text := await _fetch_text(url)
	_catalog_loading = false
	if text.is_empty():
		return false
	if _parse_catalog(text):
		var f := FileAccess.open(cache_path, FileAccess.WRITE)
		if f != null:
			f.store_string(text)
			f.close()
		return true
	return false


func _parse_catalog(text: String) -> bool:
	var j := JSON.new()
	if j.parse(text) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return false
	var rows: Variant = j.data.get("regionsById", null)
	if typeof(rows) != TYPE_DICTIONARY:
		return false
	_catalog = rows
	_catalog_loaded = true
	if logger != null:
		logger.info("WORLD", "Region catalog loaded (%d regions)" % _catalog.size())
	return true


func lookup_bundle_path(region_id: int) -> String:
	var key := OpenSROConstants.region_hex(region_id)
	var rows: Variant = _catalog.get(key, null)
	if typeof(rows) != TYPE_ARRAY:
		return ""
	# Match mission outdoor source first (mirrors region-catalog.ts missionRegion)
	for row in rows:
		if typeof(row) == TYPE_DICTIONARY and str(row.get("source", "")) == "mission-outdoor-global":
			return str(row.get("bundlePublicPath", ""))
	for row in rows:
		if typeof(row) == TYPE_DICTIONARY and str(row.get("area", "")) == "outdoor":
			return str(row.get("bundlePublicPath", ""))
	for row in rows:
		if typeof(row) == TYPE_DICTIONARY and row.has("bundlePublicPath"):
			return str(row.get("bundlePublicPath", ""))
	return ""


func load_region(region_id: int) -> void:
	if OpenSROAssets.is_mounted():
		var native := preload("res://scripts/opensro/world/native_region.gd")
		var catalog := preload("res://scripts/opensro/assets/asset_catalog.gd")
		var bundle: Variant = OpenSROAssets.read_json(catalog.region_path(region_id))
		if bundle is Dictionary and bundle.has("dungeonBlocks"):
			var root := Node3D.new()
			root.name = "Dungeon_%04X" % region_id
			var count: int = preload("res://scripts/opensro/world/dungeon_region.gd").build(root, bundle)
			region_mesh_ready.emit(region_id, root, {"dungeon":true, "object_count":count})
			return
		if not bundle is Dictionary or not bundle.get("terrain") is Dictionary:
			region_load_failed.emit(region_id, "Unsupported or missing native region")
			return
		var built := _build_terrain_node(region_id, bundle)
		if built.node == null:
			region_load_failed.emit(region_id, "Invalid terrain")
			return
		var tex: Texture2D = native.atlas(bundle)
		var terrain: MeshInstance3D = built.node.get_node("TerrainMesh")
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.roughness = 0.92
		terrain.material_override = mat
		var scenery := Node3D.new()
		scenery.name = "NativeScenery"
		built.node.add_child(scenery)
		built.meta["scenery"] = native.scenery(scenery, bundle, region_id)
		built.meta["terrain_texture"] = tex
		region_mesh_ready.emit(region_id, built.node, built.meta)
		return
	var directory := "res://generated/jangan"
	if region_id != 0x61a8:
		directory += "/regions/%04x" % region_id
	var local_path := directory + "/region.json"
	if FileAccess.file_exists(local_path):
		var local: Variant = JSON.parse_string(FileAccess.get_file_as_string(local_path))
		if local is Dictionary and int(local.get("regionId", -1)) == region_id:
			var blocks: Array = []
			for b: Dictionary in local.get("blocks", []):
				blocks.append({"blockX": b["x"], "blockZ": b["z"], "heights": b["h"]})
			var built := _build_terrain_node(region_id, {"terrain": {"blocks": blocks},
				"local_texture": directory + "/terrain.png",
				"objects": {"placementCount": local["placements"].size()}})
			if built["node"] != null:
				var scenery := Node3D.new()
				scenery.name = "JanganScenery"
				built["node"].add_child(scenery)
				built["meta"]["scenery"] = OpenSROStaticWorld.add_objects(scenery, local, directory)
				region_mesh_ready.emit(region_id, built["node"], built["meta"])
				return
	region_load_failed.emit(region_id, "Native scenery is unavailable for this region")
	return


## Sample terrain height in SRO world units for local (x, z) inside [0, 1920].
func sample_height_sro(region_id: int, local_x: float, local_z: float) -> float:
	if not _loaded_heights.has(region_id):
		return 0.0
	var grid: PackedFloat32Array = _loaded_heights[region_id]
	var fx := clampf(local_x / CELL_UNITS, 0.0, float(FULL_VERTS_AXIS - 1))
	var fz := clampf(local_z / CELL_UNITS, 0.0, float(FULL_VERTS_AXIS - 1))
	var ix := clampi(int(floor(fx)), 0, FULL_VERTS_AXIS - 2)
	var iz := clampi(int(floor(fz)), 0, FULL_VERTS_AXIS - 2)
	var tx := fx - float(ix)
	var tz := fz - float(iz)
	var h00 := grid[iz * FULL_VERTS_AXIS + ix]
	var h10 := grid[iz * FULL_VERTS_AXIS + ix + 1]
	var h01 := grid[(iz + 1) * FULL_VERTS_AXIS + ix]
	var h11 := grid[(iz + 1) * FULL_VERTS_AXIS + ix + 1]
	var h0 := lerpf(h00, h10, tx)
	var h1 := lerpf(h01, h11, tx)
	var terrain_y := lerpf(h0, h1, tz)
	if OpenSROAssets.is_mounted():
		var scale_factor := OpenSROConstants.WORLD_TO_GODOT
		return ScenerySurface.surface_height(region_id, local_x * scale_factor,
			local_z * scale_factor, terrain_y * scale_factor) / scale_factor
	return terrain_y


func _build_terrain_node(region_id: int, bundle: Dictionary) -> Dictionary:
	var terrain: Dictionary = bundle["terrain"]
	var blocks: Array = terrain.get("blocks", [])
	if blocks.is_empty():
		return {"node": null, "meta": {}}

	var height_grid := PackedFloat32Array()
	height_grid.resize(FULL_VERTS_AXIS * FULL_VERTS_AXIS)
	height_grid.fill(0.0)

	var min_y := 1e9
	var max_y := -1e9
	var has_water := false
	var water_y := -1e9

	for blk_v in blocks:
		if typeof(blk_v) != TYPE_DICTIONARY:
			continue
		var blk: Dictionary = blk_v
		var bx := int(blk.get("blockX", 0))
		var bz := int(blk.get("blockZ", 0))
		var heights: Array = blk.get("heights", [])
		if heights.size() < VERTS_PER_BLOCK_AXIS * VERTS_PER_BLOCK_AXIS:
			continue
		var wv: Variant = blk.get("water", null)
		if typeof(wv) == TYPE_DICTIONARY and int(wv.get("type", 0)) > 0:
			has_water = true
			water_y = maxf(water_y, float(wv.get("height", 0.0)))
		for lz in VERTS_PER_BLOCK_AXIS:
			for lx in VERTS_PER_BLOCK_AXIS:
				var h := float(heights[lz * VERTS_PER_BLOCK_AXIS + lx])
				var gx := bx * (VERTS_PER_BLOCK_AXIS - 1) + lx
				var gz := bz * (VERTS_PER_BLOCK_AXIS - 1) + lz
				if gx < FULL_VERTS_AXIS and gz < FULL_VERTS_AXIS:
					height_grid[gz * FULL_VERTS_AXIS + gx] = h
					min_y = minf(min_y, h)
					max_y = maxf(max_y, h)

	_loaded_heights[region_id] = height_grid

	var s := OpenSROConstants.WORLD_TO_GODOT
	var step := CELL_UNITS * s
	var total_verts := FULL_VERTS_AXIS * FULL_VERTS_AXIS
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	uvs.resize(total_verts)
	verts.resize(total_verts)
	normals.resize(total_verts)
	colors.resize(total_verts)

	var span := maxf(1.0, max_y - min_y)
	for gz in FULL_VERTS_AXIS:
		for gx in FULL_VERTS_AXIS:
			var h := height_grid[gz * FULL_VERTS_AXIS + gx]
			uvs[gz * FULL_VERTS_AXIS + gx] = Vector2(float(gx), float(gz)) / float(FULL_VERTS_AXIS - 1)
			verts[gz * FULL_VERTS_AXIS + gx] = Vector3(float(gx) * step, h * s, float(gz) * step)
			# Central difference normal
			var hl := height_grid[gz * FULL_VERTS_AXIS + maxi(0, gx - 1)]
			var hr := height_grid[gz * FULL_VERTS_AXIS + mini(FULL_VERTS_AXIS - 1, gx + 1)]
			var hd := height_grid[maxi(0, gz - 1) * FULL_VERTS_AXIS + gx]
			var hu := height_grid[mini(FULL_VERTS_AXIS - 1, gz + 1) * FULL_VERTS_AXIS + gx]
			var n := Vector3((hl - hr) * s, 2.0 * step, (hd - hu) * s).normalized()
			normals[gz * FULL_VERTS_AXIS + gx] = n

			# NaturalSilkroad-inspired vertex tint by height & slope (sand / grass / stone)
			var t := clampf((h - min_y) / span, 0.0, 1.0)
			var slope := clampf(1.0 - n.y, 0.0, 1.0)
			var grass := Color(0.28, 0.34, 0.21)
			var dirt := Color(0.46, 0.38, 0.26)
			var stone := Color(0.44, 0.42, 0.38)
			var col := grass.lerp(dirt, clampf(t * 0.65, 0.0, 1.0)).lerp(stone, clampf(slope * 2.2, 0.0, 1.0))
			# Subtle tile grid checker for clear walking perception
			if ((gx + gz) & 1) == 0:
				col = col.lightened(0.03)
			colors[gz * FULL_VERTS_AXIS + gx] = col

	var indices := PackedInt32Array()
	var quad_count := (FULL_VERTS_AXIS - 1) * (FULL_VERTS_AXIS - 1)
	indices.resize(quad_count * 6)
	var idx := 0
	for gz in FULL_VERTS_AXIS - 1:
		for gx in FULL_VERTS_AXIS - 1:
			var a := gz * FULL_VERTS_AXIS + gx
			var b := a + 1
			var c := (gz + 1) * FULL_VERTS_AXIS + gx
			var d := c + 1
			# CCW upward-facing winding
			indices[idx] = a; indices[idx + 1] = b; indices[idx + 2] = c
			indices[idx + 3] = b; indices[idx + 4] = d; indices[idx + 5] = c
			idx += 6

	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

	var mat := StandardMaterial3D.new()
	var texture_path := str(bundle.get("local_texture", ""))
	if not texture_path.is_empty():
		mat.albedo_texture = load(texture_path) as Texture2D
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
	mat.metallic = 0.0
	mesh.surface_set_material(0, mat)

	var root := Node3D.new()
	root.name = "Region_%04X" % (region_id & 0xFFFF)

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "TerrainMesh"
	mesh_inst.mesh = mesh
	root.add_child(mesh_inst)

	# Collision body for tap-to-move ground raycasts
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	var shape := ConcavePolygonShape3D.new()
	var faces := PackedVector3Array()
	faces.resize(indices.size())
	for i in indices.size():
		faces[i] = verts[indices[i]]
	shape.set_faces(faces)
	var col_shape := CollisionShape3D.new()
	col_shape.shape = shape
	body.add_child(col_shape)
	root.add_child(body)

	# Water surface if present in this region
	if has_water:
		var wm := PlaneMesh.new()
		var size := OpenSROConstants.REGION_SIZE * s
		wm.size = Vector2(size, size)
		var wi := MeshInstance3D.new()
		wi.name = "WaterPlane"
		wi.mesh = wm
		wi.position = Vector3(size * 0.5, water_y * s, size * 0.5)
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.14, 0.34, 0.44, 0.72)
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wmat.roughness = 0.15
		wmat.metallic = 0.25
		wi.material_override = wmat
		root.add_child(wi)

	var obj_count := 0
	var objs: Variant = bundle.get("objects", null)
	if typeof(objs) == TYPE_DICTIONARY:
		obj_count = int(objs.get("placementCount", 0))

	return {
		"node": root,
		"meta": {
			"region_id": region_id,
			"vertices": total_verts,
			"min_y": min_y,
			"max_y": max_y,
			"has_water": has_water,
			"water_y": water_y,
			"object_count": obj_count,
		},
	}


func _fetch_text(url: String) -> String:
	var req := HTTPRequest.new()
	req.timeout = 25.0
	req.use_threads = true
	req.set_tls_options(TLSOptions.client())
	add_child(req)
	var err := req.request(url, PackedStringArray(["Accept: application/json"]), HTTPClient.METHOD_GET)
	if err != OK:
		req.queue_free()
		return ""
	var res: Array = await req.request_completed
	req.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS or int(res[1]) != 200:
		return ""
	return (res[3] as PackedByteArray).get_string_from_utf8()
