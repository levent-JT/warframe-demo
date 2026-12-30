class_name CharacterAnimator
extends RefCounted

var _rng := RandomNumberGenerator.new()

# Procedural animation, Skeleton3D / vertex-shader posing, camera gaze tracking,
# contrapposto idle stance, critically-damped hit knockback, stagger impulse,
# and live hitbox capsule synchronization.

const JOINTS := [
	"Spine2", "Head", "L UpperArm", "R UpperArm", "L Forearm", "R Forearm",
	"L Thigh", "R Thigh", "L Calf", "R Calf", "L Foot", "R Foot"
]
const AUX_JOINTS := ["Spine1", "Neck", "L Hand", "R Hand"]

var _owner_bot: Node3D
var _visual_rig: CharacterVisualRig
var _body_col: CollisionShape3D
var _head_col: CollisionShape3D
var _legs: Array[CollisionShape3D] = []
var _head_rest: Vector3
var _head_to_body: float
var _hip_y: float
var _leg_radius: float
var _ankle_to_center: float
var _model_scale: float

var _rig: Skeleton3D
var _bones := PackedInt32Array()
var _rest: Array[Quaternion] = []
var _axes: Array[Quaternion] = []
var _aux_bones := PackedInt32Array()
var _aux_rest: Array[Quaternion] = []
var _aux_axes: Array[Quaternion] = []
var _arm_drop := Vector2.ZERO
var _head_delta := Vector3.ZERO
var _rig_to_model := Transform3D.IDENTITY

var _idle_phase: float = 0.0
var _anim_time: float = 0.0
var _step: float = 0.0
var _gaze: float = 0.0
var _flinch: float = 0.0
var _crit_kick: float = 0.0
var _knock_rot := Vector3.ZERO
var _knock_vel := Vector3.ZERO
var _pivot_y: float = 0.69
var _stance_spread: float
var _is_nahida: bool = false
var _uses_shader_pose: bool

func setup(
	owner_bot: Node3D,
	visual_rig: CharacterVisualRig,
	spec: Dictionary,
	body_col: CollisionShape3D,
	head_col: CollisionShape3D,
	legs: Array[CollisionShape3D]
) -> void:
	_owner_bot = owner_bot
	_visual_rig = visual_rig
	_body_col = body_col
	_head_col = head_col
	_legs = legs
	_head_rest = head_col.position
	_head_to_body = float(spec.head_y) - float(spec.body_y)
	_hip_y = float(spec.hip_y)
	_leg_radius = float(spec.leg_radius)
	_ankle_to_center = float(spec.leg_height) * 0.5 - _leg_radius
	_model_scale = float(spec.get("model_scale", 1.0))
	_pivot_y = float(spec.get("pivot_y", 0.69))
	_stance_spread = float(spec.stance_spread)
	var shader_mode := str(spec.get("shader_mode", "keqing_glb"))
	_is_nahida = shader_mode == "nahida_fbx"
	_uses_shader_pose = shader_mode == "keqing_glb"
	_idle_phase = _rng.randf() * TAU
	_anim_time = _rng.randf() * 10.0

	_rig = visual_rig.skeleton
	if _rig:
		_bind_skeleton_pose()

func apply_impulse(hit_dir: Vector3, force: float, is_crit: bool) -> void:
	_flinch = 1.0
	if is_crit:
		_crit_kick = 1.0
	_knock_vel.x += hit_dir.z * force * 0.36
	_knock_vel.z -= hit_dir.x * force * 0.36
	_knock_vel = _knock_vel.limit_length(3.0)

func reset_state() -> void:
	_knock_rot = Vector3.ZERO
	_knock_vel = Vector3.ZERO
	_flinch = 0.0
	_crit_kick = 0.0

func update(delta: float, travel: float, patrol_speed: float, camera: Camera3D) -> void:
	_anim_time += delta
	_idle_phase += delta * 2.15
	var breath := sin(_idle_phase)
	var sway := sin(_idle_phase * 0.5)

	_step += delta * absf(travel) * patrol_speed * 4.6
	var stride := sin(_step) * travel

	if camera:
		var toward := camera.global_position - _owner_bot.global_position
		var look := clampf(atan2(toward.x, maxf(0.5, toward.z)), -0.54, 0.54)
		_gaze = lerpf(_gaze, look, 1.0 - exp(-5.4 * delta))

	# Critically-damped angular recoil about the hip pivot (feet stay grounded!)
	var t := minf(0.05, delta)
	var slope := _knock_vel + 12.0 * _knock_rot
	_knock_rot = (_knock_rot + slope * t) * exp(-12.0 * t)
	_knock_vel = (_knock_vel - slope * 12.0 * t) * exp(-12.0 * t)
	_flinch *= exp(-9.2 * delta)
	_crit_kick *= exp(-7.2 * delta)

	var vroot := _visual_rig.visual_root
	var idle_w := clampf(1.0 - absf(travel) * 2.4, 0.0, 1.0)
	var idle_yaw := sway * 0.045 * idle_w
	vroot.rotation = Vector3(
		_knock_rot.x - _flinch * 0.048,
		travel * 0.28 + _gaze * 0.28 + idle_yaw,
		_knock_rot.z - travel * 0.052 + sway * 0.015 * idle_w
	)
	var pivot := Vector3.UP * _pivot_y
	var shift_x := (0.012 * sway * idle_w) if _is_nahida else 0.0
	vroot.position = pivot - vroot.basis * pivot + Vector3(shift_x, 0.013 * absf(stride), 0.0)

	var head_yaw := _gaze * 0.68 - travel * 0.15
	var curiosity := sin(_anim_time * 0.68 + _idle_phase * 0.12) * 0.044 * idle_w
	var head_tilt := breath * 0.024 + sway * 0.018 + curiosity + _crit_kick * 0.20

	if _rig:
		_pose_skeleton(breath, sway, stride, idle_w, head_yaw, head_tilt)
	else:
		if _uses_shader_pose:
			var pose := Vector4(breath, stride, head_yaw, head_tilt)
			var pose2 := Vector4(_anim_time, _flinch, _crit_kick, travel * clampf(patrol_speed / 3.0, 0.0, 1.5))
			_visual_rig.set_pose_uniforms(pose, pose2)
		_sync_root_hitboxes(breath, stride)

	var foot_uv := 0.14 if not _is_nahida else 0.12
	_visual_rig.update_contact_shadow(stride, foot_uv, 1.0)

func _bind_skeleton_pose() -> void:
	var part: Node3D = _rig
	var vroot := _visual_rig.visual_root
	while part != null and part != vroot:
		_rig_to_model = part.transform * _rig_to_model
		part = part.get_parent() as Node3D

	for joint: String in JOINTS:
		var id := _rig.find_bone("Bip001 " + joint)
		if id < 0:
			push_warning("CharacterAnimator: missing pose joint " + joint)
			_rig = null
			return
		_bones.append(id)
		_rest.append(_rig.get_bone_rest(id).basis.orthonormalized().get_rotation_quaternion())
		_axes.append(_rig.get_bone_global_rest(id).basis.orthonormalized().get_rotation_quaternion())

	for aux: String in AUX_JOINTS:
		var aid := _rig.find_bone("Bip001 " + aux)
		_aux_bones.append(aid)
		if aid >= 0:
			_aux_rest.append(_rig.get_bone_rest(aid).basis.orthonormalized().get_rotation_quaternion())
			_aux_axes.append(_rig.get_bone_global_rest(aid).basis.orthonormalized().get_rotation_quaternion())
		else:
			_aux_rest.append(Quaternion.IDENTITY)
			_aux_axes.append(Quaternion.IDENTITY)

	for i: int in 2:
		var arm := _rig.get_bone_global_rest(_bones[4 + i]).origin - _rig.get_bone_global_rest(_bones[2 + i]).origin
		_arm_drop[i] = atan2(absf(arm.x), -arm.y) - 0.28
	_head_delta = _rig_to_model.affine_inverse() * _head_rest - _rig.get_bone_global_rest(_bones[1]).origin

func _bend(i: int, angles: Vector3) -> void:
	var q := _axes[i]
	_rig.set_bone_pose_rotation(_bones[i], _rest[i] * q.inverse() * Quaternion.from_euler(angles) * q)

func _bend_aux(i: int, angles: Vector3) -> void:
	if i >= _aux_bones.size() or _aux_bones[i] < 0:
		return
	var q := _aux_axes[i]
	_rig.set_bone_pose_rotation(_aux_bones[i], _aux_rest[i] * q.inverse() * Quaternion.from_euler(angles) * q)

func _joint(i: int) -> Vector3:
	return _owner_bot.to_local(_rig.to_global(_rig.get_bone_global_pose(_bones[i]).origin))

func _pose_skeleton(breath: float, sway: float, stride: float, idle_w: float, gaze: float, tilt: float) -> void:
	# Contrapposto weight shift when standing idle (blends cleanly into stride when moving)
	var contra := (0.55 + 0.45 * sway) * idle_w

	# 2-segment organic breathing rib lift + contrapposto balance + snappy upper-body body-shot flinch
	_bend_aux(0, Vector3(-0.018 * breath - 0.075 * _flinch, 0.024 * contra + sway * 0.018, 0.026 * contra + 0.010 * breath))
	_bend(0, Vector3(-0.030 * breath - 0.135 * _flinch, -0.095 * stride + sway * 0.026 - 0.016 * contra, -0.016 * contra + 0.014 * breath))

	# Smooth attentive gaze split across Neck (32%) + Head (68%), curiosity tilt & crisp chin-up headshot stagger
	var has_neck := _aux_bones.size() > 1 and _aux_bones[1] >= 0
	var head_share := 0.68 if has_neck else 1.0
	if has_neck:
		_bend_aux(1, Vector3(-0.015 * breath + 0.045 * _flinch - 0.10 * _crit_kick, gaze * 0.32, tilt * 0.32))
	_bend(1, Vector3(-0.026 * breath + 0.055 * _flinch - 0.22 * _crit_kick, gaze * head_share, tilt * head_share + 0.12 * _crit_kick))

	for i: int in 2:
		var side := 1.0 if i == 0 else -1.0
		var swing := side * stride
		var is_right := float(i)
		# Softer natural asymmetric bent-elbow idle posture (right hand poised slightly higher/inward)
		var asym_sh := lerpf(0.04, -0.08, is_right) * idle_w
		var el_base := lerpf(-0.44, -0.62, is_right * idle_w)
		_bend(2 + i, Vector3(0.11 + asym_sh + swing * 0.34 - _flinch * 0.11, side * 0.05 * idle_w, side * (-_arm_drop[i] - 0.035 + 0.036 * breath + 0.125 * _flinch)))
		_bend(4 + i, Vector3(el_base - 0.14 * swing + 0.045 * breath - 0.12 * _flinch, side * lerpf(0.15, 0.22, is_right * idle_w), -side * lerpf(0.08, 0.12, is_right * idle_w)))
		_bend_aux(2 + i, Vector3(0.10 + 0.04 * breath, 0.0, side * 0.08))

		# Subtle contrapposto leg stance when idle (left knee gently relaxed) + crisp agile stride
		var leg_relax := contra if i == 0 else -0.30 * contra
		_bend(6 + i, Vector3(-0.18 * swing - 0.12 * absf(swing) - 0.065 * leg_relax, 0.0, 0.26 * stride + 0.018 * contra))
		_bend(8 + i, Vector3(maxf(0.0, swing) * 0.35 + maxf(0.0, leg_relax) * 0.095, 0.0, 0.0))
		_bend(10 + i, Vector3(-0.08 * swing - 0.030 * maxf(0.0, leg_relax), 0.0, -0.26 * stride - 0.018 * contra))

	var head := _rig.get_bone_global_pose(_bones[1])
	var twist := head.basis.orthonormalized().get_rotation_quaternion() * _axes[1].inverse()
	_head_col.position = _owner_bot.to_local(_rig.to_global(head.origin + twist * _head_delta))
	var facing := (_rig.global_basis * head.basis.y).normalized()
	_visual_rig.set_face_direction(facing)

	var left_hip := _joint(6)
	var right_hip := _joint(7)
	_align_body((left_hip + right_hip) * 0.5)
	for i: int in 2:
		_align_leg(_legs[i], _joint(10 + i), left_hip if i == 0 else right_hip)

func _sync_root_hitboxes(breath: float, stride: float) -> void:
	var xf := _visual_rig.visual_root.transform
	# Mirror the shader's offsets in model space, then apply the uniform visual scale.
	var pose_scale := _model_scale if _uses_shader_pose else 0.0
	var offset := Vector3(0.0, breath * 0.008, -_flinch * 0.032) * pose_scale
	_head_col.position = xf * (_head_rest + offset)
	_align_body(xf * (Vector3.UP * _hip_y))
	for i: int in 2:
		var side := 1.0 if i == 0 else -1.0
		var step_x := stride * side
		var ankle := Vector3(side * _stance_spread, _leg_radius, 0.022)
		ankle += Vector3(stride * 0.132, maxf(0.0, step_x) * 0.072, side * 0.030 + step_x * 0.048) * pose_scale
		_align_leg(_legs[i], xf * ankle, xf * Vector3(side * _stance_spread, _hip_y, 0.0))

# The torso stays tangent to the head even during recoil. Joints supply only
# directions and anchors, never the dimensions of a combat shape.
func _align_body(hip: Vector3) -> void:
	var axis := (_head_col.position - hip).normalized()
	_body_col.position = _head_col.position - axis * _head_to_body
	_body_col.basis = Basis(Quaternion(Vector3.UP, axis))

func _align_leg(col: CollisionShape3D, ankle: Vector3, hip: Vector3) -> void:
	var axis := (hip - ankle).normalized()
	col.position = ankle + axis * _ankle_to_center
	col.basis = Basis(Quaternion(Vector3.UP, axis))
