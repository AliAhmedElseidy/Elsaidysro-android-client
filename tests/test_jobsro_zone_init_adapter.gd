extends SceneTree

const ZoneInitAdapter = preload("res://scripts/jobsro_zone_init_adapter.gd")

func _initialize() -> void:
	var dto := {
		"character": {"name": "asd2", "level": 1, "style": "chinaman_warrior"},
		"localPlayerEntry": {
			"id": 100003,
			"startProfile": {"regionId": 25256, "x": 960.0, "y": 20.125, "z": 458.26},
		},
		"hp": 200,
		"maxHp": 200,
		"mp": 200,
		"maxMp": 200,
	}
	var result: Dictionary = ZoneInitAdapter.adapt(dto)
	assert(result.ok, str(result))
	var data: Dictionary = result.data
	assert(data.zoneId == "jangan_province")
	assert(data.regionId == 25256 and typeof(data.regionId) == TYPE_INT)
	assert(data.self.entityId == 100003 and typeof(data.self.entityId) == TYPE_INT)
	assert(data.entities.size() == 1)
	assert(data.entities[0].id == data.self.entityId)
	assert(data.entities[0].name == "asd2")
	assert(data.entities[0].x == 960.0 and data.entities[0].z == 458.26)
	assert(data.self.derived.maxHp == 200 and data.self.derived.maxMp == 200)

	var unknown := dto.duplicate(true)
	unknown.localPlayerEntry.startProfile.regionId = 25257
	var rejected: Dictionary = ZoneInitAdapter.adapt(unknown)
	assert(not rejected.ok and str(rejected.error).contains("unmapped"))
	print("zone.init adapter: pinned gid/region and unknown-region rejection passed")
	quit(0)
