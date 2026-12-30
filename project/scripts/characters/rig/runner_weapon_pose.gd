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
	var _side_roll: float = rig._side_roll
	var dodge_w: float = maxf(_tuck, maxf(_backflip, _side_roll))
	var _bow: float = rig._bow
	var clock: float = rig.clock
	var stride: float = rig.stride
	var gait: float = rig.gait
	var dive: float = rig.dive
	var air: float = rig.air
	var lift: float = rig.lift
	var reload: float = rig.reload
	var swing: float = rig.swing
	var slam: float = rig.slam
	var ads: float = rig.ads
	var swap: float = rig.swap
	var m := _motion
	var vault_w := m.mantle.x
	var slam_rec_w := m.slam_recover.x * (1.0 - air) * (1.0 - dodge_w)
	var slam_dive_w := m.slam_dive.x * (1.0 - dodge_w)
	var wall_atk_w := m.wall_attack.x * (1.0 - dodge_w)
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
	var is_blade := WeaponSpecs.is_melee(grip)
	var butt_w := 0.0 if (is_blade or preview) else m.melee_weight.x * (1.0 - dodge_w) * (1.0 - _launch)
	var melee_left_hand := Vector3.ZERO
	var melee_left_basis := torso
	var use_melee_left := false
	if is_blade:
		rear = Vector3.ZERO
		var mk := m.melee_kind
		var mp_m := m.melee_phase
		var mw := m.melee_weight.x * (1.0 - dodge_w) * (1.0 - _launch)
		# Crisp martial Long Dagger combat ready stance (held forward-low at right flank, left hand in guard)
		var b_pos := shoulders + torso * Vector3(0.28, -0.22 + _breath * 0.012, -0.34 + 0.06 * pump)
		var b_rot := torso * Basis.from_euler(Vector3(0.18 + _breath * 0.02, -0.26, -0.28))
		melee_left_hand = shoulders + torso * Vector3(-0.26, -0.18 - _breath * 0.01, -0.28 - 0.08 * pump)
		melee_left_basis = torso * Basis.from_euler(Vector3(0.42, 0.35, -0.35))
		use_melee_left = true

		if preview:
			# Stylish showcase dagger pose: right hand holds dagger diagonally forward across lower hip, left hand poised!
			b_pos = shoulders + torso * Vector3(0.25, -0.24 + _breath * 0.01, -0.32)
			b_rot = torso * Basis.from_euler(Vector3(0.26 + _breath * 0.02, -0.44, -0.36))
			melee_left_hand = shoulders + torso * Vector3(-0.24, -0.26, -0.18)
			melee_left_basis = torso * Basis.from_euler(Vector3(-0.18, 0.25, -0.15))
		elif mw > 0.01:
			var t_sw := smoothstep(0.04, 0.58, mp_m)
			var t_ret := smoothstep(0.72, 1.0, mp_m)
			var act := mw * (1.0 - t_ret * 0.72)
			match mk:
				"MELEE_1", "MELEE_AIR":
					# Explosive diagonal forehand slash: high-right shoulder -> low-left across torso!
					var p0 := shoulders + root * Vector3(0.42, 0.22, -0.16)
					var p1 := shoulders + root * Vector3(-0.26, -0.24, -0.52)
					var arc_mid := root * Vector3(0.06, 0.04, -0.24) * sin(PI * t_sw)
					var r0 := root * Basis.from_euler(Vector3(0.55, -1.15, -1.25))
					var r1 := root * Basis.from_euler(Vector3(-0.48, 1.25, -1.05))
					b_pos = b_pos.lerp(p0.lerp(p1, t_sw) + arc_mid, act)
					b_rot = b_rot.slerp(r0.slerp(r1, t_sw), act)
					melee_left_hand = melee_left_hand.lerp(shoulders + root * Vector3(-0.34, -0.12, 0.16), act)
					melee_left_basis = melee_left_basis.slerp(root * Basis.from_euler(Vector3(-0.45, 0.42, -0.25)), act)
				"MELEE_2", "MELEE_AIR_2":
					# Fluid reverse backhand upward slash: low-left -> high-right!
					var p0 := shoulders + root * Vector3(-0.28, -0.26, -0.38)
					var p1 := shoulders + root * Vector3(0.44, 0.16, -0.36)
					var arc_mid := root * Vector3(0.02, -0.02, -0.24) * sin(PI * t_sw)
					var r0 := root * Basis.from_euler(Vector3(-0.32, 1.22, 1.15))
					var r1 := root * Basis.from_euler(Vector3(0.46, -1.08, 1.28))
					b_pos = b_pos.lerp(p0.lerp(p1, t_sw) + arc_mid, act)
					b_rot = b_rot.slerp(r0.slerp(r1, t_sw), act)
					melee_left_hand = melee_left_hand.lerp(shoulders + root * Vector3(-0.36, -0.22, 0.10), act)
					melee_left_basis = melee_left_basis.slerp(root * Basis.from_euler(Vector3(-0.30, 0.28, -0.32)), act)
				"MELEE_3":
					# Lethal lunging spear-thrust finisher: coil tight at hip -> razor-straight forward drive!
					var coil_t := smoothstep(0.0, 0.20, mp_m)
					var thrust_t := smoothstep(0.16, 0.56, mp_m)
					var p_coil := shoulders + root * Vector3(0.28, -0.26, 0.08)
					var p_end := shoulders + root * Vector3(0.05, -0.10, -0.66)
					var tgt_p := b_pos.lerp(p_coil, coil_t).lerp(p_end, thrust_t)
					var tgt_r := root * Basis.from_euler(Vector3(0.06, -0.12, -0.14))
					b_pos = b_pos.lerp(tgt_p, act)
					b_rot = b_rot.slerp(tgt_r, act)
					melee_left_hand = melee_left_hand.lerp(shoulders + root * Vector3(-0.42, -0.06, 0.28), act)
					melee_left_basis = melee_left_basis.slerp(root * Basis.from_euler(Vector3(-0.55, 0.35, -0.22)), act)
				"MELEE_SPIN":
					# Low 360-deg whirlwind dagger slash: wide horizontal right sweep + tight left tuck!
					var sp_p := shoulders + torso * Vector3(0.46, -0.24, -0.32)
					var sp_r := torso * Basis.from_euler(Vector3(0.02, -0.78, -1.52))
					b_pos = b_pos.lerp(sp_p, mw)
					b_rot = b_rot.slerp(sp_r, mw)
					melee_left_hand = melee_left_hand.lerp(shoulders + torso * Vector3(-0.20, -0.14, -0.26), mw)
					melee_left_basis = melee_left_basis.slerp(torso * Basis.from_euler(Vector3(0.48, 0.52, -0.45)), mw)
				"MELEE_WALL":
					# Iconic Warframe Wall Attack: streamlined straight-ahead dagger torpedo thrust!
					var wa_p := shoulders + root * Vector3(0.08, -0.06, -0.66)
					var wa_r := root * Basis.from_euler(Vector3(m.wall_attack_pitch * 0.45, -0.08, -0.12))
					b_pos = b_pos.lerp(wa_p, wall_atk_w)
					b_rot = b_rot.slerp(wa_r, wall_atk_w)
					melee_left_hand = melee_left_hand.lerp(shoulders + root * Vector3(-0.32, -0.18, 0.36), wall_atk_w)
					melee_left_basis = melee_left_basis.slerp(root * Basis.from_euler(Vector3(-0.85, 0.20, -0.16)), wall_atk_w)
				"MELEE_SLAM_DIVE":
					# 65ms BOTH-HANDS overhead raise windup -> aggressive downward plunge drive!
					var wu := m.slam_windup
					var p_up := shoulders + root * Vector3(0.06, 0.46, -0.12)
					var p_dn := shoulders + root * Vector3(0.08, -0.24, -0.50)
					var r_up := root * Basis.from_euler(Vector3(1.18, 0.0, -0.14))
					var r_dn := root * Basis.from_euler(Vector3(-1.48, 0.0, -0.12))
					b_pos = b_pos.lerp(p_dn.lerp(p_up, wu), slam_dive_w)
					b_rot = b_rot.slerp(r_dn.slerp(r_up, wu), slam_dive_w)
					var l_up := shoulders + root * Vector3(-0.04, 0.42, -0.10)
					var l_dn := shoulders + root * Vector3(-0.18, -0.12, -0.34)
					melee_left_hand = melee_left_hand.lerp(l_dn.lerp(l_up, wu), slam_dive_w)
					melee_left_basis = melee_left_basis.slerp(root * Basis.from_euler(Vector3(lerpf(-0.65, 1.05, wu), 0.22, -0.24)), slam_dive_w)
				"MELEE_SLAM_RECOVERY":
					# Iconic 3-Point Floor Stab Impact (0..55%) -> Athletic Blade Pull-Out (55..100%)!
					var stab_hold := 1.0 - smoothstep(0.48, 0.96, m.slam_recover_prog)
					var floor_stab := Vector3(0.14, 0.26, -0.36)
					var r_stab := root * Basis.from_euler(Vector3(-1.54, 0.0, -0.10))
					b_pos = b_pos.lerp(floor_stab, slam_rec_w * stab_hold)
					b_rot = b_rot.slerp(r_stab, slam_rec_w * stab_hold)
					var floor_palm := Vector3(-0.34, 0.07, -0.24)
					melee_left_hand = melee_left_hand.lerp(floor_palm, slam_rec_w * stab_hold)
					melee_left_basis = melee_left_basis.slerp(root * Basis.from_euler(Vector3(-1.32, 0.14, -0.16)), slam_rec_w * stab_hold)
		weapon.transform = Transform3D(b_rot, b_pos)
		aim = weapon.basis
	else:
		weapon.transform = Transform3D(aim,stock-aim*Vector3(0,0.056,0.358))
		# Tactical low-ready two-handed jog during RUN (non-aiming/non-firing):
		# couples rifle & arms into a rhythmic figure-8 stride sway + vertical footstrike weight bob
		# while keeping both hands locked on grip/foregrip (bows stay vertical!).
		var jog_w := (m.jog.x if _cycle else 0.0)*(1.0-free)*(1.0-reload)*(1.0-lift)*(1.0-m.wall_latch)*(1.0-dodge_w)*(1.0-_launch)*(1.0-swap)*(1.0-ads)*(0.0 if preview else 1.0)
		if jog_w>0.001:
			var weapon_scale := 0.25 if WeaponSpecs.is_bow(grip) else (0.45 if WeaponSpecs.is_pistol(grip) else 1.0)
			var jog_aim := root*Basis.from_euler(Vector3(
				pitch*0.50+(-0.30+0.062*pump-0.044*pulse)*weapon_scale,
				(0.62+0.095*pump)*weapon_scale,
				(-0.14+0.060*pump)*weapon_scale))
			var jog_stock := stock+root*Vector3(
				(0.016-0.032*pump)*weapon_scale,
				(-0.205-0.036*pulse+0.022*absf(pump))*weapon_scale,
				(-0.048+0.034*pump)*weapon_scale)
			var low_ready := Transform3D(jog_aim,jog_stock-jog_aim*Vector3(0,0.056,0.358))
			weapon.transform = weapon.transform.interpolate_with(low_ready,jog_w)
		# Athletic Warframe one-handed sprint carry:
		# holds firearm securely at rib-to-hip height (85-110 deg bent elbow, zero sagging arm or stock clipping),
		# pumping contralaterally opposite the left arm!
		var weight := m.wrist_load.x
		var ready := root*Basis.from_euler(Vector3(
			-0.30-0.11*pump-0.048*pulse+0.10*air-0.28*weight,
			0.16+0.08*pump+0.42*m.carry_turn.x,-0.14-0.06*pump))
		var carry := shoulders+root*Vector3(
			0.255-0.022*pump+0.012*pulse,
			-0.345-0.024*pump+0.048*pump*pump-0.020*pulse-0.08*weight,
			-0.160+pump*0.155-0.10*weight)
		var loose := Transform3D(ready,carry-ready*rear)
		weapon.transform = weapon.transform.interpolate_with(loose,free)
		# Bullet Jump: streamline firearm flush against right ribcage along corkscrew axis!
		var stream := root*Basis.from_euler(Vector3(1.38,0.12,-0.16))
		var tucked := pivot+root*Vector3(0.24,0.22,-0.16)
		weapon.transform = weapon.transform.interpolate_with(Transform3D(stream,tucked-stream*rear),_launch)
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
			# Heavy two-handed Gun-Butt Melee choreography while holding the real firearm!
			var mk := m.melee_kind
			var mp_m := m.melee_phase
			var t_sw := smoothstep(0.06, 0.52, mp_m)
			var t_ret := smoothstep(0.76, 1.0, mp_m)
			var act := butt_w * (1.0 - t_ret * 0.65)
			var gb_rot := weapon.basis
			var gb_hand := weapon.transform * rear
			var gb_w := act
			match mk:
				"MELEE_1", "MELEE_AIR":
					var p0 := shoulders + root * Vector3(0.32, 0.04, -0.18)
					var p1 := shoulders + root * Vector3(-0.24, -0.10, -0.44)
					var arc_m := root * Vector3(0.04, -0.02, -0.18) * sin(PI * t_sw)
					var r0 := root * Basis.from_euler(Vector3(0.28, -0.95, 0.35))
					var r1 := root * Basis.from_euler(Vector3(-0.24, 1.42, -0.58))
					gb_hand = p0.lerp(p1, t_sw) + arc_m
					gb_rot = r0.slerp(r1, t_sw)
				"MELEE_2", "MELEE_AIR_2":
					var p0 := shoulders + root * Vector3(-0.26, -0.12, -0.34)
					var p1 := shoulders + root * Vector3(0.38, 0.08, -0.34)
					var arc_m := root * Vector3(0.0, 0.02, -0.16) * sin(PI * t_sw)
					var r0 := root * Basis.from_euler(Vector3(-0.22, 1.38, -0.48))
					var r1 := root * Basis.from_euler(Vector3(0.26, -1.05, 0.42))
					gb_hand = p0.lerp(p1, t_sw) + arc_m
					gb_rot = r0.slerp(r1, t_sw)
				"MELEE_3":
					var coil_t := smoothstep(0.0, 0.24, mp_m)
					var thrust_t := smoothstep(0.20, 0.56, mp_m)
					var p_coil := shoulders + root * Vector3(0.18, -0.10, -0.06)
					var p_end := shoulders + root * Vector3(0.06, -0.04, -0.54)
					gb_hand = gb_hand.lerp(p_coil, coil_t).lerp(p_end, thrust_t)
					gb_rot = root * Basis.from_euler(Vector3(0.10, 1.28, -0.22))
				"MELEE_SPIN":
					gb_hand = shoulders + torso * Vector3(0.36, -0.16, -0.28)
					gb_rot = torso * Basis.from_euler(Vector3(0.04, -0.95, 0.26))
					gb_w = butt_w
				"MELEE_WALL":
					gb_hand = shoulders + root * Vector3(0.10, -0.04, -0.48)
					gb_rot = root * Basis.from_euler(Vector3(m.wall_attack_pitch * 0.42, 1.18, -0.25))
					gb_w = wall_atk_w
				"MELEE_SLAM_DIVE":
					var wu := m.slam_windup
					var p_up := shoulders + root * Vector3(0.10, 0.40, -0.14)
					var p_dn := shoulders + root * Vector3(0.12, -0.22, -0.44)
					var r_up := root * Basis.from_euler(Vector3(1.12, 0.35, -0.18))
					var r_dn := root * Basis.from_euler(Vector3(-1.36, 0.22, -0.14))
					gb_hand = p_dn.lerp(p_up, wu)
					gb_rot = r_dn.slerp(r_up, wu)
					gb_w = slam_dive_w
				"MELEE_SLAM_RECOVERY":
					var rec_hold := 1.0 - smoothstep(0.48, 0.96, m.slam_recover_prog)
					gb_hand = Vector3(0.14, 0.34, -0.32)
					gb_rot = root * Basis.from_euler(Vector3(-1.38, 0.26, -0.16))
					gb_w = slam_rec_w * rec_hold
				_:
					gb_w = 0.0
			if gb_w > 0.001:
				weapon.transform = weapon.transform.interpolate_with(Transform3D(gb_rot, gb_hand - gb_rot * rear), gb_w)
		var wall_weight := minf(1.,m.wall_latch+m.wall_climb+m.wall_dash)*(1.-dodge_w)
		if wall_weight>.001: _clear_wall_gun(rig, rear,wall_weight)
		aim = weapon.basis
	rig._offhand = 0.0
	if _cycle and not is_blade:
		var held := (1.-smoothstep(.01,.18,free+reload+_launch+dodge_w+swap+vault_w+hl_w+dj_tuck))*maxf(1.-m.action.x,lift)*(1.-m.wall_latch)
		held = maxf(held, butt_w * (1.0 - reload) * (1.0 - swap) * (1.0 - vault_w) * (1.0 - m.wall_latch))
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
			if is_blade:
				hand = melee_left_hand if use_melee_left else (pivot+torso*Vector3(-0.34,0.12,-0.18))
				wrist_basis = melee_left_basis if use_melee_left else (torso*Basis(Vector3.RIGHT,-0.4))
			else:
				hand = hand.lerp(weapon.transform*Vector3(-0.026,-0.11,0.01),reload)
				wrist_basis = aim*Basis(Vector3.BACK,0.89*(1.0-reload))
			# Athletic Warframe contralateral sprint arm swing:
			# 88 deg drive to lower sternum on right footstrike (pump=+1),
			# 95 deg mid-pass by ribs, relaxed ~75 deg sweep down-back past hip crest on left footstrike (pump=-1) — ZERO chicken-wing!
			var run_hand := Vector3(
				-0.240+0.060*pump-0.010*pump*pump,
				-0.385+0.085*pump+0.050*pump*pump-0.018*pulse,
				-0.065-0.275*pump)
			var spread := Vector3(-0.42-0.12*m.descent,-0.26+0.20*m.scissor,0.08-0.26*m.ascent)
			var goal := shoulders+root*run_hand.lerp(spread,air)
			# Bullet Jump: pull free arm sleekly tight along upper chest/lead shoulder (no outstretched antenna arm!)
			goal = goal.lerp(shoulders+root*Vector3(-0.15, 0.16, -0.26), _launch)
			var open := lerpf(free,1.0,_launch) * (1.0 - (m.melee_weight.x if is_blade else butt_w))
			hand = hand.lerp(goal,open)
			hand += root*Vector3(-0.14,0.025,-0.14)*(4.0*open*(1.0-open))
			var swing_basis := root*Basis.from_euler(Vector3(-0.32+0.78*pump+1.25*_launch,0.24-0.22*pump,-0.16-0.14*pump))
			wrist_basis = wrist_basis.slerp(swing_basis,open)
			# Ground Slide off-hand balance sweep (when not ADS/reloading/gun-butt melee)
			var slide_arm_w := dive * (1.0 - air) * (1.0 - ads) * (1.0 - reload) * (1.0 - dodge_w) * (1.0 - _launch) * (1.0 - butt_w)
			if slide_arm_w > 0.001:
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
		var wrist := hand+wrist_basis*Vector3(0.009*s,0,0.072)
		if i==0:
			wrist += root*Vector3(-.045,0,-.065)*sin(PI*_launch)
		var index: int = 6+i*6
		var pole := root*Vector3(s*(0.46+lift*0.38),-0.93,0.48+0.51*free)
		if i==0 and free>0.01 and _launch<0.1 and dodge_w<0.1 and air<0.5:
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
		if i==0:
			var n := m.wall_local_n
			# Dynamic bent balance arm during Wall-Dash (~90 deg athletic tuck, never sticking straight out sideways!)
			var hop_cyc := sin(PI * clampf(m.hop_time / 0.22, 0.0, 1.0))
			var balance := shoulder+n*(.10+.05*hop_cyc)+Vector3(0.0,-.28+.08*hop_cyc,-.22-.10*hop_cyc)
			wrist = wrist.lerp(balance,m.wall_dash*(1.-dodge_w))
			if m.wall_dash > 0.01:
				pole = pole.lerp(root * Vector3(-0.45, -0.78, 0.42), m.wall_dash * (1.0 - dodge_w))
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
	var weight := _offhand*(1.-smoothstep(.08,.18,delta.length()))
	if weight<=0.: return
	var target := hand.origin-upper.origin+delta*weight
	_ik.contact(_poses.current,6,chest,upper,hand.basis,target,Plan.ARM,Plan.FOREARM,-1.)
