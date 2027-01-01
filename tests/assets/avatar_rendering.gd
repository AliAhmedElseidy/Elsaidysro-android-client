extends Node

const Catalog := preload("res://scripts/opensro/assets/asset_catalog.gd")

func inspect_node(node: Node, stats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		stats.meshes += 1
		if mesh.mesh != null:
			stats.surfaces += mesh.mesh.get_surface_count()
			var box := mesh.get_aabb()
			stats.max_extent = maxf(stats.max_extent, box.size.length())
		if mesh.skin != null:
			stats.skins += 1
		if not mesh.skeleton.is_empty():
			stats.skeleton_paths += 1
	if node is Skeleton3D:
		stats.skeletons += 1
		stats.bones += (node as Skeleton3D).get_bone_count()
	if node is AnimationPlayer:
		stats.animations += (node as AnimationPlayer).get_animation_list().size()
	for child in node.get_children():
		inspect_node(child, stats)

func _ready() -> void:
	var manifest := OpenSROAssets.manifest()
	if not OpenSROAssets.mount(manifest.get("packs", []), manifest.get("loose", [])):
		printerr("FAIL asset mount")
		get_tree().quit(1)
		return
	var failures := 0
	var rows: Array = Catalog.roster().get("models", [])
	for row: Dictionary in rows:
		var code := str(row.get("codename", ""))
		var path := Catalog.character(code)
		var bytes := OpenSROAssets.read_bytes(path)
		var avatar := OpenSROEntityAvatar.new("Diagnostic", 1)
		add_child(avatar)
		var loaded := avatar.set_model(code)
		var stats := {"meshes":0,"surfaces":0,"skins":0,"skeleton_paths":0,"skeletons":0,"bones":0,"animations":0,"max_extent":0.0}
		if avatar._model != null:
			inspect_node(avatar._model, stats)
		var ok: bool = loaded and stats.meshes > 0 and stats.surfaces > 0 and stats.bones > 0
		if not ok:
			failures += 1
		print("AVATAR ", code, " path=", path, " bytes=", bytes.size(), " loaded=", loaded, " stats=", JSON.stringify(stats), " result=", "PASS" if ok else "FAIL")
		avatar.queue_free()
		await get_tree().process_frame
	print("AVATAR TEST models=", rows.size(), " failures=", failures)
	get_tree().quit(1 if failures > 0 or rows.is_empty() else 0)