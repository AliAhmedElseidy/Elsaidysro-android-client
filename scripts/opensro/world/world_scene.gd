class_name OpenSROWorldScene
extends Node3D

## Playable 3D OpenSRO v1.150 World Scene (max level 90).
## Supports:
##   - Real live OpenSRO v1.150 terrain heightfields via OpenSRORegionLoader
##   - Immediate fallback ground plane while streaming region JSON
##   - 3D player avatar with walk/idle animation & server reconciliation
##   - Touch orbit/zoom camera + virtual thumbstick + tap-to-move raycast + WASD/Arrows
##   - Verified OpenSRO movement protocol: OP_PREDICTED_MOVE (0x0009/0x7738) + 0x72F5 stop
##   - Clear live vs. preview mode banner (NEVER fakes server entry)

signal exit_requested()
signal toggle_log_requested()

var session: OpenSROSession = null
var preview_mode: bool = false

var _region_loader: OpenSRORegionLoader
var _terrain_holder: Node3D
var _player: OpenSROEntityAvatar
var _marker: MeshInstance3D
var _camera_pivot: Node3D
var _camera: Camera3D

# State
var _region_id: int = OpenSROConstants.PREVIEW_REGION_ID
var _sro_x: float = 960.0
var _sro_y: float = 0.0
var _sro_z: float = 960.0
var _heading_rad: float = 0.0
var _walk_speed_sro: float = OpenSROConstants.DEFAULT_RUN_SPEED
var _model_codename: String = ""
var _char_name: String = "Preview"
var _char_level: int = 1
var _hp: int = 100
var _max_hp: int = 100
var _mp: int = 100
var _max_mp: int = 100
var _hud_tick := 0.0
var _game_ready_sent := false
var _has_real_terrain: bool = false
var _terrain_status: String = "Loading terrain..."

# Movement target (tap-to-move)
var _has_goal: bool = false
var _goal_pos: Vector3 = Vector3.ZERO
var _last_dir_send_ms: int = 0
var _was_dir_walking: bool = false
var _move_acks_ok: int = 0
var _move_acks_err: int = 0
var _last_move_msg: String = "idle"

# Camera orbit/zoom
var _cam_yaw: float = 0.6
var _cam_pitch: float = -0.45
var _cam_dist: float = 9.0
var _dragging_cam: bool = false
var _drag_touch_idx: int = -1
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_moved: bool = false

# Virtual joystick
var _joy_active: bool = false
var _joy_touch_idx: int = -1
var _joy_center: Vector2 = Vector2.ZERO
var _joy_vec: Vector2 = Vector2.ZERO
var _joy_radius: float = 64.0
var _joy_knob: Control = null
var _joy_base: Control = null

# HUD nodes
var _npcs: OpenSRORemoteNPCs
var _game_hud: OpenSROGameHUD
var _original_top_hud: Control
var _model_items: Array = []
var _inventory: Array = []
var _exp_percent := -1.0
var _footsteps: AudioStreamPlayer3D
var _step_delay := 0.0
var _hud_layer: CanvasLayer
var _banner_label: Label
var _stats_label: Label
var _hp_bar: ProgressBar
var _mp_bar: ProgressBar
var _coords_label: Label
var _net_label: Label


func configure(p_session: OpenSROSession, player_state: Dictionary, is_preview: bool) -> void:
	session = p_session
	preview_mode = is_preview
	_region_id = int(player_state.get("regionId", OpenSROConstants.PREVIEW_REGION_ID))
	_sro_x = float(player_state.get("x", 960.0))
	_sro_y = float(player_state.get("y", 0.0))
	_sro_z = float(player_state.get("z", 960.0))
	var angle_word := int(player_state.get("angle", 0))
	_heading_rad = OpenSROCodec.heading_word_to_radians(angle_word)
	_walk_speed_sro = maxf(10.0, float(player_state.get("runSpeed", OpenSROConstants.DEFAULT_RUN_SPEED)))
	_model_items = player_state.get("items", [])
	_inventory = player_state.get("inventory", [])
	_exp_percent = float(player_state.get("expPercent", -1.0))
	_model_codename = str(player_state.get("modelCodename", ""))
	_char_name = str(player_state.get("name", "Preview"))
	_char_level = OpenSROConstants.clamp_level(int(player_state.get("level", 1)))
	_hp = int(player_state.get("hp", 100))
	_max_hp = maxi(1, int(player_state.get("maxHp", 100)))
	_mp = int(player_state.get("mp", 100))
	_max_mp = maxi(1, int(player_state.get("maxMp", 100)))


func _ready() -> void:
	_build_environment()
	_build_entities()
	if OpenSROAssets.is_mounted():
		_footsteps = AudioStreamPlayer3D.new()
		_footsteps.stream = OpenSROAssets.audio("/assets/audio/sfx/prim/snd/player/mvwalkground.wav")
		_footsteps.volume_db = -12.0
		_player.add_child(_footsteps)
	_npcs = OpenSRORemoteNPCs.new()
	_npcs.origin_region = _region_id
	add_child(_npcs)
	_build_camera()
	_build_hud()

	if session != null:
		session.movement_receipt_received.connect(_on_movement_receipt)
		session.native_movement_received.connect(_on_native_movement)
		session.vitals_received.connect(_on_vitals)
		session.chat_received.connect(_on_chat)
		session.entity_spawned.connect(_npcs.spawn)
		session.entity_moved.connect(_npcs.move)
		session.entity_despawned.connect(_npcs.remove)
		session.npc_selected.connect(_on_npc_selected)

	_region_loader = OpenSRORegionLoader.new()
	if session != null:
		_region_loader.base_url = session.base_url
		_region_loader.logger = session.logger
	_region_loader.region_mesh_ready.connect(_on_region_ready)
	_region_loader.region_load_failed.connect(_on_region_failed)
	add_child(_region_loader)

	_sync_player_transform()
	_update_hud()
	_region_loader.load_region(_region_id)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.18, 0.34, 0.56)
	sky_mat.sky_horizon_color = Color(0.76, 0.72, 0.62)
	sky_mat.ground_bottom_color = Color(0.12, 0.11, 0.09)
	sky_mat.ground_horizon_color = Color(0.42, 0.38, 0.30)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.66, 0.58)
	env.fog_density = 0.0045
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

	_terrain_holder = Node3D.new()
	_terrain_holder.name = "TerrainHolder"
	add_child(_terrain_holder)


func _build_entities() -> void:
	_player = OpenSROEntityAvatar.new(_char_name, _char_level, true)
	_player.set_model(_model_codename)
	_player.set_equipment(_model_items, _model_codename)
	add_child(_player)

	# Tap-to-move destination marker
	_marker = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.35
	tm.outer_radius = 0.48
	_marker.mesh = tm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.95, 0.78, 0.32)
	mm.emission_enabled = true
	mm.emission = Color(0.95, 0.78, 0.32)
	mm.emission_energy_multiplier = 0.9
	_marker.material_override = mm
	_marker.visible = false
	add_child(_marker)


func _build_camera() -> void:
	_camera_pivot = Node3D.new()
	add_child(_camera_pivot)
	_camera = Camera3D.new()
	_camera.fov = 58.0
	_camera.near = 0.2
	_camera.far = 450.0
	_camera_pivot.add_child(_camera)
	_update_camera_transform()


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	_game_hud = OpenSROGameHUD.new()
	root.add_child(_game_hud)
	_game_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game_hud.player_frame_external = true
	_game_hud.chat_submitted.connect(_send_chat)
	# Reuse the JOBSRO top frame in the OpenSRO world and feed it this scene's
	# server-derived player state. Other game HUD interactions stay in GameHUD.
	var top_hud_script := load("res://scripts/ui/top_hud.gd")
	if top_hud_script != null:
		_original_top_hud = top_hud_script.new() as Control
		_original_top_hud.name = "OriginalTopHud"
		root.add_child(_original_top_hud)
	# Session controls remain separate from the original game interface.
	var controls := HBoxContainer.new()
	controls.position = Vector2(350, 12)
	root.add_child(controls)
	for spec in [["Log", func(): toggle_log_requested.emit()], ["Exit", func(): exit_requested.emit()]]:
		var button := Button.new()
		button.text = spec[0]
		button.pressed.connect(spec[1])
		controls.add_child(button)

	# Bottom-left virtual thumbstick visual
	var joy_panel := Panel.new()
	joy_panel.name = "JoystickBase"
	joy_panel.anchor_top = 1.0
	joy_panel.anchor_bottom = 1.0
	joy_panel.offset_left = 36
	joy_panel.offset_right = 36 + _joy_radius * 2.0
	joy_panel.offset_top = -36 - _joy_radius * 2.0
	joy_panel.offset_bottom = -36
	joy_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var jb := StyleBoxFlat.new()
	jb.bg_color = Color(0.08, 0.07, 0.06, 0.45)
	jb.border_color = Color(0.92, 0.76, 0.34, 0.6)
	jb.set_border_width_all(2)
	jb.set_corner_radius_all(int(_joy_radius))
	joy_panel.add_theme_stylebox_override("panel", jb)
	root.add_child(joy_panel)
	_joy_base = joy_panel

	var knob := Panel.new()
	knob.size = Vector2(46, 46)
	knob.position = Vector2(_joy_radius - 23.0, _joy_radius - 23.0)
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var jk := StyleBoxFlat.new()
	jk.bg_color = Color(0.95, 0.78, 0.36, 0.85)
	jk.set_corner_radius_all(23)
	knob.add_theme_stylebox_override("panel", jk)
	joy_panel.add_child(knob)
	_joy_knob = knob



func _on_region_ready(rid: int, node: Node3D, meta: Dictionary) -> void:
	if _npcs != null: _npcs.set_origin(rid)
	for c in _terrain_holder.get_children():
		c.queue_free()
	_terrain_holder.add_child(node)
	_has_real_terrain = not bool(meta.get("dungeon", false))
	if not preview_mode and session != null and not _game_ready_sent:
		_game_ready_sent = session.ws.send_game_ready() == OK
	var path := "res://generated/jangan"
	if rid != 0x61a8: path += "/regions/%04x" % rid
	if _game_hud != null and meta.get("terrain_texture") is Texture2D:
		_game_hud.set_terrain(meta.terrain_texture)
	elif _game_hud != null and ResourceLoader.exists(path + "/terrain.png"):
		_game_hud.set_terrain(load(path + "/terrain.png") as Texture2D)
	_terrain_status = "Real v1.150 terrain %s (%d objs)" % [
		OpenSROConstants.region_hex(rid), int(meta.get("object_count", 0))
	]
	_sro_y = _region_loader.sample_height_sro(rid, _sro_x, _sro_z)
	_sync_player_transform()
	_update_hud()


func _on_region_failed(rid: int, reason: String) -> void:
	_has_real_terrain = false
	_terrain_status = "Region unavailable (%s: %s)" % [OpenSROConstants.region_hex(rid), reason]
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		var joy_rect := _joy_base.get_global_rect().grow(28.0)
		if t.pressed:
			if joy_rect.has_point(t.position) and not _joy_active:
				_joy_active = true
				_joy_touch_idx = t.index
				_joy_center = _joy_base.get_global_rect().get_center()
				_update_joystick(t.position)
			elif not _dragging_cam:
				_dragging_cam = true
				_drag_touch_idx = t.index
				_drag_start_pos = t.position
				_drag_moved = false
		else:
			if _joy_active and t.index == _joy_touch_idx:
				_reset_joystick()
			elif _dragging_cam and t.index == _drag_touch_idx:
				if not _drag_moved:
					_try_tap_move(t.position)
				_dragging_cam = false
				_drag_touch_idx = -1
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if _joy_active and d.index == _joy_touch_idx:
			_update_joystick(d.position)
		elif _dragging_cam and d.index == _drag_touch_idx:
			if d.position.distance_to(_drag_start_pos) > 10.0:
				_drag_moved = true
			_cam_yaw -= d.relative.x * 0.007
			_cam_pitch = clampf(_cam_pitch - d.relative.y * 0.005, -1.25, -0.15)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = maxf(6.0, _cam_dist - 1.5)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = minf(38.0, _cam_dist + 1.5)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging_cam = mb.pressed
			_drag_moved = true
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if not _joy_base.get_global_rect().has_point(mb.position):
				_try_tap_move(mb.position)
	elif event is InputEventMouseMotion and _dragging_cam:
		var mm: InputEventMouseMotion = event
		_cam_yaw -= mm.relative.x * 0.007
		_cam_pitch = clampf(_cam_pitch - mm.relative.y * 0.005, -1.25, -0.15)


func _update_joystick(screen_pos: Vector2) -> void:
	var delta := screen_pos - _joy_center
	var mag := delta.length()
	var clamped := delta if mag <= _joy_radius else delta / mag * _joy_radius
	_joy_vec = clamped / _joy_radius
	if _joy_knob != null:
		_joy_knob.position = Vector2(_joy_radius - 23.0, _joy_radius - 23.0) + clamped
	_has_goal = false
	_marker.visible = false


func _reset_joystick() -> void:
	_joy_active = false
	_joy_touch_idx = -1
	_joy_vec = Vector2.ZERO
	if _joy_knob != null:
		_joy_knob.position = Vector2(_joy_radius - 23.0, _joy_radius - 23.0)
	if _was_dir_walking and not preview_mode and session != null:
		session.send_stop_move()
		_was_dir_walking = false


func _try_tap_move(screen_pos: Vector2) -> void:
	if _camera == null:
		return
	var npc := _npcs.pick(_camera, screen_pos) if _npcs != null else 0
	if npc != 0:
		if session != null and not preview_mode: session.ws.select_npc(npc)
		return
	var origin := _camera.project_ray_origin(screen_pos)
	var dir := _camera.project_ray_normal(screen_pos)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 300.0)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var pos: Vector3 = hit["position"]
	_goal_pos = pos
	_has_goal = true
	_marker.position = pos + Vector3(0.0, 0.12, 0.0)
	_marker.visible = true

	var tx_sro := pos.x / OpenSROConstants.WORLD_TO_GODOT
	var ty_sro := pos.y / OpenSROConstants.WORLD_TO_GODOT
	var tz_sro := pos.z / OpenSROConstants.WORLD_TO_GODOT
	if not preview_mode and session != null:
		var seq := session.send_move_destination(_region_id, tx_sro, ty_sro, tz_sro)
		_last_move_msg = "TX dest seq=%d" % seq if seq > 0 else "TX dest failed"
	else:
		_last_move_msg = "preview tap (%.0f, %.0f)" % [tx_sro, tz_sro]


func _process(delta: float) -> void:
	# Combine virtual joystick + keyboard WASD / Arrows
	var input_vec := _joy_vec
	if input_vec.length_squared() < 0.01:
		var kb := Vector2.ZERO
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): kb.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): kb.y += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): kb.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): kb.x += 1.0
		if kb.length_squared() > 0.01:
			input_vec = kb.normalized()

	var moving := false
	if input_vec.length() > 0.12:
		_has_goal = false
		_marker.visible = false
		var cam_basis := Basis(Vector3.UP, _cam_yaw)
		var forward := -cam_basis.z
		var right := cam_basis.x
		var move_dir := (right * input_vec.x - forward * input_vec.y).normalized()
		var step := _walk_speed_sro * delta
		_advance_position(move_dir.x * step, move_dir.z * step)
		_heading_rad = atan2(move_dir.z, move_dir.x)
		moving = true

		# Send OpenSRO angular walk update at ~4 Hz while moving
		var now_ms := Time.get_ticks_msec()
		if not preview_mode and session != null and now_ms - _last_dir_send_ms >= 250:
			_last_dir_send_ms = now_ms
			var hw := OpenSROCodec.heading_word_from_xz(move_dir.x, move_dir.z)
			var seq := session.send_predicted_move_direction(hw)
			_was_dir_walking = true
			_last_move_msg = "TX dir seq=%d h=%d" % [seq, hw]
	elif _has_goal:
		var tx := _goal_pos.x / OpenSROConstants.WORLD_TO_GODOT
		var tz := _goal_pos.z / OpenSROConstants.WORLD_TO_GODOT
		var dx := tx - _sro_x
		var dz := tz - _sro_z
		var dist := sqrt(dx * dx + dz * dz)
		var step := _walk_speed_sro * delta
		if dist <= step + 0.5:
			_sro_x = clampf(tx, 0.0, OpenSROConstants.REGION_SIZE - 1.0)
			_sro_z = clampf(tz, 0.0, OpenSROConstants.REGION_SIZE - 1.0)
			_has_goal = false
			_marker.visible = false
		else:
			_advance_position((dx / dist) * step, (dz / dist) * step)
			_heading_rad = atan2(dz, dx)
			moving = true
	elif _was_dir_walking and not preview_mode and session != null:
		session.send_stop_move()
		_was_dir_walking = false

	if _has_real_terrain:
		_sro_y = _region_loader.sample_height_sro(_region_id, _sro_x, _sro_z)
	_player.is_moving = moving
	if _footsteps != null:
		_step_delay -= delta
		if moving and _step_delay <= 0.0 and _footsteps.stream != null:
			_footsteps.play()
			_step_delay = 0.48
		elif not moving:
			_step_delay = 0.0
			_footsteps.stop()
	_sync_player_transform()
	_update_camera_transform()
	_hud_tick += delta
	if _hud_tick >= 0.1:
		_hud_tick = 0.0
		_update_hud()


func _advance_position(dx: float, dz: float) -> void:
	var x := _sro_x + dx
	var z := _sro_z + dz
	var sx := int(floor(x / OpenSROConstants.REGION_SIZE))
	var sz := int(floor(z / OpenSROConstants.REGION_SIZE))
	if sx != 0 or sz != 0:
		var next := OpenSROConstants.make_region_id(OpenSROConstants.sector_x(_region_id) + sx,
			OpenSROConstants.sector_y(_region_id) + sz)
		var path := "res://generated/jangan/regions/%04x/region.json" % next
		if next == 0x61a8: path = "res://generated/jangan/region.json"
		if FileAccess.file_exists(path) or (OpenSROAssets.is_mounted() and not preload("res://scripts/opensro/assets/asset_catalog.gd").region_path(next).is_empty()):
			_region_id = next
			_sro_x = fposmod(x, OpenSROConstants.REGION_SIZE)
			_sro_z = fposmod(z, OpenSROConstants.REGION_SIZE)
			_region_loader.load_region(next)
			return
	_sro_x = clampf(x, 0.0, OpenSROConstants.REGION_SIZE - 1.0)
	_sro_z = clampf(z, 0.0, OpenSROConstants.REGION_SIZE - 1.0)

func _sync_player_transform() -> void:
	if _player == null:
		return
	var s := OpenSROConstants.WORLD_TO_GODOT
	_player.position = Vector3(_sro_x * s, _sro_y * s, _sro_z * s)
	_player.rotation.y = lerp_angle(_player.rotation.y, -_heading_rad + PI * 0.5, minf(1.0, get_process_delta_time() * 12.0))


func _update_camera_transform() -> void:
	if _camera_pivot == null or _camera == null or _player == null:
		return
	_camera_pivot.position = _player.position + Vector3(0.0, 1.5, 0.0)
	_camera_pivot.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)
	_camera.position = Vector3(0.0, 0.0, _cam_dist)


func _on_npc_selected(result: Dictionary) -> void:
	if _game_hud == null: return
	if result.has("error"):
		_game_hud.add_chat({"sender":"System","text":"NPC selection refused"})
		return
	var gid := int(result.get("gid",0))
	var npc_name := _npcs.actor_name(gid)
	if not npc_name.is_empty(): _game_hud.show_npc(npc_name)

func _send_chat(text: String) -> void:
	if session == null or preview_mode or session.ws.send_all_chat(text) != OK:
		_game_hud.add_chat({"sender":"System","text":"Chat unavailable"})

func _on_chat(line: Dictionary) -> void:
	if _game_hud != null and str(line.get("sender","")) != _char_name:
		_game_hud.add_chat(line)

func _on_vitals(v: Dictionary) -> void:
	if bool(v.get("base", false)):
		_max_hp = maxi(1, int(v.get("maxHp", _max_hp)))
		_max_mp = maxi(1, int(v.get("maxMp", _max_mp)))
	elif int(v.get("gid", -1)) == session.local_gid:
		_hp = int(v.get("hp", _hp))
		_mp = int(v.get("mp", _mp))
	_update_hud()

func _on_movement_receipt(receipt: Dictionary) -> void:
	if bool(receipt.get("accepted", false)):
		_move_acks_ok += 1
		var world: Variant = receipt.get("world", null)
		if typeof(world) == TYPE_DICTIONARY:
			var sp: Variant = world.get("spawn", null)
			if typeof(sp) == TYPE_DICTIONARY:
				var previous_region := _region_id
				_region_id = int(sp.get("regionId", _region_id))
				_sro_x = float(sp.get("x", _sro_x))
				_sro_y = float(sp.get("y", _sro_y))
				_sro_z = float(sp.get("z", _sro_z))
				if previous_region != _region_id:
					_region_loader.load_region(_region_id)
				_last_move_msg = "ACK ok#%d" % _move_acks_ok
	else:
		_move_acks_err += 1
		_last_move_msg = "ACK rejected: %s" % str(receipt.get("error", "denied"))


func _on_native_movement(mv: Dictionary) -> void:
	if session == null:
		return
	if int(mv.get("gid", 0)) == session.local_gid and bool(mv.get("sourced", false)):
		var f: Dictionary = mv.get("from", {})
		var previous_region := _region_id
		_region_id = int(f.get("regionId", _region_id))
		_sro_x = float(f.get("x", _sro_x))
		_sro_y = float(f.get("y", _sro_y))
		_sro_z = float(f.get("z", _sro_z))
		if previous_region != _region_id: _region_loader.load_region(_region_id)


func _update_hud() -> void:
	var state := {"name": _char_name, "level": _char_level,
		"hp": _hp, "maxHp": _max_hp, "mp": _mp, "maxMp": _max_mp,
		"regionId": _region_id, "x": _sro_x, "z": _sro_z,
		"modelCodename": _model_codename, "items": _model_items, "inventory": _inventory,
		"expPercent": _exp_percent,
		"status": ("Offline preview" if preview_mode else "") if _has_real_terrain else _terrain_status}
	if _game_hud != null:
		_game_hud.update_state(state)
	if _original_top_hud != null:
		_original_top_hud.set("cname", _char_name)
		_original_top_hud.set("level", _char_level)
		_original_top_hud.set("hp", float(_hp))
		_original_top_hud.set("max_hp", float(_max_hp))
		_original_top_hud.set("mp", float(_mp))
		_original_top_hud.set("max_mp", float(_max_mp))
		_original_top_hud.queue_redraw()
