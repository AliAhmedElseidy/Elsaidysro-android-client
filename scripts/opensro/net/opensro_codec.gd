class_name OpenSROCodec
extends RefCounted

## Binary envelope codec matching:
##   - apps/server/internal/transport/envelope.go
##   - apps/server/internal/game/world/simulation/moverequest.go
##   - apps/client-next/src/engine/foundation/gameplay/native-movement.ts
##   - apps/client-next/src/engine/foundation/gameplay/direction-movement.ts
## Frame format: [u16 LE opcode][payload bytes]

static func encode_frame(opcode: int, payload: PackedByteArray = PackedByteArray()) -> PackedByteArray:
	var frame := PackedByteArray()
	frame.resize(2 + payload.size())
	frame.encode_u16(0, opcode & 0xFFFF)
	for i in payload.size():
		frame[2 + i] = payload[i]
	return frame


static func decode_frame(raw: PackedByteArray) -> Dictionary:
	if raw.size() < 2:
		return {"ok": false, "error": "Frame shorter than 2-byte opcode (%d bytes)" % raw.size()}
	if raw.size() > OpenSROConstants.MAX_SERVER_FRAME_BYTES:
		return {"ok": false, "error": "Frame exceeds MaxFrameBytes (%d bytes)" % raw.size()}
	var opcode := raw.decode_u16(0)
	var payload := raw.slice(2) if raw.size() > 2 else PackedByteArray()
	return {"ok": true, "opcode": opcode, "payload": payload}


## OpHello (0x0001): [ver u8][resumeLen u8][resume bytes][admissionLen u16 LE][admission bytes][optional u32 LE lastApplied]
static func encode_hello(
	admission_token: String,
	resume_token: PackedByteArray = PackedByteArray(),
	has_position: bool = false,
	last_applied: int = 0
) -> PackedByteArray:
	var adm_bytes := admission_token.to_utf8_buffer()
	var size := 2 + resume_token.size() + 2 + adm_bytes.size()
	if has_position:
		size += 4
	var buf := PackedByteArray()
	buf.resize(size)
	buf.encode_u8(0, OpenSROConstants.TRANSPORT_PROTOCOL_VERSION)
	buf.encode_u8(1, resume_token.size())
	var off := 2
	for i in resume_token.size():
		buf[off + i] = resume_token[i]
	off += resume_token.size()
	buf.encode_u16(off, adm_bytes.size())
	off += 2
	for i in adm_bytes.size():
		buf[off + i] = adm_bytes[i]
	off += adm_bytes.size()
	if has_position:
		buf.encode_u32(off, last_applied)
	return encode_frame(OpenSROConstants.OP_HELLO, buf)


## OpWelcome (0x0002): [ver u8][resumed u8][sessionID u64 LE][tokenLen u8][token bytes]
static func decode_welcome(payload: PackedByteArray) -> Dictionary:
	if payload.size() < 11:
		return {"ok": false, "error": "WELCOME payload too short (%d bytes)" % payload.size()}
	var token_len := payload.decode_u8(10)
	if payload.size() != 11 + token_len:
		return {"ok": false, "error": "WELCOME length mismatch (%d != %d)" % [payload.size(), 11 + token_len]}
	var resume_token := payload.slice(11, 11 + token_len) if token_len > 0 else PackedByteArray()
	var session_id_hex := ""
	for i in range(9, 1, -1):
		session_id_hex += "%02x" % payload[i]
	return {
		"ok": true,
		"version": payload.decode_u8(0),
		"resumed": payload.decode_u8(1) == 1,
		"session_id": payload.decode_u64(2),
		"session_id_hex": session_id_hex,
		"resume_token_len": token_len,
		"resume_token": resume_token,
	}


## OpTransportReport (0x000C): [version=1 u8][reason u8]
static func encode_transport_report(reason: int = OpenSROConstants.FALLBACK_NONE) -> PackedByteArray:
	var buf := PackedByteArray()
	buf.resize(2)
	buf.encode_u8(0, OpenSROConstants.TRANSPORT_REPORT_VERSION)
	buf.encode_u8(1, reason & 0xFF)
	return encode_frame(OpenSROConstants.OP_TRANSPORT_REPORT, buf)


## OpPong (0x0004): echoes OpPing payload (capped at 64 bytes)
static func encode_pong(ping_payload: PackedByteArray) -> PackedByteArray:
	var capped := ping_payload
	if capped.size() > OpenSROConstants.MAX_PING_PAYLOAD_BYTES:
		capped = ping_payload.slice(0, OpenSROConstants.MAX_PING_PAYLOAD_BYTES)
	return encode_frame(OpenSROConstants.OP_PONG, capped)


## OpBye (0x0005): [reason u8]
static func encode_bye(reason: int = OpenSROConstants.BYE_REASON_NORMAL) -> PackedByteArray:
	var buf := PackedByteArray()
	buf.resize(1)
	buf.encode_u8(0, reason & 0xFF)
	return encode_frame(OpenSROConstants.OP_BYE, buf)


## OpEnterWorld (0x0006):
## [u16 LE divLen][division utf8][u16 LE nameLen][charName utf8][u16 LE tokenLen][token utf8]
static func encode_enter_world(
	division: String,
	char_name: String,
	auth_token: String,
	session_constants_digest: String = ""
) -> PackedByteArray:
	var div_b := division.to_utf8_buffer()
	var name_b := char_name.to_utf8_buffer()
	var tok_b := auth_token.to_utf8_buffer()
	var dig_b := session_constants_digest.to_utf8_buffer()
	var size := 2 + div_b.size() + 2 + name_b.size() + 2 + tok_b.size()
	if dig_b.size() > 0:
		size += 2 + dig_b.size()
	var buf := PackedByteArray()
	buf.resize(size)
	var off := 0
	buf.encode_u16(off, div_b.size())
	off += 2
	for i in div_b.size():
		buf[off + i] = div_b[i]
	off += div_b.size()
	buf.encode_u16(off, name_b.size())
	off += 2
	for i in name_b.size():
		buf[off + i] = name_b[i]
	off += name_b.size()
	buf.encode_u16(off, tok_b.size())
	off += 2
	for i in tok_b.size():
		buf[off + i] = tok_b[i]
	off += tok_b.size()
	if dig_b.size() > 0:
		buf.encode_u16(off, dig_b.size())
		off += 2
		for i in dig_b.size():
			buf[off + i] = dig_b[i]
	return encode_frame(OpenSROConstants.OP_ENTER_WORLD, buf)


## OpEnterWorldResult (0x0007):
## [u8 ok][u32 LE nativeErrorCode][u32 LE blobLen][blob]
static func decode_enter_world_result(payload: PackedByteArray) -> Dictionary:
	if payload.size() < 9:
		return {"ok": false, "parse_error": "ENTERWORLDRESULT payload too short (%d bytes)" % payload.size()}
	var ok_flag := payload.decode_u8(0) == 1
	var err_code := payload.decode_u32(1)
	var blob_len := payload.decode_u32(5)
	if blob_len != payload.size() - 9:
		return {
			"ok": false,
			"parse_error": "ENTERWORLDRESULT blob length mismatch (header=%d actual=%d)" % [blob_len, payload.size() - 9]
		}
	var blob := payload.slice(9, 9 + blob_len) if blob_len > 0 else PackedByteArray()
	return {
		"ok": true,
		"entered": ok_flag,
		"native_error_code": err_code,
		"blob_len": blob_len,
		"blob": blob,
	}


## Extracts structured player state from OpEnterWorldResult JSON blob.
static func parse_enter_world_blob(blob: PackedByteArray) -> Dictionary:
	if blob.is_empty():
		return {}
	var text := blob.get_string_from_utf8()
	var j := JSON.new()
	if j.parse(text) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return {}
	return j.data


## OpStructuredSidecar (0x0008):
## [u16 LE kind][u32 LE blobLen][blob]
static func decode_sidecar(payload: PackedByteArray) -> Dictionary:
	if payload.size() < 6:
		return {"ok": false, "error": "SIDECAR payload too short (%d bytes)" % payload.size()}
	var kind := payload.decode_u16(0)
	var blob_len := payload.decode_u32(2)
	if blob_len != payload.size() - 6:
		return {"ok": false, "error": "SIDECAR blob length mismatch"}
	var blob := payload.slice(6, 6 + blob_len) if blob_len > 0 else PackedByteArray()
	return {"ok": true, "kind": kind, "blob_len": blob_len, "blob": blob}


## Native heading word: 1/65535 of a full 2*PI circle from (dx, dz).
static func heading_word_from_xz(dx: float, dz: float) -> int:
	var angle := atan2(dz, dx)
	if angle < 0.0:
		angle += TAU
	var w := int(floor(angle / TAU * OpenSROConstants.HEADING_SCALE))
	return clampi(w, 0, int(OpenSROConstants.HEADING_SCALE))


static func heading_word_to_radians(word: int) -> float:
	return float(word & 0xFFFF) / OpenSROConstants.HEADING_SCALE * TAU


## Native 0x7738 angular body (4 bytes): [u8 mode=0][u8 flag=1 (GO)][u16 LE heading]
static func encode_move_direction_body(heading_word: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(4)
	b.encode_u8(0, OpenSROConstants.MOVE_MODE_ANGULAR)
	b.encode_u8(1, OpenSROConstants.MOVE_ANGULAR_GO)
	b.encode_u16(2, clampi(heading_word, 0, 65535))
	return b


## Native 0x7738 destination body (9 bytes): [u8 mode=1][u16 LE regionId][i16 LE x][i16 LE y][i16 LE z]
static func encode_move_destination_body(region_id: int, x: float, y: float, z: float) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(9)
	b.encode_u8(0, OpenSROConstants.MOVE_MODE_DESTINATION)
	b.encode_u16(1, region_id & 0xFFFF)
	b.encode_s16(3, clampi(int(round(x)), -32768, 32767))
	b.encode_s16(5, clampi(int(round(y)), -32768, 32767))
	b.encode_s16(7, clampi(int(round(z)), -32768, 32767))
	return b


## OpPredictedMove (0x0009): [u8 envelope=1][u32 LE requestId][native 0x7738 body]
static func encode_predicted_move(request_id: int, move_body_7738: PackedByteArray) -> PackedByteArray:
	var payload := PackedByteArray()
	payload.resize(5 + move_body_7738.size())
	payload.encode_u8(0, OpenSROConstants.PREDICTED_ENVELOPE_PLAYER)
	payload.encode_u32(1, maxi(1, request_id))
	for i in move_body_7738.size():
		payload[5 + i] = move_body_7738[i]
	return encode_frame(OpenSROConstants.OP_PREDICTED_MOVE, payload)


## OpPredictedMoveResult (0x000A): UTF-8 JSON {v:1, id, gid, accepted, serverTimeMs, error?, world}
static func decode_predicted_move_result(payload: PackedByteArray) -> Dictionary:
	var text := payload.get_string_from_utf8()
	var j := JSON.new()
	if j.parse(text) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return {"ok": false, "error": "Invalid movement receipt JSON"}
	var d: Dictionary = j.data
	if int(d.get("v", 0)) != 1:
		return {"ok": false, "error": "Unsupported movement receipt version"}
	return {
		"ok": true,
		"id": int(d.get("id", 0)),
		"gid": int(d.get("gid", 0)),
		"accepted": bool(d.get("accepted", false)),
		"server_time_ms": float(d.get("serverTimeMs", 0.0)),
		"error": str(d.get("error", "")),
		"world": d.get("world", {}),
	}


## Native 0xB738 movement broadcast/ack decoder (mirrors native-movement.ts decodeNativeMovement)
static func decode_native_movement(payload: PackedByteArray) -> Dictionary:
	if payload.size() < 9:
		return {"ok": false, "error": "0xB738 too short (%d)" % payload.size()}
	var mode := payload.decode_u8(4)
	if mode > OpenSROConstants.MOVE_MODE_DESTINATION:
		return {"ok": false, "error": "Invalid movement mode %d" % mode}
	var angular := mode == OpenSROConstants.MOVE_MODE_ANGULAR
	var offset := 8 if angular else 13
	if payload.size() <= offset:
		return {"ok": false, "error": "Truncated source flag"}
	var sourced := payload.decode_u8(offset) == 1
	var expected := offset + 1 + (14 if sourced else 0)
	if payload.size() != expected:
		return {"ok": false, "error": "0xB738 length mismatch (%d != %d)" % [payload.size(), expected]}
	var out := {
		"ok": true,
		"gid": payload.decode_u32(0),
		"kind": "direction" if (angular and sourced) else ("keep" if angular else "destination"),
		"sourced": sourced,
	}
	if sourced:
		out["from"] = {
			"regionId": payload.decode_u16(offset + 1),
			"x": payload.decode_float(offset + 3),
			"y": payload.decode_float(offset + 7),
			"z": payload.decode_float(offset + 11),
		}
	if angular:
		out["heading"] = payload.decode_u16(6)
	else:
		out["to"] = {
			"regionId": payload.decode_u16(5),
			"x": float(payload.decode_s16(7)),
			"y": float(payload.decode_s16(9)),
			"z": float(payload.decode_s16(11)),
		}
	return out


## Native 0x33A6: object ID, flags, update mask, then the selected u32 values.
static func decode_vitals(payload: PackedByteArray) -> Dictionary:
	if payload.size() < 7: return {"ok":false}
	var mask := payload.decode_u8(6)
	if mask == 0 or (mask & ~3) != 0: return {"ok":false}
	var expected := 7 + (4 if mask & 1 else 0) + (4 if mask & 2 else 0)
	if payload.size() != expected: return {"ok":false}
	var result := {"ok":true, "gid":payload.decode_u32(0)}
	var offset := 7
	if mask & 1:
		result["hp"] = payload.decode_u32(offset)
		offset += 4
	if mask & 2: result["mp"] = payload.decode_u32(offset)
	return result


## Plain All chat, v1.150 0x7367. Text is counted in UTF-16 code units.
static func encode_all_chat(text: String) -> PackedByteArray:
	var bytes := text.to_utf16_buffer()
	if bytes.is_empty() or bytes.size() > 200:
		return PackedByteArray()
	var payload := PackedByteArray()
	payload.resize(4)
	payload.encode_u8(0, 1)
	payload.encode_u8(1, 255)
	payload.encode_u16(2, bytes.size() / 2)
	payload.append_array(bytes)
	return encode_frame(0x7367, payload)

## Named broadcasts (whisper, party, guild, global, union) and GID broadcasts.
static func decode_chat_line(payload: PackedByteArray) -> Dictionary:
	if payload.size() < 7: return {}
	var kind := payload.decode_u8(0)
	var offset := 1
	var sender := ""
	if kind in [1, 3]:
		sender = "#%d" % payload.decode_u32(offset)
		offset += 4
	elif kind in [2, 4, 5, 6, 11, 16]:
		var n := payload.decode_u16(offset)
		offset += 2
		if n > 127 or offset + n + 2 > payload.size(): return {}
		sender = payload.slice(offset, offset + n).get_string_from_utf8()
		offset += n
	else: return {}
	if offset + 2 > payload.size(): return {}
	var units := payload.decode_u16(offset)
	offset += 2
	if units > 100 or offset + units * 2 > payload.size(): return {}
	return {"kind":kind,"sender":sender,
		"text":payload.slice(offset, offset + units * 2).get_string_from_utf16()}

## Prefixes of the native single-spawn and remote movement records.
## The caller admits only references present in its local model catalog.
static func decode_entity_position(p: PackedByteArray, layout: String) -> Dictionary:
	var ref := 0
	var gid := 0
	var offset := 0
	if layout == "spawn":
		if p.size() < 24: return {}
		ref = p.decode_u32(0)
		gid = p.decode_u32(4)
		offset = 8
	elif layout == "move":
		if p.size() != 20: return {}
		gid = p.decode_u32(16)
	elif layout == "correction":
		if p.size() != 20: return {}
		gid = p.decode_u32(0)
		offset = 4
	else: return {}
	var x := p.decode_float(offset + 2)
	var y := p.decode_float(offset + 6)
	var z := p.decode_float(offset + 10)
	if gid == 0 or not is_finite(x) or not is_finite(y) or not is_finite(z): return {}
	var row := {"gid":gid,"ref":ref,"regionId":p.decode_u16(offset),
		"x":x,"y":y,"z":z,"heading":p.decode_u16(offset + 14)}
	# NPC create rows from the server have a sized UTF-8 name after the shared block.
	if layout == "spawn" and p.size() >= 48:
		var n := p.decode_u16(46)
		if n <= 127 and 48 + n == p.size():
			row["name"] = p.slice(48, 48 + n).get_string_from_utf8()
	return row
