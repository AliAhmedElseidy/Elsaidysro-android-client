extends SceneTree

## Headless unit tests for OpenSROCodec (v1.150 transport + movement),
## level-90 cap clamping, and OpenSRORedactor.

var failures: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)


func _init() -> void:
	# 1. Envelope frame roundtrip
	var payload := PackedByteArray([1, 2, 3, 4])
	var frame := OpenSROCodec.encode_frame(0x0006, payload)
	var dec := OpenSROCodec.decode_frame(frame)
	_assert(dec["ok"] == true and dec["opcode"] == 0x0006 and dec["payload"] == payload, "decode_frame roundtrip")
	_assert(OpenSROCodec.decode_frame(PackedByteArray([0x01]))["ok"] == false, "decode_frame rejects <2 bytes")

	# 2. OpHello / OpWelcome
	var hello := OpenSROCodec.encode_hello("adm_tok_test")
	_assert(hello.decode_u16(0) == OpenSROConstants.OP_HELLO and hello.decode_u8(2) == 2 and hello.decode_u16(4) == 12, "OP_HELLO layout")
	var wp := PackedByteArray(); wp.resize(27); wp.encode_u8(0, 2); wp.encode_u8(1, 0); wp.encode_u64(2, 0x0102030405060708); wp.encode_u8(10, 16)
	var w := OpenSROCodec.decode_welcome(wp)
	_assert(w["ok"] == true and w["session_id_hex"] == "0102030405060708", "OP_WELCOME decode")

	# 3. OpEnterWorld / OpEnterWorldResult
	var ew := OpenSROCodec.encode_enter_world("global-official", "HeroOne", "ew_secret_tok")
	_assert(ew.decode_u16(0) == OpenSROConstants.OP_ENTER_WORLD and ew.decode_u16(2) == 15, "OP_ENTER_WORLD layout")
	var blob := "{\"levelCap\":90,\"localPlayerEntry\":{\"id\":42,\"startProfile\":{\"regionId\":25000,\"x\":960,\"y\":0,\"z\":960,\"angle\":0}}}".to_utf8_buffer()
	var ewrp := PackedByteArray(); ewrp.resize(9 + blob.size()); ewrp.encode_u8(0, 1); ewrp.encode_u32(1, 0); ewrp.encode_u32(5, blob.size())
	for i in blob.size(): ewrp[9 + i] = blob[i]
	var ewr := OpenSROCodec.decode_enter_world_result(ewrp)
	_assert(ewr["ok"] == true and ewr["entered"] == true, "OP_ENTER_WORLD_RESULT ok")
	var dto := OpenSROCodec.parse_enter_world_blob(ewr["blob"])
	_assert(int(dto.get("levelCap", 0)) == 90 and int(dto["localPlayerEntry"]["id"]) == 42, "EnterWorld blob parsed")

	# 4. Movement 0x7738 angular body + 0x0009 wrapper
	var dir_body := OpenSROCodec.encode_move_direction_body(16384)
	_assert(dir_body.size() == 4 and dir_body[0] == 0 and dir_body[1] == 1 and dir_body.decode_u16(2) == 16384, "0x7738 angular 4-byte body")
	var pm := OpenSROCodec.encode_predicted_move(7, dir_body)
	_assert(pm.decode_u16(0) == OpenSROConstants.OP_PREDICTED_MOVE and pm.decode_u8(2) == 1 and pm.decode_u32(3) == 7 and pm.size() == 11, "OP_PREDICTED_MOVE (0x0009) wrapper")

	# 5. Movement 0x7738 destination body (9 bytes)
	var dest_body := OpenSROCodec.encode_move_destination_body(0x61A8, 960.0, -12.0, 1024.0)
	_assert(dest_body.size() == 9 and dest_body[0] == 1 and dest_body.decode_u16(1) == 0x61A8 and dest_body.decode_s16(3) == 960 and dest_body.decode_s16(5) == -12 and dest_body.decode_s16(7) == 1024, "0x7738 destination 9-byte body")

	# 6. OP_PREDICTED_MOVE_RESULT (0x000A) JSON decode
	var rjson := "{\"v\":1,\"id\":7,\"gid\":42,\"accepted\":true,\"serverTimeMs\":123456,\"world\":{\"spawn\":{\"regionId\":25000,\"x\":970,\"y\":0,\"z\":960,\"angle\":0}}}".to_utf8_buffer()
	var receipt := OpenSROCodec.decode_predicted_move_result(rjson)
	_assert(receipt["ok"] == true and receipt["accepted"] == true and receipt["id"] == 7 and receipt["gid"] == 42, "OP_PREDICTED_MOVE_RESULT decode")

	# 7. Native 0xB738 destination movement decode (unsourced)
	var mv_b := PackedByteArray(); mv_b.resize(14)
	mv_b.encode_u32(0, 42); mv_b.encode_u8(4, 1); mv_b.encode_u16(5, 0x61A8)
	mv_b.encode_s16(7, 500); mv_b.encode_s16(9, 10); mv_b.encode_s16(11, 600); mv_b.encode_u8(13, 0)
	var mv := OpenSROCodec.decode_native_movement(mv_b)
	_assert(mv["ok"] == true and mv["gid"] == 42 and mv["kind"] == "destination" and mv["to"]["x"] == 500.0, "0xB738 destination decode")

	# 8. Heading math + sector helpers
	var hw := OpenSROCodec.heading_word_from_xz(1.0, 0.0)
	_assert(hw == 0, "heading east == 0")
	_assert(OpenSROConstants.sector_x(0x61A8) == 168 and OpenSROConstants.sector_y(0x61A8) == 97, "region 0x61A8 -> (168,97)")
	_assert(OpenSROConstants.build_ws_url("https://sro.elsaidy.org", "/shards/global-official") == "wss://sro.elsaidy.org/shards/global-official/transport/ws", "build_ws_url exact")

	# 9. Strict level-90 cap enforcement
	_assert(OpenSROConstants.MAX_LEVEL == 90, "MAX_LEVEL == 90")
	_assert(OpenSROConstants.clamp_level(110) == 90 and OpenSROConstants.clamp_level(120) == 90 and OpenSROConstants.clamp_level(1) == 1, "clamp_level enforces 1..90")

	# 10. Redactor scrubs tokens & passwords
	OpenSRORedactor.register_secret("SuperSecretPass123")
	var scrubbed := OpenSRORedactor.redact("Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.abcdef {\"sessionToken\":\"tok_xyz_999\"} pw=SuperSecretPass123")
	_assert(not scrubbed.contains("SuperSecretPass123") and not scrubbed.contains("eyJhbGciOiJIUzI1NiJ9") and not scrubbed.contains("tok_xyz_999"), "Redactor scrubs secrets")
	OpenSRORedactor.clear_secrets()

	if failures == 0:
		print("=== ALL %s TESTS PASSED ===" % "17 GROUPS")
		quit(0)
	else:
		printerr("=== %d TEST(S) FAILED ===" % failures)
		quit(1)
