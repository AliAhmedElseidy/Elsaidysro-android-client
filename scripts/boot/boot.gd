extends Control

## OpenSRO v1.150 Boot Screen (v13 Silkroad visual foundation preserved).
## Never contacts hag.elsaidy.org or downloads legacy JOBSRO PCKs.
## Probes https://sro.elsaidy.org (X-OpenSRO-Protocol: 35) and opens client.

const BASE: = "https://sro.elsaidy.org"
const MAIN_SCENE: = "res://scenes/main.tscn"
const OPENSRO_WORLD_SCENE: = "res://scripts/opensro/ui/main.tscn"

var _lbl: Label
var _pack_lbl: Label
var _detail_lbl: Label
var _bar: ProgressBar
var _btn_row: HBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg: = ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.035)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	if ResourceLoader.exists("res://assets/ui/screens/loading_zangan.webp"):
		var tr: = TextureRect.new()
		tr.texture = load("res://assets/ui/screens/loading_zangan.webp")
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		add_child(tr)

	var panel: = PanelContainer.new()
	var sb: = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.09, 0.88)
	sb.border_color = Color(0.86, 0.68, 0.28, 0.88)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = -440
	panel.offset_right = 440
	panel.offset_top = -220
	panel.offset_bottom = -36
	add_child(panel)

	var vbox: = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	_lbl = Label.new()
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	_lbl.add_theme_font_size_override("font_size", 22)
	_lbl.text = "OpenSRO Android · v1.150 (Max Lv 90)"
	vbox.add_child(_lbl)

	_pack_lbl = Label.new()
	_pack_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pack_lbl.add_theme_color_override("font_color", Color(0.86, 0.78, 0.56))
	_pack_lbl.add_theme_font_size_override("font_size", 15)
	_pack_lbl.text = "Connecting to https://sro.elsaidy.org (Protocol 35)..."
	vbox.add_child(_pack_lbl)

	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(760, 16)
	_bar.max_value = 100.0
	_bar.value = 15.0
	var bar_bg: = StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.14, 0.16, 0.22, 1.0)
	bar_bg.set_corner_radius_all(6)
	var bar_fg: = StyleBoxFlat.new()
	bar_fg.bg_color = Color(0.86, 0.68, 0.28, 1.0)
	bar_fg.set_corner_radius_all(6)
	_bar.add_theme_stylebox_override("background", bar_bg)
	_bar.add_theme_stylebox_override("fill", bar_fg)
	vbox.add_child(_bar)

	_detail_lbl = Label.new()
	_detail_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_lbl.add_theme_color_override("font_color", Color(0.76, 0.82, 0.90))
	_detail_lbl.add_theme_font_size_override("font_size", 13)
	_detail_lbl.text = "org.elsaidy.opensro.android · Isolated OpenSRO client (v13 base, Protocol 35)"
	vbox.add_child(_detail_lbl)

	_btn_row = HBoxContainer.new()
	_btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_btn_row.add_theme_constant_override("separation", 12)
	_btn_row.visible = false
	vbox.add_child(_btn_row)

	var btn_world: = Button.new()
	btn_world.text = "Play OpenSRO v1.150 (3D Client)"
	btn_world.custom_minimum_size = Vector2(310, 42)
	btn_world.pressed.connect(func(): get_tree().change_scene_to_file(OPENSRO_WORLD_SCENE))
	_btn_row.add_child(btn_world)

	var btn_full: = Button.new()
	btn_full.text = "Open v13 UI Shell"
	btn_full.custom_minimum_size = Vector2(210, 42)
	btn_full.pressed.connect(func(): get_tree().change_scene_to_file(MAIN_SCENE))
	_btn_row.add_child(btn_full)

	_probe.call_deferred()


func _probe() -> void:
	Engine.set_meta(&"jobsro_version", "opensro-v1.150-0.4.0")
	Engine.set_meta(&"jobsro_update_check", {"ok": true, "version": "opensro-0.4.0", "online": true})

	var req: = HTTPRequest.new()
	req.timeout = 12.0
	req.set_tls_options(TLSOptions.client())
	add_child(req)
	var headers: = PackedStringArray(["X-OpenSRO-Protocol: 35", "Accept: application/json"])
	var err: = req.request(BASE + "/api/title/servers", headers, HTTPClient.METHOD_GET)
	if err == OK:
		var res: Array = await req.request_completed
		var code: int = int(res[1])
		var txt: String = (res[3] as PackedByteArray).get_string_from_utf8()
		var parsed = JSON.parse_string(txt)
		if code == 200 and parsed is Array and parsed.size() > 0 and parsed[0] is Dictionary:
			var s: Dictionary = parsed[0]
			_pack_lbl.text = "%s (%s) · %s · %d/%d" % [
				str(s.get("name", "OpenSRO")),
				str(s.get("id", "")),
				"ONLINE" if bool(s.get("operating", false)) else "OFFLINE",
				int(s.get("onlinePlayers", 0)),
				int(s.get("capacity", 0)),
			]
			_bar.value = 100.0
			_detail_lbl.text = "Connected to OpenSRO v1.150 (Protocol 35, Max Lv 90) · Ready"
			print("OPENSRO boot OK: ", _pack_lbl.text)
		else:
			_pack_lbl.text = "Server probe HTTP %d (retry inside client)" % code
			_bar.value = 60.0
	else:
		_pack_lbl.text = "Offline or unreachable (err=%d)" % err
		_bar.value = 40.0
	req.queue_free()
	_btn_row.visible = true
