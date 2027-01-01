class_name RunnerPoseSolver
extends RefCounted

# Procedural 3-bone core spine solver (pelvis, chest/thorax, head) for RunnerRig.
# Extracted from runner_rig.gd so full-body parkour posture math stays cleanly isolated
# from scene-graph management, weapon mesh loading, and cloth/showcase orchestration.

const Plan = preload("res://scripts/characters/body_plan.gd")
const Pose = preload("res://scripts/characters/parkour_pose.gd")
const Stride = preload("res://scripts/characters/ground_stride.gd")
const Showcase = preload("res://scripts/characters/rig/runner_showcase.gd")
const MeleePoses = preload("res://scripts/characters/rig/melee_pose_library.gd")
const STANCES = Showcase.STANCES

# Support the body on the shoulder, then back and feet (NEVER let a long sniper barrel levitate the body!).
static func ground_roll(bones: Array[Transform3D], roll: float, side_roll: float, air: float, weight: float) -> Vector3:
	var lowest := INF
	const PADDING := [0.131,0.143,0.127,0.105,0.087,0.09,0.101,0.070,0.072]
	for i in bones.size():
		lowest = minf(lowest,bones[i].origin.y-PADDING[i if i<9 else i-6])
	for foot in range(5,12,6):
		var sole := bones[foot]
		lowest = minf(lowest,(sole*Vector3(0,-0.073,-0.18)).y)
	var amount := smoothstep(0.04,0.22,roll)*(1.0-smoothstep(0.78,0.96,roll))*weight
	# Lead the elbow contact with the hips, roll across the shoulder,
	# then sit close to the ground until the recovery foot takes weight.
	var support := 0.46
	if side_roll <= 0.0:
		support = 0.54 + 0.20 * smoothstep(0.22,0.39,roll)
		support -= 0.56 * smoothstep(0.40,0.64,roll)
		support += 0.28 * smoothstep(0.69,0.89,roll)
	var contact := bones[0].origin.y-support
	lowest = minf(lowest,contact)-0.045*pow(maxf(0.0,1.-absf(contact-lowest)/0.18),2)
	return Vector3.DOWN*lowest*amount*(1-air)


static func solve_core_bones(rig, dt: float, yaw: float, pitch: float, velocity: Vector3) -> Dictionary:
	var m: Pose = rig._motion
	var stride_sys: Stride = rig._stride
	var local: Vector3 = rig.basis.inverse() * velocity
	var follow: float = 1.0 - exp(-14.0 * dt)
	var yaw_rate: float = angle_difference(rig._last_yaw, yaw) / maxf(dt, 0.001)
	rig._turn = lerpf(rig._turn, clampf(yaw_rate, -4.0, 4.0), follow) if rig._sampled or not rig._cycle else 0.0
	if rig._cycle and rig._sampled and absf(yaw_rate) > 0.0001:
		stride_sys.carry_ankles_for_yaw(yaw_rate * dt)
	rig._last_yaw = yaw

	var roll: float = rig.roll
	var is_backflip: bool = roll > 0.0 and m.roll_kind == "BACKFLIP"
	var is_side_roll: bool = roll > 0.0 and m.roll_kind.begins_with("SIDE_")
	rig._backflip = Pose.pulse(roll, 0.14, 0.80, 1.0) if is_backflip else 0.0
	rig._side_roll = Pose.pulse(roll, 0.16, 0.78, 1.0) if is_side_roll else 0.0
	rig._tuck = Pose.pulse(roll, 0.24, 0.68, 1.0) if (roll > 0.0 and not is_backflip and not is_side_roll) else 0.0

	var _tuck: float = rig._tuck
	var _backflip: float = rig._backflip
	var _side_roll: float = rig._side_roll
	var _launch: float = rig._launch
	var air: float = rig.air
	var dive: float = rig.dive
	var duck: float = rig.duck
	var lift: float = rig.lift
	var ads: float = rig.ads
	var slam: float = rig.slam
	var reload: float = rig.reload
	var spin: float = rig.spin
	var compression: float = rig.compression
	var dodge_w: float = maxf(_tuck, maxf(_backflip, _side_roll))
	var vault_w: float = m.mantle.x
	var slam_rec_w: float = m.slam_recover.x * (1.0 - air) * (1.0 - dodge_w)
	var slam_dive_w: float = m.slam_dive.x * (1.0 - dodge_w)
	var wall_atk_w: float = m.wall_attack.x * (1.0 - dodge_w)
	var hl_w: float = m.hard_land.x * (1.0 - air) * (1.0 - dive) * (1.0 - dodge_w) * (1.0 - slam_rec_w)
	var support: float = (1.0 - air) * (1.0 - dive) * (1.0 - dodge_w) * (1.0 - vault_w) * (1.0 - hl_w) * (1.0 - slam_rec_w)

	stride_sys.phase = rig.stride
	if m.resume_foot >= 0 and rig._cycle:
		stride_sys.resume_from_air(m.resume_foot)
	stride_sys.advance(dt, local, support, maxf(duck - dive, slam))
	if rig._cycle and rig._sampled:
		stride_sys.step_pivot(dt, clampf(yaw_rate * dt, -0.06, 0.06), support, duck)
	var gait: float = stride_sys.gait
	rig.gait = gait
	rig.stride = stride_sys.phase
	var _running: float = stride_sys.running
	rig._running = _running

	var speed_bank := smoothstep(2.0, 7.8, Vector2(local.x, local.z).length())
	rig.lean = lerpf(rig.lean, clampf(m.bank.x - rig._turn * (0.022 + 0.036 * speed_bank), -0.32, 0.32), follow)
	var lean: float = rig.lean
	var _breath: float = sin(rig.clock * 2.38) * (1.0 - ads * 0.72)
	rig._breath = _breath

	if roll > 0.0 and rig._cycle:
		if is_backflip:
			rig._roll_axis = Vector3.RIGHT
		elif is_side_roll:
			rig._roll_axis = Vector3.FORWARD * (1.0 if m.roll_kind == "SIDE_R" else -1.0)
		else:
			rig._roll_axis = Vector3.UP.cross(rig.basis.inverse() * m.roll_direction).normalized()
			if rig._roll_axis.is_zero_approx():
				rig._roll_axis = Vector3.LEFT

	var wind: float = m.launch_turn - m.launch_recovery
	var goal: float = rig._coil_angle.x + angle_difference(rig._coil_angle.x, wind)
	var response := lerpf(54.0, 72.0, smoothstep(Pose.MIN_SHORT_SECONDS, 0.38, m.launch_duration))
	rig._coil_angle = Pose.follow(rig._coil_angle, goal, response, dt)
	if wind == 0.0 and absf(rig._coil_angle.y) < 0.001:
		rig._coil_angle.x = wrapf(rig._coil_angle.x, -PI, PI)

	var pitch_down: float = (PI * 0.5 - m.launch_pitch) * _launch
	var axis := Vector3.UP.cross(m.launch_local_dir).normalized()
	if axis.is_zero_approx():
		axis = Vector3.LEFT
	var tumble := Basis(rig._roll_axis, m.roll_angle) if absf(m.roll_angle) > 0.0001 else Basis.IDENTITY
	if roll > 0.0 and (m.roll_kind == "FORWARD" or m.roll_kind == "GLIDE_ROLL"):
		var entry := Pose.pulse(roll, 0.22, 0.34, 0.56)
		var shoulder := Pose.pulse(roll, 0.34, 0.62, 0.88)
		tumble = tumble * Basis(Vector3.UP, -0.32 * entry) * Basis(Vector3.BACK, -0.46 * shoulder)
	var front_flip := Basis(m.flip_axis, m.flip_angle) if absf(m.flip_angle) > 0.0001 else Basis.IDENTITY
	var coil := Basis(axis, pitch_down) * Basis(Vector3.UP, rig._coil_angle.x)
	var root := Basis(Vector3.UP, spin) * tumble * front_flip * coil

	var free_run := clampf(m.relaxed.x + m.jog.x, 0.0, 1.0)
	var cut_weight := free_run * support * (1.0 - duck) * (1.0 - ads) * (1.0 - m.melee_weight.x)
	var cut := stride_sys.capture.turn(dt, local, yaw_rate, cut_weight,
			m.free_ground_run, stride_sys.phase, stride_sys.contact)
	var pivot: Vector3 = stride_sys.hips
	pivot.y -= cut.x
	pivot.y -= compression
	pivot.z += m.brake.x * 0.24 * support
	# Transfer weight towards the extended foot as the knee compresses.
	pivot.x += compression * m.landing_bias - lean * 0.073
	var sink := dive * (0.78 + 0.22 * dive)
	sink -= 0.55 * dive * (1.0 - dive) * smoothstep(0.0, 3.0, m.slide.y) * (1.0 - air)
	var hover_float := sin(rig.clock * 3.1) * 0.028 * lift * (1.0 - dodge_w)
	pivot = pivot.lerp(Vector3(0.0, 0.91 + 0.06 * m.ascent + hover_float, 0.0), air)
	# Releasing a slide already unfolds the hips. Preserve its spring on
	# takeoff instead of adding flight height and a second launch boost.
	var launch_blend := 1.0 - smoothstep(0.065, 0.16, m.launch_time)
	var low_pose := Vector3(0.045, 0.36, 0.03)
	pivot = pivot.lerp(low_pose, sink * (1.0 - air * (1.0 - launch_blend)))
	var sweep := m.sweep
	var pivot_turn := dive * (1.-air) * (1.-dodge_w) * (1.-_launch)
	# Compress over the rear leg, bring the pelvis in toward the axis,
	# then absorb the end of the turn before extending the heel again.
	var shift_in := Vector3(.043,.043,-.005)*sweep.tuck
	shift_in += Vector3(.039,-.038,.016)*sweep.load_weight
	shift_in += Vector3(-.031,.012,-.025)*sweep.push
	shift_in += Vector3(-.025,-.041,-.028)*sweep.catch
	pivot += (root*shift_in - Vector3(low_pose.x,0.,low_pose.z)*sweep.tuck)*pivot_turn
	pivot = pivot.lerp(Vector3(0.0, 0.64 + air * 0.24, 0.0), _tuck)
	if _side_roll > 0.001:
		pivot = pivot.lerp(Vector3(0.0, 0.72 + 0.16 * sin(PI * roll) + air * 0.14, 0.0), _side_roll)
	if _backflip > 0.001:
		pivot = pivot.lerp(Vector3(0.0, 0.96 + 0.26 * sin(PI * roll), 0.04), _backflip)
	if vault_w > 0.001:
		var mp := m.mantle_progress
		pivot = pivot.lerp(Vector3(0.0, 0.78 + 0.14 * sin(PI * mp), -0.10 * sin(PI * mp)), vault_w)
	if hl_w > 0.001:
		var hl_depth := 1.0 - smoothstep(0.62, 1.0, m.hard_land_prog) * 0.45
		pivot = pivot.lerp(Vector3(0.04, lerpf(0.72, 0.37, hl_depth), 0.04), hl_w)
	if slam_rec_w > 0.001:
		var rec_depth := 1.0 - smoothstep(0.52, 1.0, m.slam_recover_prog) * 0.72
		pivot = pivot.lerp(Vector3(0.04, lerpf(0.76, 0.38, rec_depth), -0.04), slam_rec_w)

	var turn := MeleePoses.body_turn(m.melee_kind, m.melee_phase, air,rig.grip) * m.melee_weight.x
	if not rig.preview and not rig.enemy:
		turn = rig.melee_blend.turn(turn, dt)
	turn *= (1.0 - dodge_w) * (1.0 - _launch)
	pivot += Vector3(0.0, -0.08, -0.14) * turn.w

	var centre := Vector3(0.0, 0.08, -0.14) * _tuck + Vector3(0.0, 0.12, 0.04) * _backflip + Vector3(0.0, 0.08, 0.0) * _side_roll
	pivot += centre - tumble * centre
	if m.flip_tuck > 0.001:
		var flip_c := Vector3(0.0, 0.08, -0.04) * m.flip_tuck
		pivot += flip_c - front_flip * flip_c

	var leap := m.scissor * m.lead
	var brace := (1.0 - _launch) * (1.0 - dodge_w)
	var dash := m.wall_dash*brace
	var climb := m.wall_climb*brace
	var latch := m.wall_latch
	var n := m.torso_wall_n
	var drive := m.wall_stride.drive
	var float_out := m.wall_stride.flight
	var reach := drive * m.torso_wall_side * dash
	var travel := m.glide_vel
	var tangent := Vector3.UP.cross(n).normalized()
	# Tuck the weapon-side shoulder against the wall on entry. The
	# supporting elbow clears first as the body moves away.
	var guard := m.wall_guard*brace
	var away := Basis.IDENTITY
	if not tangent.is_zero_approx():
		away = Basis(tangent, (.055+.095*drive+.145*float_out)*dash-.127*guard - (.34-.13*drive)*climb)
	var costume = rig.costume
	var cross_reach := 0.048 if costume and costume.profile.small else 0.012
	var sit := 0.022 + cross_reach * maxf(0.0, -n.x)
	pivot += n*((-.022+.089*float_out)*dash-.031*guard + (.102+.043*drive)*climb - sit*latch*brace)
	pivot += tangent*m.wall_step*.047*climb
	pivot.y += (drive*.068-.042)*(dash+climb)

	var idle := (1.0 - gait) * (1.0 - dive) * (1.0 - air) * (1.0 - dodge_w) * (1.0 - ads) * (1.0 - duck) * (1.0 - vault_w) * (1.0 - hl_w)
	var shift := sin(rig.clock * 1.13) * idle
	var stance: Dictionary = STANCES[rig.hero] if rig.preview and STANCES.has(rig.hero) else Showcase.NO_STANCE
	var hip_roll := -lean * 0.42 * gait * support * (1.0 - ads * 0.70)
	if stance:
		pivot += stance.hip
		pivot.x += 0.009 * shift
		hip_roll = stance.roll + 0.011 * shift

	# Use one set of weights for lean, turn and shoulder counter-rotation.
	# Do not add a flash of the shouldered pose when jog and sprint overlap.
	var travel_w := (1.0 - ads) * (1.0 - air) * (1.0 - dive) * (1.0 - dodge_w) * (1.0 - vault_w) * (1.0 - hl_w)
	var sprint_free := clampf(m.relaxed.x, 0.0, 1.0) * travel_w
	var jog_free := clampf(m.jog.x * travel_w, 0.0, travel_w - sprint_free)
	var ready_w := 1.0 - sprint_free - jog_free
	var sprint_lean: float = stride_sys.sprint.lean * stride_sys.sprint_weight * sprint_free
	var pelvis_run_lean := (-0.068 * jog_free - 0.148 * sprint_free - 0.048 * _running * ready_w) * gait * support
	pelvis_run_lean -= .45 * sprint_lean
	var bf_arch := sin(PI * clampf(roll, 0.0, 1.0)) * _backflip
	var hip_yaw := 0.025 * shift + m.drift + stride_sys.twist + 0.58 * dive + 0.28 * m.kick.x * air + leap * 0.43 + reach * 0.26 + 0.28 * hl_w + 0.30 * slam_rec_w
	hip_yaw += turn.x + cut.y
	hip_yaw += (.13*sweep.push - .32*sweep.tuck - .25*sweep.follow)*pivot_turn
	hip_roll += (.13*sweep.tuck-.07*sweep.catch)*pivot_turn
	var hip_pitch := -0.13 * duck - 0.28 * _tuck + 0.34 * bf_arch - 0.38 * m.flip_tuck - 0.26 * hl_w - 0.28 * slam_rec_w + pelvis_run_lean + stride_sys.stride_pitch * support
	hip_pitch -= (.085*sweep.push+.105*sweep.catch)*pivot_turn
	if slam_dive_w > 0.001:
		hip_pitch = lerpf(hip_pitch, lerpf(-0.34, 0.18, m.slam_windup), slam_dive_w)
	if wall_atk_w > 0.001:
		hip_pitch = lerpf(hip_pitch, -0.44 + m.wall_attack_pitch * 0.55, wall_atk_w)
	var hips := root * Basis.from_euler(Vector3(hip_pitch, hip_yaw, hip_roll + stride_sys.bank - 0.18 * dive - 0.14 * m.kick.x * air + 0.15 * leap))
	hips = hips.slerp(root, _launch)
	if lift > 0.01:
		var incline := signf(travel.y) * smoothstep(0.0, 0.8, absf(travel.y)) * deg_to_rad(32.0 if travel.y > 0.0 else 26.0)
		var lateral := -deg_to_rad(30.0) * signf(travel.x) * smoothstep(0.10, 0.75, absf(travel.x))
		hips = hips.slerp(root * Basis.from_euler(Vector3(incline, -0.13 * travel.x, lateral)), lift * brace)
	hips = away * hips * Basis(Vector3.UP, climb * m.wall_step * .22 + latch * n.x * .46)

	var stride_nod := -(0.014 + 0.012 * _running) * stride_sys.pulse * support * (1.0 - ads * 0.65)
	var accel_lean := clampf(m.brake.x * 0.78, -0.16, 0.15) * support * (1.0 - ads * 0.72)
	var nod := -0.045 - _running * gait * 0.160 - sprint_free * gait * 0.130 - jog_free * gait * 0.062 + stride_nod + accel_lean - 0.40 * compression
	nod -= maxf(duck, slam) * 0.56 * (1.0 - dive) * (1.0 - air) * (1.0 - hl_w)
	nod = lerpf(nod, -0.08, dive)
	nod = lerpf(nod, -0.22 - 0.20 * m.extend + 0.08 * m.descent - 0.18 * lift, air)
	nod = lerpf(nod, 0.22, m.kick.x * air * (1.0 - _launch))
	nod = lerpf(nod, -0.10, _launch) - 0.22 * m.scissor
	nod -= 0.82 * m.flip_tuck * (1.0 - dodge_w) * (1.0 - _launch)
	nod = lerpf(nod, -0.84, _tuck) - 0.6 * slam
	if _side_roll > 0.001:
		nod = lerpf(nod, -0.18, _side_roll)
	if _backflip > 0.001:
		nod = lerpf(nod, 0.52 * bf_arch + 0.10, _backflip)
	if vault_w > 0.001:
		nod = lerpf(nod, -0.68 * sin(PI * m.mantle_progress) - 0.14, vault_w)
	if hl_w > 0.001:
		var hl_depth2 := 1.0 - smoothstep(0.55, 1.0, m.hard_land_prog) * 0.65
		nod = lerpf(nod, -0.74 * hl_depth2, hl_w)
	if slam_dive_w > 0.001:
		nod = lerpf(nod, lerpf(-0.72, 0.32, m.slam_windup), slam_dive_w)
	if slam_rec_w > 0.001:
		var sr_d := 1.0 - smoothstep(0.50, 1.0, m.slam_recover_prog) * 0.72
		nod = lerpf(nod, -0.76 * sr_d, slam_rec_w)
	if wall_atk_w > 0.001:
		nod = lerpf(nod, -0.58 + m.wall_attack_pitch * 0.45, wall_atk_w)

	var loose := (1.0 - dodge_w) * (1.0 - dive) * (1.0 - _launch) * (1.0 - hl_w) * (1.0 - slam_rec_w)
	nod -= m.heave.x * loose
	# The shoulder line includes clavicle motion. Apply a smaller arc
	# to the whole chest, with less freedom for a supported long gun.
	var carry := jog_free*.66 + sprint_free
	if WeaponSpecs.is_bow(rig.grip) or WeaponSpecs.is_melee(rig.grip):
		carry *= .45
	elif WeaponSpecs.is_heavy_caliber(rig.grip):
		carry *= .64
	var run_weight := carry * stride_sys.forward_run * (1.-m.melee_weight.x) * (1.-reload)
	var shoulder_scale := lerpf(1., stride_sys.sprint.shoulders, stride_sys.sprint_weight)
	nod -= sprint_lean
	var upper := stride_sys.capture.upper
	var base_twist := -0.43 * ready_w - 0.18 * jog_free
	# Let the arms carry most of the swing instead of rotating the rib cage
	# through the entire opposite hip arc, especially with a shouldered rifle.
	var counter_rot := 0.42 * ready_w + 0.52 * jog_free + 0.63 * sprint_free
	nod += turn.z - 0.78 * cut.x
	nod -= (.21*sweep.load_weight + .18*sweep.tuck + .105*sweep.follow)*brace
	nod -= (.085*sweep.push + .22*sweep.catch)*pivot_turn
	var chest_swing := lerpf(counter_rot * stride_sys.drive, -deg_to_rad(upper.x)*.37*shoulder_scale, run_weight)
	nod -= (deg_to_rad(upper.w-6.45)*.48 + stride_nod*.55)*run_weight
	var twist := base_twist - chest_swing + turn.y + 0.14 * gait * ready_w * (1.0 - ads)
	twist += m.shoulder_turn.x * (1.0 - 0.75 * ads) * loose
	# The ready stance already twists the chest away from the lead knee.
	twist -= leap * 0.49 + reach * 0.34 + 0.085 * dive + 0.18 * m.kick.x * air + 0.24 * m.wall.x * m.torso_wall_side
	if hl_w > 0.001:
		twist = lerpf(twist, -0.32, hl_w)
	if slam_rec_w > 0.001:
		twist = lerpf(twist, 0.28 * (1.0 - smoothstep(0.55, 1.0, m.slam_recover_prog)), slam_rec_w)
	nod -= 0.20 * rig._bow
	twist += 0.22 * rig._bow

	var shoulder_sway := (-0.72 * stride_sys.bank - (0.012 + 0.010 * sprint_free) * stride_sys.arm_pump) * support
	# Keep the head over the support line without damping the turn itself.
	shoulder_sway *= 1.0 - 0.55 * stride_sys.forward_run
	# Retain the delay between shoulder drop and peak axial rotation.
	shoulder_sway = lerpf(shoulder_sway,deg_to_rad(upper.y)*.30*shoulder_scale,run_weight)
	var bank := -hip_roll * 0.55 - lean + 0.016 * shift + lift * 0.18 + shoulder_sway + 0.18 * dive + 0.14 * m.kick.x * air - 0.28 * reach
	var sighted := ads * (1.0 - air * (1.0 - lift)) * (1.0 - dive) * (1.0 - dodge_w)
	twist = lerpf(twist, -0.50, 0.65 * sighted)
	bank *= 1.0 - 0.58 * sighted
	bank -= (.12*sweep.load_weight + .36*sweep.reach - .065*sweep.catch)*brace

	var look := pitch * (1.0 - _launch) * (1.0 - dodge_w) * (1.0 - m.relaxed.x * 0.57)
	var torso := root * Basis.from_euler(Vector3(nod + look * 0.34 + _breath * 0.011, twist, bank))
	torso = torso.slerp(root * Basis(Vector3.UP, -0.10 + m.launch_twist_lag), _launch)
	torso = torso.slerp(root * Basis.from_euler(Vector3(-0.06 - 0.12 * travel.y + pitch * 0.56, -0.42, 0.0)), lift * brace)
	# Lead with the shoulder closest to the wall, opening after the push.
	var run_axis := Vector3(-.32+.09*drive,(.24-.43*drive)*m.torso_wall_side,-.055*m.torso_wall_side)
	torso = torso.slerp(root*Basis.from_euler(run_axis),dash)
	var climb_axis := Vector3(.035+.085*drive,-.32-.15*m.wall_step-.08*float_out,-.085*m.wall_step)
	torso = away*torso.slerp(root*Basis.from_euler(climb_axis),climb)
	var cross_turn := 1.32 if costume and costume.profile.small else 0.92
	var open_angle := -0.69 * n.z - cross_turn * maxf(0.0, -n.x)
	torso = torso.slerp(root * Basis.from_euler(Vector3(pitch * 0.30, open_angle, 0.18 * n.x)), latch * brace)
	# Hips initiate the turn, then the chest catches up through contact.
	var lead := -.12*sweep.load_weight + .37*sweep.reach + .39*sweep.follow
	var unwind := Basis(Vector3.UP, lead*brace)
	torso = unwind * torso

	# The lower spine stays nearer the loaded hip as the chest swings.
	var waist := hips.slerp(torso, 0.44 - .17*run_weight + 0.26 * _tuck + 0.16 * m.flip_tuck)
	rig._bones[0] = Transform3D(hips, pivot)
	var chest := pivot + waist.y * Plan.SPINE
	rig._bones[1] = Transform3D(torso, chest)
	var neck := chest + torso * Vector3(0.0, 0.408, -0.017)

	var head_bob := -0.012 * stride_sys.pulse * support * (1.0 - ads * 0.72)
	var head_level := -nod * 0.18 * gait * support * (1.0 - ads)
	var hl_head := lerpf(-0.28, 0.10, smoothstep(0.18, 0.65, m.hard_land_prog)) * hl_w
	var head_pitch := look * 0.82 + nod * (0.20 * (1.0 - gait * (1.0 - air))) + head_level + head_bob - 1.10 * _tuck - 0.58 * m.flip_tuck * (1.0 - dodge_w) + 0.48 * bf_arch + hl_head - 0.13 * reload + 0.44 * _launch
	head_pitch += (0.15 * m.heave.x - 0.3 * m.wrist_load.x) * loose * (1.0 - ads)
	var heading: float = -0.04 + float(rig._facing.head_gaze_yaw) * (1.0 - dodge_w) * (1.0 - _launch) - 0.16 * stride_sys.drive * support * (1.0 - ads * 0.80) + m.gaze.x * loose * (1.0 - ads) - 0.18 * _tuck
	var tilt := -lean * 0.36 + 0.26 * stride_sys.bank * support * (1.0 - ads * 0.75) - ads * 0.12 - 0.24 * _tuck
	var head_angles := Vector3(head_pitch, heading, tilt)
	head_angles.y -= .19*chest_swing*run_weight
	head_angles.z += .22*shoulder_sway*run_weight
	head_angles.x += (.34-.063*drive)*climb
	head_angles.y -= .105*m.torso_wall_side*dash
	# Look into the turn, then pick up the slide heading before the
	# shoulders settle. Avoid copying the weapon's full follow-through.
	head_angles.y += (.10*sweep.load_weight+.34*sweep.gaze-.26*sweep.follow-.12*sweep.catch)*brace
	head_angles.x -= (.035*sweep.tuck+.044*sweep.catch)*brace
	head_angles.z -= .085*sweep.reach*brace
	if rig.preview:
		head_angles = Showcase.head_angles(costume, rig.clock, shift, _breath, rig._bow, stance, heading, tilt)
	var head := unwind * root * Basis.from_euler(head_angles)
	head = head.slerp(away * head, .38 * maxf(dash, climb))
	var cheek: float = rig.stock_contact * brace
	var head_offset := Vector3(0.015 * ads, 0.105, -0.036) + Vector3(0.024, -0.014, -0.018) * cheek
	rig._bones[2] = Transform3D(head, neck + head * head_offset)

	return {
		"root": root,
		"unwind": unwind,
		"look": lerpf(look, pitch, maxf(lift, latch)),
		"ground_roll_weight": (0.55 if is_side_roll else 1.0) if (roll > 0.0 and air < 1.0 and not is_backflip) else 0.0,
	}
