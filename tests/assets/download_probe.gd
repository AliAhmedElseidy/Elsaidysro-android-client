extends Node
const Downloader := preload("res://scripts/boot/content6.gd")
func _ready() -> void:
	var manifest := OpenSROAssets.manifest()
	var entry: Dictionary = manifest.packs[0]
	var dir := "user://asset-test/"
	DirAccess.make_dir_recursive_absolute(dir)
	var worker := Downloader.new()
	var path := dir + "probe.part"
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	var url := str(manifest.base) + str(entry.file)
	var result: String = worker._get_to(url, path, int(entry.size), str(entry.sha256), TLSOptions.client())
	if not result.is_empty(): print("FAIL initial ", result); worker.free(); get_tree().quit(1); return
	var data := FileAccess.get_file_as_bytes(path)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(data.slice(0, int(data.size()/2)))
	f.close()
	result = worker._get_to(url, path, int(entry.size), str(entry.sha256), TLSOptions.client())
	var resumed := result.is_empty() and FileAccess.get_sha256(path) == str(entry.sha256)
	print("Resume verified=", resumed)
	result = worker._get_to(url, path, int(entry.size), "0".repeat(64), TLSOptions.client())
	var rejected := result.begins_with("sha:") and not FileAccess.file_exists(path)
	print("Checksum mismatch rejected=", rejected)
	worker.free()
	get_tree().quit(0 if resumed and rejected else 1)
