extends RefCounted

const Plan = preload("res://scripts/characters/body_plan.gd")
const Pose = preload("res://scripts/characters/parkour_pose.gd")
const IK = preload("res://scripts/characters/runner_ik.gd")
const Buffer = preload("res://scripts/characters/runner_pose_buffer.gd")
const Showcase = preload("res://scripts/characters/rig/runner_showcase.gd")
const STANCES = Showcase.STANCES
const Wardrobe = preload("res://scripts/characters/playable_avatar.gd")

# Preserve sight alignment by retracting first. Only an obstructed barrel
# pivots about the grip. This never changes the controller's shot ray.
static func _clear_wall_gun(rig, rear: Vector3,weight: float) -> void:
	var _motion: Pose = rig._motion
	var grip: String = rig.grip
	var weapon: MeshInstance3D = rig.weapon
	var n := _motion.wall_local_n
	var muzzle: Vector3 = WeaponSpecs.get_gun_spec(grip).muzzle_offset
	var barrel := weapon.basis*(muzzle-rear)
	var hand := weapon.transform*rear
	var gap := _motion.wall_distance+n.dot(hand)
	var clearance := .088
	var retract := clampf(clearance-gap-n.dot(barrel),0.,.15)
	hand += n*retract
	gap += retract
	var axis := weapon.basis
	if gap+n.dot(barrel)<clearance and barrel.length_squared()>.001:
		var along := barrel.slide(n)
		var high := Vector3.UP.slide(n).normalized()
		# When looking directly into the surface there is no preferred
		# tangent. Raise the muzzle rather than flipping it left to right.
		along += high*(.19*(1.-smoothstep(.0,.19,along.length())))
		if along.is_zero_approx(): along = high
		var normal_part := clampf((clearance-gap)/barrel.length(),-.99,.99)
		var safe := along.normalized()*sqrt(1.-normal_part*normal_part)+n*normal_part
		axis = Basis(Quaternion(barrel.normalized(),safe.normalized()))*axis
	var butt := Vector3(0,.074,.192 if WeaponSpecs.is_pistol(grip) else .350)
	var butt_gap := gap+n.dot(axis*(butt-rear))
	hand += n*maxf(0.,.092-butt_gap)
	weapon.transform = weapon.transform.interpolate_with(Transform3D(axis,hand-axis*rear),weight)

static func _hold(rig, root: Basis,pitch: float,kick: float,step: float,dt: float) -> void:
	var _motion: Pose = rig._motion
	var _ik: IK = rig._ik
	var _bones: Array[Transform3D] = rig._bones
	var _cycle: bool = rig._cycle
	var costume: Wardrobe = rig.costume
	var preview: bool = rig.preview
	var hero: String = rig.hero
	var grip: String = rig.grip
	var weapon: MeshInstance3D = rig.weapon
	var _running: float = rig._running
	var _breath: float = rig._breath
	var _launch: float = rig._launch
	var _tuck: float = rig._tuck
	var _backflip: float = rig._backflip
	var dodge_w: float = maxf(_tuck, _backflip)
	var _bow: float = rig._bow
	var clock: float = rig.clock
	var stride: float = rig.stride
	var gait: float = rig.gait
	var air: float = rig.air
	var lift: float = rig.lift
	var reload: float = rig.reload
	var swing: float = rig.swing
	var slam: float = rig.slam
	var ads: float = rig.ads
	var swap: float = rig.swap
	var m := _motion
	var torso := _bones[1].basis
	var shoulders := _bones[1].origin+torso.y*(Plan.CLAVICLE-Plan.SPINE)
	var pace := m.relaxed.x if _cycle else _running*gait*(1.0-ads)
	# Contralateral phase-locked arm pump & double-frequency footstrike pulse from ground_stride
	var pump: float = rig._stride.arm_pump
	var pulse: float = rig._stride.pulse
	# The tuck is applied once, after computing the free wrist trajectory.
	# Fading it through the gun first produces an elbow reversal in mid-roll.
	var free := pace*(1.0-lift)*(1.0-reload)*(1.-m.wall_latch)
	var sight := pitch+kick*0.115+reload*0.58-swap*0.64+0.022*step
	var aim := root*Basis.from_euler(Vector3(sight,-reload*0.46,-reload*0.89))
	var lock := maxf(lift,m.wall_latch)*(1.-reload)*(1.-swap)*(1.-dodge_w)
	if lock>.001:
		aim = aim.slerp(Basis(Vector3.RIGHT,pitch+kick*.115),lock)
	var stock := shoulders+torso.x*(0.186-0.014*ads)+root.x*(.021*ads)
	stock += root*Vector3(0.018*step,0.003+ads*0.047-0.129*reload,-0.086+0.049*kick)
	if preview:
		var pose_angle := Vector3(-.45,.65,-.14)
		var butt := Vector3(-.018,-.089,-.043)
		if STANCES.has(hero):
			pose_angle = STANCES[hero].aim
			butt = STANCES[hero].butt
		pose_angle.x += _breath*.016+.18*_bow
		pose_angle.z += .15*_bow
		butt += Vector3(.042,.013,-.103)*_bow
		if costume:
			pose_angle += Vector3(-.23,-.22,.16)*costume.listen
			butt += Vector3(.035,-.052,-.014)*costume.listen
		pose_angle.z += .022*sin(clock*1.13-.47)
		aim = root*Basis.from_euler(pose_angle)
		stock += butt
	var rear := Vector3(0,-0.018,0.144)
	var support := Vector3(-0.012,0.015,-0.135)
	if grip in WeaponSpecs.GUN_ORDER:
		var spec := WeaponSpecs.get_gun_spec(grip)
		if WeaponSpecs.GUN_SPECS.has(grip): rear = spec.rear_grip
		support = spec.front_grip+Vector3(-0.015,-0.042,0.036)
	if WeaponSpecs.is_bow(grip):
		support = Vector3(-0.012, 0.006, -0.172)
		stock += root * Vector3(0.026, -0.010, -0.036)
	elif WeaponSpecs.is_pistol(grip):
		stock += aim * Vector3(-0.074, 0.035, -0.211)
		support = Vector3(-0.041, -0.019, 0.13)
	var pivot := _bones[0].origin
	if grip=="blade":
		aim = torso*Basis.from_euler(Vector3(0.46+slam*1.53,-0.92+swing*1.78,-0.8))
		weapon.transform = Transform3D(aim,pivot+root*Vector3(0.35-swing*0.52,0.19+absf(swing)*0.20,-0.34+0.14*pump))
		rear = Vector3.ZERO
	else:
		weapon.transform = Transform3D(aim,stock-aim*Vector3(0,0.056,0.358))
		# Tactical low-ready two-handed jog during RUN (non-aiming/non-firing):
		# couples rifle & arms into a rhythmic figure-8 stride sway + vertical footstrike weight bob
		# while keeping both hands locked on grip/foregrip.
		var jog_w := (m.jog.x if _cycle else 0.0)*(1.0-free)*(1.0-reload)*(1.0-lift)*(1.0-m.wall_latch)*(1.0-dodge_w)*(1.0-_launch)*(1.0-swap)*(1.0-ads)*(0.0 if preview else 1.0)
		if jog_w>0.001:
			var bow_scale := 0.45 if WeaponSpecs.is_pistol(grip) else 1.0
			var jog_aim := root*Basis.from_euler(Vector3(
				pitch*0.55+(-0.28+0.048*pump-0.036*pulse)*bow_scale,
				(0.66+0.078*pump)*bow_scale,
				(-0.14+0.052*pump)*bow_scale))
			var jog_stock := stock+root*Vector3(
				(0.014-0.024*pump)*bow_scale,
				(-0.218-0.026*pulse+0.016*absf(pump))*bow_scale,
				(-0.042+0.026*pump)*bow_scale)
			var low_ready := Transform3D(jog_aim,jog_stock-jog_aim*Vector3(0,0.056,0.358))
			weapon.transform = weapon.transform.interpolate_with(low_ready,jog_w)
		# Weighty contralateral Warframe-style one-handed athletic sprint carry:
		# right arm drives forward on left footstrike (pump=-1) and sweeps back on right footstrike (pump=+1).
		var weight := m.wrist_load.x
		var ready := root*Basis.from_euler(Vector3(
			-0.34-0.14*pump-0.055*pulse+0.12*air-0.34*weight,
			0.08+0.10*pump+0.48*m.carry_turn.x,-0.10-0.08*pump))
		var carry := shoulders+root*Vector3(
			0.268-0.026*pump+0.014*pulse,
			-0.425-0.032*pump+0.036*pump*pump-0.024*pulse-0.10*weight,
			-0.185+pump*0.135-0.12*weight)
		var loose := Transform3D(ready,carry-ready*rear)
		weapon.transform = weapon.transform.interpolate_with(loose,free)
		# Keep the long axis of the weapon close to the body in a twist.
		var stream := root*Basis.from_euler(Vector3(1.48,0.055,-0.12))
		var tucked := pivot+root*Vector3(0.263,0.255,-0.176)
		weapon.transform = weapon.transform.interpolate_with(Transform3D(stream,tucked-stream*rear),_launch)
		# Clear the knee path before folding the torso. Stow the long axis
		# alongside the dominant arm; the free forearm guards the face.
		var cradle := root*Basis.from_euler(Vector3(-0.72,-0.51,-0.33))
		var across := pivot+root*Vector3(0.418,0.193,-0.296)-cradle*rear
		weapon.transform = weapon.transform.interpolate_with(Transform3D(cradle,across),_tuck)
		if _backflip > 0.001:
			# Backspring: tuck firearm safely near right hip while sweeping through the arched flip
			var bf_aim := root * Basis.from_euler(Vector3(-0.35, -0.22, -0.18))
			var bf_pos := pivot + root * Vector3(0.32, 0.24, -0.20) - bf_aim * rear
			weapon.transform = weapon.transform.interpolate_with(Transform3D(bf_aim, bf_pos), _backflip)
		var wall_weight := minf(1.,m.wall_latch+m.wall_climb+m.wall_dash)*(1.-dodge_w)
		if wall_weight>.001: _clear_wall_gun(rig, rear,wall_weight)
		aim = weapon.basis
	# At high aim angles the foregrip may leave the support arm's reach.
	# Bring the rifle back toward the off shoulder before solving either arm.
	# This keeps the gun axis intact and leaves room for a soft elbow.
	rig._offhand = 0.0
	if _cycle and grip!="blade":
		var held := (1.-smoothstep(.01,.18,free+reload+_launch+dodge_w+swap))*maxf(1.-m.action.x,lift)*(1.-m.wall_latch)
		if held>0.:
			rig._foregrip = support
			rig._offhand = held
			var elbow_room := Plan.ARM+Plan.FOREARM-.031
			var socket := support+Basis(Vector3.BACK,.89)*Vector3(-.009,0,.072)
			var offset := weapon.transform*socket-(shoulders-torso.x*Plan.SHOULDER)
			var excess := offset.length()-elbow_room
			var correction := maxf(excess,0.)+.01*pow(maxf(0.,1.-absf(excess)/.04),2)
			weapon.position -= offset.normalized()*correction*held
	rig._grip_anchor = rear+Vector3(0.009,0,0.072)
	for i in range(1,-1,-1):
		var s: float = i*2.0-1.0
		var shoulder := shoulders+torso.x*s*Plan.SHOULDER
		var hand := weapon.transform*(rear if i else support)
		var wrist_basis := aim
		if i==0:
			if grip=="blade":
				hand = pivot+torso*Vector3(-0.4,0.15,0.19)
				wrist_basis = torso*Basis(Vector3.RIGHT,-1.4)
			else:
				hand = hand.lerp(weapon.transform*Vector3(-0.026,-0.11,0.01),reload)
				wrist_basis = aim*Basis(Vector3.BACK,0.89*(1.0-reload))
			# Contralateral athletic sprint arm swing (~78 deg tight front drive on right footstrike,
			# relaxed ~100 deg pendulum past hip, ~112 deg open back sweep on left footstrike).
			var run_hand := Vector3(
				-0.225+0.075*pump+0.015*pump*pump,
				-0.445+0.100*pump+0.125*pump*pump-0.022*pulse,
				-0.068-0.310*pump)
			var spread := Vector3(-0.46-0.15*m.descent,-0.264+0.24*m.scissor,0.096-0.31*m.ascent)
			var goal := shoulders+root*run_hand.lerp(spread,air)
			goal = goal.lerp(shoulders+root*Vector3(-0.195,0.59,-0.105),_launch)
			var open := lerpf(free,1.0,_launch)
			hand = hand.lerp(goal,open)
			hand += root*Vector3(-0.17,0.035,-0.18)*(4.0*open*(1.0-open))
			var swing_basis := root*Basis.from_euler(Vector3(-0.32+0.78*pump+2.15*_launch,0.24-0.22*pump,-0.16-0.14*pump))
			wrist_basis = wrist_basis.slerp(swing_basis,open)
			hand = hand.lerp(pivot+root*Vector3(-0.19,0.37,-0.455),_tuck)
			wrist_basis = wrist_basis.slerp(root*Basis.from_euler(Vector3(0.76,0.22,-0.44)),_tuck)
			if _backflip > 0.001:
				# Warframe Backspring off-arm reaches gracefully overhead/back through the apex
				var bf_hand := shoulders + root * Vector3(-0.34, 0.34, -0.10)
				hand = hand.lerp(bf_hand, _backflip)
				wrist_basis = wrist_basis.slerp(root * Basis.from_euler(Vector3(1.85, 0.15, -0.25)), _backflip)
		var wrist := hand+wrist_basis*Vector3(0.009*s,0,0.072)
		if i==0:
			wrist += root*Vector3(-.055,0,-.083)*sin(PI*_launch)
		var index: int = 6+i*6
		var pole := root*Vector3(s*(0.46+lift*0.38),-0.93,0.48+0.51*free)
		if i==0 and free>0.01 and _launch<0.1 and _tuck<0.1 and air<0.5:
			# Athletic sprint elbow points cleanly back-down-outward so the forearm bends naturally (~95 deg)
			var sprint_pole := root*Vector3(-0.42,-0.52,0.92)
			pole = pole.lerp(sprint_pole,free*(1.0-air))
		if i==0 and grip!="blade":
			# Keep the support elbow naturally dropped and outward-left of the
			# receiver so the forearm clears the magazine well in aim and hipfire.
			var hold_w := (1.0-free)*(1.0-reload)*(1.0-dodge_w)*(1.0-_launch)
			var clear_pole := (aim*Vector3(-0.78,-0.72,-0.12)+root*Vector3(-0.34,-0.52,0.06)).normalized()
			pole = pole.normalized().lerp(clear_pole,0.68*hold_w)
		if i==0:
			# Keep the elbow outside the receiver through the release of
			# a roll, even before the relaxed arm regains its full reach.
			pole = pole.lerp(root*Vector3(-.95,-.66,.08),_tuck)
			if _backflip > 0.001:
				pole = pole.lerp(root * Vector3(-0.55, 0.12, -0.82), _backflip)
		pole = pole.lerp(root*Vector3(.22*s,-.52,1.),_launch)
		if i==0:
			var n := m.wall_local_n
			var balance := shoulder+n*(.29+.14*m.hop)+Vector3(-.1,-.23+.09*m.wall_step,-.20)
			wrist = wrist.lerp(balance,m.wall_dash*(1.-dodge_w))
			var brace := minf(1.,m.wall_latch+m.wall_climb)*(1.-dodge_w)
			if brace>.001:
				# Project the palm onto the measured plane. Reserve enough arm
				# length for the normal component before sliding the hand up.
				var palm: Vector3 = rig._wall_contact(shoulder,shoulder,6)
				var height := .115+m.wall_climb*(.17+.19*m.hop)
				var slide := (Vector3.UP*height+Vector3.FORWARD*.21).slide(n)
				var span := sqrt(maxf(0.,pow(Plan.ARM+Plan.FOREARM-.05,2)-palm.distance_squared_to(shoulder)))
				wrist = wrist.lerp(palm+slide.limit_length(span),brace)
				wrist_basis = wrist_basis.slerp(Basis.looking_at(Vector3.UP.slide(n).normalized(),n),brace)
				pole = pole.lerp(Vector3(-.48,-1.,-.62)+n*.45,brace)
		_ik.solve(_bones,index,shoulder,wrist,pole,Plan.ARM,Plan.FOREARM,dt)
		_bones[index+2].basis = wrist_basis
		if i==1:
			weapon.position += _bones[index+2].origin-wrist

# The dominant palm drives the rifle after the joint filters. Close the
# residual error in the other hand without moving the gun a second time.
static func _support_hand(rig) -> void:
	var _ik: IK = rig._ik
	var _poses: Buffer = rig._poses
	var _current_gun: Transform3D = rig._current_gun
	var _foregrip: Vector3 = rig._foregrip
	var _offhand: float = rig._offhand
	var chest := _poses.current[0]*_poses.current[1]
	var upper := chest*_poses.current[6]
	var forearm := upper*_poses.current[7]
	var hand := forearm*_poses.current[8]
	var contact := _current_gun*_foregrip+hand.basis*Vector3(-.009,0,.072)
	var delta := contact-hand.origin
	var weight := _offhand*(1.-smoothstep(.017,.05,delta.length()))
	if weight<=0.: return
	var target := hand.origin-upper.origin+delta*weight
	_ik.contact(_poses.current,6,chest,upper,hand.basis,target,Plan.ARM,Plan.FOREARM,-1.)
