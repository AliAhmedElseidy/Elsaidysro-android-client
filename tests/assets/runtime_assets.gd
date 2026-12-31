extends Node
const Catalog := preload("res://scripts/opensro/assets/asset_catalog.gd")
var failures := 0
func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		printerr("FAIL ", label)
	else: print("PASS ", label)

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	var manifest := OpenSROAssets.manifest()
	check(OpenSROAssets.mount(manifest.packs, manifest.loose), "mount all downloaded assets")
	if failures: get_tree().quit(1); return
	check(OpenSROAssets.exists("/assets/world/outdoor/regions/region-62a8.json"), "region alias")
	var native: Variant = OpenSROAssets.read_json("/assets/world/outdoor/regions/region-62a8.json")
	check(native is Dictionary and native.get("terrain",{}).get("blocks",[]).size() == 36, "native region data")
	check(OpenSROAssets.texture("/assets/images/Map_extracted/tile2d/c_dust_fld_01.texture") != null, "NTX terrain texture")
	check(OpenSROAssets.audio("/assets/audio/sfx/prim/snd/player/mvwalkground.wav") != null, "native movement audio")
	var path := Catalog.character("CHAR_CH_MAN_ADVENTURER")
	var model := OpenSROAssets.model(path)
	check(model != null, "native character GLB")
	if model != null: model.free()
	var npc := Catalog.npc(2023)
	check(not str(npc.get("path","")).is_empty(), "NPC catalog lookup")
	var npc_model := OpenSROAssets.model(str(npc.get("path","")))
	check(npc_model != null, "native NPC GLB")
	if npc_model != null: npc_model.free()
	var avatar := OpenSROEntityAvatar.new("Test", 1)
	add_child(avatar)
	check(avatar.set_model("CHAR_CH_MAN_ADVENTURER"), "avatar skeleton")
	avatar.set_equipment([{"refObjId":395},{"refObjId":71}], "CHAR_CH_MAN_ADVENTURER")
	check(avatar._equipment.size() == 2, "native equipment")
	var loader := OpenSRORegionLoader.new()
	add_child(loader)
	var seen := [false]
	loader.region_mesh_ready.connect(func(_id: int, node: Node3D, meta: Dictionary):
		seen[0] = true
		check(node.get_node("NativeScenery").get_child_count() > 0, "scenery mesh batches")
		check(meta.get("scenery",0) == 469, "native scenery")
		check(meta.get("terrain_texture") != null, "native terrain atlas")
		add_child(node)
		node.queue_free()
	)
	loader.load_region(0x62a8)
	check(seen[0], "region rendered")
	var second := OpenSRORegionLoader.new()
	add_child(second)
	var loaded := [false]
	second.region_mesh_ready.connect(func(id: int, node: Node3D, _meta: Dictionary):
		loaded[0] = id == 0x694e and node.get_node("NativeScenery").get_child_count() > 0
		node.queue_free()
	)
	second.load_region(0x694e)
	check(loaded[0], "non-Jangan outdoor region")
	var dungeon := OpenSRORegionLoader.new()
	add_child(dungeon)
	var dungeon_loaded := [false]
	dungeon.region_mesh_ready.connect(func(id: int, node: Node3D, meta: Dictionary):
		dungeon_loaded[0] = id == 0x8001 and bool(meta.get("dungeon")) and node.get_child_count() > 0
		node.queue_free()
	)
	dungeon.load_region(0x8001)
	check(dungeon_loaded[0], "native dungeon scenery")
	print("Runtime asset test failures=", failures)
	get_tree().quit(1 if failures else 0)
