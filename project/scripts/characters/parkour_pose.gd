extends RefCounted

const SlideSpin = preload("res://scripts/characters/rig/slide_spin_pose.gd")
const WallStride = preload("res://scripts/characters/rig/wall_stride.gd")
const RotationRelease = preload("res://scripts/characters/rig/rotation_release.gd")

# Continuous pose controls on the physics clock. An impulse owns a short
# animation envelope, never the player's input or their movement state.
var crouch := Vector2.ZERO
var slide := Vector2.ZERO
var flight := Vector2.ZERO
var glide := Vector2.ZERO
var glide_vel := Vector2.ZERO
var _glide_x := Vector2.ZERO
var _glide_z := Vector2.ZERO
var wall := Vector2.ZERO
var wall_latch := 0.0
var wall_dash := 0.0
var wall_climb := 0.0
var wall_local_n := Vector3.ZERO
var wall_distance := 0.0
var hop_parity := 1.0
var wall_step := 0.0
var wall_support := 0.0
var wall_left_dash := 0.0
var wall_guard := 0.0
var wall_stride := WallStride.new()
var _dash := Vector2.ZERO
var _climb := Vector2.ZERO
var _step := Vector2.ZERO
var _wall_n := Vector3.ZERO
var torso_wall_n := Vector3.ZERO
var torso_wall_side := 1.0
var _wall_turn := Vector2.ZERO
var _wall_side := Vector2.ZERO
var _wall_point := Vector3.ZERO
var kick := Vector2.ZERO
var landing := Vector2.ZERO
var bank := Vector2.ZERO
var brake := Vector2.ZERO
var anticipation := 0.0
var launch_time := 2.0
const MIN_SHORT_SECONDS := 0.24
var launch_duration := 0.38
var launch_pitch := 0.0
var launch_local_dir := Vector3.FORWARD
var launch_turn := 0.0
var launch_recovery := 0.0
var launch_twist_lag := 0.0
var launch := 0.0
var second_time := 2.0
var hop_time := 2.0
var roll_time := 2.0
var roll_duration := 0.34
var roll := 0.0
var roll_angle := 0.0
var _roll_release := RotationRelease.new()
var _roll_overlap := 0.0
var roll_direction := Vector3.FORWARD
var roll_kind := "FORWARD"
var mantle := Vector2.ZERO
var mantle_progress := 0.0
var ledge_local_point := Vector3(0.0, 1.0, -0.5)
var hard_land := Vector2.ZERO
var hard_land_prog := 0.0
var melee_kind := "NONE"
var melee_phase := 0.0
var melee_weight := Vector2.ZERO
var air_cut := Vector2.ZERO
var slam_windup := 0.0
var slam_dive := Vector2.ZERO
var slam_recover := Vector2.ZERO
var slam_recover_prog := 0.0
var wall_attack := Vector2.ZERO
var wall_attack_pitch := 0.0
const FLIP_DURATION := 0.38
var flip_angle := 0.0
var flip_tuck := 0.0
var flip_axis := Vector3.LEFT
var _flip_time := 2.0
var _flip_interrupted := false
var _flip_release := RotationRelease.new()
var wall_sign := 1.0
var lead := 1.0
var scissor := 0.0
var extend := 0.0
var ascent := 0.0
var descent := 0.0
var landing_bias := 0.0
var resume_foot := -1
var relaxed := Vector2.ZERO
var free_ground_run := false
var jog := Vector2.ZERO
var action := Vector2.ZERO
var recovery := 0.0
var firing := 0.0
var drift := 0.0
var shoulder_turn := Vector2.ZERO
var gaze := Vector2.ZERO
var carry_turn := Vector2.ZERO
var heave := Vector2.ZERO
var wrist_load := Vector2.ZERO
var _tracked := false
var _heading := 0.0
var _prev_v := Vector3.ZERO
var _was_air := false
var _can_double := true
var sweep := SlideSpin.new()
var _last_roll := 0.0
var _launch_pending := false
var _launch_dir := Vector3.ZERO
var _hop_pending := false
var _double_jump_pending := false
var _short := false
var _bank_only := false
var _bank_start := 0.0
var _bank_angle := 0.0
var _handoff_weight := 0.0
var _handoff_lag := 0.0
var _handoff_rate := 0.0
var _tilt_rate := 0.0
var _interrupted := false
var _floor := PhysicsRayQueryParameters3D.new()

func _init() -> void:
	_floor.collision_mask = 1

# Exact damped spring for a constant goal. Keep the incoming derivative on
# reversals, including a slide that is cancelled halfway into a jump.
static func follow(state: Vector2, goal: float, rate: float, dt: float) -> Vector2:
	var offset := state.x-goal
	var b := state.y+offset*rate
	var decay := exp(-rate*dt)
	return Vector2(goal+(offset+dt*b)*decay,(state.y-dt*rate*b)*decay)

static func pulse(time: float, peak: float, fade: float, end: float) -> float:
	return smoothstep(0,peak,time)*(1.0-smoothstep(fade,end,time))

# Events survive same-tick state changes, such as jump + roll or a
# wall push while holding aim. A state name cannot represent both.
func launched(dir: Vector3) -> void:
	_launch_pending = true
	_launch_dir = dir.normalized()

func pushed() -> void:
	_hop_pending = true

func double_jumped() -> void:
	_double_jump_pending = true

func _launch_pose(p: PlayerController,frame: Basis,dt: float,rolling: bool,jumping: bool) -> void:
	if _launch_pending:
		launch_time = 0.
		# Clamp extreme straight-down/straight-up pitch cleanly away from +/-90 deg nadir pole flip.
		launch_pitch = clampf(asin(clampf(_launch_dir.y,-1.,1.)), -1.42, 1.42)
		var hang := 2.*maxf(0.,p.velocity.y)/p.config.gravity
		_short = not _was_air and hang<.315
		launch_duration = clampf(hang, 0.28, 0.38) if _short else clampf(0.86 * hang, 0.40, 0.52)
		_bank_only = false
		_interrupted = false
		launch = 0.
		launch_turn = 0.
		launch_recovery = 0.
		launch_twist_lag = 0.
		_tilt_rate = 0.0
	if launch_time>launch_duration+.16:
		return
	var ceiling := p.is_on_ceiling() and launch_time<.08
	var cancel := jumping or rolling or _hop_pending or p.locomotion in ["AIM_GLIDE","WALL_LATCH","MANTLE"]
	var steep := smoothstep(.15,1.42,-launch_pitch)
	var exit_phase := lerpf(.68,.55,steep)
	# An already recovering dive must not restart its ease-out at zero speed.
	if not _interrupted and (ceiling or cancel) and launch_time < launch_duration * exit_phase:
		_interrupted = true
		_bank_only = ceiling or (rolling and launch_time<.044)
		_bank_start = launch_time
		_bank_angle = wrapf(launch_turn-launch_recovery,-PI,PI)
		_handoff_weight = launch
		_handoff_lag = launch_twist_lag
		_handoff_rate = _tilt_rate
		launch_recovery = 0.
	launch_time += dt
	if launch_time>launch_duration+.16:
		launch = 0.
		launch_turn = 0.
		launch_recovery = 0.
		launch_twist_lag = 0.
		return
	launch_local_dir = frame*_launch_dir
	if _interrupted:
		var handoff := launch_time-_bank_start
		var release := 1.-smoothstep(0.,.105+.035*absf(_bank_angle),handoff)
		launch_turn = _bank_angle*release
		var exit_time := lerpf(.115,.18,steep)
		var u := minf(1.,handoff/exit_time)
		var tangent := minf(_handoff_rate * exit_time, 3.0*(1.0-_handoff_weight))
		launch = _handoff_weight*(1.-smoothstep(0.,1.,u)) + tangent*u*(1.-u)*(1.-u)
		launch_twist_lag = _handoff_lag*release
		if _bank_only:
			launch_turn -= .58*pulse(handoff,.09,.11,.27)
		return
	var phase := minf(1.,launch_time/launch_duration)
	# Steep aerial dives turn through nearly twice the usual angle.
	var align := maxf(.12*launch_duration,lerpf(.048,.112,steep))
	var t := minf(1.0,launch_time/align)
	_tilt_rate = 6.0*t*(1.0-t)/align
	launch = smoothstep(0.,1.,t)*(1.-smoothstep(exit_phase,1.,phase))
	# Clean exact 360-deg (1.0 * TAU) Warframe corkscrew spin — finishes aligned forward (never 90 deg sideways!)
	launch_turn = TAU*pow(phase,.72)
	launch_recovery = 0.0
	launch_twist_lag = -0.34*sin(PI*phase)

func _wall_pose(p: PlayerController,frame: Basis,dt: float,airborne: bool) -> void:
	var solver := p.movement.wall
	var mode := solver.wall_action if airborne else "NONE"
	if mode!="NONE" and not solver.wall_contact_normal.is_zero_approx():
		_wall_n = solver.wall_contact_normal.normalized()
		_wall_point = solver.wall_contact_point
		hop_parity = solver.wall_hop_parity
	wall_local_n = frame*_wall_n
	wall_distance = _wall_n.dot(p.global_position-_wall_point)
	if absf(wall_local_n.x)>.18:
		wall_sign = -signf(wall_local_n.x)
	# Only the torso carries momentum across a corner. Hands and feet keep
	# the current contact plane. Interpolating yaw handles opposite walls.
	var wall_yaw := atan2(wall_local_n.x,wall_local_n.z)
	if maxf(wall_latch,maxf(wall_climb,wall_dash)) < 0.01:
		_wall_turn = Vector2(wall_yaw,0.0)
		_wall_side = Vector2(wall_sign,0.0)
	else:
		var target := _wall_turn.x + angle_difference(_wall_turn.x,wall_yaw)
		_wall_turn = follow(_wall_turn,target,30.0,dt)
		_wall_side = follow(_wall_side,wall_sign,30.0,dt)
	torso_wall_side = _wall_side.x
	torso_wall_n = Vector3(sin(_wall_turn.x),0,cos(_wall_turn.x))
	_dash = follow(_dash,float(mode=="DASH"),41.,dt)
	_climb = follow(_climb,float(mode=="CLIMB"),41.,dt)
	wall = follow(wall,float(mode=="LATCH"),34.,dt)
	if mode in ["CLIMB","DASH"]:
		var elapsed := 0. if _hop_pending else hop_time
		wall_stride.sample(elapsed,p.config.wall_hop_interval,hop_parity,frame*p.velocity,wall_local_n)
	_step = follow(_step,hop_parity*cos(PI*wall_stride.phase),48.,dt)
	wall_latch = wall.x
	wall_dash = _dash.x
	wall_climb = _climb.x
	wall_step = _step.x
	wall_left_dash = wall_dash*smoothstep(-.35,.35,wall_local_n.x)
	wall_support = minf(1.,wall_latch+wall_climb+wall_left_dash)
	wall_guard = wall_dash*smoothstep(.35,.9,torso_wall_side)*(1.-wall_stride.flight)

func _advance_spin(p: PlayerController, dt: float) -> void:
	var active := p.combat == "MELEE_SPIN"
	var hit := float(WeaponSpecs.get_melee_stats(p.selected_melee).get("hit_phase",.22)) if active else .22
	sweep.advance(active,p.combat_timer,maxf(p.combat_duration,.01),hit,dt)

func _advance_flip(p: PlayerController, frame: Basis, dt: float, airborne: bool, jumping: bool, rolling: bool) -> void:
	if jumping:
		_flip_time = 0.0
		_flip_interrupted = false
		_flip_release.reset()
		var local_h := frame * Vector3(p.velocity.x, 0.0, p.velocity.z)
		if local_h.length_squared() > 2.25:
			flip_axis = Vector3.UP.cross(local_h.normalized()).normalized()
		else:
			flip_axis = Vector3.LEFT
		if flip_axis.is_zero_approx():
			flip_axis = Vector3.LEFT
	if _flip_time >= FLIP_DURATION and not _flip_release.active():
		flip_angle = 0.0
		flip_tuck = 0.0
		return
	var cancel := (not airborne) or rolling or _hop_pending or _launch_pending or p.locomotion in ["AIM_GLIDE", "WALL_LATCH", "MANTLE"]
	if not _flip_interrupted and cancel:
		_flip_interrupted = true
		_flip_release.start(_flip_time / FLIP_DURATION, FLIP_DURATION)
	_flip_time += dt
	var phase := _flip_release.advance(dt) if _flip_interrupted else minf(_flip_time / FLIP_DURATION,1.0)
	if _flip_interrupted and not _flip_release.active(): _flip_time = FLIP_DURATION
	flip_angle = TAU * smoothstep(0.0, 1.0, phase)
	flip_tuck = sin(PI * phase)

func advance(p: PlayerController,dt: float,foot_phase: float,facing_yaw: float = INF,landing_scale := 1.) -> void:
	_advance_spin(p,dt)
	var airborne := not p.pose_grounded()
	var state := p.locomotion
	var ref_yaw := p.yaw if is_inf(facing_yaw) else facing_yaw
	if not _tracked:
		_heading = ref_yaw
		_prev_v = p.velocity
		_tracked = true
	var frame := Basis(Vector3.UP,-ref_yaw)
	var local := frame*p.velocity
	var acceleration := frame*(p.velocity-_prev_v)/maxf(dt,0.0001)
	# Explicit double-jump event guarantees Mid-Air Bullet Jump NEVER self-cancels its corkscrew spin!
	var jumping := _double_jump_pending
	var wall_jump := _hop_pending
	var rolling := p.roll_timer>_last_roll
	if airborne and not _was_air:
		lead = 1.0 if foot_phase<0.5 else -1.0
		recovery = 0.0
	_launch_pose(p,frame,dt,rolling,jumping)
	_advance_flip(p,frame,dt,airborne,jumping,rolling)
	_wall_pose(p,frame,dt,airborne)
	if jumping:
		second_time = 0.0
	if wall_jump:
		hop_time = 0.0
	if _last_roll > dt*1.5 and p.roll_timer <= 0.0:
		_roll_release.start(roll,roll_duration)
		roll_time = roll_duration
	if rolling:
		roll_time = 0.0
		_roll_release.reset()
		# When the second jump is already rotating forward, let it carry
		# the first part of the roll. Recover the time before the roll ends.
		_roll_overlap = 0.0
		if _flip_release.active() and p.roll_kind in ["FORWARD","GLIDE_ROLL"]:
			var roll_axis := Vector3.UP.cross(frame*p.movement.maneuvers.roll_direction).normalized()
			_roll_overlap = pulse(flip_angle,2.1,3.4,5.9) * smoothstep(1.45,1.75,flip_angle) * maxf(0.0,flip_axis.dot(roll_axis))
		roll_duration = maxf(0.10, p.roll_active_duration)
		roll_direction = p.movement.maneuvers.roll_direction
		roll_kind = p.roll_kind
	if not airborne and _was_air:
		landing_bias = -.19 * lead
		recovery = 1.0
	second_time += dt
	roll_time += dt
	hop_time += dt
	roll = roll_time/roll_duration if roll_time<roll_duration else 0.0
	roll -= _roll_overlap * roll * (1.0-roll) * (1.0-0.60*roll)
	if _roll_release.active(): roll = _roll_release.advance(dt)
	roll_angle = TAU * smoothstep(0.0, 1.0, roll)
	var approach := 0.0
	if airborne and local.y< -0.5 and state!="WALL_LATCH":
		var ahead := p.velocity*0.054
		_floor.from = p.global_position+Vector3(ahead.x,0.18,ahead.z)
		_floor.to = _floor.from+Vector3.DOWN*(0.68-local.y*0.14)
		var hit := p.get_world_3d().direct_space_state.intersect_ray(_floor)
		if not hit.is_empty() and hit.normal.y>0.48:
			var gap := maxf(0.0,p.global_position.y-hit.position.y)
			var eta := (sqrt(local.y*local.y+2.0*p.config.gravity*gap)+local.y)/p.config.gravity
			approach = 1.0-smoothstep(0.012,0.15,eta)
	# Keep reaching through contact. Retracting as soon as the collision
	# reports floor made the feet spring upwards for two or three frames.
	if airborne:
		anticipation = lerpf(anticipation,approach,1.0-exp(-39*dt))
	else:
		anticipation = maxf(anticipation,flight.x)
		anticipation *= exp(-7*dt)
	recovery = maxf(0.0,recovery-dt*6.0)
	# Look into a turn first. A heavier chest and the lowered weapon catch
	# up independently, even when the next turn reverses before settling.
	var delta_yaw := angle_difference(ref_yaw,_heading)
	var turning := clampf(delta_yaw/maxf(dt,0.0001),-6.0,6.0)
	drift = lerpf(drift,turning*0.043,1.0-exp(-13.0*dt))
	shoulder_turn = follow(shoulder_turn,turning*0.026,35.0,dt)
	gaze = follow(gaze,turning*0.012,65.0,dt)
	carry_turn = follow(carry_turn,turning*0.052,26.0,dt)
	_heading = ref_yaw
	if p.recoil_kick>0.025 or p.input_buf.is_fire_held():
		firing = 0.24
	firing = maxf(0.0,firing-dt)
	var aiming := p.cam_rig.wants_ads(p.input_buf.is_aim_held()) or p.ads_blend>0.05 or firing>0.0 or p.reload_timer>0
	var h_speed := p.get_horizontal_speed()
	# Input goes idle before friction has removed the ground velocity.
	var coasting := state == "IDLE" and h_speed > 0.1
	var is_ground_move := not airborne and not p.crouching and p.combat == "NONE" and (state in ["RUN", "SPRINT"] or coasting)
	free_ground_run = is_ground_move and not aiming
	# Only rephase a running landing while the airborne pose still owns
	# the limbs. A one-tick gap on stairs must not restart the stride.
	resume_foot = -1
	if _was_air and free_ground_run and flight.x > .9 and -local.z > maxf(3., h_speed*.8) \
			and anticipation > .35 and roll <= 0. and launch < .1 and flip_tuck < .1:
		resume_foot = 1 if lead > 0. else 0
		landing_bias = .12 * lead
	if not airborne and _was_air:
		var impact := smoothstep(1.8,20.0,-_prev_v.y)
		var absorb := landing_scale if resume_foot >= 0 else 1.
		landing.y += (1.95+impact*7.5)*(1.0-slide.x)*absorb
	# A direction change briefly loses speed. Keep the free hand clear of
	# the foregrip through the turn, then blend back as the player slows.
	var carry := relaxed.x * float(state == "SPRINT" or coasting)
	var sprint_lo := p.config.walk_speed * lerpf(1.04, 0.88, carry)
	var sprint_hi := maxf(sprint_lo + 0.6, p.config.sprint_speed * lerpf(0.88, 0.71, carry))
	var run := 0.0
	if is_ground_move:
		if state == "SPRINT" or coasting:
			run = smoothstep(sprint_lo, sprint_hi, h_speed)
		else:
			run = smoothstep(p.config.walk_speed * 1.16, p.config.sprint_speed * 0.96, h_speed)
	var jog_goal := smoothstep(0.85, 3.8, h_speed) * (1.0 - run) if is_ground_move else 0.0
	if coasting:
		jog_goal *= 1.0 - relaxed.x
	jog = follow(jog, 0.0 if aiming else jog_goal, 48.0 if aiming else 20.0, dt)
	# The tucked pose already owns the wrist at mid-roll. Prepare its
	# airborne exit now, avoiding a brief grab and release of the foregrip.
	var spread := 1. if state!="ROLL" else smoothstep(.36,.63,roll)
	var open := maxf(run,.80*spread if airborne else 0.)
	var carry_rate := 17.0 if coasting else 21.0
	relaxed = follow(relaxed,0.0 if aiming else open,48.0 if aiming else carry_rate,dt)
	action = follow(action,float(airborne or state in ["SLIDE","ROLL"]),32,dt)
	var low := (p.crouching and state!="ROLL" and not airborne) or state=="HARD_LAND"
	slide = follow(slide,float(state=="SLIDE"),27.0 if not airborne else 32.0,dt)
	crouch = follow(crouch,float(low),32.0,dt)
	flight = follow(flight,float(airborne and state!="MANTLE"),31.0 if airborne else 38.0,dt)
	glide = follow(glide,float(state=="AIM_GLIDE" or (state=="ROLL" and p.roll_gliding)),23.0,dt)
	mantle = follow(mantle,float(state=="MANTLE"),36.0,dt)
	if state == "MANTLE":
		mantle_progress = clampf(p.mantle_progress, 0.0, 1.0)
		ledge_local_point = frame * (p.movement.mantle.ledge_point - p.global_position)
	else:
		mantle_progress = lerpf(mantle_progress, 1.0 if mantle.x > 0.05 else 0.0, 1.0 - exp(-20.0 * dt))
	hard_land = follow(hard_land, float(state == "HARD_LAND"), 34.0, dt)
	if state == "HARD_LAND":
		hard_land_prog = clampf(1.0 - p.hard_land_timer / maxf(0.01, p.config.hard_landing_duration), 0.0, 1.0)
	elif hard_land.x < 0.001:
		hard_land_prog = 1.0
	var active_melee := p.combat != "NONE"
	if active_melee:
		melee_kind = p.combat
		melee_phase = clampf(p.combat_timer / maxf(0.01, p.combat_duration), 0.0, 1.0)
	melee_weight = follow(melee_weight, 1.0 if active_melee else 0.0, 48.0 if active_melee else 24.0, dt)
	if melee_weight.x < 0.01 and not active_melee:
		melee_kind = "NONE"
		melee_phase = 0.0
	# Opposite knee leads the return cut. Keep the leg transfer continuous
	# when chaining in mid-air or cancelling into a different maneuver.
	var lead_knee := 0.
	if p.combat in ["MELEE_AIR","MELEE_AIR_2"]:
		lead_knee = (1. if p.combat=="MELEE_AIR" else -1.)*(1.-smoothstep(.46,.94,melee_phase))
	air_cut = follow(air_cut,lead_knee,38.,dt)
	var in_slam_dive := p.combat == "MELEE_SLAM_DIVE"
	slam_dive = follow(slam_dive, 1.0 if in_slam_dive else 0.0, 44.0 if in_slam_dive else 28.0, dt)
	if in_slam_dive:
		var wu := maxf(0.01, p.combat_sys.melee.slam_windup_duration)
		slam_windup = 1.0 - smoothstep(wu * 0.65, wu * 1.25, p.combat_timer)
	else:
		slam_windup = lerpf(slam_windup, 0.0, 1.0 - exp(-24.0 * dt))
	var in_slam_rec := p.combat == "MELEE_SLAM_RECOVERY"
	slam_recover = follow(slam_recover, 1.0 if in_slam_rec else 0.0, 46.0 if in_slam_rec else 24.0, dt)
	if in_slam_rec:
		slam_recover_prog = clampf(p.combat_timer / maxf(0.01, p.combat_duration), 0.0, 1.0)
	elif slam_recover.x < 0.001:
		slam_recover_prog = 1.0
	var in_wall_atk := p.combat == "MELEE_WALL"
	wall_attack = follow(wall_attack, 1.0 if in_wall_atk else 0.0, 44.0 if in_wall_atk else 24.0, dt)
	if in_wall_atk:
		wall_attack_pitch = clampf(asin(clampf(p.combat_sys.melee.wall_attack_dir.y, -0.85, 0.85)), -0.75, 0.75)
	else:
		wall_attack_pitch = lerpf(wall_attack_pitch, 0.0, 1.0 - exp(-18.0 * dt))
	_glide_x = follow(_glide_x,clampf(local.x / 9.0, -1.0, 1.0),26.,dt)
	_glide_z = follow(_glide_z,clampf(local.z / 9.0, -1.0, 1.0),26.,dt)
	glide_vel = Vector2(_glide_x.x,_glide_z.x)
	kick = follow(kick,float(state=="AIR_SLIDE" or (airborne and p.crouching and (state=="AIM_GLIDE" or h_speed>7.0))),28,dt)
	landing = follow(landing,0.0,18.0,dt)
	bank = follow(bank,clampf(local.x*0.015+acceleration.x*0.0005,-0.28,0.28),17.0,dt)
	brake = follow(brake,clampf(acceleration.z*0.0024,-0.20,0.22),19.0,dt)
	# The pelvis accepts the impact first. Weight reaches the sternum,
	# then the hands. An upward impulse also briefly loads the wrists.
	var strain := landing.x*1.45+brake.x*0.38+ascent*0.076
	heave = follow(heave,strain,42.0,dt)
	wrist_load = follow(wrist_load,strain,29.0,dt)
	ascent = lerpf(ascent,smoothstep(-1,9,local.y),1.0-exp(-16*dt))
	descent = lerpf(descent,smoothstep(0,13,-local.y),1.0-exp(-15*dt))
	scissor = pulse(second_time,0.145,0.18,0.47)
	extend = pulse(second_time,0.058,0.076,0.21)
	_prev_v = p.velocity
	_was_air = airborne
	_last_roll = p.roll_timer
	_launch_pending = false
	_hop_pending = false
	_double_jump_pending = false
	_can_double = p.double_jump_available
