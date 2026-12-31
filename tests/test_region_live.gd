extends SceneTree

## Headless live test of OpenSRORegionLoader downloading and building
## the real OpenSRO v1.150 Jangan (0x61A8) 3D heightfield terrain mesh.

var _loader: OpenSRORegionLoader
var _done: bool = false
var _elapsed: float = 0.0


func _init() -> void:
	_loader = OpenSRORegionLoader.new()
	_loader.logger = OpenSROLogger.new()
	root.add_child(_loader)
	_loader.region_mesh_ready.connect(_on_ready)
	_loader.region_load_failed.connect(_on_failed)
	call_deferred("_start")


func _start() -> void:
	_loader.load_region(OpenSROConstants.PREVIEW_REGION_ID)


func _on_ready(rid: int, node: Node3D, meta: Dictionary) -> void:
	var h := _loader.sample_height_sro(rid, 960.0, 960.0)
	print("PASS: Live v1.150 terrain built for %s verts=%d minY=%.1f maxY=%.1f sampleCenterY=%.2f objs=%d" % [
		OpenSROConstants.region_hex(rid),
		int(meta.get("vertices", 0)),
		float(meta.get("min_y", 0.0)),
		float(meta.get("max_y", 0.0)),
		h,
		int(meta.get("object_count", 0)),
	])
	node.queue_free()
	_done = true
	quit(0)


func _on_failed(rid: int, reason: String) -> void:
	printerr("FAIL: Region %s failed: %s" % [OpenSROConstants.region_hex(rid), reason])
	_done = true
	quit(1)


func _process(delta: float) -> bool:
	_elapsed += delta
	if not _done and _elapsed > 45.0:
		printerr("FAIL: Timed out downloading region 0x61A8")
		quit(2)
		return true
	return false
