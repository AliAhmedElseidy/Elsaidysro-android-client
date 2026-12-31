class_name OpenSROEntityAvatar
extends Node3D

## Stylized 3D player/entity avatar for OpenSRO native Android client.
## Renders without proprietary external textures; supports smooth idle/walk animation.

var _body_pivot: Node3D
var _left_leg: MeshInstance3D
var _right_leg: MeshInstance3D
var _left_arm: MeshInstance3D
var _right_arm: MeshInstance3D
var _name_label: Label3D
var _walk_phase: float = 0.0
var is_moving: bool = false


func _init(display_name: String = "Player", level: int = 1, is_local: bool = true) -> void:
	name = "Avatar_" + display_name
	_build_mesh(display_name, level, is_local)


func _mat(color: Color, rough: float = 0.65, metal: float = 0.15) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


func _build_mesh(display_name: String, level: int, is_local: bool) -> void:
	var primary := Color(0.86, 0.68, 0.28) if is_local else Color(0.32, 0.62, 0.88)
	var cloth := Color(0.18, 0.24, 0.36) if is_local else Color(0.28, 0.18, 0.20)
	var skin := Color(0.88, 0.72, 0.56)

	# Ground ring for crisp spatial readability
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.48
	torus.outer_radius = 0.56
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.04, 0.0)
	ring.material_override = _mat(primary, 0.4, 0.3)
	add_child(ring)

	_body_pivot = Node3D.new()
	add_child(_body_pivot)

	# Legs
	var leg_mesh := CapsuleMesh.new()
	leg_mesh.radius = 0.12
	leg_mesh.height = 0.72
	_left_leg = MeshInstance3D.new()
	_left_leg.mesh = leg_mesh
	_left_leg.position = Vector3(-0.16, 0.42, 0.0)
	_left_leg.material_override = _mat(cloth)
	_body_pivot.add_child(_left_leg)

	_right_leg = MeshInstance3D.new()
	_right_leg.mesh = leg_mesh
	_right_leg.position = Vector3(0.16, 0.42, 0.0)
	_right_leg.material_override = _mat(cloth)
	_body_pivot.add_child(_right_leg)

	# Torso (armor)
	var torso := MeshInstance3D.new()
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.26
	torso_mesh.height = 0.76
	torso.mesh = torso_mesh
	torso.position = Vector3(0.0, 1.04, 0.0)
	torso.material_override = _mat(cloth, 0.55, 0.25)
	_body_pivot.add_child(torso)

	# Chest emblem / sash
	var sash := MeshInstance3D.new()
	var sash_box := BoxMesh.new()
	sash_box.size = Vector3(0.56, 0.16, 0.42)
	sash.mesh = sash_box
	sash.position = Vector3(0.0, 1.02, 0.0)
	sash.material_override = _mat(primary, 0.38, 0.55)
	_body_pivot.add_child(sash)

	# Shoulders
	for side in [-1.0, 1.0]:
		var sh := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.15
		sm.height = 0.26
		sh.mesh = sm
		sh.position = Vector3(side * 0.34, 1.28, 0.0)
		sh.material_override = _mat(primary, 0.35, 0.65)
		_body_pivot.add_child(sh)

	# Arms
	var arm_mesh := CapsuleMesh.new()
	arm_mesh.radius = 0.09
	arm_mesh.height = 0.56
	_left_arm = MeshInstance3D.new()
	_left_arm.mesh = arm_mesh
	_left_arm.position = Vector3(-0.36, 0.96, 0.0)
	_left_arm.material_override = _mat(cloth)
	_body_pivot.add_child(_left_arm)

	_right_arm = MeshInstance3D.new()
	_right_arm.mesh = arm_mesh
	_right_arm.position = Vector3(0.36, 0.96, 0.0)
	_right_arm.material_override = _mat(cloth)
	_body_pivot.add_child(_right_arm)

	# Stylized blade on right hand (facing indicator)
	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.10, 1.15)
	blade.mesh = bm
	blade.position = Vector3(0.0, -0.18, 0.56)
	blade.material_override = _mat(Color(0.82, 0.86, 0.92), 0.25, 0.85)
	_right_arm.add_child(blade)

	# Head
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.21
	hm.height = 0.44
	head.mesh = hm
	head.position = Vector3(0.0, 1.62, 0.0)
	head.material_override = _mat(skin, 0.72, 0.05)
	_body_pivot.add_child(head)

	# Floating nameplate
	_name_label = Label3D.new()
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.position = Vector3(0.0, 2.25, 0.0)
	_name_label.pixel_size = 0.008
	_name_label.font_size = 34
	_name_label.outline_size = 8
	_name_label.modulate = primary if is_local else Color.WHITE
	_name_label.text = "%s [Lv.%d]" % [display_name, OpenSROConstants.clamp_level(level)]
	add_child(_name_label)


func set_character_label(display_name: String, level: int) -> void:
	if _name_label != null:
		_name_label.text = "%s [Lv.%d]" % [display_name, OpenSROConstants.clamp_level(level)]


func _process(delta: float) -> void:
	if _body_pivot == null:
		return
	if is_moving:
		_walk_phase += delta * 10.5
		var swing := sin(_walk_phase) * 0.55
		_left_leg.rotation.x = swing
		_right_leg.rotation.x = -swing
		_left_arm.rotation.x = -swing * 0.75
		_right_arm.rotation.x = swing * 0.55
		_body_pivot.position.y = absf(sin(_walk_phase)) * 0.06
	else:
		_walk_phase += delta * 2.0
		_left_leg.rotation.x = lerpf(_left_leg.rotation.x, 0.0, minf(1.0, delta * 10.0))
		_right_leg.rotation.x = lerpf(_right_leg.rotation.x, 0.0, minf(1.0, delta * 10.0))
		_left_arm.rotation.x = lerpf(_left_arm.rotation.x, 0.0, minf(1.0, delta * 10.0))
		_right_arm.rotation.x = lerpf(_right_arm.rotation.x, 0.0, minf(1.0, delta * 10.0))
		_body_pivot.position.y = sin(_walk_phase) * 0.015
