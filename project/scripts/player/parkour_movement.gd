class_name ParkourMovement
extends RefCounted

# 120Hz Warframe Parkour 2.0 locomotion coordinator:
# Owns capsule height/headroom, ground/sprint/crouch/slide/slope acceleration, footsteps,
# RMB aim-glide, and air jump-kick; delegates wall mechanics to WallParkourSolver and
# burst maneuvers / landing cancellation to ParkourManeuvers.

signal wall_hop_fx(point: Vector3, normal: Vector3)
signal bullet_jump_fx(pos: Vector3, dir: Vector3)
signal double_jump_fx(pos: Vector3)
signal roll_fx(pos: Vector3, dir: Vector3, kind: String)
signal slide_fx(pos: Vector3, dir: Vector3)
signal mantle_fx(point: Vector3, normal: Vector3)

const STAND_BOTTOM_GAP := 0.04
const PLAYER_RADIUS := 0.42
const STAND_HEIGHT := 1.82
const CROUCH_HEIGHT := 1.06

const LedgeMantle = preload("res://scripts/player/ledge_mantle_solver.gd")
const GroundSolver = preload("res://scripts/player/ground_slide_solver.gd")
const AirSolver = preload("res://scripts/player/air_control_solver.gd")

var wall := WallParkourSolver.new()
var maneuvers := ParkourManeuvers.new()
var mantle := LedgeMantle.new()
var ground_solver := GroundSolver.new()
var air_solver := AirSolver.new()

var _body: CharacterBody3D
var _stand := PhysicsShapeQueryParameters3D.new()
var _floor_guard := PhysicsRayQueryParameters3D.new()
var _capsule: CapsuleShape3D
var _collider: CollisionShape3D
var _config: ParkourConfig
var _audio: TacticalAudio
var _input: PlayerInputBuffer
var _cam_rig: PlayerCameraRig
var _cancel_cb: Callable
var _emit_cancel_cb: Callable

var locomotion: String = "IDLE"
var crouching: bool = false
var current_height: float = STAND_HEIGHT

# Warframe Parkour 2.0 air resources:
# - Ground BJ leaves Double Jump available; Mid-Air BJ or Double Jump consumes BOTH air jump slots.
# - Air Roll is strictly 1 per airborne phase (refreshed by Ground, Wall Hop/Latch, Mantle, BJ, or Double Jump).
# - Aim Glide (3.0s) and Wall Latch (6.0s) draw from one shared hangtime energy pool.
var bullet_jump_available: bool = true
var double_jump_available: bool = true
var air_roll_available: bool = true
var air_slide_boost_available: bool = true
var aim_glide_energy: float = 1.0

var _was_grounded: bool = false
var _settle := 0.0
var _pre_land_vy: float = 0.0
var _pre_pos: Vector3 = Vector3.ZERO

# Forwarded wall & maneuver state for PlayerController
var wall_action: String:
	get: return wall.wall_action
var wall_hop_parity: float:
	get: return wall.wall_hop_parity
var wall_contact_normal: Vector3:
	get: return wall.wall_contact_normal
var wall_contact_point: Vector3:
	get: return wall.wall_contact_point
var wall_latch_energy: float:
	get: return aim_glide_energy
	set(v):
		aim_glide_energy = clampf(v, 0.0, 1.0)
		wall.wall_latch_energy = aim_glide_energy
var last_wall_normal: Vector3:
	get: return wall.last_wall_normal
	set(v): wall.last_wall_normal = v
var wall_probe_hit: bool:
	get: return wall.wall_probe_hit
	set(v): wall.wall_probe_hit = v
var wall_probe_side: String:
	get: return wall.wall_probe_side
	set(v): wall.wall_probe_side = v
var roll_timer: float:
	get: return maneuvers.roll_timer
	set(v): maneuvers.roll_timer = v
var roll_active_duration: float:
	get: return maneuvers.roll_active_duration
var roll_cooldown: float:
	get: return maneuvers.roll_cooldown
	set(v): maneuvers.roll_cooldown = v
var bullet_jump_cooldown: float:
	get: return maneuvers.bullet_jump_cooldown
	set(v): maneuvers.bullet_jump_cooldown = v
var roll_side_sign: float:
	get: return maneuvers.roll_side_sign
	set(v): maneuvers.roll_side_sign = v
var roll_kind: String:
	get: return maneuvers.roll_kind
	set(v): maneuvers.roll_kind = v
var roll_gliding: bool:
	get: return maneuvers.roll_gliding
	set(v): maneuvers.roll_gliding = v
var mantle_progress: float:
	get: return mantle.progress if mantle.active else 0.0
var bullet_jump_timer: float:
	get: return maneuvers.bullet_jump_timer
	set(v): maneuvers.bullet_jump_timer = v
var hard_land_timer: float:
	get: return maneuvers.hard_land_timer
	set(v): maneuvers.hard_land_timer = v

func setup(
	body: CharacterBody3D,
	capsule: CapsuleShape3D,
	collider: CollisionShape3D,
	cfg: ParkourConfig,
	sfx: TacticalAudio,
	input_buf: PlayerInputBuffer,
	cam_rig: PlayerCameraRig,
	cancel_cb: Callable,
	emit_cancel_cb: Callable
) -> void:
	_body = body
	_capsule = capsule
	var shape := CapsuleShape3D.new()
	shape.radius = capsule.radius
	shape.height = STAND_HEIGHT - STAND_BOTTOM_GAP
	_stand.shape = shape
	_stand.collision_mask = 1
	_stand.exclude = [body.get_rid()]
	_floor_guard.collision_mask = 1
	_floor_guard.exclude = [body.get_rid()]
	_collider = collider
	_config = cfg
	_audio = sfx
	_input = input_buf
	_cam_rig = cam_rig
	_cancel_cb = cancel_cb
	_emit_cancel_cb = emit_cancel_cb

	wall.setup(body, cfg, sfx, input_buf, cam_rig, cancel_cb)
	wall.wall_hop_fx.connect(wall_hop_fx.emit)
	maneuvers.setup(body, cfg, sfx, input_buf, cam_rig, cancel_cb, emit_cancel_cb)
	maneuvers.bullet_jump_fx.connect(bullet_jump_fx.emit)
	maneuvers.double_jump_fx.connect(double_jump_fx.emit)
	maneuvers.roll_fx.connect(roll_fx.emit)
	maneuvers.slide_fx.connect(slide_fx.emit)
	mantle.setup(body, cfg, sfx, cam_rig)
	mantle.mantle_fx.connect(mantle_fx.emit)

func reset() -> void:
	_settle = 0.0
	ground_solver.reset()
	air_solver.reset()
	locomotion = "IDLE"
	bullet_jump_available = true
	double_jump_available = true
	air_roll_available = true
	air_slide_boost_available = true
	aim_glide_energy = 1.0
	crouching = false
	wall.reset()
	maneuvers.reset()
	mantle.reset()
	_set_capsule_height(STAND_HEIGHT)

func get_horizontal_speed() -> float:
	if _body == null:
		return 0.0
	return Vector2(_body.velocity.x, _body.velocity.z).length()

func tick_cooldowns(dt: float) -> void:
	_settle = maxf(0.0, _settle - dt)
	air_solver.tick_cooldown(dt)
	wall.tick_cooldowns(dt)
	maneuvers.tick_cooldowns(dt)
	mantle.tick_cooldowns(dt)

func update_grounded_resources(grounded: bool, dt: float) -> void:
	if grounded:
		bullet_jump_available = true
		double_jump_available = true
		air_roll_available = true
		air_slide_boost_available = true
		aim_glide_energy = minf(1.0, aim_glide_energy + dt * 3.5)
		wall.wall_latch_energy = aim_glide_energy
		wall.recharge_latch(dt)

func _refresh_air_resources() -> void:
	bullet_jump_available = true
	double_jump_available = true
	air_roll_available = true
	air_slide_boost_available = true
	aim_glide_energy = 1.0
	wall.wall_latch_energy = 1.0

func _refresh_latch_jumps_only() -> void:
	# Warframe rule: latching onto a wall refreshes jumps/air-roll, while hangtime drains the shared Aim Glide / Wall Latch pool.
	bullet_jump_available = true
	double_jump_available = true
	air_roll_available = true
	air_slide_boost_available = true

func update_capsule_stance(crouch_held: bool) -> void:
	# Decouple crouch intent (used by Bullet Jump detection) from low-roll capsule tuck:
	# a forward/side roll temporarily ducks the collider without setting crouching = true,
	# so pressing Space near the end of a roll never misfires an accidental Bullet Jump!
	var low_roll := roll_timer > 0.0 and maneuvers.roll_kind != "BACKFLIP"
	if crouch_held:
		crouching = true
		_set_capsule_height(CROUCH_HEIGHT)
		return
	var needs_stand_check := crouching or current_height < STAND_HEIGHT - 0.005
	var can_stand := (not needs_stand_check) or _can_stand_up()
	if crouching and can_stand:
		crouching = false
	if crouching or low_roll or not can_stand:
		if not can_stand and not low_roll:
			crouching = true
		_set_capsule_height(CROUCH_HEIGHT)
	else:
		_set_capsule_height(STAND_HEIGHT)

func _set_capsule_height(h: float) -> void:
	if absf(current_height - h) < 0.005:
		return
	current_height = h
	_capsule.height = h
	_collider.position.y = h * 0.5

func _can_stand_up() -> bool:
	_stand.transform = Transform3D(Basis.IDENTITY,_body.global_position + Vector3.UP*((STAND_HEIGHT+STAND_BOTTOM_GAP)*0.5))
	return _body.get_world_3d().direct_space_state.intersect_shape(_stand,1).is_empty()

func probe_nearby_wall() -> void:
	if _body.is_on_floor():
		wall.wall_probe_hit = false
		wall.clear_contact()
		return
	wall.update_wall_probe(current_height, PLAYER_RADIUS)

func process_priority_maneuvers(wish_dir: Vector3, grounded: bool, crouch_held: bool, space_held: bool, aim_held: bool = false) -> bool:
	# The latch correction is not player momentum. Discard it before
	# rolls choose a heading or jumps sample the incoming speed.
	if locomotion == "WALL_LATCH":
		var inbound := minf(0.0, _body.velocity.dot(last_wall_normal))
		_body.velocity -= last_wall_normal * inbound
	wall.update_hold(wish_dir, space_held)
	var can_ground_jump: bool = grounded or _input.coyote_timer > 0.0
	# Bullet Jump triggers strictly by pressing Jump while crouching or sliding (ground crouch,
	# ground slide, OR mid-air crouch / air slide). Pressing Jump then Crouch performs Air Slide!
	var is_crouch_jumping: bool = crouch_held or _input.crouch_tap_timer > 0.0 or crouching or locomotion in ["SLIDE", "AIR_SLIDE"]
	var h_speed: float = get_horizontal_speed()
	var linked_jump := maneuvers.chain_window > 0.0 and _input.jump_buffer > 0.0 and double_jump_available
	# A press against a contacted face can redirect a launch immediately.
	# A nearby probe alone must not eat a queued double jump.
	var wall_redirect := not grounded and locomotion == "BULLET_JUMP" and _input.jump_buffer > 0.0 and wall.wall_probe_hit and _body.is_on_wall()
	var auto_hop := space_held and not wall.pulling_away(wish_dir) and roll_timer <= 0.0 and _input.roll_buffer <= 0.0 and not maneuvers.steering()

	# Warframe non-locking mantle cancel: jump or roll straight out of a ledge vault.
	if mantle.active:
		if _input.jump_buffer > 0.0:
			mantle.cancel()
			if is_crouch_jumping and bullet_jump_available and maneuvers.bullet_jump_cooldown <= 0.0:
				maneuvers.perform_bullet_jump(true, maxf(h_speed, mantle.exit_velocity.length()))
				bullet_jump_available = false
				air_roll_available = true
				locomotion = "BULLET_JUMP"
				wall.lockout_after_bullet_jump()
			else:
				_emit_cancel_cb.call("VAULT", "JUMP")
				_body.velocity.x = mantle.exit_velocity.x * 1.08
				_body.velocity.z = mantle.exit_velocity.z * 1.08
				maneuvers.perform_ground_jump()
				air_roll_available = true
				locomotion = "AIR"
			return false
		if _input.roll_buffer > 0.0 and maneuvers.roll_timer <= 0.0 and maneuvers.roll_cooldown <= 0.0:
			var roll_dir := wish_dir if wish_dir.length_squared() > 0.01 else -mantle.ledge_normal
			var into_ledge := roll_dir.dot(-mantle.ledge_normal) > 0.25
			if into_ledge and _body.global_position.y < mantle.ledge_point.y - 0.12:
				# Finish vaulting rapidly over the lip, then explode immediately into a full-speed Vault Roll on top!
				mantle.queue_vault_roll(wish_dir)
				_input.consume_roll()
				return false
			mantle.cancel()
			_emit_cancel_cb.call("VAULT", "ROLL")
			maneuvers.perform_roll(wish_dir, false, maxf(h_speed, mantle.exit_velocity.length()), aim_held, aim_glide_energy)
			air_roll_available = false
			update_capsule_stance(crouch_held)
			locomotion = "ROLL"
			return false

	# Warframe exact jump economy:
	# - Ground Bullet Jump consumes BJ only (Double Jump remains available in air).
	# - Mid-Air Bullet Jump consumes BOTH BJ & Double Jump (1 air jump total).
	# - Mid-Air Double Jump consumes BOTH Double Jump & BJ (cannot BJ after Double Jump!).
	# - Bullet Jump respects brief internal CD (0.45s) to prevent floor/ramp/ceiling BJ spamming.
	var can_bj_now: bool = bullet_jump_available and maneuvers.bullet_jump_cooldown <= 0.0
	if _input.jump_buffer > 0.0 and is_crouch_jumping and can_bj_now:
		var from_ground_or_latch := can_ground_jump or locomotion == "WALL_LATCH"
		var wall_n := last_wall_normal if locomotion == "WALL_LATCH" else Vector3.ZERO
		maneuvers.perform_bullet_jump(from_ground_or_latch, h_speed, wall_n)
		bullet_jump_available = false
		if not from_ground_or_latch:
			double_jump_available = false
		air_roll_available = true
		locomotion = "BULLET_JUMP"
		wall.lockout_after_bullet_jump()
		grounded = false
	elif wall_redirect or (not linked_jump and wall.can_wall_hop(grounded, auto_hop, locomotion)):
		maneuvers.stop_air_chain()
		wall.perform_wall_hop(wish_dir, space_held, h_speed, _refresh_air_resources)
		locomotion = "WALL_HOP"
	elif _input.jump_buffer > 0.0 and can_ground_jump:
		maneuvers.perform_ground_jump()
		air_roll_available = true
		locomotion = "AIR"
		grounded = false
	elif _input.jump_buffer > 0.0 and not grounded and double_jump_available:
		maneuvers.perform_double_jump(wish_dir, h_speed)
		double_jump_available = false
		bullet_jump_available = false
		air_roll_available = true
		locomotion = "DOUBLE_JUMP"

	# Warframe exact Dodge/Roll rule:
	# - Cannot self-cancel mid-roll (must finish active roll; input buffer chains seamlessly on frame 0 after end).
	# - Ground rolls have 0 post-roll cooldown; Mid-Air rolls are strictly ONCE per air phase!
	var can_roll_now := maneuvers.roll_timer <= 0.0 and maneuvers.roll_cooldown <= 0.0 and (grounded or air_roll_available)
	if _input.roll_buffer > 0.0 and can_roll_now:
		# Slow frames may deliver jump, second jump and roll together.
		# Apply the queued lift first only if the roll came after both.
		if _input.roll_after_jump_pair and _input.jump_buffer > 0.0 and not grounded and double_jump_available:
			maneuvers.perform_double_jump(wish_dir, get_horizontal_speed())
			double_jump_available = false
			bullet_jump_available = false
			air_roll_available = true
		maneuvers.perform_roll(wish_dir, grounded, get_horizontal_speed(), aim_held, aim_glide_energy)
		if not grounded:
			air_roll_available = false
		elif maneuvers.roll_kind == "BACKFLIP":
			# Ground backflip launches cleanly off the floor; still counts as this hop's roll so you can't double-roll in the hop!
			grounded = false
			air_roll_available = false
		update_capsule_stance(crouch_held)
		locomotion = "ROLL"

	return grounded

func execute_locomotion(
	dt: float,
	wish_dir: Vector3,
	grounded: bool,
	crouch_held: bool,
	aim_held: bool,
	combat_state: String,
	slam_dive_dir: Vector3,
	jump_kick_cb: Callable,
	slam_in_windup: bool = false,
	slam_dive_speed: float = 36.0,
	slam_min_vy: float = -26.0
) -> void:
	if hard_land_timer > 0.0 and crouch_held:
		hard_land_timer = 0.0
		if grounded and get_horizontal_speed() > _config.slide_min_speed * 0.8:
			maneuvers.land_in_slide(true)
			locomotion = "SLIDE"
		else:
			_emit_cancel_cb.call("HARD LAND", "CROUCH")
	if combat_state == "NONE":
		maneuvers.blend_air_link(dt)
	elif not grounded or maneuvers.steering():
		maneuvers.stop_air_chain()
	if combat_state == "MELEE_SLAM_DIVE":
		mantle.cancel()
		if slam_in_windup:
			_body.velocity.y = maxf(_body.velocity.y - _config.gravity * 0.18 * dt, -2.0)
		else:
			_body.velocity = MeleeCombat.dive_velocity(slam_dive_dir, slam_dive_speed, slam_min_vy)
		locomotion = "AIR"
	elif mantle.active:
		locomotion = "MANTLE"
		if mantle.step(dt, wish_dir, crouch_held):
			_settle = 0.18
			if mantle.queued_roll:
				var qdir := wish_dir if wish_dir.length_squared() > 0.01 else mantle.queued_roll_dir
				mantle.queued_roll = false
				mantle.queued_roll_dir = Vector3.ZERO
				_emit_cancel_cb.call("VAULT", "ROLL")
				maneuvers.perform_roll(qdir, true, maxf(get_horizontal_speed(), mantle.exit_velocity.length()), aim_held, aim_glide_energy)
				update_capsule_stance(crouch_held)
				locomotion = "ROLL"
			else:
				locomotion = "SLIDE" if crouch_held else "SPRINT"
	elif maneuvers.roll_timer > 0.0:
		maneuvers.roll_timer = maxf(0.0, maneuvers.roll_timer - dt)
		var roll_prog := 1.0 - maneuvers.roll_timer / maxf(0.01, maneuvers.roll_active_duration)
		locomotion = "ROLL"
		# Warframe Roll-to-Slide tail cancel on ground: pressing crouch in final 44% preserves full momentum into Slide!
		if grounded and crouch_held and roll_prog > 0.56 and get_horizontal_speed() > _config.slide_min_speed * 0.80:
			maneuvers.roll_timer = 0.0
			maneuvers.roll_gliding = false
			maneuvers.land_in_slide(false)
			locomotion = "SLIDE"
			return
		var can_glide_now := aim_held and aim_glide_energy > 0.0 and not maneuvers.roll_started_grounded
		if not grounded:
			# Warframe Glide-Roll / Aerial Aim-Backflip: holding Aim during a mid-air roll maintains low-gravity hover!
			# Ground Backflip & Ground Side Roll keep crisp grounded gravity arcs without draining Aim Glide energy.
			if can_glide_now:
				maneuvers.roll_gliding = true
				aim_glide_energy = maxf(0.0, aim_glide_energy - dt / _config.aim_glide_duration)
				wall.wall_latch_energy = aim_glide_energy
				AirSolver.apply_aim_glide_vertical(dt, _body, _config)
			else:
				maneuvers.roll_gliding = false
				var grav_mult := 1.0 if maneuvers.roll_started_grounded else (0.84 if maneuvers.roll_kind == "BACKFLIP" else 0.86)
				_body.velocity.y -= _config.gravity * grav_mult * dt
		else:
			maneuvers.roll_gliding = false
			# Front-loaded Warframe ground roll velocity envelope: full burst through 0..60%,
			# then smooth athletic taper toward sprint speed (never harsh brake below sprint!).
			if roll_prog > 0.60 and not maneuvers.steering():
				var flat_r := Vector3(_body.velocity.x, 0.0, _body.velocity.z)
				var cur_r := flat_r.length()
				var floor_r := _config.sprint_speed * 0.96
				if cur_r > floor_r:
					var next_r := lerpf(floor_r, cur_r, exp(-4.2 * dt))
					_body.velocity.x = flat_r.x * (next_r / cur_r)
					_body.velocity.z = flat_r.z * (next_r / cur_r)
		if wish_dir.length_squared() > 0.0:
			var flat := Vector3(_body.velocity.x, 0.0, _body.velocity.z)
			var steer_rate := 16.5 if maneuvers.roll_gliding else (8.5 if maneuvers.roll_kind == "BACKFLIP" else 13.5)
			var steer := flat + wish_dir * steer_rate * dt
			steer = steer.normalized() * flat.length() if maneuvers.steering() else steer.limit_length(flat.length())
			_body.velocity.x = steer.x
			_body.velocity.z = steer.z
		if maneuvers.roll_timer <= 0.0:
			var was_gliding := maneuvers.roll_gliding
			maneuvers.roll_gliding = false
			update_capsule_stance(crouch_held)
			if grounded:
				_settle = 0.24
			locomotion = ("SLIDE" if crouch_held else "RUN") if grounded else ("AIM_GLIDE" if (was_gliding and can_glide_now) else ("AIR_SLIDE" if crouch_held else "AIR"))
	elif maneuvers.hard_land_timer > 0.0:
		maneuvers.hard_land_timer = maxf(0.0, maneuvers.hard_land_timer - dt)
		locomotion = "HARD_LAND"
		_body.velocity.x *= exp(-7.5 * dt)
		_body.velocity.z *= exp(-7.5 * dt)
		if not grounded:
			_body.velocity.y -= _config.gravity * dt
	elif combat_state != "MELEE_WALL" and wall.can_wall_latch(grounded, aim_held, maneuvers.bullet_jump_timer, aim_glide_energy, wish_dir) and not wall.pulling_away(wish_dir) and not maneuvers.steering() and _body.velocity.dot(wall.wall_probe_normal) < 0.5:
		maneuvers.stop_air_chain()
		var latch_drain := wall.step_wall_latch(dt, locomotion == "WALL_LATCH", _refresh_latch_jumps_only)
		aim_glide_energy = maxf(0.0, aim_glide_energy - latch_drain)
		wall.wall_latch_energy = aim_glide_energy
		locomotion = "WALL_LATCH"
	elif not (aim_held and aim_glide_energy > 0.0) and mantle.try_start(wish_dir, grounded, crouch_held, locomotion, combat_state, _refresh_air_resources):
		maneuvers.stop_air_chain()
		wall.clear_contact()
		locomotion = "MANTLE"
		mantle.step(dt, wish_dir, crouch_held)
	elif grounded:
		locomotion = ground_solver.tick(
			dt, _body, _config, _input, maneuvers, _cam_rig, _audio,
			wish_dir, crouch_held, aim_held, combat_state, locomotion, crouching, _settle
		)
	else:
		ground_solver.clear_slide_exhaustion()
		var air_res := air_solver.tick(
			dt, _body, _config, _input, wall, maneuvers, _cam_rig, _cancel_cb,
			wish_dir, crouch_held, aim_held, combat_state, locomotion,
			aim_glide_energy, air_slide_boost_available, jump_kick_cb
		)
		locomotion = String(air_res["locomotion"])
		aim_glide_energy = float(air_res["aim_glide_energy"])
		air_slide_boost_available = bool(air_res["air_slide_boost_available"])
	if wall.wall_action != "NONE" and locomotion not in ["WALL_HOP", "WALL_LATCH"]:
		wall.clear_contact()

func begin_move_and_slide() -> void:
	_was_grounded = _body.is_on_floor()
	_pre_land_vy = _body.velocity.y
	_pre_pos = _body.global_position
	# On a moving landing, project the first contact onto the surface.
	# Deferring sliding by a pass can send the remaining vertical motion
	# through the floor and bounce the capsule back on the following tick.
	_body.floor_stop_on_slope = _was_grounded or get_horizontal_speed() < 0.1
	_body.floor_snap_length = 0.35 if (_was_grounded and _body.velocity.y <= 0.15 and not mantle.active) else 0.0

func finish_move_and_slide(crouch_held: bool, combat_state: String, slam_land_cb: Callable, aim_held: bool = false) -> bool:
	if _body.global_position.y < -28.0:
		return true
	# Guard against GodotPhysics3D single-tick shallow GJK miss on high-speed oblique landings.
	if not _was_grounded and not _body.is_on_floor() and _pre_land_vy < -3.0 and not mantle.active:
		_floor_guard.from = _pre_pos + Vector3.UP * 0.18
		_floor_guard.to = _body.global_position - Vector3.UP * 0.02
		var hit := _body.get_world_3d().direct_space_state.intersect_ray(_floor_guard)
		if not hit.is_empty() and hit.normal.y > 0.62 and _body.global_position.y < hit.position.y - 0.0005:
			var saved_h := Vector3(_body.velocity.x, 0.0, _body.velocity.z)
			_body.global_position.y = hit.position.y + 0.0012
			_body.velocity = Vector3(0.0, -0.18, 0.0)
			_body.floor_snap_length = 0.05
			_body.move_and_slide()
			if _body.global_position.y < hit.position.y:
				_body.global_position.y = hit.position.y + 0.0004
			_body.velocity.x = saved_h.x
			_body.velocity.z = saved_h.z
	if not _was_grounded and _body.is_on_floor() and not mantle.active:
		wall.clear_contact()
		_settle = 0.22
		_refresh_air_resources()
		var landed_loco: String = maneuvers.handle_landing(_pre_land_vy, crouch_held, get_horizontal_speed(), combat_state, slam_land_cb, aim_held)
		if landed_loco != "":
			locomotion = landed_loco
	return false
