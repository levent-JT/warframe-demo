class_name MeleePoseLibrary
extends RefCounted

# Extensible 3P melee & gun-butt choreography solver keyed by melee anim_style.
# Extracted from runner_weapon_pose.gd so adding new melee weapon styles (katana, heavy blade, etc.)
# never bloats firearm holding or arm IK code.

const Pose = preload("res://scripts/characters/parkour_pose.gd")
const Motion = preload("res://scripts/weapons/melee_motion.gd")

static func body_turn(kind: String, phase: float, air: float, grip: String) -> Vector4:
	if WeaponSpecs.is_melee_weapon(grip) and kind in Motion.STRIKES:
		var spec := WeaponSpecs.get_melee_stats(grip)
		if spec.anim_style == "thrust":
			var push := smoothstep(.06,spec.hit_phase,phase)*(1.-smoothstep(.45,.92,phase))
			return Vector4(-.12+.19*push,-.32+.53*push,-.15*push,push*(1.-air))
		if spec.anim_style == "cleave" and kind == "MELEE_3":
			var drop := smoothstep(.23,.66,phase)
			return Vector4(.08,-.14+.26*drop,.18-.5*drop,drop*(1.-air))
		phase = clampf(phase+.31-float(spec.get("hit_phase",.31)),0.,1.)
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
			var tilt := .075*sweep.load_weight-.036*sweep.follow
			var to := (level.normalized()+Vector3.UP*tilt).normalized()
			target.basis = Basis(Quaternion(forward.normalized(),to))*target.basis
		target.origin.y += .09*sweep.tuck
		var arc := ready.interpolate_with(target,blend)
		b_pos = arc.origin
		b_rot = arc.basis
		var counter := Vector3(-.4,-.16,.05+.16*sweep.reach)
		left_hand = left_hand.lerp(shoulders + torso*counter,blend)
		left_basis = left_basis.slerp(torso*Basis.from_euler(Vector3(-.33,.46,-.53)),blend)
	elif spec.has("hit_phase") and (preview or mk == "NONE" or mk in Motion.STRIKES):
		var ready := Transform3D(torso,shoulders)*Motion.stance(spec.anim_style,pump,breath,preview)
		if not preview and mk in Motion.STRIKES:
			var cut := Transform3D(root,shoulders)*Motion.stroke(spec,mk,mp_m)
			ready = ready.interpolate_with(cut, mw*Motion.strength(mp_m))
		b_pos = ready.origin
		b_rot = ready.basis
	elif preview:
		b_pos = shoulders + torso * Vector3(0.25, -0.24 + breath * 0.01, -0.32)
		b_rot = torso * Basis.from_euler(Vector3(0.26 + breath * 0.02, -0.44, -0.36))
		left_hand = shoulders + torso * Vector3(-0.24, -0.26, -0.18)
		left_basis = torso * Basis.from_euler(Vector3(-0.18, 0.25, -0.15))
	elif mw > 0.01:
		var t_sw := smoothstep(0.04, 0.58, mp_m)
		var t_ret := smoothstep(0.72, 1.0, mp_m)
		var act := mw * (1.0 - t_ret * 0.72)
		match mk:
			"MELEE_1", "MELEE_AIR":
				var p0 := shoulders + root * Vector3(0.42, 0.22, -0.16)
				var p1 := shoulders + root * Vector3(-0.26, -0.24, -0.52)
				var arc_mid := root * Vector3(0.06, 0.04, -0.24) * sin(PI * t_sw)
				var r0 := root * Basis.from_euler(Vector3(0.55, -1.15, -1.25))
				var r1 := root * Basis.from_euler(Vector3(-0.48, 1.25, -1.05))
				b_pos = b_pos.lerp(p0.lerp(p1, t_sw) + arc_mid, act)
				b_rot = b_rot.slerp(r0.slerp(r1, t_sw), act)
				left_hand = left_hand.lerp(shoulders + root * Vector3(-0.34, -0.12, 0.16), act)
				left_basis = left_basis.slerp(root * Basis.from_euler(Vector3(-0.45, 0.42, -0.25)), act)
			"MELEE_2", "MELEE_AIR_2":
				var p0 := shoulders + root * Vector3(-0.28, -0.26, -0.38)
				var p1 := shoulders + root * Vector3(0.44, 0.16, -0.36)
				var arc_mid := root * Vector3(0.02, -0.02, -0.24) * sin(PI * t_sw)
				# Begin the return cut with the edge still turned in. Roll
				# the wrist over the sweep instead of flipping at the catch.
				var r0 := root * Basis.from_euler(Vector3(-0.32, 1.22, 0.12))
				var r1 := root * Basis.from_euler(Vector3(0.46, -1.08, 1.28))
				b_pos = b_pos.lerp(p0.lerp(p1, t_sw) + arc_mid, act)
				b_rot = b_rot.slerp(r0.slerp(r1, t_sw), act)
				left_hand = left_hand.lerp(shoulders + root * Vector3(-0.36, -0.22, 0.10), act)
				left_basis = left_basis.slerp(root * Basis.from_euler(Vector3(-0.30, 0.28, -0.32)), act)
			"MELEE_3":
				var coil_t := smoothstep(0.0, 0.20, mp_m)
				var thrust_t := smoothstep(0.16, 0.56, mp_m)
				var p_coil := shoulders + root * Vector3(0.28, -0.26, 0.08)
				var p_end := shoulders + root * Vector3(0.05, -0.10, -0.66)
				var tgt_p := b_pos.lerp(p_coil, coil_t).lerp(p_end, thrust_t)
				var tgt_r := root * Basis.from_euler(Vector3(0.06, -0.12, -0.14))
				b_pos = b_pos.lerp(tgt_p, act)
				b_rot = b_rot.slerp(tgt_r, act)
				left_hand = left_hand.lerp(shoulders + root * Vector3(-0.42, -0.06, 0.28), act)
				left_basis = left_basis.slerp(root * Basis.from_euler(Vector3(-0.55, 0.35, -0.22)), act)
			"MELEE_WALL":
				var wa_p := shoulders + root * Vector3(0.08, -0.06, -0.66)
				var wa_r := root * Basis.from_euler(Vector3(m.wall_attack_pitch * 0.45, -0.08, -0.12))
				b_pos = b_pos.lerp(wa_p, wall_atk_w)
				b_rot = b_rot.slerp(wa_r, wall_atk_w)
				left_hand = left_hand.lerp(shoulders + root * Vector3(-0.32, -0.18, 0.36), wall_atk_w)
				left_basis = left_basis.slerp(root * Basis.from_euler(Vector3(-0.85, 0.20, -0.16)), wall_atk_w)
			"MELEE_SLAM_DIVE":
				var wu := m.slam_windup
				var p_up := shoulders + root * Vector3(0.06, 0.46, -0.12)
				var p_dn := shoulders + root * Vector3(0.08, -0.24, -0.50)
				var r_up := root * Basis.from_euler(Vector3(1.18, 0.0, -0.14))
				var r_dn := root * Basis.from_euler(Vector3(-1.48, 0.0, -0.12))
				b_pos = b_pos.lerp(p_dn.lerp(p_up, wu), slam_dive_w)
				b_rot = b_rot.slerp(r_dn.slerp(r_up, wu), slam_dive_w)
				var l_up := shoulders + root * Vector3(-0.04, 0.42, -0.10)
				var l_dn := shoulders + root * Vector3(-0.18, -0.12, -0.34)
				left_hand = left_hand.lerp(l_dn.lerp(l_up, wu), slam_dive_w)
				left_basis = left_basis.slerp(root * Basis.from_euler(Vector3(lerpf(-0.65, 1.05, wu), 0.22, -0.24)), slam_dive_w)
			"MELEE_SLAM_RECOVERY":
				var stab_hold := 1.0 - smoothstep(0.48, 0.96, m.slam_recover_prog)
				var length := absf(spec.tip_offset.z)
				var floor_stab := Vector3(0.14, 0.58 if length > .8 else .26, -.36)
				var pitch := -asin(.54/length) if length > .8 else -1.54
				var r_stab := root * Basis.from_euler(Vector3(pitch, 0.0, -0.10))
				b_pos = b_pos.lerp(floor_stab, slam_rec_w * stab_hold)
				b_rot = b_rot.slerp(r_stab, slam_rec_w * stab_hold)
				var floor_palm := Vector3(-0.34, 0.07, -0.24)
				left_hand = left_hand.lerp(floor_palm, slam_rec_w * stab_hold)
				left_basis = left_basis.slerp(root * Basis.from_euler(Vector3(-1.32, 0.14, -0.16)), slam_rec_w * stab_hold)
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
