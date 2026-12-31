extends Control
## OpenSRO first-run installer. Reuses the v13 content downloader's ranged
## transfer and SHA-256 verification for OpenSRO SROPACK2 containers.

const Paths := preload("res://scripts/opensro/assets/asset_paths.gd")
const Downloader := preload("res://scripts/boot/content6.gd")
const LOBBY := "res://scripts/opensro/ui/main.tscn"
var _worker: Node
var _thread := Thread.new()
var _manifest: Dictionary
var _current := -1
var _completed := 0
var _status := "Preparing OpenSRO assets"
var _label: Label
var _bar: ProgressBar
var _retry: Button
var _running := false
var _cancel := false
var _mutex := Mutex.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#17120c")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 220)
	center.add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#21180e")
	style.border_color = Color("#c59a46")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 24; style.content_margin_right = 24
	style.content_margin_top = 20; style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := Label.new()
	title.text = "OpenSRO · Client resources"
	title.add_theme_font_size_override("font_size", 26)
	title.modulate = Color("#f0cb69")
	box.add_child(title)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_label)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size.y = 28
	box.add_child(_bar)
	_retry = Button.new()
	_retry.text = "Retry download"
	_retry.visible = false
	_retry.pressed.connect(_start)
	box.add_child(_retry)
	_worker = Downloader.new()
	_manifest = OpenSROAssets.manifest()
	_start.call_deferred()

func _start() -> void:
	if _running: return
	_retry.hide()
	if _manifest.get("format") != "opensro-android-assets" or int(_manifest.get("protocol",0)) != 35:
		_label.text = "Invalid OpenSRO asset manifest."
		return
	DirAccess.make_dir_recursive_absolute(OpenSROAssets.PACK_DIR)
	var dir := DirAccess.open(OpenSROAssets.PACK_DIR)
	if dir == null:
		_label.text = "Cannot open Android storage."
		_retry.show()
		return
	var needed := 64 * 1024 * 1024
	for p: Dictionary in _manifest.packs + _manifest.get("loose", []):
		var path := Paths.destination(p)
		if not Paths.ready(p):
			needed += maxi(0, int(p.size) - Downloader._fsize(path + ".part"))
	if dir.get_space_left() >= 0 and dir.get_space_left() < needed:
		_label.text = "Insufficient storage. Free %.2f GiB and retry." % (needed / 1073741824.0)
		_retry.show()
		return
	_cancel = false
	_worker._w_cancel = false
	_current = -1
	_completed = 0
	_status = "Downloading OpenSRO resources"
	_running = true
	var err := _thread.start(_download)
	if err != OK:
		_running = false
		_label.text = "Cannot start download worker."
		_retry.show()

func _download() -> String:
	var total := 0
	var packs: Array = _manifest.packs + _manifest.get("loose", [])
	for i in packs.size():
		var p: Dictionary = packs[i]
		_mutex.lock()
		_current = i
		_completed = total
		_mutex.unlock()
		if not Paths.ready(p):
			var result := ""
			for attempt in 4:
				if _cancel: return "Download cancelled"
				var dest := Paths.destination(p)
				DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
				result = _worker._get_to(Paths.url(p, _manifest), dest + ".part",
					int(p.size), str(p.sha256), TLSOptions.client())
				if result.is_empty():
					if FileAccess.file_exists(dest): DirAccess.remove_absolute(dest)
					if DirAccess.rename_absolute(dest + ".part", dest) != OK:
						return "Cannot finalize downloaded resource"
					var marker := FileAccess.open(dest + ".ok", FileAccess.WRITE)
					if marker == null: return "Cannot save resource verification marker"
					marker.store_string(str(p.sha256))
					marker.close()
					break
				if attempt < 3:
					OS.delay_msec(500 * (1 << attempt))
			if not result.is_empty(): return "%s: %s" % [p.file, result]
		total += int(p.size)
	_mutex.lock()
	_completed = total
	_current = -1
	_mutex.unlock()
	return ""

func _process(_delta: float) -> void:
	if not _running: return
	_mutex.lock()
	var index := _current
	var done := _completed
	_mutex.unlock()
	var packs: Array = _manifest.packs + _manifest.get("loose", [])
	var total := maxi(1, int(_manifest.total_bytes))
	if index >= 0 and index < packs.size():
		var p: Dictionary = packs[index]
		var path := Paths.destination(p)
		var partial := int(p.size) if Paths.ready(p) else Downloader._fsize(path + ".part")
		done += mini(partial, int(p.size))
		_label.text = "Resource %d / %d · %.1f / %.1f MiB" % [
			index + 1, packs.size(), done / 1048576.0, total / 1048576.0]
	_bar.value = 100.0 * done / total
	if not _thread.is_alive():
		var result: String = _thread.wait_to_finish()
		_running = false
		if not result.is_empty():
			_label.text = "Download failed. %s" % result
			_retry.show()
			return
		_label.text = "Mounting verified OpenSRO resources…"
		if not OpenSROAssets.mount(_manifest.packs, _manifest.get("loose", [])):
			_label.text = "Resource mount failed. Retry the download."
			_retry.show()
			return
		_bar.value = 100
		get_tree().change_scene_to_file(LOBBY)

func _exit_tree() -> void:
	if _running:
		_cancel = true
		_worker._w_cancel = true
		if _thread.is_started(): _thread.wait_to_finish()
	if _worker != null: _worker.free()
