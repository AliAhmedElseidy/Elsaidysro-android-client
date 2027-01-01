class_name OpenSROGameHUD
extends Control

## Original v1.150 interface art, using the v13 frame dimensions and mobile layout.
signal chat_submitted(text: String)

const ART := "res://generated/jangan/ui/"
const NATIVE_ART := "/assets/images/Media_extracted/interface/"
const ART_GROUPS := {"pmi_":"playerminiinfo/", "int_":"inventory/", "mm_":"minimap/",
	"main_":"mainpopup/", "chat_":"chattingwnd/"}
const SCALE := 1.6
var state: Dictionary = {}
var _art: Dictionary = {}
var _buttons: Dictionary = {}
var _blocker: Control
var _panel := ""
var _terrain: Texture2D
var _chat_edit: LineEdit
var _chat_lines: Array[String] = []
var _npc_name := ""
var _close_panel: Button
var _inventory_list: ItemList
var _inventory_cache: Array = []
var player_frame_external := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for key in ["pmi_face","pmi_hp","pmi_mp","mm_window","mm_sign_character",
		"int_window_left_up","int_window_mid_up","int_window_right_up",
		"int_window_left_side","int_window_right_side","int_window_left_down",
		"int_window_mid_down","int_window_right_down","int_window_downbox",
		"main_sysbutton_inventory","main_sysbutton_character","main_sysbutton_skill",
		"chat_window"]:
		var path := ART + str(key) + ".png"
		if OpenSROAssets.is_mounted():
			for prefix: String in ART_GROUPS:
				if str(key).begins_with(prefix):
					var tex := OpenSROAssets.texture(NATIVE_ART + str(ART_GROUPS[prefix]) + str(key) + ".texture")
					if tex != null: _art[key] = tex
					break
		elif ResourceLoader.exists(path): _art[key] = load(path)
	_blocker = Control.new()
	_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_blocker.visible = false
	add_child(_blocker)
	_chat_edit = LineEdit.new()
	_chat_edit.placeholder_text = "All chat"
	_chat_edit.max_length = 100
	_chat_edit.visible = false
	_chat_edit.text_submitted.connect(_submit_chat)
	_blocker.add_child(_chat_edit)
	_close_panel = Button.new()
	_close_panel.text = "×"
	_close_panel.position = Vector2(291, 5)*SCALE
	_close_panel.size = Vector2(24, 24)*SCALE
	_close_panel.pressed.connect(_close_window)
	_blocker.add_child(_close_panel)
	_inventory_list = ItemList.new()
	_inventory_list.position = Vector2(18, 40)*SCALE
	_inventory_list.size = Vector2(284, 180)*SCALE
	_inventory_list.visible = false
	_blocker.add_child(_inventory_list)
	for key in ["character","inventory","skill","chat"]:
		var button := TextureButton.new()
		var art_key := "main_sysbutton_" + str(key)
		if _art.has(art_key):
			button.texture_normal = _art[art_key]
		else:
			button.ignore_texture_size = true
			var label := Label.new()
			label.text = "Chat"
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			button.add_child(label)
			var style := StyleBoxFlat.new()
			style.bg_color = Color(0.10,0.08,0.06,0.9)
			style.border_color = Color(0.67,0.52,0.25)
			style.set_border_width_all(2)
			var background := Panel.new()
			background.add_theme_stylebox_override("panel", style)
			background.mouse_filter = Control.MOUSE_FILTER_IGNORE
			background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			button.add_child(background)
			button.move_child(background, 0)
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_SCALE
		button.tooltip_text = str(key).capitalize()
		button.pressed.connect(_toggle.bind(str(key)))
		add_child(button)
		_buttons[key] = button
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	if _buttons.is_empty(): return
	var i := 0
	for key in ["character","inventory","skill","chat"]:
		var b: TextureButton = _buttons[key]
		b.position = Vector2(size.x - (4-i)*54.0*SCALE - 12, size.y - 42.0*SCALE)
		b.size = Vector2(42,42)*SCALE
		i += 1
	if _blocker != null:
		_blocker.size = Vector2(320,240)*SCALE
		_blocker.position = Vector2(size.x - _blocker.size.x - 14, size.y - _blocker.size.y - 76*SCALE)
	if _chat_edit != null:
		_chat_edit.position = Vector2(20, 204)*SCALE
		_chat_edit.size = Vector2(280, 24)*SCALE
	queue_redraw()

func _toggle(key: String) -> void:
	_panel = "" if _panel == key else key
	_blocker.visible = not _panel.is_empty()
	_inventory_list.visible = _panel == "inventory"
	_chat_edit.visible = _panel == "chat"
	if _chat_edit.visible: _chat_edit.grab_focus()
	queue_redraw()

func _close_window() -> void:
	_panel = ""
	_inventory_list.visible = false
	_blocker.visible = false
	_chat_edit.visible = false
	queue_redraw()

func show_npc(npc_name: String) -> void:
	_npc_name = npc_name
	_panel = "npc"
	_inventory_list.visible = false
	_blocker.visible = true
	_chat_edit.visible = false
	queue_redraw()

func _submit_chat(text: String) -> void:
	var clean := text.strip_edges()
	if clean.is_empty(): return
	_chat_edit.clear()
	chat_submitted.emit(clean)

func add_chat(line: Dictionary) -> void:
	_chat_lines.append("%s: %s" % [line.get("sender",""),line.get("text","")])
	if _chat_lines.size() > 6: _chat_lines.pop_front()
	queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_C: _toggle("character")
			KEY_I: _toggle("inventory")
			KEY_K: _toggle("skill")
			KEY_ENTER: _toggle("chat")
			_: return
		get_viewport().set_input_as_handled()

func update_state(data: Dictionary) -> void:
	state = data
	var rows: Array = data.get("inventory", [])
	if _inventory_list != null and rows != _inventory_cache:
		_inventory_cache = rows.duplicate(true)
		_inventory_list.clear()
		for item: Dictionary in rows:
			_inventory_list.add_item("[%d] %s" % [item.get("slot", -1), item.get("name", "")])
	queue_redraw()

func set_terrain(texture: Texture2D) -> void:
	_terrain = texture
	queue_redraw()

func _piece(key: String, rect: Rect2) -> void:
	if _art.has(key): draw_texture_rect(_art[key], rect, false)

func _text(pos: Vector2, text: String, font_size: int, color := Color.WHITE) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _gauge(key: String, r: Rect2, value: float, maximum: float) -> void:
	draw_rect(r, Color(0.06,0.05,0.04,0.9))
	if not _art.has(key): return
	var tex: Texture2D = _art[key]
	var f := clampf(value / maxf(1.0,maximum),0.0,1.0)
	if f > 0:
		draw_texture_rect_region(tex, Rect2(r.position,Vector2(r.size.x*f,r.size.y)),
			Rect2(Vector2.ZERO,Vector2(tex.get_width()*f,tex.get_height())))

func _draw() -> void:
	var s := SCALE
	if not str(state.get("status","")).is_empty():
		_text(Vector2(24,150), str(state["status"]), 16, Color(1,0.75,0.35))
	if not player_frame_external:
		draw_rect(Rect2(10,10,205*s,62*s), Color(0.07,0.06,0.045,0.78))
		_piece("pmi_face", Rect2(16,15,48*s,48*s))
		_text(Vector2(72*s, 20*s), "%s  Lv.%d" % [state.get("name",""), int(state.get("level",1))], 16)
		_gauge("pmi_hp",Rect2(72,24,124*s,12*s),float(state.get("hp",0)),float(state.get("maxHp",1)))
		_gauge("pmi_mp",Rect2(72,41,124*s,12*s),float(state.get("mp",0)),float(state.get("maxMp",1)))
		_text(Vector2(74*s,34*s),"%d / %d" % [state.get("hp",0),state.get("maxHp",1)], 13)
		_text(Vector2(74*s,51*s),"%d / %d" % [state.get("mp",0),state.get("maxMp",1)], 13)
		if float(state.get("expPercent", -1)) >= 0:
			_text(Vector2(72*s,68*s), "EXP %.2f%%" % float(state["expPercent"]), 13)
	var map_origin := Vector2(size.x - 140*s - 12,12)
	if _terrain != null:
		var x := clampf(float(state.get("x",960))/1920.0,0,1)
		var z := clampf(float(state.get("z",960))/1920.0,0,1)
		var tw := float(_terrain.get_width())
		var th := float(_terrain.get_height())
		var crop := minf(tw,th)*0.14
		var src := Rect2(clampf(x*tw-crop/2,0,tw-crop),clampf(z*th-crop/2,0,th-crop),crop,crop)
		draw_texture_rect_region(_terrain,Rect2(map_origin+Vector2(13,56)*s,Vector2(104,104)*s),src)
	_piece("mm_window",Rect2(map_origin,Vector2(140,184)*s))
	_piece("mm_sign_character",Rect2(map_origin+Vector2(59,103)*s,Vector2(12,12)*s))
	_text(map_origin+Vector2(20,42)*s,"Region %04X" % int(state.get("regionId",0)),14)
	if _panel.is_empty() or _blocker == null: return
	var r := Rect2(_blocker.position,_blocker.size)
	draw_rect(r,Color(0.08,0.065,0.045,0.96))
	var edge := 16*s
	for cell in [
		["left_up",0,0],["right_up",1,0],["left_down",0,1],["right_down",1,1]]:
		var p := r.position + Vector2((r.size.x-edge)*float(cell[1]),(r.size.y-edge)*float(cell[2]))
		_piece("int_window_"+str(cell[0]),Rect2(p,Vector2.ONE*edge))
	_piece("int_window_mid_up",Rect2(r.position+Vector2(edge,0),Vector2(r.size.x-2*edge,edge)))
	_piece("int_window_mid_down",Rect2(r.position+Vector2(edge,r.size.y-edge),Vector2(r.size.x-2*edge,edge)))
	_piece("int_window_left_side",Rect2(r.position+Vector2(0,edge),Vector2(edge,r.size.y-2*edge)))
	_piece("int_window_right_side",Rect2(r.position+Vector2(r.size.x-edge,edge),Vector2(edge,r.size.y-2*edge)))
	_text(r.position+Vector2(22,29)*s,_panel.capitalize(),20,Color(0.93,0.79,0.51))
	var lines: Array[String] = []
	match _panel:
		"character":
			lines = ["Name: %s" % state.get("name",""),"Level: %s" % state.get("level",1),
				"HP: %s / %s" % [state.get("hp",0),state.get("maxHp",1)],
				"MP: %s / %s" % [state.get("mp",0),state.get("maxMp",1)],
				"Model: %s" % state.get("modelCodename","")]
		"inventory":
			lines = []
		"skill": lines = ["Skill data unavailable in this session."]
		"npc": lines = [_npc_name, "NPC selected"]
		"chat":
			lines = _chat_lines.duplicate()
			if lines.is_empty(): lines.append("All chat")
	var y := 55.0*s
	for line in lines:
		if y > r.size.y-20*s: break
		_text(r.position+Vector2(22*s,y),line,15)
		y += 22*s
