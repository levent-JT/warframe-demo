class_name MeleePoseLibrary
extends RefCounted

# Extensible 3P melee & gun-butt choreography solver keyed by melee anim_style.
# Extracted from runner_weapon_pose.gd so adding new melee weapon styles (katana, heavy blade, etc.)
# never bloats firearm holding or arm IK code.

const Pose = preload("res://scripts/characters/parkour_pose.gd")
const Motion = preload("res://scripts/weapons/melee_motion.gd")

static func body_turn(kind: String, phase: float, air: float, grip: String) -> Vector4:
	if WeaponSpecs.is_melee_weapon(grip) and (kind in Motion.STRIKES or kind=="MELEE_WALL"):
		var spec := WeaponSpecs.get_melee_stats(grip)
		var contact := float(spec.get("hit_phase",.22))
		var load := smoothstep(0.,contact*.44,phase)
		var recover := 1.-smoothstep(contact+.18,1.,phase)
		var drive := smoothstep(.015,contact,phase)*recover
		var end := kind=="MELEE_3"
		var reach := drive*(1.-air)
		if kind=="MELEE_WALL":
			return Vector4(-.13,-.38,-.08,0.)*drive
		if spec.anim_style=="thrust" or (end and spec.anim_style=="dagger"):
			var coil := load*recover-drive
			return Vector4(-.14*coil+.13*drive,-.36*coil+.23*drive,-.16*drive,reach*(1. if end else .61))
		if end and spec.anim_style=="cleave":
			var drop := Motion.swing_phase(contact,phase)
			return Vector4(.08,-.14+.26*drop,.18-.51*drop,reach)*load*recover
		# Hips lead the shoulders. Settle over the front foot while the
		# blade continues through contact, then release the twist.
		var side := -1. if kind in ["MELEE_2","MELEE_AIR_2"] else 1.
		var hip := Motion.swing_phase(contact,phase+.048)
		var chest := Motion.swing_phase(contact,phase+.012)
		var turn := Vector4(side*lerpf(-.26,.31,hip),side*lerpf(-.64,.74,chest),-.11*side,0.)
		turn *= load*recover*(1.29 if end else 1.)
		turn.w = reach*(.86 if end else .41)
		return turn
	var arc := sin(PI * clampf(phase * 1.18, 0.0, 1.0))
	var hip := smoothstep(0.0, 0.65, phase)
	var swing := smoothstep(0.05, 0.62, phase)
	var recover := 1.0 - smoothstep(0.75, 1.0, phase) * 0.45
	match kind:
		"MELEE_1", "MELEE_AIR":
			return Vector4(lerpf(-0.24, 0.34, hip), lerpf(-0.72, 0.86, swing) * recover, -0.14 * arc, 0.0)
		"MELEE_2", "MELEE_AIR_2":
			return Vector4(lerpf(0.32, -0.28, hip), lerpf(0.78, -0.74, swing) * recover, 0.08 * arc, 0.0)
		"MELEE_3":
			var thrust := lerpf(-0.98, 1.08, smoothstep(0.04, 0.58, phase))
			thrust *= 1.0 - smoothstep(0.78, 1.0, phase) * 0.40
			return Vector4(lerpf(-0.48, 0.42, smoothstep(0.0, 0.68, phase)), thrust,
				-0.24 * arc, arc * (1.0 - smoothstep(0.25, 0.75, air)))
		"MELEE_WALL":
			return Vector4(0.0, -0.44, 0.0, 0.0)
	return Vector4.ZERO

static func solve_blade(
	spec: Dictionary,
	shoulders: Vector3,
	root: Basis,
	torso: Basis,
	m: Pose,
	preview: bool,
	breath: float,
	pump: float,
	dodge_w: float,
	launch: float,
	slam_dive_w: float,
	slam_rec_w: float,
	wall_atk_w: float
) -> Dictionary:
	var mk := m.melee_kind
	var mp_m := m.melee_phase
	var mw := m.melee_weight.x * (1.0 - dodge_w) * (1.0 - launch)
	# Crisp martial Long Dagger combat ready stance (held forward-low at right flank, left hand in guard)
	var b_pos := shoulders + torso * Vector3(0.28, -0.22 + breath * 0.012, -0.34 + 0.06 * pump)
	var b_rot := torso * Basis.from_euler(Vector3(0.18 + breath * 0.02, -0.26, -0.28))
	var left_hand := shoulders + torso * Vector3(-0.26, -0.18 - breath * 0.01, -0.28 - 0.08 * pump)
	var left_basis := torso * Basis.from_euler(Vector3(0.42, 0.35, -0.35))

	if mk == "MELEE_SPIN" and not preview:
		var ready := Transform3D(b_rot,b_pos)
		if spec.has("hit_phase"):
			ready = Transform3D(torso,shoulders)*Motion.stance(spec.anim_style,pump,breath,false)
		var sweep := m.sweep
		var pose := Motion.spin_grip(spec.anim_style,sweep.load_weight,sweep.reach,sweep.follow)
		var blend := mw*sweep.strength
		var target := Transform3D(torso,shoulders)*pose
		# Keep the cutting plane near horizontal even as the shoulder dips.
		var forward := -target.basis.z
		var level := forward.slide(Vector3.UP)
		if level.length_squared()>.01:
			var tilt := .075*sweep.load_weight+.048*sweep.reach-.028*sweep.follow
			var to := (level.normalized()+Vector3.UP*tilt).normalized()
			target.basis = Basis(Quaternion(forward.normalized(),to))*target.basis
		target.origin.y += .105*sweep.tuck+.042*sweep.catch
		var arc := ready.interpolate_with(target,blend)
		b_pos = arc.origin
		b_rot = arc.basis
		# Counterbalance a one-handed sweep with the outside arm, then
		# release the elbow as the blade passes the leading knee.
		var counter := Vector3(-.32,-.21,-.09)
		counter += Vector3(-.174,.102,.295)*sweep.reach
		counter += Vector3(.092,-.062,.074)*sweep.follow
		left_hand = left_hand.lerp(shoulders + torso*counter,blend)
		left_basis = left_basis.slerp(torso*Basis.from_euler(Vector3(-.33,.46,-.53)),blend)
	elif preview and not spec.has("hit_phase"):
		b_pos = shoulders + torso * Vector3(0.25, -0.24 + breath * 0.01, -0.32)
		b_rot = torso * Basis.from_euler(Vector3(0.26 + breath * 0.02, -0.44, -0.36))
		left_hand = shoulders + torso * Vector3(-0.24, -0.26, -0.18)
		left_basis = torso * Basis.from_euler(Vector3(-0.18, 0.25, -0.15))
	else:
		var ready := Transform3D(b_rot,b_pos)
		if spec.has("hit_phase"):
			ready = Transform3D(torso,shoulders)*Motion.stance(spec.anim_style,pump,breath,preview)
		var pole: bool = spec.anim_style=="thrust"
		var target := ready
		var weight := 0.
		var counter := shoulders+root*Vector3(-.38,-.16,.18)
		var off_axis := root*Basis.from_euler(Vector3(-.41,.34,-.25))
		if not preview and mk in Motion.STRIKES:
			var contact := float(spec.get("hit_phase",.22))
			target = Transform3D(root,shoulders)*Motion.stroke(spec,mk,mp_m)
			weight = mw*Motion.strength(mp_m,contact)
			counter += root*Vector3(0,.09,.11)*sin(PI*Motion.swing_phase(contact,mp_m))
		elif not preview and mk=="MELEE_WALL":
			target = Transform3D(root,shoulders)*Motion.wall(spec,mp_m,m.wall_attack_pitch)
			weight = wall_atk_w*Motion.strength(mp_m,float(spec.get("hit_phase",.22)))
		elif not preview and mk=="MELEE_SLAM_DIVE":
			var lift := m.slam_windup
			var high := Vector3(.12,.35,-.14) if not pole else Vector3(.23,.12,-.09)
			var low := Vector3(.09,-.25,-.42) if not pole else Vector3(.17,-.11,-.19)
			var down := -.59 if pole else (-.94 if spec.has("hit_phase") else -1.41)
			var axis := Vector3(lerpf(down,.98,lift),.26 if pole else .04,.24 if pole else -.15)
			target = Transform3D(root*Basis.from_euler(axis),shoulders+root*low.lerp(high,lift))
			weight = slam_dive_w
			counter = shoulders+root*Vector3(-.22,-.13,-.33).lerp(Vector3(-.15,.34,-.16),lift)
			off_axis = root*Basis.from_euler(Vector3(lerpf(-.65,1.05,lift),.22,-.24))
		elif not preview and mk=="MELEE_SLAM_RECOVERY":
			var recoil := sin(PI*clampf(m.slam_recover_prog/.42,0.,1.))
			var low := Vector3(.11,.43,-.54) if not pole else Vector3(.16,.54,-.41)
			if not spec.has("hit_phase"): low = Vector3(.14,.18,-.36)
			low.y -= .052*recoil
			var length := absf(spec.tip_offset.z)
			var pitch := -asin(minf(.98,(low.y+.06)/length))
			var axis := Vector3(pitch,.24 if pole else .04,.23 if pole else -.14)
			target = Transform3D(root*Basis.from_euler(axis),low)
			weight = slam_rec_w*(1.-smoothstep(.38,.98,m.slam_recover_prog))
			counter = Vector3(-.34,.07,-.24)
			off_axis = root*Basis.from_euler(Vector3(-1.32,.14,-.16))
		var action := ready.interpolate_with(target,weight)
		b_pos = action.origin
		b_rot = action.basis
		left_hand = left_hand.lerp(counter,weight)
		left_basis = left_basis.slerp(off_axis,weight)
	return {
		"weapon_xform": Transform3D(b_rot, b_pos),
		"left_hand": left_hand,
		"left_basis": left_basis,
	}


static func solve_gun_butt(
	shoulders: Vector3,
	root: Basis,
	torso: Basis,
	m: Pose,
	current_xform: Transform3D,
	rear: Vector3,
	butt_w: float,
	slam_dive_w: float,
	slam_rec_w: float,
	wall_atk_w: float
) -> Transform3D:
	if butt_w <= 0.01:
		return current_xform
	var mk := m.melee_kind
	var mp_m := m.melee_phase
	var t_sw := smoothstep(0.06, 0.52, mp_m)
	var t_ret := smoothstep(0.76, 1.0, mp_m)
	var act := butt_w * (1.0 - t_ret * 0.65)
	var gb_rot := current_xform.basis
	var gb_hand := current_xform * rear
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
			# Keep the foregrip in front of the left shoulder while turning
			# the butt inward. Passing through the shoulder inverts its IK pole.
			var p_coil := shoulders + torso * Vector3(0.15, -0.19, -0.28)
			var p_end := shoulders + root * Vector3(0.06, -0.04, -0.54)
			gb_hand = gb_hand.lerp(p_coil, coil_t).lerp(p_end, thrust_t)
			gb_rot = root * Basis.from_euler(Vector3(0.10, 1.28, -0.22))
		"MELEE_SPIN":
			gb_hand = shoulders + torso * Vector3(.29-.22*m.sweep.follow,-.16,-.27-.12*m.sweep.reach)
			gb_rot = torso * Basis.from_euler(Vector3(.09,-.95+.87*m.sweep.follow,.26))
			gb_w = butt_w * m.sweep.strength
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
	if gb_w <= 0.001:
		return current_xform
	return current_xform.interpolate_with(Transform3D(gb_rot, gb_hand - gb_rot * rear), gb_w)
