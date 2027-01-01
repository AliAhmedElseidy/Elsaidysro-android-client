extends Node
## Read-only virtual filesystem for verified OpenSRO SROPACK2 containers.

const PACK_DIR := "user://opensro/packs/"
const MANIFEST := "res://opensro_asset_manifest.json"
var _files: Dictionary = {}
var _textures: Dictionary = {}
var _mounted := false

func is_mounted() -> bool:
	return _mounted

func manifest() -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	return v if v is Dictionary else {}

func mount(packs: Array, loose: Array = []) -> bool:
	_files.clear()
	_textures.clear()
	_mounted = false
	for entry: Dictionary in packs:
		var path := PACK_DIR + str(entry.get("file", ""))
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null or f.get_length() != int(entry.get("size", -1)):
			return false
		var magic := f.get_buffer(8).get_string_from_ascii()
		var length := f.get_32()
		if magic != "SROPACK2" or length < 2 or length > 32 * 1024 * 1024:
			return false
		var parsed: Variant = JSON.parse_string(f.get_buffer(length).get_string_from_utf8())
		if not parsed is Dictionary or parsed.get("version") != 2:
			return false
		var base := 12 + length
		for row: Dictionary in parsed.get("files", []):
			var key := str(row.get("path", ""))
			var stored: Dictionary = row.get("stored", {})
			var count := int(stored.get("length", row.get("length", 0)))
			var offset := int(row.get("offset", -1))
			if not key.begins_with("/assets/") or key.contains("..") or offset < 0 or count < 0 or base + offset + count > f.get_length():
				return false
			if _files.has(key):
				return false
			_files[key] = {"pack":path, "offset":base + offset, "count":count,
				"length":int(row.get("length", 0)), "encoding":str(stored.get("encoding", ""))}
		f.close()
	for entry: Dictionary in loose:
		var key := "/" + str(entry.file)
		var path := "user://opensro/loose/" + str(entry.file)
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null or f.get_length() != int(entry.size): return false
		f.close()
		if _files.has(key): return false
		_files[key] = {"pack":path,"offset":0,"count":int(entry.size),"length":int(entry.size),"encoding":""}
	_mounted = not _files.is_empty()
	return _mounted

func _key(path: String) -> String:
	if _files.has(path): return path
	if _files.has(path + ".gz"): return path + ".gz"
	if path.ends_with(".tex") and _files.has(path.trim_suffix(".tex") + ".texture"):
		return path.trim_suffix(".tex") + ".texture"
	return path

func exists(path: String) -> bool:
	return _files.has(_key(path))

func read_bytes(path: String) -> PackedByteArray:
	var key := _key(path)
	if not _files.has(key): return PackedByteArray()
	var row: Dictionary = _files[key]
	var f := FileAccess.open(str(row.pack), FileAccess.READ)
	if f == null: return PackedByteArray()
	f.seek(int(row.offset))
	var data := f.get_buffer(int(row.count))
	f.close()
	if row.encoding == "gzip":
		data = data.decompress(int(row.length), FileAccess.COMPRESSION_GZIP)
	elif not str(row.encoding).is_empty():
		return PackedByteArray()
	return data if data.size() == int(row.length) else PackedByteArray()

func read_json(path: String) -> Variant:
	var data := read_bytes(path)
	if data.size() >= 2 and data[0] == 0x1f and data[1] == 0x8b:
		data = data.decompress_dynamic(128 * 1024 * 1024, FileAccess.COMPRESSION_GZIP)
	return JSON.parse_string(data.get_string_from_utf8()) if not data.is_empty() else null

func decode_texture(data: PackedByteArray) -> Image:
	if data.size() < 20 or data.slice(0, 4).get_string_from_ascii() != "NTX1":
		return null
	var w := data.decode_u32(4)
	var h := data.decode_u32(8)
	if w < 1 or h < 1 or w > 8192 or h > 8192: return null
	var code := data.slice(12, 16).get_string_from_ascii()
	var fmt := -1
	match code:
		"DXT1": fmt = Image.FORMAT_DXT1
		"DXT3": fmt = Image.FORMAT_DXT3
		"DXT5": fmt = Image.FORMAT_DXT5
	if data.decode_u32(12) == 21:
		if data.size() < 20 + w * h * 4: return null
		var pixels := data.slice(20, 20 + w*h*4)
		for i in range(0, pixels.size(), 4):
			var b := pixels[i]
			pixels[i] = pixels[i+2]
			pixels[i+2] = b
		return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, pixels)
	if fmt < 0: return null
	var block := 8 if fmt == Image.FORMAT_DXT1 else 16
	var n := maxi(1, ceili(w / 4.0)) * maxi(1, ceili(h / 4.0)) * block
	if data.size() < 20 + n: return null
	var image := Image.create_from_data(w, h, false, fmt, data.slice(20, 20+n))
	if image == null or image.decompress() != OK: return null
	return image

func texture(path: String) -> Texture2D:
	if _textures.has(path): return _textures[path]
	var data := read_bytes(path)
	var image := decode_texture(data)
	if image == null:
		image = Image.new()
		if image.load_png_from_buffer(data) != OK: return null
	var tex := ImageTexture.create_from_image(image)
	if _textures.size() >= 128: _textures.clear()
	_textures[path] = tex
	return tex

func _model_failed(path: String, stage: String, error: int = OK) -> Node:
	if OS.is_debug_build():
		push_warning("OpenSRO model stage=%s error=%d path=%s" % [stage, error, path])
	return null

func model(path: String) -> Node:
	var raw := read_bytes(path)
	if raw.size() < 28 or raw.slice(0,4).get_string_from_ascii() != "glTF":
		return _model_failed(path, "GLB lookup or header")
	# OpenSRO GLBs can embed NTX textures. Convert those to PNG for GLTFDocument.
	var json_len := raw.decode_u32(12)
	if json_len < 2 or 20 + json_len + 8 > raw.size():
		return _model_failed(path, "JSON length")
	var doc: Variant = JSON.parse_string(raw.slice(20,20+json_len).get_string_from_utf8())
	if not doc is Dictionary: return _model_failed(path, "JSON parse")
	var bin_start := 20 + json_len
	var bin_len := raw.decode_u32(bin_start)
	if bin_start + 8 + bin_len > raw.size(): return _model_failed(path, "BIN length")
	var bin := raw.slice(bin_start+8, bin_start+8+bin_len)
	for image: Dictionary in doc.get("images", []):
		if image.get("mimeType") != "application/x-sro-texture": continue
		var view: Dictionary = doc["bufferViews"][int(image["bufferView"])]
		var off := int(view.get("byteOffset",0))
		var decoded := decode_texture(bin.slice(off,off+int(view["byteLength"])))
		if decoded == null: continue
		var png := decoded.save_png_to_buffer()
		while bin.size() % 4: bin.append(0)
		view["byteOffset"] = bin.size()
		view["byteLength"] = png.size()
		bin.append_array(png)
		image["mimeType"] = "image/png"
	doc["buffers"][0]["byteLength"] = bin.size()
	var js := JSON.stringify(doc).to_utf8_buffer()
	while js.size() % 4: js.append(32)
	while bin.size() % 4: bin.append(0)
	var glb := PackedByteArray()
	glb.resize(20)
	glb[0] = 0x67; glb[1] = 0x6c; glb[2] = 0x54; glb[3] = 0x46
	glb.encode_u32(4,2); glb.encode_u32(8,28+js.size()+bin.size())
	glb.encode_u32(12,js.size())
	glb[16] = 0x4a; glb[17] = 0x53; glb[18] = 0x4f; glb[19] = 0x4e
	glb.append_array(js)
	var chunk := PackedByteArray()
	chunk.resize(8); chunk.encode_u32(0,bin.size())
	chunk[4] = 0x42; chunk[5] = 0x49; chunk[6] = 0x4e
	glb.append_array(chunk); glb.append_array(bin)
	var state := GLTFState.new()
	var reader := GLTFDocument.new()
	var err := reader.append_from_buffer(glb, "", state)
	if err != OK: return _model_failed(path, "GLTF append", err)
	var scene := reader.generate_scene(state)
	if scene == null: return _model_failed(path, "GLTF scene")
	return scene

func audio(path: String) -> AudioStream:
	var bytes := read_bytes(path)
	if bytes.is_empty(): return null
	if path.to_lower().ends_with(".wav"):
		return AudioStreamWAV.load_from_buffer(bytes)
	if path.to_lower().ends_with(".ogg"):
		return AudioStreamOggVorbis.load_from_buffer(bytes)
	return null
