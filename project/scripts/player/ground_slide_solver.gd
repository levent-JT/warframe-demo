class_name GroundSlideSolver
extends RefCounted

# Single-responsibility grounded locomotion & Warframe 2-phase slide solver
# (extracted from ParkourMovement so slide friction, slope accel, and ground momentum carry stay isolated).

var _slide_elapsed: float = 0.0
var _slide_exhausted: bool = false
var _step_accum: float = 0.0


func reset() -> void:
	_slide_elapsed = 0.0
	_slide_exhausted = false
	_step_accum = 0.0


func clear_slide_exhaustion() -> void:
	_slide_exhausted = false


func tick(
	dt: float,
	body: CharacterBody3D,
	config: ParkourConfig,
	input_buf: PlayerInputBuffer,
	maneuvers: ParkourManeuvers,
	cam_rig: PlayerCameraRig,
	audio: TacticalAudio,
	wish_dir: Vector3,
	crouch_held: bool,
	aim_held: bool,
	combat_state: String,
	locomotion: String,
	crouching: bool,
	settle: float
) -> String:
	if not crouch_held:
		_slide_exhausted = false
	var h_speed: float = Vector2(body.velocity.x, body.velocity.z).length()
	var sprinting: bool = input_buf.wants_sprint() and wish_dir.length_squared() > 0.0 and not aim_held
	var melee_slide_cancel: bool = crouch_held and input_buf.crouch_tap_timer > 0.0 and combat_state != "NONE" and combat_state != "MELEE_SPIN"
	var tap_start_slide: bool = wish_dir.length_squared() > 0.0 and h_speed >= config.slide_min_speed * 0.85 and input_buf.crouch_edge_timer > 0.0 and maneuvers.slide_boost_cooldown <= 0.0
	var slide_eligible: bool = false
	if locomotion == "SLIDE":
		if h_speed > config.slide_min_speed * 0.88:
			slide_eligible = true
		else:
			_slide_exhausted = true
	elif not _slide_exhausted:
		slide_eligible = h_speed >= config.slide_min_speed or (sprinting and h_speed > config.crouch_speed * 0.95) or tap_start_slide

	if crouch_held and (melee_slide_cancel or slide_eligible):
		if locomotion != "SLIDE":
			maneuvers.enter_slide(wish_dir, h_speed, combat_state)
			input_buf.consume_crouch_edge()
			_slide_elapsed = 0.0
		_slide_elapsed += dt
		var fn: Vector3 = body.get_floor_normal()
		if fn.y < 0.995:
			var slope_down := Vector3(fn.x, 0.0, fn.z)
			if slope_down.length_squared() > 0.0001:
				slope_down = slope_down.normalized()
				var steep: float = sqrt(maxf(0.0, 1.0 - fn.y * fn.y))
				body.velocity.x += slope_down.x * config.slide_slope_accel * steep * dt
				body.velocity.z += slope_down.z * config.slide_slope_accel * steep * dt

		# Two-phase Warframe slide friction: silky glide burst (0..0.22s), then progressive decay to crouch-walk (~1.2s).
		var phase_mult := 0.48 if _slide_elapsed < 0.22 else 1.0
		var flat_s := Vector3(body.velocity.x, 0.0, body.velocity.z)
		var cur_s := flat_s.length()
		var max_slope_cap := maxf(config.slide_boost_speed * 1.48, 22.0 * config.mobility)
		if cur_s > 0.01:
			var next_s := maxf(0.0, cur_s * exp(-config.slide_friction * phase_mult * dt) - config.slide_floor_drag * phase_mult * dt)
			next_s = minf(next_s, max_slope_cap)
			var heading := flat_s / cur_s
			if wish_dir.length_squared() > 0.0:
				var align := heading.dot(wish_dir)
				if align < -0.25:
					next_s = maxf(0.0, next_s - 10.5 * (-align) * dt)
				var turn_rate := 2.4 * dt
				var angle := heading.signed_angle_to(wish_dir, Vector3.UP)
				heading = heading.rotated(Vector3.UP, clampf(angle, -turn_rate, turn_rate))
			body.velocity.x = heading.x * next_s
			body.velocity.z = heading.z * next_s
		return "SLIDE"

	_slide_elapsed = 0.0
	var target_speed: float = 0.0
	var next_loco := "IDLE"
	if crouching:
		target_speed = config.crouch_speed
		next_loco = "CROUCH"
	elif sprinting:
		target_speed = config.sprint_speed
		next_loco = "SPRINT"
	elif wish_dir.length_squared() > 0.0:
		target_speed = config.walk_speed * (0.76 if aim_held else 1.0)
		next_loco = "RUN"

	_ground_response(dt, body, config, wish_dir, target_speed, h_speed, settle)

	# In third person the foot contacts of the rendered gait own this sound.
	if not cam_rig.third_person and h_speed > 2.0 and not crouching:
		_step_accum += h_speed * dt
		var stride: float = 2.75 if sprinting else 2.25
		if _step_accum >= stride:
			_step_accum = 0.0
			audio.play("footstep", -10.5 if sprinting else -15.5, 1.08 if sprinting else 0.95, 0.09)
	else:
		_step_accum = 1.6
	return next_loco


# Separate sideways input from braking. On contact the player can turn at
# full responsiveness while still carrying momentum along the old heading.
static func _ground_response(
	dt: float,
	body: CharacterBody3D,
	config: ParkourConfig,
	direction: Vector3,
	target_speed: float,
	speed: float,
	settle: float
) -> void:
	var flat := Vector3(body.velocity.x, 0.0, body.velocity.z)
	var heading := flat.normalized()
	var desired := direction * target_speed
	var alignment := heading.dot(direction)
	var response := config.ground_friction if direction.is_zero_approx() else config.ground_accel
	var coast := lerpf(response, 4.2, smoothstep(0.0, 0.65, alignment))
	coast = lerpf(coast, 2.3, smoothstep(0.0, 0.24, settle))
	var excess := smoothstep(0.45, 2.5, speed - target_speed)
	var carry := excess * smoothstep(-0.6, 0.0, alignment)
	var brake := lerpf(response, coast, carry)
	var blend := 1.0 - exp(-brake * dt)
	var next := flat.lerp(desired, blend)
	if brake < response:
		var sideways := desired - heading * desired.dot(heading)
		next += sideways * (1.0 - exp(-response * dt) - blend)
		next = next.limit_length(maxf(speed, target_speed))
	body.velocity.x = next.x
	body.velocity.z = next.z
