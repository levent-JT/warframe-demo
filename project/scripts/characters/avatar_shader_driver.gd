class_name AvatarShaderDriver
extends RefCounted

# Owns per-frame GPU shader parameter updates for PlayableAvatar:
# - High-frequency aerodynamic silk/hair-tip micro-flutter (cloth_flutter)
# - All 16 per-instance garment-fit collision capsule endpoints & floor/weapon constraints
# - Facial expression blend, blinking, and dynamic face light-direction tracking.

const Layout = preload("res://scripts/characters/avatar_layout.gd")
const Fabric = preload("res://scripts/characters/fabric_motion.gd")
const Roster = preload("res://scripts/characters/roster.gd")

var focus: float = 0.0
var blink: float = 0.0

var _flutter_phase: float = 0.0
var _flutter_amp: float = 0.0
var _flutter_dir: Vector2 = Vector2(0.0, 1.0)
var _next_blink: float = 2.7


func reset() -> void:
	focus = 0.0
	blink = 0.0
	_flutter_amp = 0.0
	_flutter_phase = 0.0
	_flutter_dir = Vector2(0.0, 1.0)
	_next_blink = 2.7


func update_flutter(dt: float, velocity: Vector3, yaw: float, cloth: Fabric) -> void:
	var local_air: Vector3 = Basis(Vector3.UP, -yaw) * (cloth.world_wind - velocity)
	if cloth.xpbd and cloth.xpbd.has_active_gust():
		local_air += cloth.xpbd.gust_vel * 0.55
	var air_spd := local_air.length()
	var target_amp := smoothstep(1.2, 14.5, air_spd)
	_flutter_amp = lerpf(_flutter_amp, target_amp, 1.0 - exp(-10.0 * dt))
	_flutter_phase = fposmod(_flutter_phase + dt * (5.2 + _flutter_amp * 14.5), TAU * 64.0)
	var xz := Vector2(local_air.x, local_air.z)
	if xz.length_squared() > 0.04:
		_flutter_dir = _flutter_dir.lerp(xz.normalized(), 1.0 - exp(-12.0 * dt)).normalized()
	RenderingServer.global_shader_parameter_set(&"cloth_flutter", Vector4(_flutter_dir.x, _flutter_dir.y, _flutter_amp, _flutter_phase))


func push_surface_state(
	avatar_id: String,
	dt: float,
	global_xf: Transform3D,
	model: MeshInstance3D,
	profile: Layout,
	body: Array[Transform3D],
	obstacles,
	cloth,
	gun: MeshInstance3D,
	gun_id: String,
	hand_scale: float,
	floor_up: Vector3,
	ground: float,
	focus_target: float,
	acting_mats: Array[ShaderMaterial],
	face_mats: Array[ShaderMaterial]
) -> void:
	obstacles.sync(global_xf)
	var is_blade := WeaponSpecs.is_melee(gun_id)
	var tip: Vector3 = WeaponSpecs.get_melee_tip_offset(gun_id) if is_blade else WeaponSpecs.get_gun_spec(gun_id).muzzle_offset
	if is_blade and gun.has_meta(&"flex_tip"):
		tip = gun.get_meta(&"flex_tip")
	var muzzle := gun.transform * tip
	var clearance := (0.028 if is_blade else 0.063) * hand_scale
	model.set_instance_shader_parameter(&"weapon_tip", Vector4(muzzle.x, muzzle.y, muzzle.z, clearance))

	var left := body[3].origin
	var right := body[9].origin
	var knee_l := body[4].origin
	var knee_r := body[10].origin
	var radius := 0.091 if profile.small else 0.098
	_endpoint(model, &"ankle_a", body[5].origin, 0.070)
	_endpoint(model, &"ankle_b", body[11].origin, 0.070)
	_endpoint(model, &"spine_end", body[2].origin, 0.115 if profile.small else (0.118 if profile.wide_drape else 0.139))
	_endpoint(model, &"shoulder_a", body[6].origin, 0.073)
	_endpoint(model, &"shoulder_b", body[12].origin, 0.073)
	_endpoint(model, &"elbow_a", body[7].origin, 0.061)
	_endpoint(model, &"elbow_b", body[13].origin, 0.061)
	_endpoint(model, &"wrist_a", body[8].origin, 0.049)
	_endpoint(model, &"wrist_b", body[14].origin, 0.049)
	model.set_instance_shader_parameter(&"floor_axis", floor_up)
	model.set_instance_shader_parameter(&"outfit_left", Vector4(left.x, left.y, left.z, radius))
	model.set_instance_shader_parameter(&"outfit_right", Vector4(right.x, right.y, right.z, ground))

	var gaze := 0.0
	if avatar_id in Roster.CUSTOM:
		var phase := fmod(cloth.age, 8.3)
		gaze = 0.0022 * smoothstep(2.95, 3.06, phase) * (1.0 - smoothstep(3.25, 3.62, phase))
		gaze -= 0.0015 * smoothstep(4.23, 4.33, phase) * (1.0 - smoothstep(4.47, 4.86, phase))
		gaze *= (1.0 - smoothstep(0.3, 2.0, cloth.last_speed.length())) * (1.0 - focus)
	model.set_instance_shader_parameter(&"outfit_knee_r", Vector4(knee_r.x, knee_r.y, knee_r.z, gaze))

	var t: float = cloth.age - _next_blink
	blink = smoothstep(0.0, 0.069, t) * (1.0 - smoothstep(0.084, 0.188, t))
	if t > 0.20:
		_next_blink += 3.6 + sin(cloth.age * 1.71) * 0.76
	model.set_instance_shader_parameter(&"outfit_knee_l", Vector4(knee_l.x, knee_l.y, knee_l.z, blink * profile.scale * profile.head_scale))
	var lid := (body[2].basis * Layout.TURN).get_rotation_quaternion()
	model.set_instance_shader_parameter(&"outfit_lids", Vector4(lid.x, lid.y, lid.z, lid.w))

	if not acting_mats.is_empty():
		_update_expression(avatar_id, dt, profile, cloth, focus_target, acting_mats)
	var face_dir := -(global_xf.basis * body[2].basis.z)
	for mat: ShaderMaterial in face_mats:
		mat.set_shader_parameter("face_direction", face_dir)


func _update_expression(avatar_id: String, dt: float, profile: Layout, cloth, focus_target: float, acting_mats: Array[ShaderMaterial]) -> void:
	focus = lerpf(focus, focus_target, 1.0 - exp((-19.0 if focus_target > focus else -6.5) * dt))
	var phase := fmod(cloth.age, 8.3)
	var glance := smoothstep(2.74, 3.32, phase) * (1.0 - smoothstep(4.1, 5.12, phase))
	var rest := 1.0 - smoothstep(0.25, 3.9, cloth.last_speed.length())
	var ease := (1.0 - focus) * rest
	var smile := (0.72 if avatar_id == "aha" else 0.29) + glance * 0.46 + sin(cloth.age * 2.38) * 0.08
	var lift := ease * (0.19 + 0.54 * glance)
	var state := Vector4(smile * ease - 0.62 * focus, focus, lift, profile.scale * profile.head_scale)
	for mat: ShaderMaterial in acting_mats:
		mat.set_shader_parameter("expression", state)


static func _endpoint(model: MeshInstance3D, key: StringName, p: Vector3, radius: float) -> void:
	model.set_instance_shader_parameter(key, Vector4(p.x, p.y, p.z, radius))
