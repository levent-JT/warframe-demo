extends RefCounted

const Handling = preload("res://scripts/weapons/weapon_handling.gd")
const GroundWeapon = preload("res://scripts/characters/rig/ground_weapon_pose.gd")
const Bow = preload("res://scripts/weapons/geometry/bow_geometry.gd")
const Plan = preload("res://scripts/characters/body_plan.gd")
const Pose = preload("res://scripts/characters/parkour_pose.gd")
const IK = preload("res://scripts/characters/runner_ik.gd")
const Buffer = preload("res://scripts/characters/runner_pose_buffer.gd")
const Showcase = preload("res://scripts/characters/rig/runner_showcase.gd")
const MeleePoses = preload("res://scripts/characters/rig/melee_pose_library.gd")
const STANCES = Showcase.STANCES
const Wardrobe = preload("res://scripts/characters/playable_avatar.gd")

const PALM_OFFSET := Vector3(0.009,0,0.072)

static func rear_grip(grip: String) -> Vector3:
	if WeaponSpecs.is_melee(grip): return Vector3.ZERO
	if WeaponSpecs.GUN_SPECS.has(grip) or WeaponSpecs.is_bow(grip): return WeaponSpecs.get_gun_spec(grip).rear_grip
	return Vector3(0,-0.018,0.144)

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
	var _side_roll: float = rig._side_roll
	var dodge_w: float = maxf(_tuck, maxf(_backflip, _side_roll))
	var _bow: float = rig._bow
	var clock: float = rig.clock
	var stride: float = rig.stride
	var gait: float = rig.gait
	var dive: float = rig.dive
	var air: float = rig.air
	var lift: float = rig.lift
	var handling: Handling = rig._weapon_display.handling
	var reload: float = handling.weight if handling else rig.reload
	var swing: float = rig.swing
	var slam: float = rig.slam
	var ads: float = rig.ads
	var swap: float = rig.swap
	var m := _motion
	var vault_w := m.mantle.x
	# Special attacks override the normal strike blend. Release their grip
	# with the same envelope so the last frame cannot snap to a tucked gun.
	var strike := m.melee_weight.x * (1.0 - dodge_w) * (1.0 - _launch)
	var slam_rec_w := minf(strike, m.slam_recover.x * (1.0 - air) * (1.0 - dodge_w))
	var slam_dive_w := minf(strike, m.slam_dive.x * (1.0 - dodge_w))
	var wall_atk_w := minf(strike, m.wall_attack.x * (1.0 - dodge_w))
	var hl_w := m.hard_land.x * (1.0 - air) * (1.0 - dive) * (1.0 - dodge_w) * (1.0 - slam_rec_w)
	var dj_tuck := m.flip_tuck * (1.0 - _launch) * (1.0 - dodge_w) * (1.0 - lift) * (1.0 - ads)
	var torso := _bones[1].basis
	var shoulders := _bones[1].origin+torso.y*(Plan.CLAVICLE-Plan.SPINE)
	var pace := m.relaxed.x if _cycle else _running*gait*(1.0-ads)
	# Contralateral phase-locked arm pump & double-frequency footstrike pulse from ground_stride
	var pump: float = rig._stride.arm_pump
	var pulse: float = rig._stride.pulse
	# The tuck is applied once, after computing the free wrist trajectory.
	# Fading it through the gun first produces an elbow reversal in mid-roll.
	var free := pace*(1.0-lift)*(1.0-reload)*(1.-m.wall_latch)*(1.0-ads)
	var sight := pitch+kick*0.115+reload*0.58-swap*0.64+0.022*step*(1.0-ads)
	var aim := root*Basis.from_euler(Vector3(sight,-reload*0.46,-reload*0.89))
	if handling:
		aim = root * Basis.from_euler(Vector3(sight - reload*.62,0,0) + handling.tilt)
	var lock := maxf(lift,m.wall_latch)*(1.-reload)*(1.-swap)*(1.-dodge_w)
	if lock>.001:
		aim = aim.slerp(Basis(Vector3.RIGHT,pitch+kick*.115),lock)
	var stock := shoulders+torso.x*(0.186-0.014*ads)+root.x*(.021*ads)
	stock += root*Vector3(0.018*step*(1.0-ads),0.003+ads*0.047-0.129*reload,-0.086+0.049*kick)
	if handling:
		stock += root * Vector3(.01,-.03,-.043) * reload
	# Pull the raised stock into the shoulder pocket without moving the ray.
	stock += root*Vector3(-0.056,0.009,0.025)*rig.stock_contact*(1.0-dodge_w)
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
	var rear := handling.rear if handling else rear_grip(grip)
	var support := Vector3(-0.012,0.015,-0.135)
	if grip in WeaponSpecs.GUN_ORDER:
		var spec := WeaponSpecs.get_gun_spec(grip)
		support = spec.front_grip+Vector3(-0.015,-0.042,0.036)
	var carry_bow := 0.0
	var support_roll := 0.89
	var bow := WeaponSpecs.is_bow(grip)
	if bow:
		support = WeaponSpecs.get_gun_spec(grip).front_grip
		support_roll = -0.62
		# A tensioned string needs both hands. Keep the loaded bow across
		# the chest through a corkscrew or somersault, even without ADS.
		var stow_weight := 1.0 - smoothstep(0.0,1.0,rig.bow_hold)
		_launch *= stow_weight
		dj_tuck *= stow_weight
		# Move the bow into the right hand when the left arm has to brace
		# against a wall, protect the head, or support a landing.
		var brace := maxf(maxf(vault_w,hl_w),maxf(m.wall_latch,maxf(m.wall_climb,m.wall_dash)))
		# dj_tuck already excludes launch and dodge. A direct cancel
		# should keep the grip in the same hand through both phases.
		carry_bow = maxf(brace, 1.0 - (1.0 - dodge_w) * (1.0 - _launch) + dj_tuck)
		# Only display tension once the left hand returns to the riser.
		# The combat charge clock keeps running independently.
		if _cycle:
			rig.bow_draw = minf(rig.bow_draw, 1.0 - smoothstep(0.02,0.30,carry_bow))
		if not preview and Bow.string_index(weapon) >= 0:
			rear.z += Bow.STRING_TRAVEL * rig.bow_draw
		# Keep the left palm on the riser when running. Only the nock
		# travels back toward the cheek as the right elbow opens.
		free = 0.0
		stock += root * Vector3(-0.083, 0.010, -0.025)
	elif WeaponSpecs.is_pistol(grip):
		stock += aim * Vector3(-0.074, 0.035, -0.211)
		support = Vector3(-0.041, -0.019, 0.13)
	var pivot := _bones[0].origin
	var is_blade := WeaponSpecs.is_melee(grip)
	var melee_spec := WeaponSpecs.get_melee_stats(WeaponSpecs.resolve_melee_id(grip)) if is_blade else {}
	var two_handed := melee_spec.has("support_z")
	if two_handed:
		free = 0.
		support = Vector3(0,0,melee_spec.support_z)
	var firearm := not (bow or is_blade or preview) and _cycle
	var butt_w := 0.0 if (is_blade or preview or not rig.melee_blend.allows_butt()) else strike
	var braced := GroundWeapon.brace(grip, air, dodge_w, _launch, dive) * free if firearm else 0.0
	free -= braced
	var jog_w := m.jog.x if _cycle and not preview else 0.0
	jog_w *= (1.0-reload) * (1.0-lift) * (1.0-m.wall_latch) * (1.0-dodge_w) * (1.0-_launch) * (1.0-ads)
	jog_w = (jog_w + braced) * (1.0-swap)
	var loose_w := free * (1.0-air) * (1.0-dive) * (1.0-dodge_w) * (1.0-strike) * (1.0-_launch) * (1.0-vault_w) * (1.0-hl_w)
	if _cycle:
		rig.arm_release = Vector2(free, loose_w if firearm else 0.0)
	var melee_left_hand := Vector3.ZERO
	var melee_left_basis := torso
	var use_melee_left := false
	if is_blade:
		var b_res := MeleePoses.solve_blade(
			melee_spec, shoulders, root, torso, m, preview, _breath, pump,
			dodge_w, _launch, slam_dive_w, slam_rec_w, wall_atk_w
		)
		weapon.transform = b_res["weapon_xform"] as Transform3D
		melee_left_hand = b_res["left_hand"] as Vector3
		melee_left_basis = b_res["left_basis"] as Basis
		use_melee_left = true
		aim = weapon.basis
	else:
		var depth := handling.stock_depth if handling else .358
		weapon.transform = Transform3D(aim,stock-aim*Vector3(0,0.056,depth))
		if firearm and jog_w + free > 0.0:
			weapon.transform = GroundWeapon.carry(weapon.transform, root, Transform3D(torso, shoulders),
					rear, grip, pitch, rig._stride, m, jog_w, free, braced, air)
		elif jog_w > 0.0 and bow:
			var bow_axis := root * Basis.from_euler(Vector3(
				pitch * 0.50 + (-0.30 + 0.062*pump - 0.044*pulse)*0.25,
				(0.62 + 0.095*pump)*0.25, (-0.14 + 0.060*pump)*0.25))
			var bow_stock := stock + root * Vector3(0.016-0.032*pump,
				-0.205-0.036*pulse+0.022*absf(pump), -0.048+0.034*pump) * 0.25
			var upright := Transform3D(bow_axis, bow_stock - bow_axis * Vector3(0,0.056,0.358))
			weapon.transform = weapon.transform.interpolate_with(upright, jog_w)
		elif free > 0.0:
			var loose := GroundWeapon.airborne(root, shoulders, rear, rig._stride, m, air)
			weapon.transform = weapon.transform.interpolate_with(loose, free)
		# Bullet Jump: streamline firearm flush against right ribcage along corkscrew axis!
		var stream := root*Basis.from_euler(Vector3(1.38,0.12,-0.16))
		var tucked := pivot+root*Vector3(0.24,0.22,-0.16)
		# The wrist follows the torso into the spin. Turning a lowered
		# muzzle all the way up during the initial tilt overloads the grip.
		var stow := _launch * smoothstep(0.0, 0.105, m.launch_time)
		weapon.transform = weapon.transform.interpolate_with(Transform3D(stream,tucked-stream*rear),stow)
		# Double Jump compact tuck: draw firearm cleanly beside right flank during somersault!
		if dj_tuck > 0.001:
			var dj_aim := root * Basis.from_euler(Vector3(-0.55, -0.35, -0.25))
			var dj_pos := pivot + root * Vector3(0.32, 0.22, -0.26) - dj_aim * rear
			weapon.transform = weapon.transform.interpolate_with(Transform3D(dj_aim, dj_pos), dj_tuck)
		# Forward Roll: clean diagonal stow beside right thigh (zero crushed 165-deg elbow!)
		var cradle := root*Basis.from_euler(Vector3(-0.56,-0.34,-0.28))
		var across := pivot+root*Vector3(0.34,0.16,-0.26)-cradle*rear
		weapon.transform = weapon.transform.interpolate_with(Transform3D(cradle,across),_tuck)
		if _side_roll > 0.001:
			# Lateral Sidespring: hold firearm compactly parallel across torso/right rib
			var sr_aim := root * Basis.from_euler(Vector3(-0.32, -0.28, -0.22))
			var sr_pos := pivot + root * Vector3(0.30, 0.22, -0.24) - sr_aim * rear
			weapon.transform = weapon.transform.interpolate_with(Transform3D(sr_aim, sr_pos), _side_roll)
		if _backflip > 0.001:
			# Backspring: tuck firearm safely near right hip while sweeping through the arched flip
			var bf_aim := root * Basis.from_euler(Vector3(-0.32, -0.20, -0.16))
			var bf_pos := pivot + root * Vector3(0.30, 0.22, -0.22) - bf_aim * rear
			weapon.transform = weapon.transform.interpolate_with(Transform3D(bf_aim, bf_pos), _backflip)
		if hl_w > 0.001:
			# Hard Landing 3-point impact: pull firearm cleanly out to right flank while left palm slams floor!
			var hl_aim := root * Basis.from_euler(Vector3(-0.28, 0.22, -0.18))
			var hl_pos := pivot + root * Vector3(0.34, 0.16, -0.22) - hl_aim * rear
			weapon.transform = weapon.transform.interpolate_with(Transform3D(hl_aim, hl_pos), hl_w)
		if butt_w > 0.01:
			weapon.transform = MeleePoses.solve_gun_butt(
				shoulders, root, torso, m, weapon.transform, rear,
				butt_w, slam_dive_w, slam_rec_w, wall_atk_w
			)
	rig.bow_transfer = carry_bow
	if carry_bow > 0.0:
		# Transfer around the hand after choosing the pose. Moving the
		# anchor during the tuck would swing the wrist through the shoulder.
		var carried := rear.lerp(support,carry_bow)
		weapon.position += weapon.basis * (rear - carried)
		# Keep the free palm on its outgoing path as the bow changes hands.
		support += carried - rear
		rear = carried
	var arm_frame := Transform3D(torso, shoulders)
	if _cycle:
		weapon.transform = rig.melee_blend.grip(arm_frame, weapon.transform, rear, grip)
		aim = weapon.basis
	if not is_blade:
		var wall_weight := minf(1.,m.wall_latch+m.wall_climb+m.wall_dash)*(1.-dodge_w)*(1.-_launch)
		var guard := m.wall_guard*(1.-dodge_w)*(1.-_launch)
		if firearm and guard>.001:
			var tuck := guard*(1.-reload)*(1.-ads)
			var safe := root*Basis.from_euler(Vector3(-.06,.37,-.22))
			var palm := shoulders+root*Vector3(.128,-.19,-.25)
			weapon.transform = GroundWeapon.blend(weapon.transform,Transform3D(safe,palm-safe*rear),rear,tuck)
		if wall_weight>.001: _clear_wall_gun(rig, rear,wall_weight)
		aim = weapon.basis
	# Let the supporting palm cross the handguard instead of pointing
	# down the barrel. Use the same wrist frame for reach and final IK.
	var support_axis := Basis(Vector3.BACK, support_roll * (1.0 - reload))
	if handling:
		support_axis = handling.axis
		support = handling.front + support_axis * Vector3(-.024,0,.001)
		support.z += handling.support_slide * (1.0 - reload)
	if firearm and not WeaponSpecs.is_pistol(grip):
		support_axis = Basis(Vector3.UP, -0.43 * jog_w) * support_axis
	rig._offhand = 0.0
	if two_handed:
		rig._foregrip = support
		rig._offhand = (1.-free)*(1.-dodge_w)*(1.-_launch)*(1.-vault_w)*(1.-hl_w)*(1.-m.wall_support)
	if _cycle and not is_blade:
		var held := (1.-smoothstep(.01,.18,free+reload+_launch+dodge_w+swap+vault_w+hl_w+dj_tuck))*maxf(1.-m.action.x,lift)*(1.-m.wall_latch)
		held = maxf(held, butt_w * (1.0 - reload) * (1.0 - swap) * (1.0 - vault_w) * (1.0 - m.wall_latch))
		if held>0.:
			rig._offhand = held
			var elbow_room := Plan.ARM+Plan.FOREARM-.031
			var socket := support+support_axis*Vector3(-.009,0,.072)
			var offset := weapon.transform*socket-(shoulders-torso.x*Plan.SHOULDER)
			if butt_w > 0.0:
				# Preserve room for the folded elbow when the long barrel
				# sweeps across the left shoulder. Move both grips together.
				var depth := -offset.dot(torso.z)
				var push := maxf(0.0, 0.23 - depth) * butt_w
				weapon.position -= torso.z * push
				offset -= torso.z * push
			var excess := offset.length()-elbow_room
			var correction := maxf(excess,0.)+.01*pow(maxf(0.,1.-absf(excess)/.04),2)
			if handling:
				# Slide the palm down the rail before drawing a long stock
				# through the shoulder to compensate for limited reach.
				var slide := minf(.061, correction) * held
				support.z += slide
				correction -= slide
			rig._foregrip = support
			weapon.position -= offset.normalized()*correction*held
	rig._grip_anchor = rear+PALM_OFFSET
	for i in range(1,-1,-1):
		var s: float = i*2.0-1.0
		var shoulder := shoulders+torso.x*s*Plan.SHOULDER
		var hand := weapon.transform*(rear if i else support)
		var wrist_offset := Vector3(0.009*s,0,0.072)
		var wrist_basis := aim
		var elbow_axis := Vector3.ZERO
		if i==0:
			if two_handed:
				wrist_basis = aim * Basis(Vector3.BACK,1.16 if support.z<0. else .38)
			elif is_blade:
				hand = melee_left_hand if use_melee_left else (pivot+torso*Vector3(-0.34,0.12,-0.18))
				wrist_basis = melee_left_basis if use_melee_left else (torso*Basis(Vector3.RIGHT,-0.4))
			elif handling:
				wrist_basis = aim * support_axis
			else:
				var load_point := Vector3(-0.026, -0.11, 0.01).lerp(Vector3(-0.018, -0.012, -0.022), rig.shell_push)
				hand = hand.lerp(weapon.transform * load_point, reload)
				wrist_basis = aim * support_axis
			var run_hand := Vector3(
				-0.240+0.060*pump-0.010*pump*pump,
				-0.385+0.085*pump+0.050*pump*pump-0.018*pulse,
				-0.065-0.275*pump)
			var spread := Vector3(-0.42-0.12*m.descent,-0.26+0.20*m.scissor,0.08-0.26*m.ascent)
			var goal := shoulders+root*run_hand.lerp(spread,air)
			var swing_basis := root*Basis.from_euler(Vector3(-0.32+0.78*pump+1.25*_launch,0.24-0.22*pump,-0.16-0.14*pump))
			if firearm and free > 0.0:
				elbow_axis = root * GroundWeapon.upper_arm(rig._stride)
				var moving := GroundWeapon.free_hand(root, shoulder, elbow_axis, rig._stride, wrist_offset)
				var swing_w := (1.0-air)*(1.0-_launch)
				goal = goal.lerp(moving.origin, swing_w)
				swing_basis = swing_basis.slerp(moving.basis, swing_w)
			# Bullet Jump: pull free arm sleekly tight along upper chest/lead shoulder (no outstretched antenna arm!)
			goal = goal.lerp(shoulders+root*Vector3(-0.15, 0.16, -0.26), _launch)
			var open := lerpf(free,1.0,_launch) * (1.0 - (m.melee_weight.x if is_blade else butt_w))
			var arc := Vector3(-0.14,0.025,-0.14)
			if firearm:
				# Keep the trailing elbow bent while it clears the hip.
				var reach := smoothstep(4.0, 12.0, -m.relaxed.y)
				var trailing := 1.0 - smoothstep(-0.88, 0.28, pump)
				open += 0.48 * open * (1.0-open) * trailing * reach * (1.0-air) * (1.0-_launch)
				var regrip := Vector3(-0.046, 0.054, -0.078).lerp(Vector3(-0.02, -0.012, -0.028), trailing)
				var path := Vector3(-0.105, -0.012, -0.046).lerp(regrip, reach)
				arc = arc.lerp(path, (1.0-air)*(1.0-_launch))
			hand = hand.lerp(goal,open)
			hand += root*arc*(4.0*open*(1.0-open))
			wrist_basis = wrist_basis.slerp(swing_basis,open)
			# Ground Slide off-hand balance sweep (when not ADS/reloading/gun-butt melee)
			var slide_arm_w := (0.0 if bow else dive) * (1.0 - air) * (1.0 - ads) * (1.0 - reload) * (1.0 - dodge_w) * (1.0 - _launch) * (1.0 - butt_w)
			if slide_arm_w > 0.001 and not two_handed:
				slide_arm_w *= 1.-m.sweep.reach
				var sl_hand := shoulders + root * Vector3(-0.36, -0.32, 0.22)
				hand = hand.lerp(sl_hand, slide_arm_w)
				wrist_basis = wrist_basis.slerp(root * Basis.from_euler(Vector3(-0.55, 0.35, -0.28)), slide_arm_w)
			# Double Jump compact somersault arm tuck
			if dj_tuck > 0.001:
				hand = hand.lerp(pivot + root * Vector3(-0.22, 0.24, -0.34), dj_tuck)
				wrist_basis = wrist_basis.slerp(root * Basis.from_euler(Vector3(0.55, 0.24, -0.35)), dj_tuck)
			# Forward Roll: clean protective forearm guard across brow/chest (~95 deg elbow, zero 165-deg crush!)
			hand = hand.lerp(pivot+root*Vector3(-0.24,0.26,-0.36),_tuck)
			wrist_basis = wrist_basis.slerp(root*Basis.from_euler(Vector3(0.62,0.22,-0.38)),_tuck)
			# Lateral Sidespring: compact forearm guard across ribs
			if _side_roll > 0.001:
				hand = hand.lerp(pivot + root * Vector3(-0.24, 0.24, -0.30), _side_roll)
				wrist_basis = wrist_basis.slerp(root * Basis.from_euler(Vector3(0.35, 0.25, -0.30)), _side_roll)
			if _backflip > 0.001:
				# Warframe Backspring off-arm sweeps gracefully wide & overhead through layout apex!
				var bf_hand := shoulders + root * Vector3(-0.36, 0.26, -0.18)
				hand = hand.lerp(bf_hand, _backflip)
				wrist_basis = wrist_basis.slerp(root * Basis.from_euler(Vector3(1.55, 0.15, -0.22)), _backflip)
			if vault_w > 0.001:
				# Ledge Mantle: left hand PLANTS FIRMLY on ledge lip during climb (0..0.72), then pushes off cleanly!
				var mp := m.mantle_progress
				var plant_w := vault_w * (1.0 - smoothstep(0.62, 0.92, mp))
				var lip := m.ledge_local_point + Vector3(-0.18, 0.04, 0.04)
				var to_lip := (lip - shoulder).limit_length(Plan.ARM + Plan.FOREARM - 0.04)
				hand = hand.lerp(shoulder + to_lip, plant_w)
				wrist_basis = wrist_basis.slerp(root * Basis.from_euler(Vector3(-0.85, 0.10, -0.18)), plant_w)
			if hl_w > 0.001:
				# Iconic Warframe 3-point Hard Landing: left palm SLAMS DOWN ONTO FLOOR!
				var slam_w := hl_w * (1.0 - smoothstep(0.65, 1.0, m.hard_land_prog))
				var floor_palm := Vector3(-0.26, 0.055, -0.32)
				var to_floor := (floor_palm - shoulder).limit_length(Plan.ARM + Plan.FOREARM - 0.035)
				hand = hand.lerp(shoulder + to_floor, slam_w)
				wrist_basis = wrist_basis.slerp(root * Basis.from_euler(Vector3(-1.35, 0.12, -0.14)), slam_w)
			if _cycle:
				var support_pose: Transform3D = rig.melee_blend.support(arm_frame, Transform3D(wrist_basis, hand))
				hand = support_pose.origin
				wrist_basis = support_pose.basis
		var wrist := hand + wrist_basis * wrist_offset
		if i==0:
			wrist += root*Vector3(-.045,0,-.065)*sin(PI*_launch)
		var index: int = 6+i*6
		var pole := root*Vector3(s*(0.46+lift*0.38),-0.93,0.48+0.51*free)
		if i == 0 and firearm:
			pole = pole.normalized().lerp(elbow_axis, loose_w)
		elif i==0 and free>0.01 and _launch<0.1 and dodge_w<0.1 and air<0.5:
			# Athletic sprint elbow points cleanly down-back-outward (never chicken-winging behind neck!)
			var sprint_pole := root*Vector3(-0.32,-0.82,0.48)
			pole = pole.lerp(sprint_pole,free*(1.0-air))
		if i==0 and not is_blade:
			var hold_w := (1.0-free*(1.0-butt_w))*(1.0-reload)*(1.0-dodge_w)*(1.0-_launch)*(1.0-vault_w)*(1.0-hl_w)*(1.0-dj_tuck)
			var clear_pole := (aim*Vector3(-0.78,-0.72,-0.12)+root*Vector3(-0.34,-0.52,0.06)).normalized()
			pole = pole.normalized().lerp(clear_pole,0.68*hold_w)
		if i==0:
			pole = pole.lerp(root*Vector3(-.88,-.64,.16),maxf(_tuck, maxf(_side_roll, dj_tuck)))
			if _backflip > 0.001:
				pole = pole.lerp(root * Vector3(-0.55, 0.12, -0.82), _backflip)
			if hl_w > 0.001:
				pole = pole.lerp(root * Vector3(-0.62, 0.18, 0.76), hl_w)
			if vault_w > 0.001:
				pole = pole.lerp(root * Vector3(-0.52, 0.25, 0.80), vault_w)
		pole = pole.lerp(root*Vector3(-.38*s,-.45,.82),_launch)
		var n := m.wall_local_n
		var wall_stride := m.wall_stride
		var available := (1.-dodge_w)*(1.-_launch)*(1.-vault_w)*(1.-wall_atk_w)
		var dash := m.wall_dash*available
		if i==1:
			# Keep the trigger hand on the grip. Guard the right side
			# with the bent elbow instead of reaching across the gun.
			pole = pole.lerp(-n*.78+Vector3(0,-.68,.65),(m.wall_dash-m.wall_left_dash)*available)
		else:
			if dash>.001:
				var swing_arm := .5-wall_stride.drive
				var balance := shoulder+Vector3(-.055,-.19-.17*swing_arm,-.20-.39*swing_arm)
				wrist = wrist.lerp(balance,dash)
				pole = pole.lerp(root*Vector3(-.52,-.69,.49),dash)
			var side_press := m.wall_left_dash
			var total := m.wall_latch+m.wall_climb+side_press
			var brace := m.wall_support*available
			if brace>.001:
				# Project the palm onto the measured plane. Reserve enough arm
				# length for the normal component before sliding the hand up.
				var palm: Vector3 = rig._wall_contact(shoulder,shoulder,6)
				var release := wall_stride.flight*(m.wall_climb+side_press)/total
				palm += n*.185*release
				var slide := wall_stride.palm_slide(n,side_press/total,m.wall_climb/total)
				var span := sqrt(maxf(0.,pow(Plan.ARM+Plan.FOREARM-.052,2)-palm.distance_squared_to(shoulder)))
				wrist = wrist.lerp(palm+slide.limit_length(span),brace)
				var palm_axis := Basis.looking_at(Vector3.UP.slide(n).normalized(),n)
				palm_axis *= Basis.from_euler(Vector3(-.63*release,0.,.14*release))
				wrist_basis = wrist_basis.slerp(palm_axis,brace)
				pole = pole.lerp(Vector3(-.56,-1.,.32)+n*.46,brace)
		_ik.solve(_bones,index,shoulder,wrist,pole,Plan.ARM,Plan.FOREARM,dt)
		if i == 0 and firearm and loose_w > 0.0:
			wrist_basis = GroundWeapon.relaxed_wrist(wrist_basis, -_bones[index+1].basis.y, loose_w)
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
	# Let the filtered arm finish the reach. Correcting a 10 cm miss in
	# one tick snaps the wrist on glides and can invert a folded elbow.
	var reach := hand.origin.distance_to(upper.origin)
	var weight := _offhand * smoothstep(0.11, 0.23, reach) * (1.0 - smoothstep(0.04, 0.13, delta.length()))
	if weight<=0.: return
	var target := hand.origin-upper.origin+delta.limit_length(0.006)*weight
	_ik.contact(_poses.current,6,chest,upper,hand.basis,target,Plan.ARM,Plan.FOREARM,-1.)
