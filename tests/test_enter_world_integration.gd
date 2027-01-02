extends Node

const Codec = preload("res://scripts/opensro/net/opensro_codec.gd")

class TestHud extends Control:
	var cooldowns: Dictionary = {}

class MainProbe extends "res://scripts/main.gd":
	var got_zone_init: Dictionary = {}

	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func _status(_message: String) -> void:
		pass

	func p_fx2_trim_after_load() -> void:
		pass

	func _on_zone_init(data: Dictionary) -> void:
		got_zone_init = data.duplicate(true)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var net: Variant = get_node_or_null("/root/Net")
	assert(is_instance_valid(net), "project Net autoload wasn't initialized")
	var probe := MainProbe.new()
	probe.zone_loaded = "jangan_province" # avoid invoking terrain loading in this contract test
	probe.hud = TestHud.new()
	probe.set_process(false)
	probe.set_physics_process(false)
	get_tree().root.add_child(probe)
	net.frame.connect(probe._on_frame)
	var errors: Array[Dictionary] = []
	net.frame.connect(func(kind: String, data):
		if kind == "err" and data is Dictionary:
			errors.append(data)
	)

	var zone_def: Dictionary = probe._zone_def("jangan_province")
	assert(zone_def.get("name") == "Jangan", "JOBSRO zone definition missing")
	assert(probe._zone_def("62a8").is_empty(), "hex region must not be treated as JOBSRO zone key")
	assert(not zone_def.has("regionId"), "zone lookup is a legacy key translation, not numeric equality")

	var dto := {
		"character": {"name": "asd2", "level": 1, "style": "chinaman_warrior"},
		"localPlayerEntry": {"id": 100003, "startProfile": {
			"regionId": 25256, "x": 960.0, "y": 20.125, "z": 458.26,
		}},
		"hp": 200, "maxHp": 200, "mp": 200, "maxMp": 200,
	}
	net._opensro_handle_frame(_build_result(dto))
	var received: Dictionary = probe.got_zone_init
	assert(received.get("zoneId") == "jangan_province")
	assert(received.get("regionId") == 25256 and typeof(received.regionId) == TYPE_INT)
	assert(received.self.get("entityId") == 100003)
	assert(received.entities.size() == 1 and received.entities[0].id == 100003)
	assert(received.self.name == "asd2" and received.self.hp == 200)
	assert(received.self.derived.maxHp == 200 and received.self.derived.maxMp == 200)
	assert(received.self.x == 960.0 and received.self.z == 458.26)

	var before := received.duplicate(true)
	for invalid_dto in [
		{},
		{"character": {"name": "asd2"}, "localPlayerEntry": {"id": 100003}},
		{"localPlayerEntry": {"id": 100003, "startProfile": {"regionId": 25256, "x": 1, "y": 2, "z": 3}}},
		{"character": {"name": "asd2"}, "localPlayerEntry": {"id": "100003", "startProfile": {"regionId": 25256, "x": 1, "y": 2, "z": 3}}},
		{"character": {"name": "asd2"}, "localPlayerEntry": {"id": 100003, "startProfile": {"regionId": "25256", "x": 1, "y": 2, "z": 3}}},
		{"character": {"name": "asd2"}, "localPlayerEntry": {"id": 100003, "startProfile": {"regionId": 25256, "x": 1, "z": 3}}},
		{"character": {"name": "asd2"}, "localPlayerEntry": {"id": 100003, "startProfile": {"regionId": 25257, "x": 1, "y": 2, "z": 3}}},
	]:
		net._opensro_handle_frame(_build_result(invalid_dto))
	assert(probe.got_zone_init == before, "invalid DTO must not emit zone.init")
	assert(errors.size() == 7, "expected an adapter error for every invalid DTO, got %d" % errors.size())
	print("enter-world integration: OP 0x0007 -> Net -> adapter -> Main._on_frame/_on_zone_init passed; seven invalid DTOs rejected")
	get_tree().quit(0)

func _build_result(dto: Dictionary) -> PackedByteArray:
	var blob := JSON.stringify(dto).to_utf8_buffer()
	var payload := PackedByteArray()
	payload.resize(9 + blob.size())
	payload.encode_u8(0, 1)
	payload.encode_u32(1, 0)
	payload.encode_u32(5, blob.size())
	for i in blob.size():
		payload[9 + i] = blob[i]
	return Codec.encode_frame(0x0007, payload)
