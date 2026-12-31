extends RefCounted
## Lazily loaded OpenSRO metadata. The pack store owns the actual resource bytes.

static var _roster: Dictionary = {}
static var _npc: Dictionary = {}
static var _npc_ids: Dictionary = {}
static var _regions: Dictionary = {}

static func roster() -> Dictionary:
	if _roster.is_empty():
		var d: Variant = OpenSROAssets.read_json("/assets/char/roster.json")
		if d is Dictionary: _roster = d
	return _roster

static func character(code: String) -> String:
	for row: Dictionary in roster().get("models", []):
		if str(row.get("codename", "")).to_upper() == code.to_upper():
			return str(row.get("glb", ""))
	return ""

static func equipment(id: int, body: String) -> Dictionary:
	var rows: Dictionary = roster().get("dress", {}).get("equipment", {})
	var entry: Dictionary = rows.get(str(id), {}).get("bodies", {}).get(body, {})
	var covers: Array = []
	for group: Variant in entry.get("covers", {}).values():
		if group is Array:
			for n: Variant in group:
				if not covers.has(int(n)): covers.append(int(n))
	return {"path":str(entry.get("glb", "")), "covers":covers}

static func npc(id: int) -> Dictionary:
	if _npc.is_empty():
		var d: Variant = OpenSROAssets.read_json("/assets/npc/manifest.json")
		if not d is Dictionary: return {}
		_npc = d
		for row: Dictionary in _npc.get("models", {}).values():
			_npc_ids[str(int(row.get("refObjId",0)))] = row
	if not _npc_ids.has(str(id)): return {}
	var row: Dictionary = _npc_ids[str(id)]
	var resource: Dictionary = _npc.get("resources", {}).get(str(row.get("bsr", "")), {})
	return {"name":str(row.get("codename","")), "code":str(row.get("codename","")), "path":str(resource.get("glb",""))}

static func region_path(id: int) -> String:
	var dungeon := "/assets/world/dungeon/regions/0x%04x.json" % id
	if OpenSROAssets.exists(dungeon): return dungeon
	if _regions.is_empty():
		var d: Variant = OpenSROAssets.read_json("/assets/world/world-region-catalog.json")
		if d is Dictionary: _regions = d.get("regionsById", {})
	var rows: Array = _regions.get("0x%04x" % id, [])
	for row: Dictionary in rows:
		if row.get("source") == "mission-outdoor-global":
			return str(row.get("bundlePublicPath", ""))
	for row: Dictionary in rows:
		if row.get("area") == "outdoor":
			return str(row.get("bundlePublicPath", ""))
	# Other bundle formats require their own renderer.
	return ""
