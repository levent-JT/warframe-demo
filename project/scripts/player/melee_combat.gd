class_name MeleeCombat
extends RefCounted

# 3-hit melee combo timing, slide spin attack, air slash, ground slam dive +
# landing shockwave, hitscan cone/radius melee hit check, and live slam landing preview.

const Feedback = preload("res://scripts/player/combat_feedback.gd")
var feedback := Feedback.new()
signal hit_confirmed(killed: bool, is_headshot: bool)
signal slam_shockwave_fx(pos: Vector3)
signal slam_preview_updated(visible: bool, world_pos: Vector3)

const COMBAT_CANCEL_NAMES := {
	"MELEE_1": "MELEE 1",
	"MELEE_2": "MELEE 2",
	"MELEE_3": "MELEE 3",
	"MELEE_SPIN": "SPIN ATTACK",
	"MELEE_AIR": "AIR SLASH",
	"MELEE_SLAM_DIVE": "SLAM DIVE",
	"MELEE_SLAM_RECOVERY": "SLAM RECOVERY",
}

var _probe := PhysicsShapeQueryParameters3D.new()
var _shape := CapsuleShape3D.new()
var _sight := PhysicsRayQueryParameters3D.new()
var _preview := false
var _blocked_until_release := false
var _body: CharacterBody3D
var _audio: TacticalAudio
var _cam_rig: PlayerCameraRig

var combat: String = "NONE"
var combat_timer: float = 0.0
var combat_duration: float = 0.0
var combat_hit_fired: bool = false
var melee_combo_step: int = 0
var melee_combo_reset_timer: float = 0.0
var melee_combo_count: int = 0
var slam_dive_dir: Vector3 = Vector3.DOWN
var started_this_tick: bool = false

func setup(body: CharacterBody3D, sfx: TacticalAudio, cam_rig: PlayerCameraRig) -> void:
	_body = body
	_shape.radius = ParkourMovement.PLAYER_RADIUS
	_probe.shape = _shape
	_probe.collision_mask = 1
	_probe.exclude = [body.get_rid()]
	_sight.collision_mask = 1
	_audio = sfx
	feedback.confirmed.connect(hit_confirmed.emit)
	_cam_rig = cam_rig

func _hide_preview() -> void:
	if _preview:
		slam_preview_updated.emit(false,Vector3.ZERO)
	_preview = false

func reset() -> void:
	_blocked_until_release = false
	_hide_preview()
	combat = "NONE"
	combat_timer = 0.0
	combat_duration = 0.0
	combat_hit_fired = false
	melee_combo_step = 0
	melee_combo_reset_timer = 0.0
	melee_combo_count = 0
	slam_dive_dir = Vector3.DOWN
	started_this_tick = false

func clear_started() -> void:
	started_this_tick = false

func cancel_combat_state() -> String:
	_blocked_until_release = combat == "MELEE_SLAM_DIVE"
	_hide_preview()
	slam_dive_dir = Vector3.DOWN
	var prev: String = str(COMBAT_CANCEL_NAMES.get(combat, combat))
	combat = "NONE"
	combat_timer = 0.0
	combat_duration = 0.0
	return prev

func tick_combo_timer(dt: float) -> void:
	melee_combo_reset_timer = maxf(0.0, melee_combo_reset_timer - dt)
	if melee_combo_reset_timer <= 0.0:
		melee_combo_step = 0
		melee_combo_count = 0

func can_start_melee() -> bool:
	if combat != "NONE":
		if combat == "MELEE_SLAM_DIVE":
			return false
		if combat_timer < combat_duration * 0.46:
			return false
	return true

func start_melee(
	wish_dir: Vector3,
	grounded: bool,
	locomotion: String,
	crouching: bool,
	clear_move_state_cb: Callable
) -> void:
	started_this_tick = true
	combat_hit_fired = false
	combat_timer = 0.0
	melee_combo_reset_timer = 0.90

	if clear_move_state_cb.is_valid():
		clear_move_state_cb.call()

	var fwd: Vector3 = _cam_rig.get_horizontal_forward()
	var lunge_dir: Vector3 = wish_dir if wish_dir.length_squared() > 0.0 else fwd
	var h_speed: float = Vector2(_body.velocity.x, _body.velocity.z).length()
	var mob: float = _cam_rig.config.mobility if _cam_rig and _cam_rig.config else 1.0

	if (grounded and (locomotion == "SLIDE" or crouching)) or (locomotion == "AIR_SLIDE" and _cam_rig.pitch > -0.35):
		combat = "MELEE_SPIN"
		combat_duration = 0.34
		var spd: float = maxf(h_speed + 3.6 * mob, 18.2 * mob)
		_body.velocity.x = lunge_dir.x * spd
		_body.velocity.z = lunge_dir.z * spd
		if not grounded:
			_body.velocity.y = maxf(_body.velocity.y, 2.2 * sqrt(mob))
		_cam_rig.add_fov_kick(7.2)
		_audio.play("melee_spin", -4.0)
		return

	if not grounded:
		if _cam_rig.pitch <= -0.35:
			combat = "MELEE_SLAM_DIVE"
			combat_duration = 2.0
			slam_dive_dir = dive_direction(_cam_rig.get_camera_forward())
			_cam_rig.add_fov_kick(9.0)
			_audio.play("melee_swing", -4.0, 0.82)
			return

		combat = "MELEE_AIR"
		combat_duration = 0.28
		var air_dir := _cam_rig.get_camera_forward()
		var air_h := Vector3(air_dir.x, 0.0, air_dir.z)
		var push_dir := air_h.normalized() if air_h.length_squared() > 0.01 else fwd
		_body.velocity.x += push_dir.x * 7.6 * mob
		_body.velocity.z += push_dir.z * 7.6 * mob
		_body.velocity.y = maxf(_body.velocity.y, (3.2 + maxf(0.0, air_dir.y) * 4.5) * sqrt(mob))
		_audio.play("melee_swing", -5.0, 1.12)
		return

	var step: int = melee_combo_step % 3
	melee_combo_step = (step + 1) % 3
	if step == 0:
		combat = "MELEE_1"
		combat_duration = 0.26
	elif step == 1:
		combat = "MELEE_2"
		combat_duration = 0.26
	else:
		combat = "MELEE_3"
		combat_duration = 0.33

	var lunge: float = 6.4 if step == 2 else 4.4
	_body.velocity.x += lunge_dir.x * lunge
	_body.velocity.z += lunge_dir.z * lunge
	_audio.play("melee_swing", -5.0, 0.94 + float(step) * 0.12)

func update_combat(dt: float) -> float:
	if combat == "NONE":
		return 0.0
	combat_timer += dt
	if combat == "MELEE_SLAM_DIVE":
		return 0.0

	var hitstop: float = 0.0
	if not combat_hit_fired and combat != "MELEE_SLAM_RECOVERY" and combat_timer >= combat_duration * 0.23:
		combat_hit_fired = true
		var origin: Vector3 = _body.global_position + Vector3.UP * _cam_rig.eye_height
		var dir: Vector3 = _cam_rig.get_camera_forward()
		var hits: int = 0
		if combat == "MELEE_SPIN":
			hits = melee_hit_check("spin", origin, dir, 4.6, 95.0)
		elif combat == "MELEE_AIR":
			hits = melee_hit_check("air", origin, dir, 3.9, 70.0)
		else:
			var dmg: float = 95.0 if combat == "MELEE_3" else (65.0 if combat == "MELEE_2" else 55.0)
			hits = melee_hit_check("slash", origin, dir, 3.9, dmg)

		if hits > 0:
			melee_combo_count += hits
			hitstop = 0.036 if (combat == "MELEE_SPIN" or combat == "MELEE_3") else 0.024
			_cam_rig.add_screen_shake(0.16)

	if combat_timer >= combat_duration:
		combat = "NONE"
		combat_timer = 0.0
		combat_duration = 0.0

	return hitstop

func resolve_slam_landing() -> float:
	_hide_preview()
	slam_dive_dir = Vector3.DOWN
	combat = "MELEE_SLAM_RECOVERY"
	combat_timer = 0.0
	combat_duration = 0.34
	_body.velocity.x *= 0.35
	_body.velocity.z *= 0.35
	_cam_rig.add_dip_impulse(-5.4)
	_cam_rig.add_screen_shake(0.54, true)
	_audio.play("slam_impact", -1.5)
	var hits: int = melee_hit_check("slam", _body.global_position + Vector3(0.0, 0.8, 0.0), _cam_rig.get_horizontal_forward(), 6.5, 135.0)
	slam_shockwave_fx.emit(_body.global_position)
	return 0.038 if hits > 0 else 0.0

static func dive_direction(forward: Vector3) -> Vector3:
	if forward.y > -0.45:
		forward.y = -0.65
	return forward.normalized()

static func dive_velocity(direction: Vector3) -> Vector3:
	var speed := direction * 34.0
	speed.y = minf(speed.y,-24.0)
	return speed

func update_slam_preview() -> void:
	var diving := combat == "MELEE_SLAM_DIVE"
	if _body.is_on_floor() or _cam_rig.pitch > -0.35 or diving: _blocked_until_release = false
	if _blocked_until_release: return
	if _body.is_on_floor() or (not diving and (combat != "NONE" or _cam_rig.pitch > -0.35)):
		_hide_preview()
		return
	var direction := slam_dive_dir if diving else dive_direction(_cam_rig.get_camera_forward())
	var height := (_body as PlayerController).movement.current_height
	if _shape.height != height: _shape.height = height
	var origin := _body.global_position + Vector3.UP * height * 0.5
	_probe.transform = Transform3D(Basis.IDENTITY,origin)
	var sweep := dive_velocity(direction).normalized() * 48.0
	_probe.motion = sweep
	var space := _body.get_world_3d().direct_space_state
	var fractions := space.cast_motion(_probe)
	if fractions.size() == 2 and fractions[0] < 1.0:
		_probe.motion = Vector3.ZERO
		_probe.transform = Transform3D(Basis.IDENTITY,origin+sweep*fractions[1]+sweep.normalized()*0.004)
		var hit := space.get_rest_info(_probe)
		var drop := -sweep.y*fractions[0]
		if not hit.is_empty() and hit.normal.y>0.55 and sweep.dot(hit.normal)<0.0 and (diving or drop>1.2):
			_preview = true
			slam_preview_updated.emit(true,hit.point)
			return
	_hide_preview()

func melee_hit_check(kind: String, origin: Vector3, dir: Vector3, reach: float, damage: float) -> int:
	var hits: int = 0
	feedback.begin()
	var is_heavy: bool = kind == "slam" or kind == "spin" or combat == "MELEE_3"
	for node: Node in _body.get_tree().get_nodes_in_group("target_bots"):
		if not (node is TargetBot):
			continue
		var bot := node as TargetBot
		if not bot.alive:
			continue
		var center: Vector3 = bot.global_position + Vector3(0.0, 1.05, 0.0)
		var to_bot: Vector3 = center - origin
		var dist: float = to_bot.length()
		if dist > reach:
			continue
		var radial := kind == "slam" or kind == "spin" or kind == "blast"
		if not radial and to_bot.normalized().dot(dir) <= 0.22 and dist >= 1.45: continue
		_sight.from = origin
		_sight.to = center
		if not _body.get_world_3d().direct_space_state.intersect_ray(_sight).is_empty(): continue
		var force := 12.0 if kind == "slam" else (6.0 if kind == "blast" else (8.0 if radial else 6.8))
		var killed := bot.take_damage(damage,to_bot.normalized() if radial else dir,force,false,center)
		feedback.record(bot,killed,false,is_heavy,center)
		hits += 1
	feedback.finish(_audio)
	return hits
