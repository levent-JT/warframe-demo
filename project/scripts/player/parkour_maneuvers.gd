class_name ParkourManeuvers
extends RefCounted

# Warframe Parkour 2.0 burst maneuvers & landing resolution:
# Slide boost impulse, Alt+Space Bullet Jump (with low-pitch vertical launch &
# jump-to-BJ grace), Ground Jump, Double Jump, 0ms Ground/Air/Glide Roll,
# Aim Side-Roll & Backflip, and Hard/Soft Landing + Slide/Roll Cancel.

signal bullet_jump_fx(pos: Vector3, dir: Vector3)
signal double_jump_fx(pos: Vector3)
signal roll_fx(pos: Vector3, dir: Vector3, kind: String)
signal slide_fx(pos: Vector3, dir: Vector3)

var _body: CharacterBody3D
var _config: ParkourConfig
var _audio: TacticalAudio
var _input: PlayerInputBuffer
var _cam_rig: PlayerCameraRig
var _cancel_cb: Callable
var _emit_cancel_cb: Callable

var slide_boost_cooldown: float = 0.0
var roll_timer: float = 0.0
var roll_cooldown: float = 0.0
var roll_side_sign: float = 1.0
var roll_direction := Vector3.FORWARD
var roll_kind := "FORWARD"
var roll_gliding := false
var bullet_jump_timer: float = 0.0
var hard_land_timer: float = 0.0
var ground_jump_grace: float = 0.0
const LINK_TIME := 0.056
var chain_window := 0.0
var _link_left := 0.0
var _link_velocity := Vector3.ZERO
var _link_duration := LINK_TIME
var _lift_left := 0.0

func setup(
	body: CharacterBody3D,
	cfg: ParkourConfig,
	sfx: TacticalAudio,
	input_buf: PlayerInputBuffer,
	cam_rig: PlayerCameraRig,
	cancel_cb: Callable,
	emit_cancel_cb: Callable
) -> void:
	_body = body
	_config = cfg
	_audio = sfx
	_input = input_buf
	_cam_rig = cam_rig
	_cancel_cb = cancel_cb
	_emit_cancel_cb = emit_cancel_cb

func reset() -> void:
	stop_air_chain()
	slide_boost_cooldown = 0.0
	roll_timer = 0.0
	roll_cooldown = 0.0
	roll_side_sign = 1.0
	roll_direction = Vector3.FORWARD
	roll_kind = "FORWARD"
	roll_gliding = false
	bullet_jump_timer = 0.0
	hard_land_timer = 0.0
	ground_jump_grace = 0.0

func tick_cooldowns(dt: float) -> void:
	chain_window = maxf(0.0,chain_window-dt)
	slide_boost_cooldown = maxf(0.0, slide_boost_cooldown - dt)
	roll_cooldown = maxf(0.0, roll_cooldown - dt)
	bullet_jump_timer = maxf(0.0, bullet_jump_timer - dt)
	ground_jump_grace = maxf(0.0, ground_jump_grace - dt)

func enter_slide(wish_dir: Vector3, h_speed: float, combat_state: String) -> void:
	if combat_state != "NONE" and combat_state != "MELEE_SPIN":
		_cancel_cb.call("SLIDE")
	_audio.play("slide_start", -6.5, 1.0 + clampf(h_speed / 28.0, 0.0, 0.14))
	var d: Vector3 = wish_dir if wish_dir.length_squared() > 0.0 else _cam_rig.get_horizontal_forward()
	if slide_boost_cooldown <= 0.0:
		var target := maxf(h_speed, _config.slide_boost_speed)
		if h_speed > _config.slide_min_speed:
			var motion := Vector3(_body.velocity.x, 0.0, _body.velocity.z).normalized()
			# Responsive Warframe slide redirection without snapping away carried momentum
			d = motion.slerp(d, 0.36) if motion.dot(d) > -0.15 else motion.slerp(d, 0.18)
			d = d.normalized()
		_body.velocity.x = d.x * target
		_body.velocity.z = d.z * target
		slide_boost_cooldown = _config.slide_boost_cooldown
		_cam_rig.add_fov_kick(5.4)
		slide_fx.emit(_body.global_position, d)

func enter_air_slide(wish_dir: Vector3, h_speed: float, combat_state: String, has_boost: bool) -> bool:
	if combat_state != "NONE" and combat_state != "MELEE_SPIN":
		_cancel_cb.call("AIR SLIDE")
	var flat := Vector3(_body.velocity.x, 0.0, _body.velocity.z)
	var d: Vector3 = wish_dir if wish_dir.length_squared() > 0.0 else (flat.normalized() if h_speed > 1.5 else _cam_rig.get_horizontal_forward())
	if has_boost and slide_boost_cooldown <= 0.0:
		var base := _config.air_slide_boost_speed
		var target := minf(_config.bullet_jump_max_speed, maxf(base, h_speed + _config.air_slide_boost_add)) if h_speed > base * 0.72 else base
		if h_speed > 3.5:
			var motion := flat / h_speed
			d = motion.slerp(d, 0.52) if motion.dot(d) > -0.15 else motion.slerp(d, 0.30)
			d = d.normalized()
		_body.velocity.x = d.x * target
		_body.velocity.z = d.z * target
		# Subtle aerodynamic lift cushion on flying kick entry (never acts as a free extra jump)
		if _body.velocity.y < 1.0 and _body.velocity.y > -12.0:
			_body.velocity.y = maxf(_body.velocity.y + 1.15, 0.45)
		slide_boost_cooldown = _config.slide_boost_cooldown
		_cam_rig.add_fov_kick(4.8)
		_audio.play("slide_start", -6.0, 1.16 + clampf(h_speed / 32.0, 0.0, 0.12))
		slide_fx.emit(_body.global_position, d)
		return true
	_audio.play("slide_start", -10.5, 1.12)
	return false

func perform_bullet_jump(was_on_ground: bool, h_speed: float, push_off_normal: Vector3 = Vector3.ZERO) -> void:
	_cancel_cb.call("BULLET JUMP")
	_input.consume_bullet_jump()
	_link_left = 0.0
	_lift_left = 0.0
	roll_timer = 0.0
	roll_gliding = false
	hard_land_timer = 0.0
	ground_jump_grace = 0.0
	chain_window = 0.68
	bullet_jump_timer = 0.24

	var dir: Vector3 = _cam_rig.get_camera_forward()
	if not push_off_normal.is_zero_approx():
		# Bullet jumping directly off a Wall Latch deflects cleanly away from the wall face
		var into := dir.dot(push_off_normal)
		if into < 0.16:
			dir = (dir + push_off_normal * (0.16 - into)).normalized()
	if was_on_ground and dir.y < 0.0:
		# Shallow downward view still launches briskly forward with Warframe loft; looking at feet launches vertically up!
		var angle := lerpf(atan(_config.bullet_jump_loft), PI * 0.5, smoothstep(0.50, 1.06, -_cam_rig.pitch))
		dir = _cam_rig.get_horizontal_forward() * cos(angle) + Vector3.UP * sin(angle)
	elif dir.y > -0.45 and dir.y < 0.52:
		# Smooth aerodynamic loft when launching level or slightly downward in air
		var loft := smoothstep(-0.45, -0.12, dir.y) * (1.0 - smoothstep(0.05, 0.52, dir.y))
		dir.y += _config.bullet_jump_loft * loft
		dir = dir.normalized()

	var bonus: float = maxf(0.0, h_speed - _config.walk_speed) * _config.bullet_jump_momentum_inherit
	var launch_speed: float = minf(_config.bullet_jump_max_speed, _config.bullet_jump_speed + bonus)
	_body.velocity = dir * launch_speed

	_cam_rig.add_fov_kick(_config.bullet_jump_fov_kick)
	_cam_rig.add_dip_impulse(-1.15)
	_cam_rig.set_pitch_offset(-0.013)
	_cam_rig.add_screen_shake(0.24)
	_audio.play("bullet_jump", -2.5, 1.0 + clampf(bonus / 18.0, 0.0, 0.12))
	bullet_jump_fx.emit(_body.global_position, dir)

func perform_ground_jump() -> void:
	_cancel_cb.call("JUMP")
	stop_air_chain()
	roll_timer = 0.0
	roll_gliding = false
	hard_land_timer = 0.0
	ground_jump_grace = _config.jump_to_bj_grace
	_input.consume_jump()
	_body.velocity.y = _config.jump_speed
	_cam_rig.add_dip_impulse(-1.4)
	_audio.play("jump", -6.0)

func stop_air_chain(keep_turn := false) -> void:
	chain_window = 0.0
	bullet_jump_timer = 0.0
	_lift_left = 0.0
	if not keep_turn:
		_link_left = 0.0

# A short circular turn preserves momentum even for a full reversal.
# More travel angle gets more time. Both straight and turning moves start
# on the input tick, and the angular rate reaches zero at handoff.
func _steer_to(direction: Vector3, speed: float, height_speed: float) -> void:
	var flat := Vector3(_body.velocity.x,0,_body.velocity.z)
	var angle := flat.angle_to(direction) if flat.length_squared()>0.01 else 0.0
	_link_duration = lerpf(LINK_TIME,0.1,angle/PI)
	_link_left = _link_duration if speed>0.1 else 0.0
	_link_velocity = direction*speed
	_link_velocity.y = height_speed
	# Lift is independent of turn angle. Compare the stored float32 values
	# to avoid a one-ULP rounding difference introducing an extra boost.
	_lift_left = LINK_TIME if _link_velocity.y>_body.velocity.y else 0.0

func steering() -> bool:
	return _link_left>0.0 or _lift_left>0.0

func blend_air_link(dt: float) -> void:
	if _lift_left>0.0:
		if _body.is_on_ceiling():
			_lift_left = 0.0
		else:
			var step := 1.0-pow(maxf(0.0,1.0-dt/_lift_left),2.0)
			_body.velocity.y = lerpf(_body.velocity.y,_link_velocity.y,step)
			_lift_left = maxf(0.0,_lift_left-dt)
	if _link_left<=0.0:
		return
	# A contact belongs to the previous physics tick. Cancel only the
	# component aimed into it, never an outward roll, wall tangent or lift.
	if _body.is_on_wall():
		var normal := _body.get_wall_normal()
		normal = Vector3(normal.x,0,normal.z).normalized()
		if _link_velocity.dot(normal)<0.0:
			_link_velocity = _link_velocity.slide(normal)
			if Vector2(_link_velocity.x,_link_velocity.z).length_squared()<0.01:
				# The requested move is entirely blocked. The collision solver
				# already preserved any tangent, so don't steer it toward zero.
				_link_left = 0.0
				return
	var before := _link_left/_link_duration
	_link_left = _link_left-dt if _link_left>dt+0.000001 else 0.0
	var after := _link_left/_link_duration
	# Remaining fraction of a Hermite ease, with a non-zero initial slope.
	var step := 1.0-(after*after*(2.25-1.25*after))/(before*before*(2.25-1.25*before))
	var flat := Vector2(_body.velocity.x,_body.velocity.z)
	var goal := Vector2(_link_velocity.x,_link_velocity.z)
	var heading := goal.angle() if flat.length_squared()<0.01 else lerp_angle(flat.angle(),goal.angle(),step)
	var speed := lerpf(flat.length(),goal.length(),step)
	_body.velocity.x = cos(heading)*speed
	_body.velocity.z = sin(heading)*speed

func _roll_travel(wish_dir: Vector3, speed: float) -> Vector3:
	if not wish_dir.is_zero_approx():
		return wish_dir
	# With no input, stationary rolls follow the camera. Only substantial
	# momentum should override it, so a tiny drift cannot reverse a roll.
	var facing := _cam_rig.get_horizontal_forward()
	if speed<0.01:
		return facing
	var motion := Vector3(_body.velocity.x,0,_body.velocity.z)/speed
	var carry := smoothstep(0.1,0.7,speed/_config.walk_speed)
	return facing.rotated(Vector3.UP,facing.signed_angle_to(motion,Vector3.UP)*carry)

func perform_double_jump(wish_dir: Vector3, h_speed: float) -> void:
	_cancel_cb.call("DOUBLE JUMP")
	_input.consume_jump()
	roll_timer = 0.0
	roll_gliding = false
	ground_jump_grace = 0.0
	var linked := chain_window > 0.0
	var vy := maxf(_body.velocity.y, _config.double_jump_up_speed + maxf(0.0, _body.velocity.y) * (0.24 if linked else 0.25))
	var speed := 0.0
	if not wish_dir.is_zero_approx():
		speed = maxf(h_speed, _config.sprint_speed * 1.12) if linked else maxf(h_speed * _config.double_jump_preserve_ratio, _config.sprint_speed * 1.08)
	bullet_jump_timer = 0.0
	if linked:
		chain_window = 0.44
		# Crisp immediate secondary impulse even when chaining straight out of a Bullet Jump
		_body.velocity.y = maxf(_body.velocity.y, vy * 0.90)
		_cam_rig.add_fov_kick(4.2)
		_cam_rig.add_dip_impulse(-1.1)
	else:
		_body.velocity.y = vy
		_cam_rig.add_fov_kick(5.6)
		_cam_rig.add_dip_impulse(-1.6)
	_steer_to(wish_dir, speed, vy)
	_audio.play("double_jump", -4.6, 1.08 if linked else 1.0)
	double_jump_fx.emit(_body.global_position)

func perform_roll(wish_dir: Vector3, grounded: bool, h_speed: float, aim_held: bool = false, aim_glide_energy: float = 0.0) -> void:
	var glide_roll := (not grounded) and aim_held and aim_glide_energy > 0.0
	var fwd := _cam_rig.get_horizontal_forward()
	var right := _cam_rig.get_horizontal_right()

	roll_direction = _roll_travel(wish_dir, h_speed)
	var f_dot := roll_direction.dot(fwd)
	var r_dot := roll_direction.dot(right)
	roll_side_sign = signf(r_dot) if absf(r_dot) > 0.25 else 1.0

	# Warframe signature: Aim + Back = Backflip, Aim + Left/Right = Side Roll, Aim + Air = Glide-Roll!
	if glide_roll and f_dot >= -0.55 and absf(r_dot) <= 0.65:
		roll_kind = "GLIDE_ROLL"
	elif aim_held and f_dot < -0.55:
		roll_kind = "BACKFLIP"
	elif aim_held and absf(r_dot) > 0.65:
		roll_kind = "SIDE_R" if r_dot > 0.0 else "SIDE_L"
	elif glide_roll:
		roll_kind = "GLIDE_ROLL"
	else:
		roll_kind = "FORWARD"

	var cancel_label := "GLIDE ROLL" if roll_kind == "GLIDE_ROLL" else ("BACKFLIP" if roll_kind == "BACKFLIP" else ("SIDE ROLL" if roll_kind.begins_with("SIDE_") else ("ROLL" if grounded else "AIR ROLL")))
	_cancel_cb.call(cancel_label)
	_input.consume_roll()
	hard_land_timer = 0.0
	ground_jump_grace = 0.0
	roll_timer = _config.roll_duration
	roll_cooldown = _config.roll_cooldown
	roll_gliding = glide_roll

	var linked := not grounded and chain_window > 0.0
	var speed := maxf(h_speed, _config.roll_speed)
	if grounded:
		if roll_kind == "BACKFLIP":
			speed = maxf(h_speed * 0.65, _config.roll_backflip_speed)
		elif roll_kind.begins_with("SIDE_"):
			speed = maxf(h_speed * 0.72, _config.roll_side_speed)

	var vy := _body.velocity.y
	if not grounded:
		var floor_speed := _config.roll_speed * (1.05 if (linked or glide_roll) else 0.96)
		var boost := _config.roll_air_boost * (1.18 if glide_roll else 0.95)
		var cap := _config.bullet_jump_max_speed + (2.6 * _config.mobility if glide_roll else 1.8 * _config.mobility)
		if roll_kind == "BACKFLIP":
			# Mid-air backflip snaps you cleanly backward to arrest overshoot
			speed = maxf(_config.roll_backflip_speed, h_speed * 0.78)
		elif roll_kind.begins_with("SIDE_"):
			speed = maxf(_config.roll_side_speed, h_speed * 0.85)
		else:
			speed = minf(cap, maxf(floor_speed, h_speed + boost))
		if glide_roll:
			# Warframe Glide-Roll: immediately arrests fall and launches horizontally with buoyant Aim-Glide lift!
			vy = maxf(vy, 1.55)
		elif vy > -9.5 and vy < 0.6:
			# Normal Air Roll stays tighter & faster to the floor (for rapid Slide-Landing loops)
			vy = maxf(0.6, vy + (0.0 if linked else 0.6))
		if _lift_left > 0.0:
			vy = maxf(vy, _link_velocity.y)

	if linked or glide_roll:
		chain_window = 0.42
		bullet_jump_timer = 0.0
		_cam_rig.add_fov_kick(6.2 if glide_roll else 4.8)
		_cam_rig.add_dip_impulse(-1.0)
	else:
		_cam_rig.add_fov_kick(7.2)
		_cam_rig.add_dip_impulse(-1.3)

	# Start decisively from rest. A running character already has momentum.
	if h_speed < speed * 0.64:
		var heading := Vector2(roll_direction.x, roll_direction.z).angle()
		var incoming := Vector2(_body.velocity.x, _body.velocity.z)
		var carry := smoothstep(0.15, 0.6, h_speed / maxf(speed, 0.01))
		var angle := lerp_angle(heading, incoming.angle(), carry)
		_body.velocity.x = cos(angle) * speed * 0.64
		_body.velocity.z = sin(angle) * speed * 0.64
	_steer_to(roll_direction, speed, vy)
	var sfx_pitch := 1.24 if glide_roll else (1.06 if roll_kind == "BACKFLIP" else (0.96 if grounded else 1.16))
	_audio.play("roll", -4.5, sfx_pitch)
	roll_fx.emit(_body.global_position, roll_direction, roll_kind)

func land_in_slide(hard: bool) -> void:
	# Keep the contact heading and avoid a second slide impulse.
	slide_boost_cooldown = _config.slide_boost_cooldown
	if hard:
		_emit_cancel_cb.call("HARD LAND", "SLIDE")
	_audio.play("slide_start", -8.5)
	var flat := Vector3(_body.velocity.x, 0.0, _body.velocity.z)
	if flat.length_squared() > 16.0:
		slide_fx.emit(_body.global_position, flat.normalized())

func handle_landing(pre_vy: float, crouch_held: bool, h_speed: float, combat_state: String, slam_land_cb: Callable, aim_held: bool = false) -> String:
	# Grounding consumes the vertical impulse, but must not freeze a
	# reversing roll halfway through its turn.
	var keep_roll_turn := roll_timer > 0.0 and combat_state == "NONE" and not (crouch_held and h_speed > _config.slide_min_speed * 0.80 and not steering())
	stop_air_chain(keep_roll_turn)
	roll_gliding = false
	ground_jump_grace = 0.0
	if combat_state == "MELEE_SLAM_DIVE":
		if slam_land_cb.is_valid():
			slam_land_cb.call()
		return "IDLE"

	var impact := smoothstep(3.0, 25.0, -pre_vy)
	var hard := pre_vy < -_config.hard_landing_velocity and not aim_held
	_cam_rig.add_dip_impulse(-impact * 1.9)
	# Warframe Roll-to-Slide: holding crouch while touching down out of a mid-air roll flows straight into slide!
	if roll_timer > 0.0:
		if crouch_held and h_speed > _config.slide_min_speed * 0.80 and roll_timer < _config.roll_duration * 0.86 and not steering():
			roll_timer = 0.0
			land_in_slide(hard)
			return "SLIDE"
		return "ROLL"
	if crouch_held and h_speed > _config.slide_min_speed * 0.80:
		land_in_slide(hard)
		return "SLIDE"
	if hard and not crouch_held and _input.jump_buffer <= 0.0 and _input.roll_buffer <= 0.0:
		hard_land_timer = _config.hard_landing_duration
		_audio.play("land_hard", -5.0)
		return "HARD_LAND"
	if pre_vy < -2.2:
		_audio.play("land_soft", -9.0)
	return "CROUCH" if crouch_held else ("RUN" if h_speed > 0.5 else "IDLE")
