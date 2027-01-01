class_name MeleeCombat
extends RefCounted

# Warframe Parkour 2.0 + Melee 2.99997/3.0 Combat Solver:
# - Data-driven via WeaponSpecs.get_melee_stats(selected_melee) (default: long_dagger 长匕首)
# - 3-hit ground combo with soft reticle magnetism
# - Genuine Slide Spin Attack (ground SLIDE & air AIR_SLIDE only — zero stationary crouch teleport!)
# - Directional Air Slash 2-hit combo with authentic Warframe air-lift decay (no infinite helicopter!)
# - Aim Glide Melee synergy (aerial slashes execute cleanly while hovering in Aim Glide!)
# - Wall Attack high-speed directional lunge off Wall Latch / Wall Hop
# - Directional Ground Slam (-38 deg threshold, 65 ms overhead windup hang, height-scaled shockwave, 0 ms Slam Cancel)

const Feedback = preload("res://scripts/player/combat_feedback.gd")
var feedback := Feedback.new()
signal hit_confirmed(killed: bool, is_headshot: bool)
signal slam_shockwave_fx(pos: Vector3)
signal slam_preview_updated(visible: bool, world_pos: Vector3)
signal melee_slash_fx(pos: Vector3, basis: Basis, kind: String, color: Color, slash_scale: float, slash_alpha: float)
signal wall_attack_fx(pos: Vector3, dir: Vector3)

const SLAM_PITCH_THRESHOLD := -0.66 # ~ -37.8 deg downward gaze required for Directional Ground Slam

const COMBAT_CANCEL_NAMES := {
	"MELEE_1": "MELEE 1",
	"MELEE_2": "MELEE 2",
	"MELEE_3": "MELEE 3",
	"MELEE_SPIN": "SPIN ATTACK",
	"MELEE_AIR": "AIR SLASH",
	"MELEE_AIR_2": "AIR SLASH II",
	"MELEE_WALL": "WALL ATTACK",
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

var selected_melee: String = WeaponSpecs.DEFAULT_MELEE:
	set(value):
		if value != selected_melee:
			melee_combo_step = 0
			melee_combo_count = 0
			melee_combo_reset_timer = 0.
		selected_melee = value
var combat: String = "NONE"
var combat_timer: float = 0.0
var combat_duration: float = 0.0
var combat_hit_fired: bool = false
var melee_combo_step: int = 0
var melee_combo_reset_timer: float = 0.0
var melee_combo_count: int = 0
var air_melee_count: int = 0
var slam_dive_dir: Vector3 = Vector3.DOWN
var slam_start_y: float = 0.0
var slam_windup_duration: float = 0.065
var wall_attack_dir: Vector3 = Vector3.FORWARD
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
		slam_preview_updated.emit(false, Vector3.ZERO)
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
	air_melee_count = 0
	slam_dive_dir = Vector3.DOWN
	slam_start_y = 0.0
	wall_attack_dir = Vector3.FORWARD
	started_this_tick = false

func reset_air_melee() -> void:
	air_melee_count = 0

func clear_started() -> void:
	started_this_tick = false

func is_slam_windup() -> bool:
	return combat == "MELEE_SLAM_DIVE" and combat_timer < slam_windup_duration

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
		var ms: Dictionary = WeaponSpecs.get_melee_stats(selected_melee)
		var gate: float = float(ms.get("combo_gate", 0.44))
		if combat == "MELEE_WALL" and combat_timer < combat_duration * maxf(0.62, gate):
			return false
		if combat_timer < combat_duration * gate:
			return false
	return true

func _magnet_lunge_dir(base_dir: Vector3, max_range: float, horizontal_only: bool) -> Vector3:
	if _body == null or _body.get_tree() == null:
		return base_dir
	var origin: Vector3 = _body.global_position + Vector3.UP * (_cam_rig.eye_height * 0.72)
	var best_dir := base_dir
	var best_score := -1.0
	var space := _body.get_world_3d().direct_space_state
	for node: Node in _body.get_tree().get_nodes_in_group("target_bots"):
		if not (node is TargetBot):
			continue
		var bot := node as TargetBot
		if not bot.alive:
			continue
		var target_pt: Vector3 = bot.global_position + Vector3.UP * 1.05
		var to_t := target_pt - origin
		var dist := to_t.length()
		if dist < 0.35 or dist > max_range:
			continue
		var dir_to := Vector3(to_t.x, 0.0, to_t.z).normalized() if horizontal_only else (to_t / dist)
		if dir_to.is_zero_approx():
			continue
		var align := base_dir.dot(dir_to)
		if align < 0.72:
			continue
		_sight.from = origin
		_sight.to = target_pt
		if not space.intersect_ray(_sight).is_empty():
			continue
		var score := align * 2.0 - dist / maxf(max_range, 0.1)
		if score > best_score:
			best_score = score
			best_dir = base_dir.slerp(dir_to, 0.45).normalized()
	return best_dir

func _emit_world_slash(kind: String, ms: Dictionary) -> void:
	if _body == null or _cam_rig == null:
		return
	var is_heavy := kind in ["MELEE_3", "MELEE_SPIN", "MELEE_WALL", "MELEE_SLAM_DIVE"]
	var base_col: Color = (ms.get("heavy_color", Color(1.0, 0.78, 0.16)) if is_heavy else ms.get("slash_color", Color(0.20, 0.90, 1.0))) as Color
	var col: Color = WeaponSpecs.get_skin_fx_color(selected_melee, "heavy_color" if is_heavy else "slash_color", base_col)
	var fwd := _cam_rig.get_horizontal_forward()
	var basis := Basis.looking_at(fwd, Vector3.UP)
	var fwd_pad: float = float(ms.get("slash_fwd", 0.45))
	var pos := _body.global_position + Vector3.UP * (0.76 if kind == "MELEE_SPIN" else 1.12) + fwd * fwd_pad
	if kind == "MELEE_WALL" and not wall_attack_dir.is_zero_approx():
		var up_r := Vector3.RIGHT if absf(wall_attack_dir.y) > 0.94 else Vector3.UP
		basis = Basis.looking_at(wall_attack_dir, up_r)
		pos = _body.global_position + Vector3.UP * 1.02 + wall_attack_dir * (fwd_pad + 0.08)
	elif kind in ["MELEE_AIR", "MELEE_AIR_2"]:
		var aim_f := _cam_rig.get_camera_forward()
		var up_a := Vector3.RIGHT if absf(aim_f.y) > 0.94 else Vector3.UP
		basis = Basis.looking_at(aim_f, up_a)
		pos = _body.global_position + Vector3.UP * 1.08 + aim_f * (fwd_pad + 0.03)
	var trail := kind
	if kind in ["MELEE_1", "MELEE_2", "MELEE_3", "MELEE_AIR", "MELEE_AIR_2"]:
		trail = str(ms.get("trail", kind))
	melee_slash_fx.emit(pos, basis, trail, col, float(ms.get("slash_scale", 1.0)), float(ms.get("slash_alpha", 0.92)))

func _start_trail(ms: Dictionary) -> void:
	if not ms.has("hit_phase"):
		_emit_world_slash(combat, ms)

func start_melee(
	wish_dir: Vector3,
	grounded: bool,
	locomotion: String,
	_crouching: bool,
	wall_action: String,
	wall_normal: Vector3,
	clear_move_state_cb: Callable
) -> void:
	started_this_tick = true
	combat_hit_fired = false
	combat_timer = 0.0
	var ms: Dictionary = WeaponSpecs.get_melee_stats(selected_melee)
	var sfx_pitch: float = float(ms.get("sfx_pitch", 1.0))
	melee_combo_reset_timer = float(ms.get("combo_reset_sec", 0.92))

	if clear_move_state_cb.is_valid():
		clear_move_state_cb.call()

	var fwd: Vector3 = _cam_rig.get_horizontal_forward()
	var lunge_dir: Vector3 = wish_dir if wish_dir.length_squared() > 0.0 else fwd
	var h_speed: float = Vector2(_body.velocity.x, _body.velocity.z).length()
	var cfg: ParkourConfig = _cam_rig.config if _cam_rig else null
	var mob: float = cfg.mobility if cfg else ParkourConfig.DEFAULT_MOBILITY
	var slide_min: float = cfg.slide_min_speed if cfg else 6.8
	var bj_max: float = cfg.bullet_jump_max_speed if cfg else 26.0

	# 1. Warframe Wall Attack: pressing Melee during Wall Latch or Wall Dash/Climb launches off the wall.
	var on_wall_move := (not grounded) and (locomotion == "WALL_LATCH" or wall_action in ["LATCH", "DASH", "CLIMB"])
	if on_wall_move:
		combat = "MELEE_WALL"
		combat_duration = float(ms.get("dur_wall", 0.34))
		var launch_dir: Vector3 = _cam_rig.get_camera_forward()
		var wn := Vector3(wall_normal.x, 0.0, wall_normal.z).normalized() if not wall_normal.is_zero_approx() else Vector3.ZERO
		if not wn.is_zero_approx():
			var away := launch_dir.dot(wn)
			if away < 0.24:
				launch_dir = (launch_dir + wn * (0.24 - away)).normalized()
		launch_dir = _magnet_lunge_dir(launch_dir, float(ms.get("reach_wall", 4.25)) + float(ms.get("magnet_pad_wall", 1.8)), false)
		wall_attack_dir = launch_dir
		var wall_add: float = float(ms.get("wall_add_h", 4.2))
		var keep_wall: float = h_speed + wall_add * mob if wall_add > 0.0 else h_speed * 0.85
		var wall_spd: float = minf(bj_max * float(ms.get("wall_cap_mult", 1.0)), maxf(keep_wall, float(ms.get("wall_speed", 21.5)) * mob))
		_body.velocity = launch_dir * wall_spd
		_body.velocity.y = maxf(_body.velocity.y, float(ms.get("wall_lift", 2.4)) * sqrt(mob))
		air_melee_count = 0
		_cam_rig.add_fov_kick(float(ms.get("fov_kick_wall", 7.6)))
		_audio.play("melee_spin", -3.5, 1.24 * sfx_pitch)
		wall_attack_fx.emit(_body.global_position, launch_dir)
		_start_trail(ms)
		return

	# 2. Warframe Slide Spin Attack: ONLY during genuine ground SLIDE (>= 75% slide_min_speed) or AIR_SLIDE.
	var valid_ground_slide := grounded and locomotion == "SLIDE" and h_speed >= slide_min * 0.75
	var valid_air_slide := (not grounded) and locomotion == "AIR_SLIDE" and _cam_rig.pitch > SLAM_PITCH_THRESHOLD
	if valid_ground_slide or valid_air_slide:
		combat = "MELEE_SPIN"
		combat_duration = float(ms.get("dur_spin", 0.30))
		lunge_dir = _magnet_lunge_dir(lunge_dir, float(ms.get("reach_spin", 3.85)) + float(ms.get("magnet_pad_spin", 0.9)), true)
		var base_spin: float = float(ms.get("spin_speed", 15.8)) * mob
		var spin_add: float = float(ms.get("spin_add_ground", 3.2)) if grounded else float(ms.get("spin_add_air", 2.4))
		var carry_spin: float = h_speed + spin_add * mob if spin_add > 0.0 else h_speed * 0.90
		var spd: float = minf(bj_max * float(ms.get("spin_cap_mult", 0.92)), maxf(carry_spin, base_spin if grounded else base_spin * 0.90))
		_body.velocity.x = lunge_dir.x * spd
		_body.velocity.z = lunge_dir.z * spd
		if not grounded:
			if air_melee_count == 0:
				_body.velocity.y = maxf(_body.velocity.y, float(ms.get("spin_air_lift", 1.6)) * sqrt(mob))
			air_melee_count += 1
		_cam_rig.add_fov_kick(float(ms.get("fov_kick_spin", 6.8)))
		_audio.play("melee_spin", -4.0, 1.08 * sfx_pitch)
		_start_trail(ms)
		return

	# 3. Airborne Melee: Directional Ground Slam (<= -38 deg) vs Directional Air Slash combo.
	if not grounded:
		if _cam_rig.pitch <= SLAM_PITCH_THRESHOLD:
			combat = "MELEE_SLAM_DIVE"
			combat_duration = 2.4 if bool(ms.get("is_gun_butt", false)) else 2.2
			slam_start_y = _body.global_position.y
			slam_windup_duration = float(ms.get("dur_slam_windup", 0.065))
			slam_dive_dir = dive_direction(_cam_rig.get_camera_forward())
			var keep_s: float = float(ms.get("slam_vel_keep", 0.30))
			_body.velocity.x *= keep_s
			_body.velocity.z *= keep_s
			_body.velocity.y = clampf(_body.velocity.y * 0.25 + float(ms.get("slam_hang_up", 1.4)), -2.0, 3.2)
			_cam_rig.add_fov_kick(float(ms.get("fov_kick_slam", 8.6)))
			_audio.play("melee_swing", -3.8, 0.80 * sfx_pitch)
			return

		var is_second_air := (air_melee_count % 2 == 1)
		combat = "MELEE_AIR_2" if is_second_air else "MELEE_AIR"
		combat_duration = float(ms.get("dur_air", 0.24))
		var air_dir := _magnet_lunge_dir(_cam_rig.get_camera_forward(), float(ms.get("reach_air", 3.45)) + float(ms.get("magnet_pad", 1.1)), false)
		var air_h := Vector3(air_dir.x, 0.0, air_dir.z)
		var push_dir := air_h.normalized() if air_h.length_squared() > 0.01 else fwd
		var max_cap: float = bj_max * float(ms.get("air_cap_mult", 0.90))
		var air_blend: float = float(ms.get("air_vel_blend", 0.82))
		var lift_scale: float = float(ms.get("air_lift_scale", 1.0))
		var air_lunge_spd: float = float(ms.get("air_lunge", 9.4)) * mob
		if air_melee_count == 0:
			var carry_h: float = h_speed * float(ms.get("air_keep_h", 1.0)) + float(ms.get("air_bonus_h", 3.8)) * mob
			var target_h: float = minf(max_cap, maxf(carry_h, air_lunge_spd))
			_body.velocity.x = lerpf(_body.velocity.x, push_dir.x * target_h, air_blend)
			_body.velocity.z = lerpf(_body.velocity.z, push_dir.z * target_h, air_blend)
			var lift_vy: float = (2.6 + clampf(air_dir.y, -0.25, 0.85) * 4.4) * sqrt(mob) * lift_scale
			_body.velocity.y = maxf(_body.velocity.y, lift_vy) if air_dir.y >= -0.15 else minf(_body.velocity.y, maxf(-8.5, air_dir.y * 12.0))
		elif air_melee_count == 1:
			var kick_h: float = float(ms.get("air_second_kick", 3.4)) * mob
			var sprint_cap: float = (cfg.sprint_speed if cfg else 10.6) * 1.16
			var limit_h: float = maxf(h_speed * float(ms.get("air_keep_h", 1.0)), air_lunge_spd if float(ms.get("air_bonus_h", 3.8)) <= 0.0 else sprint_cap)
			var next_h := Vector2(_body.velocity.x + push_dir.x * kick_h, _body.velocity.z + push_dir.z * kick_h)
			if next_h.length() > limit_h and next_h.length() > 0.001:
				next_h = next_h.normalized() * limit_h
			_body.velocity.x = next_h.x
			_body.velocity.z = next_h.y
			var arrest_vy: float = float(ms.get("air_second_lift", 0.65)) * sqrt(mob)
			_body.velocity.y = maxf(_body.velocity.y, arrest_vy) if _body.velocity.y < 1.2 else _body.velocity.y
		else:
			_body.velocity.y = maxf(_body.velocity.y, float(ms.get("air_third_floor_vy", -2.6)))
		air_melee_count += 1
		var fk_air: float = float(ms.get("fov_kick_air", 3.2))
		_cam_rig.add_fov_kick(fk_air if air_melee_count <= 2 else fk_air * 0.45)
		_audio.play("melee_swing", -4.8, (1.22 if is_second_air else 1.14) * sfx_pitch)
		_start_trail(ms)
		return

	# 4. Grounded 3-Hit Combo with soft reticle magnetism
	var step: int = melee_combo_step % 3
	melee_combo_step = (step + 1) % 3
	var lunge: float = float(ms.get("lunge_%d" % (step + 1), 4.6))
	combat = "MELEE_%d" % (step + 1)
	combat_duration = float(ms.get("dur_%d" % (step + 1), 0.21))
	lunge_dir = _magnet_lunge_dir(lunge_dir, float(ms.get("reach", 3.25)) + float(ms.get("magnet_pad", 1.1)), true)
	var lunge_spd: float = maxf(h_speed * float(ms.get("lunge_keep", 0.72)), lunge * mob)
	var l_blend: float = float(ms.get("lunge_blend", 0.78))
	_body.velocity.x = lerpf(_body.velocity.x, lunge_dir.x * lunge_spd, l_blend)
	_body.velocity.z = lerpf(_body.velocity.z, lunge_dir.z * lunge_spd, l_blend)
	_audio.play("melee_swing", -4.8, (1.02 + float(step) * 0.11) * sfx_pitch)
	_start_trail(ms)

func update_combat(dt: float) -> float:
	if combat == "NONE":
		return 0.0
	var previous := combat_timer
	combat_timer += dt
	if combat == "MELEE_SLAM_DIVE":
		return 0.0

	var hitstop: float = 0.0
	var ms: Dictionary = WeaponSpecs.get_melee_stats(selected_melee)
	var hit_time := combat_duration * float(ms.get("hit_phase", .22))
	# Start the trail on the forward stroke. A cancelled windup leaves no slash.
	var trail_time := hit_time * .52
	if ms.has("hit_phase") and combat != "MELEE_SLAM_RECOVERY" and previous < trail_time and combat_timer >= trail_time:
		_emit_world_slash(combat, ms)
	if not combat_hit_fired and combat != "MELEE_SLAM_RECOVERY" and combat_timer >= hit_time:
		combat_hit_fired = true
		var origin: Vector3 = _body.global_position + Vector3.UP * _cam_rig.eye_height
		var dir: Vector3 = wall_attack_dir if combat == "MELEE_WALL" else _cam_rig.get_camera_forward()
		var hits: int = 0
		if combat == "MELEE_SPIN":
			hits = melee_hit_check("spin", origin, dir, float(ms.get("reach_spin", 3.85)), float(ms.get("damage_spin", 95.0)))
		elif combat == "MELEE_WALL":
			hits = melee_hit_check("wall", origin, dir, float(ms.get("reach_wall", 4.25)), float(ms.get("damage_wall", 115.0)))
		elif combat in ["MELEE_AIR", "MELEE_AIR_2"]:
			hits = melee_hit_check("air", origin, dir, float(ms.get("reach_air", 3.45)), float(ms.get("damage_air", 70.0)))
		else:
			var dmg: float = float(ms.get("damage_3", 95.0)) if combat == "MELEE_3" else (float(ms.get("damage_2", 65.0)) if combat == "MELEE_2" else float(ms.get("damage_1", 55.0)))
			hits = melee_hit_check("slash", origin, dir, float(ms.get("reach", 3.25)), dmg)

		if hits > 0:
			melee_combo_count += hits
			hitstop = 0.036 if combat in ["MELEE_SPIN", "MELEE_3", "MELEE_WALL"] else 0.022
			_cam_rig.add_screen_shake(0.18 if combat == "MELEE_WALL" else 0.14)

	if combat_timer >= combat_duration:
		combat = "NONE"
		combat_timer = 0.0
		combat_duration = 0.0

	return hitstop

func resolve_slam_landing() -> float:
	_hide_preview()
	var ms: Dictionary = WeaponSpecs.get_melee_stats(selected_melee)
	var drop_h: float = maxf(0.0, slam_start_y - _body.global_position.y)
	var radius: float = lerpf(float(ms.get("slam_radius_min", 5.4)), float(ms.get("slam_radius_max", 6.8)), smoothstep(1.5, 10.0, drop_h))
	slam_dive_dir = Vector3.DOWN
	combat = "MELEE_SLAM_RECOVERY"
	combat_timer = 0.0
	combat_duration = float(ms.get("dur_slam_recovery", 0.30))
	var keep_l: float = float(ms.get("slam_land_keep", 0.28))
	_body.velocity.x *= keep_l
	_body.velocity.z *= keep_l
	_cam_rig.add_dip_impulse(float(ms.get("slam_dip", -5.6)))
	_cam_rig.add_screen_shake(float(ms.get("slam_shake", 0.54)), true)
	_audio.play("slam_impact", -1.5, float(ms.get("slam_sfx_pitch", 1.0)))
	var hits: int = melee_hit_check("slam", _body.global_position + Vector3(0.0, 0.8, 0.0), _cam_rig.get_horizontal_forward(), radius, float(ms.get("damage_slam", 135.0)))
	slam_shockwave_fx.emit(_body.global_position)
	return 0.038 if hits > 0 else 0.0

static func dive_direction(forward: Vector3) -> Vector3:
	if forward.y > -0.55:
		forward.y = -0.72
	return forward.normalized()

static func dive_velocity(direction: Vector3, dive_speed: float = 36.0, min_vy: float = -26.0) -> Vector3:
	var speed := direction * dive_speed
	speed.y = minf(speed.y, min_vy)
	return speed

func get_slam_dive_speed() -> float:
	return float(WeaponSpecs.get_melee_stats(selected_melee).get("slam_dive_speed", 36.0))

func get_slam_min_vy() -> float:
	return float(WeaponSpecs.get_melee_stats(selected_melee).get("slam_min_vy", -26.0))

func update_slam_preview() -> void:
	var diving := combat == "MELEE_SLAM_DIVE"
	if _body.is_on_floor() or _cam_rig.pitch > SLAM_PITCH_THRESHOLD or diving:
		_blocked_until_release = false
	if _blocked_until_release:
		return
	if _body.is_on_floor() or (not diving and (combat != "NONE" or _cam_rig.pitch > SLAM_PITCH_THRESHOLD)):
		_hide_preview()
		return
	var direction := slam_dive_dir if diving else dive_direction(_cam_rig.get_camera_forward())
	var height := (_body as PlayerController).movement.current_height
	if _shape.height != height:
		_shape.height = height
	var origin := _body.global_position + Vector3.UP * height * 0.5
	_probe.transform = Transform3D(Basis.IDENTITY, origin)
	var sweep := dive_velocity(direction, get_slam_dive_speed(), get_slam_min_vy()).normalized() * 48.0
	_probe.motion = sweep
	var space := _body.get_world_3d().direct_space_state
	var fractions := space.cast_motion(_probe)
	if fractions.size() == 2 and fractions[0] < 1.0:
		_probe.motion = Vector3.ZERO
		_probe.transform = Transform3D(Basis.IDENTITY, origin + sweep * fractions[1] + sweep.normalized() * 0.004)
		var hit := space.get_rest_info(_probe)
		var drop := -sweep.y * fractions[0]
		if not hit.is_empty() and hit.normal.y > 0.55 and sweep.dot(hit.normal) < 0.0 and (diving or drop > 1.2):
			_preview = true
			slam_preview_updated.emit(true, hit.point)
			return
	_hide_preview()

func melee_hit_check(kind: String, origin: Vector3, dir: Vector3, reach: float, damage: float) -> int:
	var hits: int = 0
	feedback.begin()
	var is_heavy: bool = kind in ["slam", "spin", "wall"] or combat == "MELEE_3"
	var radial := kind in ["slam", "spin", "blast"]
	var ms := WeaponSpecs.get_melee_stats(selected_melee)
	var min_dot := .14 if kind == "wall" else float(ms.get("hit_dot", .22))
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
		if not radial:
			# Relax the cone at arm's length, without turning a thrust into a rear hit.
			var threshold := min_dot
			if dist < 1.45:
				threshold = min_dot * smoothstep(.55,1.45,dist) if ms.has("hit_dot") else -2.
			if to_bot.normalized().dot(dir) <= threshold:
				continue
		_sight.from = origin
		_sight.to = center
		if not _body.get_world_3d().direct_space_state.intersect_ray(_sight).is_empty():
			continue
		var force := 12.0 if kind == "slam" else (9.5 if kind == "wall" else (6.0 if kind == "blast" else (8.0 if radial else 6.8)))
		var killed := bot.take_damage(damage, to_bot.normalized() if radial else dir, force, false, center)
		feedback.record(bot, killed, false, is_heavy, center)
		hits += 1
	feedback.finish(_audio)
	return hits
