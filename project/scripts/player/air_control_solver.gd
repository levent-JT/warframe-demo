class_name AirControlSolver
extends RefCounted

# Single-responsibility airborne locomotion solver:
# Warframe Aim Glide hover physics, Air Slide / Glide-Slide bursts, Jump-Kick hit trigger,
# aerodynamic drag, and responsive air steering/braking (extracted from ParkourMovement).

var _jump_kick_cooldown: float = 0.0


func reset() -> void:
	_jump_kick_cooldown = 0.0


func tick_cooldown(dt: float) -> void:
	_jump_kick_cooldown = maxf(0.0, _jump_kick_cooldown - dt)


static func apply_aim_glide_vertical(dt: float, body: CharacterBody3D, config: ParkourConfig) -> void:
	var terminal := -config.aim_glide_max_fall_speed
	if body.velocity.y > config.aim_glide_upward_soft_cap:
		body.velocity.y = lerpf(body.velocity.y, config.aim_glide_upward_soft_cap, 1.0 - exp(-config.aim_glide_upward_damp * dt))
	elif body.velocity.y < terminal:
		body.velocity.y = lerpf(body.velocity.y, terminal, 1.0 - exp(-22.0 * dt))
	else:
		body.velocity.y = maxf(terminal, body.velocity.y - config.gravity * config.aim_glide_gravity_scale * dt)


func tick(
	dt: float,
	body: CharacterBody3D,
	config: ParkourConfig,
	input_buf: PlayerInputBuffer,
	wall: WallParkourSolver,
	maneuvers: ParkourManeuvers,
	cam_rig: PlayerCameraRig,
	cancel_cb: Callable,
	wish_dir: Vector3,
	crouch_held: bool,
	aim_held: bool,
	combat_state: String,
	locomotion: String,
	aim_glide_energy: float,
	air_slide_boost_available: bool,
	jump_kick_cb: Callable
) -> Dictionary:
	var next_loco := locomotion
	var next_energy := aim_glide_energy
	var next_air_slide_avail := air_slide_boost_available
	var h_speed := Vector2(body.velocity.x, body.velocity.z).length()

	# Publish takeoff impulse briefly (~0.045s) before Aim Glide or Air Slide blends in seamlessly.
	var launching_bj := next_loco == "BULLET_JUMP" and maneuvers.bullet_jump_timer > 0.195
	var pushed_off := (next_loco == "WALL_HOP" and wall.wall_hold_hop_timer == config.wall_hop_interval) or launching_bj
	var aim_gliding: bool = aim_held and next_energy > 0.0 and not pushed_off
	var in_bj_launch := next_loco == "BULLET_JUMP" and maneuvers.bullet_jump_timer > 0.0
	var air_sliding: bool = crouch_held and not in_bj_launch and not pushed_off
	if aim_gliding:
		maneuvers.bullet_jump_timer = 0.0
		if combat_state != "NONE" and combat_state not in ["MELEE_AIR", "MELEE_AIR_2", "MELEE_SPIN", "MELEE_WALL"]:
			cancel_cb.call("AIM GLIDE")
		if crouch_held and input_buf.crouch_edge_timer > 0.0 and next_air_slide_avail:
			if maneuvers.enter_air_slide(wish_dir, h_speed, combat_state, true):
				next_air_slide_avail = false
			input_buf.consume_crouch_edge()
		next_loco = "AIM_GLIDE"
		next_energy = maxf(0.0, next_energy - dt / config.aim_glide_duration)
		wall.wall_latch_energy = next_energy
		apply_aim_glide_vertical(dt, body, config)
	else:
		body.velocity.y -= config.gravity * dt
		if next_loco == "AIM_GLIDE" or next_loco == "WALL_LATCH":
			next_loco = "AIR"
		if next_loco == "BULLET_JUMP" and maneuvers.bullet_jump_timer <= 0.0:
			next_loco = "AIR"
		if next_loco == "WALL_HOP":
			if wall.wall_action == "NONE":
				next_loco = "AIR"
			else:
				wish_dir = wall.guide_dash(dt, wish_dir)
		if air_sliding:
			if next_loco != "AIR_SLIDE":
				if maneuvers.enter_air_slide(wish_dir, h_speed, combat_state, next_air_slide_avail):
					next_air_slide_avail = false
				input_buf.consume_crouch_edge()
			next_loco = "AIR_SLIDE"
		elif next_loco not in ["BULLET_JUMP", "DOUBLE_JUMP", "WALL_HOP"]:
			next_loco = "AIR"

	# Warframe Air Slide / Jump-Kick hitbox check
	var cur_h_speed := Vector2(body.velocity.x, body.velocity.z).length()
	if crouch_held and cur_h_speed > 7.0 and _jump_kick_cooldown <= 0.0 and jump_kick_cb.is_valid():
		if int(jump_kick_cb.call(body.global_position + Vector3(0.0, 0.7, 0.0), cam_rig.get_horizontal_forward())) > 0:
			_jump_kick_cooldown = 0.40

	var drag: float = config.air_drag * (0.24 if aim_gliding else (0.55 if next_loco == "AIR_SLIDE" else 1.0))
	var df: float = maxf(0.0, 1.0 - drag * dt)
	body.velocity.x *= df
	body.velocity.z *= df

	if wish_dir.length_squared() > 0.0:
		var flat := Vector3(body.velocity.x, 0.0, body.velocity.z)
		var cur_h: float = flat.length()
		var braking_in_glide := aim_gliding and cur_h > 2.5 and flat.normalized().dot(wish_dir) < 0.35
		var steer: float = config.air_control_accel * (2.35 if braking_in_glide else (1.55 if aim_gliding else 1.0))
		var nx: float = body.velocity.x + wish_dir.x * steer * dt
		var nz: float = body.velocity.z + wish_dir.z * steer * dt
		var nh: float = Vector2(nx, nz).length()
		var cap: float = maxf(cur_h, config.sprint_speed * 0.96)
		var floor_speed := cur_h if (maneuvers.steering() and not braking_in_glide) else 0.0
		if (nh > cap or nh < floor_speed) and nh > 0.0001:
			var s: float = clampf(nh, floor_speed, cap) / nh
			body.velocity.x = nx * s
			body.velocity.z = nz * s
		else:
			body.velocity.x = nx
			body.velocity.z = nz

	return {
		"locomotion": next_loco,
		"aim_glide_energy": next_energy,
		"air_slide_boost_available": next_air_slide_avail,
	}
