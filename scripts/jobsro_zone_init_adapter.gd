extends RefCounted
class_name JobsroZoneInitAdapter
## Converts the OpenSRO EnterWorld DTO into the legacy JOBSRO zone.init contract.

const REGION_TO_ZONE := {
	25256: "jangan_province", # 0x62A8: pinned OpenSRO China start profile.
}

static func adapt(dto: Dictionary) -> Dictionary:
	var local_entry: Variant = dto.get("localPlayerEntry")
	if not local_entry is Dictionary:
		return {"ok": false, "error": "missing localPlayerEntry"}
	var start_profile: Variant = local_entry.get("startProfile")
	if not start_profile is Dictionary:
		return {"ok": false, "error": "missing startProfile"}
	var character: Variant = dto.get("character")
	if not character is Dictionary:
		return {"ok": false, "error": "missing character"}

	var gid_value: Variant = local_entry.get("id")
	var region_value: Variant = start_profile.get("regionId")
	if not (gid_value is int or gid_value is float) or int(gid_value) <= 0:
		return {"ok": false, "error": "invalid localPlayerEntry.id"}
	if not (region_value is int or region_value is float):
		return {"ok": false, "error": "invalid startProfile.regionId"}
	var gid := int(gid_value)
	var region_id := int(region_value)
	if region_id < 0 or region_id > 65535:
		return {"ok": false, "error": "regionId outside u16 range"}
	if not REGION_TO_ZONE.has(region_id):
		return {"ok": false, "error": "unmapped OpenSRO regionId %d" % region_id}
	for key in ["x", "y", "z"]:
		var value: Variant = start_profile.get(key)
		if not (value is int or value is float):
			return {"ok": false, "error": "invalid startProfile.%s" % key}

	var name := str(character.get("name", ""))
	var level := OpenSROConstants.clamp_level(int(character.get("level", 1)))
	var hp := maxi(0, int(dto.get("hp", 100)))
	var max_hp := maxi(1, int(dto.get("maxHp", 100)))
	var mp := maxi(0, int(dto.get("mp", 100)))
	var max_mp := maxi(1, int(dto.get("maxMp", 100)))
	var style := str(character.get("style", "chinaman_warrior"))
	var equip: Dictionary = character.get("equip", {}) if character.get("equip") is Dictionary else {}
	var self_info := {
		"entityId": gid,
		"name": name,
		"level": level,
		"hp": hp,
		"mp": mp,
		"derived": {"maxHp": max_hp, "maxMp": max_mp},
		"regionId": region_id,
		"x": float(start_profile.x),
		"y": float(start_profile.y),
		"z": float(start_profile.z),
		"style": style,
	}
	var self_entity := {
		"id": gid,
		"kind": "player",
		"name": name,
		"x": float(start_profile.x),
		"y": float(start_profile.y),
		"z": float(start_profile.z),
		"appearance": {"style": style, "equip": equip.duplicate(true)},
	}
	return {
		"ok": true,
		"data": {
			"zoneId": str(REGION_TO_ZONE[region_id]),
			"regionId": region_id,
			"self": self_info,
			"entities": [self_entity],
		},
	}
