class_name PlayerCameraRig
extends RefCounted

# CS standard m_yaw 0.022° raw mouse look, ADS focal FOV scaling, speed/bullet-jump FOV kick,
# damped harmonic landing dip spring, anti-nausea camera banking, and render-clock position interpolation.

const STAND_EYE_HEIGHT := 1.62
const CROUCH_EYE_HEIGHT := 0.86
const THIRD_PERSON_SLIDE_EYE := 1.18
const THIRD_PERSON_CROUCH_EYE := 1.08
const LAUNCH_BANK := 0.024
const LAUNCH_RATE := 18.0
const WALL_CLEARANCE := 0.30
const AdsTransition = preload("res://scripts/player/ads_transition.gd")

var third_person := true
var _ads := AdsTransition.new()
var pose_ads: float:
	get: return _ads.visual
var render_ads: float:
	get: return _ads.rendered
var viewmodel_weight: float:
	get: return _ads.handoff
var first_person_view: bool:
	get: return viewmodel_weight >= 0.5
var shoulder := 1.0
var side := 1.0
var eye_origin := Vector3.ZERO
var boom_length := 0.0
# Keep the actor at the rendered body sample. Stance smoothing and camera
# follow must never translate the avatar or its feet.
var render_body_position := Vector3.ZERO
var _reach := 1.0
var _reach_velocity := 0.0
var _release_delay := 0.0
var _side_velocity := 0.0
var _wall_shift := Vector3.ZERO
var _previous_wall_shift := Vector3.ZERO
var _wall_velocity := Vector3.ZERO
var _boom_pull := Vector2.ZERO
var _previous_boom_pull := 0.0
var _head_drop := Vector2.ZERO
var _check_headroom := false
var _previous_body := Vector3.ZERO
var _vertical_lag := 0.0
var _travel := Vector3.ZERO
var _sample_dt := 0.0
var _hip_fov := 74.0
var _eye_velocity := 0.0
var _bank := Vector2.ZERO
var _launch := Vector2.ZERO
var _launch_rate := LAUNCH_RATE
var _was_launching := false
var _pitch_velocity := 0.0
var _fov_velocity := 0.0
var _probe := PhysicsShapeQueryParameters3D.new()
var config: ParkourConfig
var camera: Camera3D

var yaw: float = 0.0
var pitch: float = 0.0

var eye_height: float = STAND_EYE_HEIGHT
var cam_roll: float = 0.0
var cam_pitch_offset: float = 0.0
var cam_dip: float = 0.0
var _cam_dip_vel: float = 0.0
var fov_kick: float = 0.0
var current_fov: float = 74.0
var ads_blend: float = 0.0
var _ads_progress: float = 0.0
var _ads_repress_required: bool = false
var ads_repress_required: bool:
	get: return _ads_repress_required
var slide_blend: float = 0.0
var speed_lines_intensity: float = 0.0
var visual_impact := Vector2.ZERO
var _shake_age := 0.0
var _vertical_hit := false
var screen_shake: float = 0.0

var _previous_eye: Vector3 = Vector3.ZERO
var _previous_tilt: Vector2 = Vector2.ZERO
var _previous_fov: float = 74.0

func setup(cfg: ParkourConfig, cam: Camera3D, body_pos: Vector3) -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = 0.17
	_probe.shape = sphere
	_probe.collision_mask = 1
	config = cfg
	camera = cam
	current_fov = config.base_fov
	_hip_fov = current_fov
	_reset_samples(body_pos)

func reset(body_pos: Vector3) -> void:
	yaw = 0.0
	pitch = 0.0
	set_ads_blend_direct(0.0)
	_ads_repress_required = false
	current_fov = config.base_fov
	_hip_fov = current_fov
	cam_dip = 0
	_cam_dip_vel = 0
	cam_roll = 0
	cam_pitch_offset = 0
	eye_height = STAND_EYE_HEIGHT
	fov_kick = 0.0
	slide_blend = 0.0
	speed_lines_intensity = 0.0
	screen_shake = 0.0
	visual_impact = Vector2.ZERO
	_eye_velocity = 0.0
	_pitch_velocity = 0.0
	_bank = Vector2.ZERO
	_was_launching = false
	_fov_velocity = 0.0
	_head_drop = Vector2.ZERO
	_check_headroom = false
	_reset_samples(body_pos)

func _reset_samples(body_pos: Vector3) -> void:
	_ads.reset_focus()
	_ads.sample(1.0, third_person)
	_reach = 1.0
	_reach_velocity = 0.0
	_release_delay = 0.0
	side = shoulder
	_side_velocity = 0.0
	_wall_shift = Vector3.ZERO
	_wall_velocity = Vector3.ZERO
	_boom_pull = Vector2.ZERO
	_previous_boom_pull = 0.0
	_launch = Vector2.ZERO
	cam_roll = _bank.x
	_travel = Vector3.ZERO
	_vertical_lag = 0.0
	_sample_dt = 0.0
	_previous_body = body_pos
	render_body_position = body_pos
	save_sample(body_pos)

func snap_to(body_pos: Vector3) -> void:
	_reset_samples(body_pos)
	if camera:
		camera.global_position = _previous_eye
		camera.fov = current_fov
		camera.rotation = Vector3(clampf(pitch + cam_pitch_offset, -1.53, 1.53), yaw, cam_roll)
		_apply_boom(1.0)

func shot_origin() -> Vector3:
	return eye_origin - Vector3.UP * (0.14 * (1.0 - viewmodel_weight))

func set_ads_blend_direct(value: float) -> void:
	ads_blend = value
	_ads_progress = value
	_ads.snap(value, third_person)

func interrupt_ads(aim_held: bool) -> bool:
	var was_ads := ads_blend > 0.05 or _ads_progress > 0.05
	_ads_progress = 0.0
	ads_blend = 0.0
	if aim_held:
		_ads_repress_required = true
	return was_ads

func wants_ads(aim_held: bool) -> bool:
	return aim_held and not _ads_repress_required

func save_sample(body_pos: Vector3) -> void:
	# Commit one completed physics interval. Render frames read fractional
	# samples without feeding them back, even if several frames share a tick.
	_vertical_lag = _follow_vertical(body_pos.y-_previous_body.y,_sample_dt)
	_sample_dt = 1.0 / Engine.physics_ticks_per_second
	_previous_body = body_pos
	_ads.save_sample()
	_previous_wall_shift = _wall_shift
	_previous_boom_pull = _boom_pull.x
	_previous_eye = body_pos + Vector3.UP * (eye_height + cam_dip)
	_previous_tilt = Vector2(cam_pitch_offset, cam_roll)
	_previous_fov = current_fov

func get_camera_forward() -> Vector3:
	var cp := cos(pitch)
	return Vector3(-sin(yaw) * cp, sin(pitch), -cos(yaw) * cp).normalized()

func get_horizontal_forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()

func get_horizontal_right() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw)).normalized()

func ads_target_fov(selected_gun: String, locomotion: String) -> float:
	return WeaponSpecs.ads_vfov(selected_gun, config.base_fov, locomotion == "AIM_GLIDE")

func apply_mouse_motion(rel: Vector2, locomotion: String, selected_gun: String, absorb_recoil: Callable) -> void:
	# Exact CS:GO / CS2 Sensitivity Formula (m_yaw = 0.022 deg/count, hipfire 100% invariant to speed-FOV!)
	var ads_vfov_ratio := ads_target_fov(selected_gun,locomotion)/maxf(30.0,config.base_fov)
	var rad_per_count := config.get_cs_rad_per_count(ads_blend, ads_vfov_ratio)
	var dyaw := -rel.x * rad_per_count
	var dpitch := -rel.y * rad_per_count
	yaw += dyaw
	# CS2 / Valorant Spray-Control Compensation:
	# Pulling mouse DOWN eats active recoil climb first, so releasing trigger NEVER snaps crosshair into floor!
	if dpitch < 0.0 and absorb_recoil.is_valid():
		dpitch = float(absorb_recoil.call(dpitch))
	pitch = clampf(pitch + dpitch, -1.51, 1.51)

func add_fov_kick(amount: float) -> void:
	# Additive clamped FOV kick so chained parkour combos (Slide -> BJ -> DJ -> Air Roll) feel palpably cumulative!
	var blended := maxf(fov_kick, amount) + minf(fov_kick, amount) * 0.35
	fov_kick = minf(13.5, blended)

func add_dip_impulse(dv: float) -> void:
	_cam_dip_vel = clampf(_cam_dip_vel+dv,-4.0,2.0)

func set_pitch_offset(offset: float) -> void:
	if third_person:
		_pitch_velocity += offset*48.0
	else:
		cam_pitch_offset = offset

func add_screen_shake(amount: float, override_current: bool = false) -> void:
	_vertical_hit = override_current
	_shake_age = 0.0
	screen_shake = amount if override_current else maxf(screen_shake, amount)

# Exact critically damped response to a constant target. Retain velocity
# across cancellation, e.g. slide -> launch -> air roll -> landing.
static func _spring(value: float, speed: float, goal: float, rate: float, dt: float) -> Vector2:
	var x := value-goal
	var term := (speed+rate*x)*dt
	var decay := exp(-rate*dt)
	return Vector2(goal+(x+term)*decay,(speed-rate*term)*decay)

# Exact first-order follow of a linearly moving body. Vertical inertia affects
# only the shoulder camera. Aim, shot origin and lateral movement stay direct.
func _follow_vertical(delta_y: float, dt: float) -> float:
	if not third_person or dt<=0:
		return 0.0
	var speed := delta_y/dt
	# Bound the steady displacement to 0.50 m, including very fast dives.
	var rate := maxf(46.0,absf(speed)*2.0)
	return lerpf(_vertical_lag,-speed/rate,1.0-exp(-rate*dt))

# A critically damped velocity impulse has the envelope r*t*exp(1-r*t).
# It starts at zero and peaks once at 1/r, independently of the tick rate.
func _launch_impulse(dt: float, launching: bool, aiming: bool) -> void:
	if not third_person or not launching or aiming:
		# Stop winding up on the input tick. Preserve the current angle
		# and any inward velocity, even on a very early double jump.
		_launch.y = minf(_launch.y,0.0)
		_launch_rate = 38.0
	elif not _was_launching:
		_launch_rate = LAUNCH_RATE
		_launch.y = LAUNCH_RATE*exp(1.0)*(1.0-_launch.x)
		# The maneuver already supplies the main FOV kick. Add only a
		# small leading impulse to the lens spring, never a direct FOV step.
		_fov_velocity += config.bullet_jump_fov_kick*7.0
	_was_launching = launching
	_launch = _spring(_launch.x,_launch.y,0.0,_launch_rate,dt)

# Keep clearance in world space so a mouse turn on a latch cannot drag
# the shoulder back into the wall. Carry velocity through adjacent walls.
func _follow_wall(dt: float, on_wall: bool, normal: Vector3) -> void:
	var goal := Vector3.ZERO
	if third_person and on_wall:
		var flat := Vector3(normal.x,0.0,normal.z).normalized()
		var into := maxf(0.0,-flat.dot(get_horizontal_right())*side)
		goal = flat*(WALL_CLEARANCE+0.44*into)
	const RATE := 28.0
	var error := _wall_shift-goal
	var term := (_wall_velocity+RATE*error)*dt
	var decay := exp(-RATE*dt)
	_wall_shift = goal+(error+term)*decay
	_wall_velocity = (_wall_velocity-RATE*term)*decay

func update_physics_feel(
	dt: float,
	aim_held: bool,
	velocity: Vector3,
	locomotion: String,
	combat: String,
	crouching: bool,
	active_weapon: String,
	selected_gun: String,
	reload_timer: float,
	roll_timer: float,
	roll_side_sign: float,
	last_wall_normal: Vector3,
	roll_active_duration: float = 0.44,
	roll_kind: String = "FORWARD"
) -> void:
	_sample_dt = dt
	# Extrapolating downwards would predict a wall inside the floor on landing.
	_travel = Vector3(velocity.x,0,velocity.z)
	var target_eye := CROUCH_EYE_HEIGHT if crouching or locomotion=="SLIDE" else STAND_EYE_HEIGHT
	_check_headroom = crouching or (locomotion in ["SLIDE","ROLL"] and roll_kind != "BACKFLIP")
	if third_person:
		# Warframe 3P camera elevation: comfortable waist-to-chest height during ground slide/crouch
		# (never dragging near ground at 0.86m), rock-steady on aerial chains and rolls!
		if locomotion == "SLIDE":
			target_eye = THIRD_PERSON_SLIDE_EYE
		elif locomotion == "CROUCH" or locomotion == "HARD_LAND":
			target_eye = THIRD_PERSON_CROUCH_EYE
		elif locomotion=="ROLL":
			var phase := clampf((roll_timer+0.5*dt)/maxf(0.01,roll_active_duration),0.0,1.0)
			if roll_kind == "BACKFLIP":
				target_eye = 1.56 + 0.06 * sin(PI * phase)
			else:
				var drop := 0.08 if aim_held else 0.16
				target_eye = (1.52 if aim_held else 1.46) - drop * sin(PI * phase)
		elif crouching and locomotion in ["AIR","AIR_SLIDE","BULLET_JUMP","DOUBLE_JUMP","AIM_GLIDE","WALL_HOP"]:
			target_eye = 1.44
		var height := _spring(eye_height,_eye_velocity,target_eye,22.0,dt)
		eye_height = height.x
		_eye_velocity = height.y
		var tilt := _spring(cam_pitch_offset,_pitch_velocity,0.0,25.0,dt)
		cam_pitch_offset = tilt.x
		_pitch_velocity = tilt.y
	else:
		eye_height = lerpf(eye_height,target_eye,1.0-exp(-14.0*dt))
		_eye_velocity = 0.0
		cam_pitch_offset *= exp(-16.0*dt)
		_pitch_velocity = 0.0

	var dip := _spring(cam_dip,_cam_dip_vel,0.0,14.0,dt)
	cam_dip = clampf(dip.x,-0.22,0.06)
	_cam_dip_vel = dip.y if cam_dip==dip.x else 0.0

	# Warframe-style rock-steady anti-nausea camera horizon (character body banks; camera stays ultra-clean!)
	var target_roll := 0.0
	var right := get_horizontal_right()
	var strafe := velocity.x * right.x + velocity.z * right.z
	var on_wall := locomotion=="WALL_HOP" or locomotion=="WALL_LATCH"
	_follow_wall(dt,on_wall,last_wall_normal)
	if locomotion == "ROLL":
		var p := clampf((roll_timer+0.5*dt)/maxf(0.01,roll_active_duration),0.0,1.0)
		if roll_kind == "BACKFLIP":
			target_roll = 0.0
		elif roll_kind.begins_with("SIDE_"):
			target_roll = sin(p * PI) * 0.024 * roll_side_sign
		else:
			target_roll = sin(p * PI) * (0.014 if aim_held else 0.028) * roll_side_sign
	elif locomotion == "SLIDE":
		target_roll = -0.018 * shoulder - clampf(strafe / 16.0, -1.0, 1.0) * 0.028
	elif locomotion == "AIR_SLIDE":
		target_roll = -0.014 * shoulder - clampf(strafe / 16.0, -1.0, 1.0) * 0.022
	elif on_wall:
		target_roll = last_wall_normal.dot(right) * 0.085
	else:
		target_roll = -clampf(strafe / 16.0, -1.0, 1.0) * 0.016

	if combat == "MELEE_1":
		target_roll += 0.045
	elif combat == "MELEE_2":
		target_roll -= 0.045
	elif combat == "MELEE_SPIN":
		target_roll += 0.072

	_bank = _spring(_bank.x,_bank.y,target_roll,31.0,dt)
	_launch_impulse(dt,locomotion=="BULLET_JUMP",aim_held)
	cam_roll = _bank.x+LAUNCH_BANK*shoulder*_launch.x

	if not aim_held:
		_ads_repress_required = false
	var ads_blocked := locomotion == "ROLL" or locomotion == "BULLET_JUMP" or combat != "NONE"
	var target_ads := 1.0 if (aim_held and not _ads_repress_required and not ads_blocked and active_weapon == "rifle" and reload_timer <= 0.0) else 0.0
	var start_ads := _ads_progress
	var duration := WeaponSpecs.ads_duration(selected_gun)
	_ads_progress = move_toward(_ads_progress, target_ads, dt / duration)
	ads_blend = smoothstep(0.0, 1.0, _ads_progress)

	var target_slide := 1.0 if locomotion in ["SLIDE", "AIR_SLIDE"] else 0.0
	slide_blend = lerpf(slide_blend,target_slide,1.0-exp(-15.0*dt))

	var mid_kick := fov_kick*exp(-3.75*dt)
	fov_kick *= exp(-7.5*dt)
	var mid_ads := smoothstep(0.0,1.0,(start_ads+_ads_progress)*0.5)
	var spd := Vector2(velocity.x,velocity.z).length()
	var spd_ratio := clampf((spd - config.walk_speed) / 19.5, 0.0, 1.0)
	var hip := clampf(config.base_fov + spd_ratio*config.max_speed_fov_bonus + mid_kick, 18.0, 134.0)
	var lens := _spring(_hip_fov,_fov_velocity,hip,29.0,dt)
	_hip_fov = clampf(lens.x, 18.0, 136.0)
	_fov_velocity = lens.y
	current_fov = _ads.tick(dt, _ads_progress, _hip_fov, ads_target_fov(selected_gun, locomotion))

	# Warframe signature 3P dynamic speed boom pullback (critically damped, framerate-invariant, zero aim-sens impact)
	var speed_pull := clampf((spd - config.sprint_speed * 0.96) / 18.0, 0.0, 1.0) * 0.34
	var state_pull := 0.22 if locomotion == "BULLET_JUMP" else (0.17 if locomotion == "ROLL" else (0.12 if locomotion in ["SLIDE", "AIR_SLIDE"] else (0.09 if locomotion == "DOUBLE_JUMP" else 0.0)))
	var target_pull := minf(0.48, speed_pull + state_pull) * (1.0 - mid_ads) if third_person else 0.0
	_boom_pull = _spring(_boom_pull.x, _boom_pull.y, target_pull, 18.0, dt)

	var target_lines := clampf((spd - 13.0) / 12.0 + (0.38 if locomotion == "BULLET_JUMP" else (0.24 if locomotion == "ROLL" and spd > 14.0 else (0.18 if locomotion == "AIR_SLIDE" else 0.0))), 0.0, 1.0)
	speed_lines_intensity = lerpf(speed_lines_intensity,target_lines,1.0-exp(-10.0*dt))

func update_render_pose(body_pos: Vector3, recoil_offset: Vector2, recoil_roll: float, dt: float) -> void:
	# Interpolate the completed physics samples only. Never interpolate yaw or mouse pitch.
	if screen_shake > 0.0:
		_shake_age += dt
		screen_shake *= exp(-19.0*dt)
		if screen_shake < 0.0001: screen_shake = 0.0
		var hit := Vector2(cos(_shake_age*71.0),sin(_shake_age*48.0)*0.36)
		if _vertical_hit: hit = Vector2(hit.y,hit.x)
		visual_impact = hit*screen_shake*lerpf(1.0,0.12,ads_blend)
	var alpha := clampf(Engine.get_physics_interpolation_fraction(),0.0,1.0)
	_render_sample(body_pos,recoil_offset,recoil_roll,dt,alpha)

func _render_sample(body_pos: Vector3,recoil_offset: Vector2,recoil_roll: float,dt: float,alpha: float) -> void:
	render_body_position = _previous_body.lerp(body_pos,alpha)
	var eye := body_pos + Vector3.UP * (eye_height + cam_dip)
	var tilt := _previous_tilt.lerp(Vector2(cam_pitch_offset, cam_roll), alpha)
	camera.global_position = _previous_eye.lerp(eye, alpha)
	camera.fov = lerpf(_previous_fov, current_fov, alpha)
	camera.rotation = Vector3(
		clampf(pitch + tilt.x + recoil_offset.x, -1.53, 1.53),
		yaw + recoil_offset.y,
		tilt.y + recoil_roll
	)
	var lag := _follow_vertical((body_pos.y-_previous_body.y)*alpha,_sample_dt*alpha) if alpha>0.0 else _vertical_lag
	_ads.sample(alpha, third_person)
	_apply_boom(dt,lag,alpha)

# Sweep from inside the short capsule, even if the old standing eye is already
# above the lintel. Apply the safety correction before choosing a perspective.
func _safe_eye(dt: float, extra: float) -> float:
	var top := INF
	if _check_headroom:
		var low := render_body_position+Vector3.UP*0.66
		_probe.transform = Transform3D(Basis.IDENTITY,low)
		_probe.motion = eye_origin-low+Vector3.UP*maxf(0.0,extra)
		var clearance := camera.get_world_3d().direct_space_state.cast_motion(_probe)[0]
		if clearance<1.0: top = low.y+_probe.motion.y*clearance-0.01
	if _head_drop.x>0.0:
		_head_drop = _spring(_head_drop.x,_head_drop.y,0.0,26.0,dt)
		if _head_drop.x<0.00001: _head_drop = Vector2.ZERO
	var required := maxf(0.0,eye_origin.y-top)
	if required>=_head_drop.x:
		_head_drop = Vector2(required,0.0)
	var available := maxf(0.0,eye_origin.y-render_body_position.y-CROUCH_EYE_HEIGHT)
	eye_origin.y -= maxf(required,minf(available,_head_drop.x))
	return top

# Sweep the entire shoulder offset, retract immediately and damp only the return.
func _apply_boom(dt: float, lag := 0.0, alpha := 1.0) -> void:
	eye_origin = camera.global_position
	boom_length = 0.0
	if not third_person:
		_safe_eye(dt,0.0)
		camera.global_position = eye_origin
		return
	var change := _spring(side,_side_velocity,shoulder,34.0,dt)
	side = change.x
	_side_velocity = change.y
	if render_ads >= 1.0:
		_safe_eye(dt,0.0)
		camera.global_position = eye_origin
		_ads.converge(camera, Vector3.ZERO)
		return
	var pull := lerpf(_previous_boom_pull, _boom_pull.x, alpha)
	var offset := camera.global_basis * Vector3(side * 0.73, 0.17, 2.78 + pull)
	offset += _previous_wall_shift.lerp(_wall_shift,alpha)
	offset.y += lag
	offset *= 1.0 - _ads.travel()
	var space := camera.get_world_3d().direct_space_state
	var top := _safe_eye(dt,offset.y)
	offset.y = minf(offset.y,top-eye_origin.y)
	_probe.transform = Transform3D(Basis.IDENTITY,eye_origin)
	_probe.motion = offset
	var safe := space.cast_motion(_probe)[0]
	var goal := safe
	# A shoulder boom can lose half its travel in one frame when a strafe
	# crosses the edge of cover. Ease in before reaching that edge. The real
	# sweep remains the final hard limit even when the player suddenly turns.
	var cross_speed := absf(_travel.dot(get_horizontal_right()))
	if cross_speed>1.5:
		var ahead := (_travel*0.13).limit_length(1.72)
		_probe.transform = Transform3D(Basis.IDENTITY,eye_origin+ahead)
		goal = minf(goal,space.cast_motion(_probe)[0])
	if safe<=_reach and safe<1.0:
		_reach = safe
		_reach_velocity = 0.0
		_release_delay = 0.035
	else:
		# A seam or a single clear frame should not fling the boom out and back.
		var closer := goal<_reach
		var free_time := dt if closer else maxf(0.0,dt-_release_delay)
		_release_delay = maxf(0.0,_release_delay-dt)
		var retract_rate := maxf(34.0,_travel.length()*4.2)
		var response := _spring(_reach,_reach_velocity,goal,retract_rate if closer else 19.0,free_time)
		# Rate limit the forecast only. The measured contact always wins.
		var limit := 29.0/maxf(0.1,offset.length())
		_reach = clampf(maxf(response.x,_reach-limit*free_time),0.0,safe)
		_reach_velocity = maxf(response.y,-limit) if _reach<safe else 0.0
	camera.global_position = eye_origin+offset*_reach
	boom_length = offset.length()*_reach
	_ads.converge(camera, offset * _reach)
