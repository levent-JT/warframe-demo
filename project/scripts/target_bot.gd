class_name TargetBot
extends Node3D

# High-Resolution Genshin Impact Anime Character Target (Keqing 刻晴 / Nahida 纳西妲):
# - Uses authentic MiHoYo HD meshes + Genshin Cel-Shading shaders (zero placeholder cubes!)
# - Zero per-frame / per-shot memory allocations (pooled 3D damage popups & uniform hit-flash!)
# - Exact Headshot (2.0x CRIT) & Body hitboxes matched to Keqing (1.61m) & Nahida (1.35m)

@export var max_hp: float = 120.0
var hp: float = 120.0
var alive: bool = true
var char_kind: String = "keqing"

var patrol_axis: Vector3 = Vector3.ZERO
var patrol_distance: float = 0.0
var patrol_speed: float = 0.0
var _patrol_phase: float = 0.0
var _origin_pos: Vector3 = Vector3.ZERO
var _idle_phase: float = 0.0

var _respawn_timer: float = 0.0
var _flash_timer: float = 0.0
var _knock_rot: Vector3 = Vector3.ZERO
var _knock_vel: Vector3 = Vector3.ZERO

var _visual_root: Node3D
var _keqing_mats: Array[ShaderMaterial] = []
var _nahida_meshes: Array[MeshInstance3D] = []
var _hp_bar_fill: MeshInstance3D
var _body_col: CollisionShape3D
var _head_col: CollisionShape3D
var _dmg_pool: Array[Dictionary] = []
var _next_dmg_idx: int = 0
var _face_mats: Array[ShaderMaterial] = []
var _rig: Skeleton3D
var _bones := PackedInt32Array()
var _rest: Array[Quaternion] = []
var _axes: Array[Quaternion] = []
var _arm_drop := Vector2.ZERO
var _legs: Array[CollisionShape3D] = []
var _bar: MeshInstance3D
var _gaze := 0.0
var _step := 0.0
var _flinch := 0.0
var _crit_kick := 0.0
var _head_delta := Vector3.ZERO
var _rig_to_model := Transform3D.IDENTITY
const JOINTS := ["Spine2", "Head", "L UpperArm", "R UpperArm", "L Forearm", "R Forearm",
	"L Thigh", "R Thigh", "L Calf", "R Calf", "L Foot", "R Foot"]

static var _numbers := PackedStringArray()
static var _crits := PackedStringArray()
static var _shared_flash_mat: StandardMaterial3D
static var _keqing_toon_shader: Shader

func setup(kind: String, char_scene: PackedScene, ui_font: Font = null, p_axis: Vector3 = Vector3.ZERO, p_dist: float = 0.0, p_speed: float = 0.0) -> void:
	char_kind = kind
	_origin_pos = position
	patrol_axis = p_axis.normalized() if p_axis.length_squared() > 0.001 else Vector3.ZERO
	patrol_distance = p_dist
	patrol_speed = p_speed
	_patrol_phase = randf() * TAU
	_idle_phase = randf() * TAU

	if _shared_flash_mat == null:
		for n in 361:
			_numbers.append(str(n))
			_crits.append(str(n) + "!")
		_shared_flash_mat = StandardMaterial3D.new()
		_shared_flash_mat.albedo_color = Color(1.0, 0.72, 0.36, 0.55)
		_shared_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_flash_mat.emission_enabled = true
		_shared_flash_mat.emission = Color(1.0, 0.55, 0.16)
		_shared_flash_mat.emission_energy_multiplier = 1.6
		_shared_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	if _keqing_toon_shader == null:
		_keqing_toon_shader = load("res://shaders/keqing_toon.gdshader") as Shader

	var is_nahida := kind == "nahida"
	var body_h := 0.50 if is_nahida else 0.62
	var body_r := 0.119 if is_nahida else 0.146
	var head_y := 1.153 if is_nahida else 1.376
	var head_r := 0.132 if is_nahida else 0.124
	var bar_y := 1.62 if is_nahida else 1.92

	# Body Hitbox (Layer 2)
	var body_static := StaticBody3D.new()
	body_static.collision_layer = 2
	body_static.collision_mask = 0
	body_static.set_meta("bot", self)
	body_static.set_meta("is_head", false)
	_body_col = CollisionShape3D.new()
	var bcap := CapsuleShape3D.new()
	bcap.radius = body_r
	bcap.height = body_h
	_body_col.shape = bcap
	_body_col.position = Vector3(0.0, 0.788 if is_nahida else 0.958, 0.0)
	body_static.add_child(_body_col)
	add_child(body_static)
	for i in 2:
		var leg := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.066 if is_nahida else 0.074
		capsule.height = 0.677 if is_nahida else 0.812
		leg.shape = capsule
		body_static.add_child(leg)
		_legs.append(leg)

	# Headshot Hitbox (Layer 2)
	var head_static := StaticBody3D.new()
	head_static.collision_layer = 2
	head_static.collision_mask = 0
	head_static.set_meta("bot", self)
	head_static.set_meta("is_head", true)
	_head_col = CollisionShape3D.new()
	var hsph := SphereShape3D.new()
	hsph.radius = head_r
	_head_col.shape = hsph
	_head_col.position = Vector3(0.0, head_y, 0.0)
	head_static.add_child(_head_col)
	add_child(head_static)

	_visual_root = Node3D.new()
	add_child(_visual_root)

	if char_scene:
		var inst := char_scene.instantiate()
		_visual_root.add_child(inst)
		if is_nahida:
			# Nahida from DearIcer/nahida-render comes pre-wired with full 1:1 Genshin cel shaders & outlines!
			_collect_nahida_meshes(inst)
			_rig = inst.get_node_or_null("Model/Avatar_Loli_Catalyst_Nahida_Manekin/Skeleton3D") as Skeleton3D
			if _rig:
				_bind_pose()
		else:
			# Upgrade Keqing's GLB materials onto crisp Genshin Cel Shader with uniform hit-flash!
			_apply_keqing_cel_shader(inst)

	# Clean overhead nameplate + HP bar
	var bar_bg := MeshInstance3D.new()
	_bar = bar_bg
	var bg_m := BoxMesh.new(); bg_m.size = Vector3(0.68, 0.048, 0.025)
	bar_bg.mesh = bg_m
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.08, 0.10, 0.14); dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bar_bg.material_override = dark
	bar_bg.position = Vector3(0.0, bar_y, 0.0)
	_visual_root.add_child(bar_bg)

	_hp_bar_fill = MeshInstance3D.new()
	var fm := BoxMesh.new(); fm.size = Vector3(0.64, 0.036, 0.032)
	_hp_bar_fill.mesh = fm
	var hp_mat := StandardMaterial3D.new()
	hp_mat.albedo_color = Color(0.46, 0.92, 0.42) if is_nahida else Color(0.76, 0.52, 1.0)
	hp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hp_bar_fill.material_override = hp_mat
	_hp_bar_fill.position = Vector3(0.0, bar_y, 0.0)
	_visual_root.add_child(_hp_bar_fill)

	# Pre-allocate 6 reusable 3D damage popups (ZERO runtime Label3D allocations!)
	for i in 6:
		var lbl := Label3D.new()
		if ui_font:
			lbl.font = ui_font
		lbl.pixel_size = 0.0041
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.outline_size = 6
		lbl.outline_modulate = Color(0.04, 0.06, 0.09, 0.92)
		lbl.visible = false
		add_child(lbl)
		_dmg_pool.append({"node": lbl, "life": 0.0, "max_life": 0.60, "vy": 1.4})

func _collect_nahida_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		_nahida_meshes.append(mesh)
		# The imported face updater writes direction each frame. Isolate each bot's SDF.
		if mesh.name == &"Face" or mesh.name == &"Face_Eye" or mesh.name == &"Brow":
			for s in mesh.mesh.get_surface_count():
				var src := mesh.get_active_material(s) as ShaderMaterial
				if src:
					var local := src.duplicate() as ShaderMaterial
					mesh.set_surface_override_material(s, local)
					_face_mats.append(local)
	for child in node.get_children():
		_collect_nahida_meshes(child)

func _apply_keqing_cel_shader(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				var orig := mi.get_active_material(s)
				if orig is StandardMaterial3D and _keqing_toon_shader:
					var std := orig as StandardMaterial3D
					var sm := ShaderMaterial.new()
					sm.shader = _keqing_toon_shader
					sm.set_shader_parameter(&"face", s < 8)
					sm.set_shader_parameter(&"hair", s == 8 or s == 9)
					if std.albedo_texture:
						sm.set_shader_parameter(&"albedo_tex", std.albedo_texture)
					var scissor := std.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
					sm.set_shader_parameter(&"use_alpha_scissor", scissor)
					sm.set_shader_parameter(&"alpha_cutoff", 0.42)
					mi.set_surface_override_material(s, sm)
					_keqing_mats.append(sm)
	for child in node.get_children():
		_apply_keqing_cel_shader(child)

func take_damage(amount: float, hit_dir: Vector3, force: float = 5.0, is_crit: bool = false, hit_world_pos: Vector3 = Vector3.ZERO) -> bool:
	if not alive:
		return false
	hp = maxf(0.0, hp - amount)
	_flash_timer = 0.066
	_flinch = 1.0
	_crit_kick = 1.0 if is_crit else _crit_kick
	_set_hit_flash(true)
	_knock_vel.x += hit_dir.z * force * 0.36
	_knock_vel.z -= hit_dir.x * force * 0.36
	_knock_vel = _knock_vel.limit_length(3.0)

	_hp_bar_fill.scale.x = clampf(hp / max_hp, 0.001, 1.0)
	var pop_pos := (hit_world_pos - global_position) if hit_world_pos != Vector3.ZERO else Vector3(0, 1.45 if is_crit else 1.05, 0)
	_trigger_damage_popup(int(roundf(amount)), is_crit, pop_pos)

	if hp <= 0.0:
		alive = false
		_respawn_timer = 3.5
		_bar.visible = false
		_hp_bar_fill.visible = false
		_collision_enabled(false)
		return true
	return false

func _set_hit_flash(active: bool) -> void:
	if char_kind == "keqing":
		var v := 0.65 if active else 0.0
		for sm in _keqing_mats:
			sm.set_shader_parameter(&"flash_amount", v)
	else:
		var mat_ov: Material = _shared_flash_mat if active else null
		for mi in _nahida_meshes:
			mi.material_overlay = mat_ov

func _trigger_damage_popup(dmg: int, is_crit: bool, local_pos: Vector3) -> void:
	var slot: Dictionary = _dmg_pool[_next_dmg_idx]
	_next_dmg_idx = (_next_dmg_idx + 1) % _dmg_pool.size()
	var lbl: Label3D = slot["node"]
	lbl.text = _crits[dmg] if is_crit else _numbers[dmg]
	lbl.font_size = 54 if is_crit else 38
	lbl.modulate = Color(1.0, 0.30, 0.16, 1.0) if is_crit else Color(0.98, 0.90, 0.48, 1.0)
	lbl.position = local_pos + Vector3(randf_range(-0.18, 0.18), 0.16, randf_range(-0.18, 0.18))
	lbl.visible = true
	slot["life"] = 0.62
	slot["max_life"] = 0.62
	slot["vy"] = 1.65 if is_crit else 1.2

func _process(delta: float) -> void:
	# Update pooled 3D damage popups (zero GC / zero allocation!)
	for slot in _dmg_pool:
		var life := float(slot["life"])
		if life <= 0.0:
			continue
		life -= delta
		slot["life"] = life
		var lbl: Label3D = slot["node"]
		if life <= 0.0:
			lbl.visible = false
			continue
		lbl.position.y += float(slot["vy"]) * delta
		slot["vy"] = float(slot["vy"]) * maxf(0.0, 1.0 - 2.8 * delta)
		lbl.modulate.a = clampf(life / float(slot["max_life"]) * 1.4, 0.0, 1.0)

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			_set_hit_flash(false)

	if not alive:
		_respawn_timer = maxf(0.0, _respawn_timer - delta)
		var fall := smoothstep(0.0, 0.52, 3.5 - _respawn_timer)
		var rise := 1.0 - smoothstep(0.0, 0.38, _respawn_timer)
		var amount := 1.0 - fall + rise
		_visual_root.visible = amount > 0.001
		_visual_root.scale = Vector3.ONE * maxf(0.001, amount)
		_visual_root.position.y = -0.32 * (1.0 - amount)
		_visual_root.rotation.x = -0.38 * fall * (1.0 - rise)
		if _respawn_timer > 0.0:
			return
		alive = true
		hp = max_hp
		_hp_bar_fill.scale.x = 1.0
		_hp_bar_fill.visible = true
		_bar.visible = true
		_knock_rot = Vector3.ZERO
		_knock_vel = Vector3.ZERO
		_flinch = 0.0
		_crit_kick = 0.0
		_collision_enabled(true)

	_idle_phase += delta * 2.2
	var breath := sin(_idle_phase)
	var travel := 0.0
	if patrol_distance > 0.1:
		_patrol_phase += patrol_speed / maxf(1.0, patrol_distance) * delta
		position = _origin_pos + patrol_axis * (sin(_patrol_phase) * patrol_distance)
		travel = cos(_patrol_phase)
	_step += delta * absf(travel) * patrol_speed * 4.6
	var stride := sin(_step) * travel
	var camera := get_viewport().get_camera_3d()
	if camera:
		var toward := camera.global_position - global_position
		var look := clampf(atan2(toward.x, maxf(0.5, toward.z)), -0.49, 0.49)
		_gaze = lerpf(_gaze, look, 1.0 - exp(-4.2 * delta))

	# Damped angular impulse, about the hips instead of the feet.
	var t := minf(0.05, delta)
	var slope := _knock_vel + 12.0 * _knock_rot
	_knock_rot = (_knock_rot + slope * t) * exp(-12.0 * t)
	_knock_vel = (_knock_vel - slope * 12.0 * t) * exp(-12.0 * t)
	_flinch *= exp(-10.0 * delta)
	_crit_kick *= exp(-8.0 * delta)
	_visual_root.rotation = Vector3(_knock_rot.x, travel * 0.28 + _gaze * 0.27, _knock_rot.z - travel * 0.048)
	var pivot := Vector3.UP * 0.69
	_visual_root.position = pivot - _visual_root.basis * pivot + Vector3.UP * (0.012 * absf(stride))
	var gaze := _gaze * 0.65 - travel * 0.16
	var tilt := breath * 0.027 + _crit_kick * 0.20
	if _rig:
		_pose_skeleton(breath, stride, gaze, tilt)
	else:
		var pose := Vector4(breath, stride, gaze, tilt)
		for sm in _keqing_mats:
			sm.set_shader_parameter(&"pose", pose)
		_match_keqing(breath, stride)

func _collision_enabled(enabled: bool) -> void:
	_body_col.disabled = not enabled
	_head_col.disabled = not enabled
	for leg in _legs:
		leg.disabled = not enabled

func _bind_pose() -> void:
	var part: Node3D = _rig
	while part != _visual_root:
		_rig_to_model = part.transform * _rig_to_model
		part = part.get_parent() as Node3D
	for joint in JOINTS:
		var id := _rig.find_bone("Bip001 " + joint)
		if id < 0:
			push_warning("Missing pose joint " + joint)
			_rig = null
			return
		_bones.append(id)
		_rest.append(_rig.get_bone_rest(id).basis.orthonormalized().get_rotation_quaternion())
		_axes.append(_rig.get_bone_global_rest(id).basis.orthonormalized().get_rotation_quaternion())
	for i in 2:
		var arm := _rig.get_bone_global_rest(_bones[4+i]).origin - _rig.get_bone_global_rest(_bones[2+i]).origin
		_arm_drop[i] = atan2(absf(arm.x), -arm.y) - 0.30
	_head_delta = _rig_to_model.affine_inverse() * Vector3(0, 1.153, 0.016) - _rig.get_bone_global_rest(_bones[1]).origin

func _bend(i: int, angles: Vector3) -> void:
	# Convert model-axis rotation through the imported FBX rest orientation.
	var q := _axes[i]
	_rig.set_bone_pose_rotation(_bones[i], _rest[i] * q.inverse() * Quaternion.from_euler(angles) * q)

func _joint(i: int) -> Vector3:
	return to_local(_rig.to_global(_rig.get_bone_global_pose(_bones[i]).origin))

func _pose_skeleton(breath: float, stride: float, gaze: float, tilt: float) -> void:
	_bend(0, Vector3(0.024 * breath - 0.105 * _flinch, -0.09 * stride, 0.014 * breath))
	_bend(1, Vector3(-0.032 * breath - 0.14 * _crit_kick, gaze, tilt))
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var swing := side * stride
		_bend(2+i, Vector3(0.12 + swing * 0.36, 0, side * (-_arm_drop[i] + 0.035 * breath + 0.08 * _flinch)))
		_bend(4+i, Vector3(-0.42 - 0.10 * swing, side * 0.12, -side * 0.09))
		_bend(6+i, Vector3(-0.17 * swing - 0.12 * absf(swing), 0, 0.28 * stride))
		_bend(8+i, Vector3(maxf(0.0, swing) * 0.34, 0, 0))
		_bend(10+i, Vector3(-0.08 * swing, 0, -0.28 * stride))
	var head := _rig.get_bone_global_pose(_bones[1])
	var twist := head.basis.orthonormalized().get_rotation_quaternion() * _axes[1].inverse()
	_head_col.position = to_local(_rig.to_global(head.origin + twist * _head_delta))
	var facing := (_rig.global_basis * head.basis.y).normalized()
	for mat in _face_mats:
		mat.set_shader_parameter(&"face_direction", facing)
	_fit_capsule(_body_col, (_joint(6) + _joint(7)) * 0.5, _joint(0) + Vector3.UP * 0.046)
	for i in 2:
		_fit_capsule(_legs[i], _joint(10+i), _joint(6+i))

func _match_keqing(breath: float, stride: float) -> void:
	var xf := _visual_root.transform
	_head_col.position = xf * Vector3(0, 1.376 + breath * 0.008, 0.018)
	_fit_capsule(_body_col, xf * Vector3(0, 0.794, 0.012), xf * Vector3(0, 1.115 + breath * 0.006, 0.012))
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var ankle := Vector3(side * 0.078 + stride * 0.128, 0.074 + maxf(0.0, stride * side) * 0.069, 0.027 + stride * side * 0.044)
		_fit_capsule(_legs[i], xf * ankle, xf * Vector3(side * 0.07, 0.745, 0.018))

func _fit_capsule(col: CollisionShape3D, base: Vector3, top: Vector3) -> void:
	var shape := col.shape as CapsuleShape3D
	var axis := top - base
	col.position = (top + base) * 0.5
	col.basis = Basis(Quaternion(Vector3.UP, axis.normalized()))
	var height := axis.length() + 2.0 * shape.radius
	if absf(shape.height - height) > 0.001:
		shape.height = height
