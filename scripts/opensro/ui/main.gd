extends Control

## OpenSRO v1.150 Native Android Client (max level 90, org.elsaidy.opensro.android)
## Launches directly into the real 3D WorldScene when OP_ENTER_WORLD_RESULT confirms ok=1,
## and also provides an explicitly labeled offline preview of live Jangan (0x61A8) terrain.

const COL_BG := Color(0.043, 0.039, 0.035, 1.0)
const COL_PANEL := Color(0.09, 0.082, 0.07, 1.0)
const COL_BORDER := Color(0.72, 0.56, 0.24, 0.45)
const COL_GOLD := Color(0.95, 0.78, 0.36, 1.0)
const COL_TEXT := Color(0.94, 0.91, 0.85, 1.0)
const COL_MUTED := Color(0.68, 0.64, 0.56, 1.0)
const COL_OK := Color(0.32, 0.82, 0.52, 1.0)
const COL_ERR := Color(0.95, 0.38, 0.34, 1.0)

var session: OpenSROSession
var _world_scene: OpenSROWorldScene = null
var _lobby_root: MarginContainer
var _bg_rect: ColorRect
var _log_overlay: PanelContainer

var _status_label: Label
var _server_summary_label: Label
var _endpoint_edit: LineEdit
var _username_edit: LineEdit
var _password_edit: LineEdit
var _connect_btn: Button
var _login_btn: Button
var _logout_btn: Button
var _refresh_btn: Button
var _enter_btn: Button
var _preview_btn: Button
var _roster_box: VBoxContainer
var _selected_label: Label
var _world_label: Label
var _log_view: RichTextLabel
var _log_overlay_text: RichTextLabel
var _char_buttons: Array[Button] = []


func _ready() -> void:
	session = OpenSROSession.new()
	add_child(session)
	session.state_changed.connect(_on_state_changed)
	session.server_info_updated.connect(_on_server_info_updated)
	session.roster_updated.connect(_on_roster_updated)
	session.character_selected.connect(_on_character_selected)
	session.world_entered.connect(_on_world_entered)
	session.world_status_updated.connect(_on_world_status_updated)
	session.logger.entry_added.connect(_on_log_entry)

	_build_ui()
	_log_view.text = session.logger.get_all_text()
	_log_overlay_text.text = _log_view.text

	session.check_server(OpenSROConstants.DEFAULT_BASE_URL)


func _make_panel_style(border_color: Color = COL_BORDER, bg: Color = COL_PANEL) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border_color
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


func _make_btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _style_button(btn: Button, accent: bool = false) -> void:
	btn.custom_minimum_size = Vector2(0, 42)
	btn.add_theme_font_size_override("font_size", 14)
	if accent:
		btn.add_theme_color_override("font_color", COL_BG)
		btn.add_theme_stylebox_override("normal", _make_btn_style(COL_GOLD, COL_GOLD))
		btn.add_theme_stylebox_override("hover", _make_btn_style(COL_GOLD.lightened(0.1), COL_GOLD))
		btn.add_theme_stylebox_override("pressed", _make_btn_style(COL_GOLD.darkened(0.15), COL_GOLD))
	else:
		btn.add_theme_color_override("font_color", COL_TEXT)
		btn.add_theme_stylebox_override("normal", _make_btn_style(Color(0.14, 0.125, 0.105), COL_BORDER))
		btn.add_theme_stylebox_override("hover", _make_btn_style(Color(0.20, 0.175, 0.14), COL_GOLD))
		btn.add_theme_stylebox_override("pressed", _make_btn_style(Color(0.11, 0.10, 0.085), COL_GOLD))
	btn.add_theme_stylebox_override("disabled", _make_btn_style(Color(0.08, 0.075, 0.068), Color(0.28, 0.25, 0.20)))


func _build_ui() -> void:
	_bg_rect = ColorRect.new()
	_bg_rect.color = COL_BG
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg_rect)

	_lobby_root = MarginContainer.new()
	_lobby_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lobby_root.add_theme_constant_override("margin_left", 18)
	_lobby_root.add_theme_constant_override("margin_right", 18)
	_lobby_root.add_theme_constant_override("margin_top", 14)
	_lobby_root.add_theme_constant_override("margin_bottom", 14)
	add_child(_lobby_root)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	_lobby_root.add_child(root)

	# Header
	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", _make_panel_style())
	root.add_child(header)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 12)
	header.add_child(hrow)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(title_box)

	var title := Label.new()
	title.text = "OPENSRO %s · MAX LV %d" % [OpenSROConstants.TARGET_VERSION.to_upper(), OpenSROConstants.MAX_LEVEL]
	title.add_theme_color_override("font_color", COL_GOLD)
	title.add_theme_font_size_override("font_size", 19)
	title_box.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "%s · Godot 4.7.2 Native 3D · Protocol v%s · No WebView" % [
		OpenSROConstants.ANDROID_PACKAGE_ID, OpenSROConstants.RELEASE_PROTOCOL_VERSION
	]
	subtitle.add_theme_color_override("font_color", COL_MUTED)
	subtitle.add_theme_font_size_override("font_size", 12)
	title_box.add_child(subtitle)

	_status_label = Label.new()
	_status_label.text = "Initializing..."
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.add_theme_color_override("font_color", COL_TEXT)
	_status_label.add_theme_font_size_override("font_size", 13)
	hrow.add_child(_status_label)

	# Split body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root.add_child(body)

	# Left column
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 0.95
	left_panel.add_theme_stylebox_override("panel", _make_panel_style())
	body.add_child(left_panel)

	var left_scroll := ScrollContainer.new()
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_panel.add_child(left_scroll)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	left_scroll.add_child(left)

	left.add_child(_section_heading("1. SERVER & ACCOUNT"))
	left.add_child(_small_label("OpenSRO Endpoint"))
	_endpoint_edit = LineEdit.new()
	_endpoint_edit.text = OpenSROConstants.DEFAULT_BASE_URL
	_endpoint_edit.custom_minimum_size = Vector2(0, 38)
	left.add_child(_endpoint_edit)

	_connect_btn = Button.new()
	_connect_btn.text = "Check Server Status"
	_style_button(_connect_btn, false)
	_connect_btn.pressed.connect(func(): session.check_server(_endpoint_edit.text))
	left.add_child(_connect_btn)

	_server_summary_label = _small_label("Shard: checking...")
	_server_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_server_summary_label)

	left.add_child(HSeparator.new())
	left.add_child(_small_label("Account ID"))
	_username_edit = LineEdit.new()
	_username_edit.placeholder_text = "Enter OpenSRO account ID"
	_username_edit.custom_minimum_size = Vector2(0, 38)
	left.add_child(_username_edit)

	left.add_child(_small_label("Password"))
	_password_edit = LineEdit.new()
	_password_edit.secret = true
	_password_edit.placeholder_text = "Enter password (redacted)"
	_password_edit.custom_minimum_size = Vector2(0, 38)
	left.add_child(_password_edit)

	var auth_row := HBoxContainer.new()
	auth_row.add_theme_constant_override("separation", 8)
	left.add_child(auth_row)

	_login_btn = Button.new()
	_login_btn.text = "Login & Load Roster"
	_login_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(_login_btn, true)
	_login_btn.pressed.connect(func(): session.login_and_load_roster(_endpoint_edit.text, _username_edit.text, _password_edit.text))
	auth_row.add_child(_login_btn)

	_logout_btn = Button.new()
	_logout_btn.text = "Logout"
	_style_button(_logout_btn, false)
	_logout_btn.pressed.connect(func(): session.disconnect_and_logout())
	auth_row.add_child(_logout_btn)

	# Right column
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.15
	right_panel.add_theme_stylebox_override("panel", _make_panel_style())
	body.add_child(right_panel)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right_panel.add_child(right)

	var roster_hdr := HBoxContainer.new()
	right.add_child(roster_hdr)
	var rh := _section_heading("2. CHARACTER ROSTER & 3D WORLD")
	rh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_hdr.add_child(rh)

	_refresh_btn = Button.new()
	_refresh_btn.text = "Refresh"
	_style_button(_refresh_btn, false)
	_refresh_btn.disabled = true
	_refresh_btn.pressed.connect(func(): session.refresh_roster())
	roster_hdr.add_child(_refresh_btn)

	var roster_scroll := ScrollContainer.new()
	roster_scroll.custom_minimum_size = Vector2(0, 120)
	roster_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(roster_scroll)

	_roster_box = VBoxContainer.new()
	_roster_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster_box.add_theme_constant_override("separation", 6)
	roster_scroll.add_child(_roster_box)
	_roster_box.add_child(_small_label("Log in to retrieve characters from /api/character/list"))

	_selected_label = _small_label("Selected: none")
	_selected_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_selected_label.add_theme_color_override("font_color", COL_GOLD)
	right.add_child(_selected_label)

	var world_btn_row := HBoxContainer.new()
	world_btn_row.add_theme_constant_override("separation", 8)
	right.add_child(world_btn_row)

	_enter_btn = Button.new()
	_enter_btn.text = "Enter 3D World (Live)"
	_enter_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(_enter_btn, true)
	_enter_btn.disabled = true
	_enter_btn.pressed.connect(func(): session.attempt_enter_world())
	world_btn_row.add_child(_enter_btn)

	_preview_btn = Button.new()
	_preview_btn.text = "Preview Jangan 3D"
	_style_button(_preview_btn, false)
	_preview_btn.pressed.connect(_open_preview_world)
	world_btn_row.add_child(_preview_btn)

	_world_label = _small_label("World entry: NOT CONFIRMED")
	_world_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_world_label)

	# Bottom redacted log
	var log_panel := PanelContainer.new()
	log_panel.custom_minimum_size = Vector2(0, 150)
	log_panel.add_theme_stylebox_override("panel", _make_panel_style())
	root.add_child(log_panel)

	var log_vbox := VBoxContainer.new()
	log_vbox.add_theme_constant_override("separation", 4)
	log_panel.add_child(log_vbox)

	var log_hdr := HBoxContainer.new()
	log_vbox.add_child(log_hdr)
	var lh := _section_heading("REDACTED PROTOCOL LOG")
	lh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_hdr.add_child(lh)

	var copy_btn := Button.new()
	copy_btn.text = "Copy"
	_style_button(copy_btn, false)
	copy_btn.custom_minimum_size = Vector2(72, 28)
	copy_btn.pressed.connect(func(): DisplayServer.clipboard_set(session.logger.get_all_text()))
	log_hdr.add_child(copy_btn)

	_log_view = RichTextLabel.new()
	_log_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_view.scroll_following = true
	_log_view.selection_enabled = true
	_log_view.add_theme_font_size_override("normal_font_size", 11)
	_log_view.add_theme_color_override("default_color", COL_MUTED)
	log_vbox.add_child(_log_view)

	# In-world toggleable log overlay
	_log_overlay = PanelContainer.new()
	_log_overlay.visible = false
	_log_overlay.anchor_left = 0.05
	_log_overlay.anchor_right = 0.95
	_log_overlay.anchor_top = 0.14
	_log_overlay.anchor_bottom = 0.86
	_log_overlay.add_theme_stylebox_override("panel", _make_panel_style(COL_GOLD, Color(0.05, 0.045, 0.04, 0.94)))
	add_child(_log_overlay)

	var ov := VBoxContainer.new()
	_log_overlay.add_child(ov)
	var ov_hdr := HBoxContainer.new()
	ov.add_child(ov_hdr)
	var ov_t := _section_heading("LIVE REDACTED PROTOCOL LOG")
	ov_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ov_hdr.add_child(ov_t)
	var ov_close := Button.new()
	ov_close.text = "Close"
	_style_button(ov_close, false)
	ov_close.pressed.connect(func(): _log_overlay.visible = false)
	ov_hdr.add_child(ov_close)
	_log_overlay_text = RichTextLabel.new()
	_log_overlay_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_overlay_text.scroll_following = true
	_log_overlay_text.selection_enabled = true
	_log_overlay_text.add_theme_font_size_override("normal_font_size", 11)
	ov.add_child(_log_overlay_text)


func _open_preview_world() -> void:
	var preview_state := {
		"name": "PreviewHero",
		"modelCodename": "CHAR_CH_MAN_ADVENTURER",
		"level": 90,
		"hp": 12450,
		"maxHp": 12450,
		"mp": 8420,
		"maxMp": 8420,
		"regionId": 0x62a8,
		"x": 960.0,
		"y": 0.0,
		"z": 960.0,
		"angle": 0,
		"runSpeed": OpenSROConstants.DEFAULT_RUN_SPEED,
	}
	session.logger.info("WORLD", "Opening offline 3D preview of Jangan region 0x62a8 (NOT connected to server)")
	_enter_3d_scene(preview_state, true)


func _on_world_entered(player_state: Dictionary) -> void:
	_enter_3d_scene(player_state, false)


func _enter_3d_scene(player_state: Dictionary, is_preview: bool) -> void:
	_exit_3d_scene()
	_world_scene = OpenSROWorldScene.new()
	_world_scene.configure(session, player_state, is_preview)
	_world_scene.exit_requested.connect(_on_exit_world)
	_world_scene.toggle_log_requested.connect(func(): _log_overlay.visible = not _log_overlay.visible)
	get_tree().root.add_child(_world_scene)
	_lobby_root.visible = false
	_bg_rect.visible = false
	_log_overlay.visible = false


func _exit_3d_scene() -> void:
	if _world_scene != null:
		_world_scene.queue_free()
		_world_scene = null
	_lobby_root.visible = true
	_bg_rect.visible = true
	_log_overlay.visible = false


func _on_exit_world() -> void:
	_exit_3d_scene()
	if session.ws.is_socket_open():
		session.ws.disconnect_transport(true)
	session.logger.info("WORLD", "Returned to lobby / character select")


func _section_heading(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", COL_GOLD)
	l.add_theme_font_size_override("font_size", 13)
	return l


func _small_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", COL_TEXT)
	l.add_theme_font_size_override("font_size", 13)
	return l


func _on_state_changed(phase: int, status_text: String) -> void:
	_status_label.text = status_text
	if phase == OpenSROSession.Phase.ERROR:
		_status_label.add_theme_color_override("font_color", COL_ERR)
	elif phase == OpenSROSession.Phase.IN_WORLD or phase == OpenSROSession.Phase.ROSTER_READY or phase == OpenSROSession.Phase.READY_TO_LOGIN:
		_status_label.add_theme_color_override("font_color", COL_OK)
	else:
		_status_label.add_theme_color_override("font_color", COL_GOLD)

	var logged_in := not session.session_token.is_empty()
	_refresh_btn.disabled = not logged_in
	_enter_btn.disabled = not (logged_in and session.selected_character != null and not session.selected_character.delete_pending)


func _on_server_info_updated(build_info: Dictionary, servers: Array) -> void:
	var rev := str(build_info.get("revision", "unknown")).left(12)
	var lines: Array[String] = ["Server rev: %s · %s · Max Lv %d" % [rev, OpenSROConstants.TARGET_VERSION, OpenSROConstants.MAX_LEVEL]]
	for srv in servers:
		if typeof(srv) == TYPE_DICTIONARY:
			lines.append("%s (%s) · %s · %d/%d" % [
				str(srv.get("name", "")),
				str(srv.get("id", "")),
				"ONLINE" if bool(srv.get("operating", false)) else "OFFLINE",
				int(srv.get("onlinePlayers", 0)),
				int(srv.get("capacity", 0)),
			])
	_server_summary_label.text = "\n".join(lines)


func _on_roster_updated(chars: Array) -> void:
	for child in _roster_box.get_children():
		child.queue_free()
	_char_buttons.clear()
	if chars.is_empty():
		_roster_box.add_child(_small_label("No characters found on this account."))
		_selected_label.text = "Selected: none"
		_enter_btn.disabled = true
		return
	for c in chars:
		var btn := Button.new()
		btn.text = c.summary()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_style_button(btn, c == session.selected_character)
		btn.pressed.connect(func(): session.select_character(c))
		_roster_box.add_child(btn)
		_char_buttons.append(btn)


func _on_character_selected(entry: CharacterEntry) -> void:
	_selected_label.text = "Selected: %s (Lv.%d/%d, model=%s, worn=%d, SP=%d)" % [
		entry.name, entry.level, OpenSROConstants.MAX_LEVEL, entry.model_codename,
		entry.worn_item_count, entry.skill_points
	]
	for i in _char_buttons.size():
		if i < session.characters.size():
			_style_button(_char_buttons[i], session.characters[i] == entry)
	_enter_btn.disabled = entry.delete_pending or session.session_token.is_empty()


func _on_world_status_updated(stats: Dictionary) -> void:
	var entered := bool(stats.get("entered", false))
	var state_txt := "CONFIRMED BY SERVER" if entered else "NOT CONFIRMED"
	var opcodes: Array = stats.get("world_init_opcodes", [])
	_world_label.text = "World: %s · frames=%d (init=%d) · opcodes=%s" % [
		state_txt,
		int(stats.get("frames_received", 0)),
		int(stats.get("world_init_frames", 0)),
		", ".join(opcodes.slice(0, 6)) if opcodes.size() > 0 else "(none)",
	]


func _on_log_entry(line: String) -> void:
	if _log_view != null:
		_log_view.append_text(line + "\n")
	if _log_overlay_text != null:
		_log_overlay_text.append_text(line + "\n")
