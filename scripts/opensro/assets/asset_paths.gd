extends RefCounted
const ROOT := "user://opensro/"

static func destination(entry: Dictionary) -> String:
	var file := str(entry.get("file",""))
	return ROOT + "loose/" + file if file.begins_with("assets/") else ROOT + "packs/" + file

static func ready(entry: Dictionary) -> bool:
	var path := destination(entry)
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() != int(entry.get("size",-1)): return false
	f.close()
	return FileAccess.file_exists(path + ".ok") and FileAccess.get_file_as_string(path + ".ok").strip_edges() == str(entry.get("sha256",""))

static func url(entry: Dictionary, manifest: Dictionary) -> String:
	var file := str(entry.get("file",""))
	if file.begins_with("assets/"):
		var parts := file.split("/")
		for i in parts.size(): parts[i] = parts[i].uri_encode()
		return str(manifest.origin) + "/".join(parts)
	return str(manifest.base) + file
