extends RefCounted

const Pose = preload("res://scripts/characters/parkour_pose.gd")
const Stride = preload("res://scripts/characters/ground_stride.gd")
const Plan = preload("res://scripts/characters/body_plan.gd")

# Rotate about the palm, not the mesh origin. A long barrel should not
# send the wrist in a circle as the support hand leaves the foregrip.
static func blend(a: Transform3D, b: Transform3D, rear: Vector3, weight: float) -> Transform3D:
	var axis := a.basis.slerp(b.basis, weight)
	var palm := (a * rear).lerp(b * rear, weight)
	return Transform3D(axis, palm - axis * rear)

# Return the part of the relaxed pose that still needs a second hand.
# In the air the wall, roll and jump controllers own the support wrist.
static func brace(grip: String, air: float, dodge: float, launch: float, slide: float) -> float:
	if not WeaponSpecs.is_heavy_caliber(grip): return 0.0
	return (1.0 - air) * (1.0 - dodge) * (1.0 - launch) * (1.0 - slide)

static func carry(base: Transform3D, root: Basis, chest: Transform3D, rear: Vector3,
		grip: String, pitch: float, stride: Stride, motion: Pose, jog: float, free: float,
		braced: float, air: float) -> Transform3D:
	var muzzle: Vector3 = WeaponSpecs.get_gun_spec(grip).muzzle_offset
	var leverage := lerpf(1.16, 0.62, smoothstep(0.30, 0.97, rear.distance_to(muzzle)))
	# The two envelopes crossfade. Normalize the low pose in the remaining
	# space so the shouldered pose never leaks into a full-speed handoff.
	if jog > 0.0:
		var low := low_ready(root, chest.basis, chest.origin, rear, pitch, stride, motion,
				WeaponSpecs.is_pistol(grip), leverage, braced)
		base = blend(base, low, rear, minf(1.0, jog / maxf(0.0001, 1.0 - free)))
	if free > 0.0:
		var loose := sprint(root, chest, rear, stride, motion, leverage)
		if air > 0.0:
			loose = blend(loose, airborne(root, chest.origin, rear, stride, motion, air), rear, air)
		base = blend(base, loose, rear, free)
	return base

static func airborne(root: Basis, shoulders: Vector3, rear: Vector3, stride: Stride,
		motion: Pose, air: float) -> Transform3D:
	var pump := stride.arm_pump
	var pulse := stride.pulse
	var weight := motion.wrist_load.x
	var ready := root * Basis.from_euler(Vector3(
		-0.30-0.11*pump-0.048*pulse+0.10*air-0.28*weight,
		0.16+0.08*pump+0.42*motion.carry_turn.x, -0.14-0.06*pump))
	var hand := shoulders + root * Vector3(
		0.255-0.022*pump+0.012*pulse,
		-0.345-0.024*pump+0.048*pump*pump-0.020*pulse-0.08*weight,
		-0.160+pump*0.155-0.10*weight)
	return Transform3D(ready, hand - ready * rear)

static func low_ready(root: Basis, torso: Basis, shoulders: Vector3, rear: Vector3,
		pitch: float, stride: Stride, motion: Pose, pistol: bool, leverage: float, braced: float) -> Transform3D:
	# Follow the support shoulder partway through its turn. The two elbows
	# stay bent instead of alternately reaching full extension at footfall.
	var drive := stride.arm_pump
	var beat := stride.pulse
	var sway := (0.55 * drive + 0.45 * stride.step) * leverage
	var angles := Vector3(-0.27 + pitch * 0.46 + 0.034 * sway - 0.016 * beat,
			0.69 + 0.055 * sway + 0.18 * motion.carry_turn.x, -0.14 + 0.038 * sway)
	var hand := Vector3(0.115 - 0.015 * sway, -0.275 + 0.012 * beat, -0.202 + 0.016 * drive)
	# Pull a supported long gun closer as the runner leans into the sprint.
	angles += Vector3(-0.074, 0.088, -0.072) * braced
	hand += Vector3(0.012, -0.027, 0.030) * braced
	if pistol:
		angles = Vector3(-0.32 + pitch * 0.50 + 0.046 * sway, 0.18 + 0.04 * sway, -0.06)
		hand = Vector3(0.036 - 0.013 * sway, -0.225 + 0.009 * beat, -0.385 + 0.013 * drive)
	# Turn both grips about the sternum. Following only the support
	# shoulder cancels most of the measured sway at the trigger hand.
	var arc := clampf((root.inverse()*torso).get_euler().y + .18, -.23, .23)
	var follow := stride.forward_run * (.68 - .24*braced)
	var carry_axis := root * Basis(Vector3.UP, arc*follow)
	var axis := carry_axis * Basis.from_euler(angles)
	var track := (root.x - torso.x) * Plan.SHOULDER * (0.20 if pistol else 0.56)
	return Transform3D(axis, shoulders + track*(1.-stride.forward_run) + carry_axis * hand - axis * rear)

static func sprint(root: Basis, chest: Transform3D, rear: Vector3, stride: Stride,
		motion: Pose, leverage: float) -> Transform3D:
	# Let the elbow lead the gun. Its forward arc is longer than the
	# backswing, while the muzzle absorbs the second beat of the stride.
	var drive := 0.94 * stride.arm_pump + 0.34 * stride.arm_lead
	var swing := drive * leverage
	# The wrist lifts before the muzzle. Keep the barrel quieter on
	# longer weapons without locking the shoulder to the receiver.
	var lift := (0.91 * stride.arm_pump + 0.42 * stride.arm_lead) * leverage
	var beat := stride.pulse
	var load := motion.wrist_load.x
	var axis := root * Basis.from_euler(Vector3(
		-0.34 - 0.042 * stride.arm_pump * leverage - 0.012 * beat - 0.23 * load,
		0.19 + 0.046 * swing + 0.34 * motion.carry_turn.x, -0.16 - 0.045 * swing))
	var hand := Vector3(0.26 - 0.015 * swing + 0.009 * stride.arm_lead,
		-0.35 - 0.061 * lift + 0.025 * drive * drive + 0.011 * beat - 0.08 * load,
		-0.223 + 0.145 * swing - 0.016 * drive * drive - 0.10 * load)
	# Carry the grip with the moving shoulder while the barrel trails.
	var socket := (chest.basis.x - root.x) * (Plan.SHOULDER * .72 * stride.forward_run)
	return Transform3D(axis, chest.origin + socket + root * hand - axis * rear)

# Start from the live shoulder. The upper arm leads the forearm, making
# the wrist travel on two different arcs on its way up and back down.
static func upper_arm(stride: Stride) -> Vector3:
	var lead := 0.90 * stride.arm_pump + 0.43 * stride.arm_lead
	lead = lerpf(lead, stride.capture.upper.z / 17.6, stride.forward_run * .58)
	var angle := -0.36 + 0.67 * lead * stride.arm_swing
	var outward := 0.23 - 0.08 * lead + 0.04 * stride.arm_lead
	return Vector3(-outward, -cos(angle), -sin(angle)).normalized()

static func free_hand(root: Basis, shoulder: Vector3, elbow_axis: Vector3,
		stride: Stride, wrist_offset: Vector3) -> Transform3D:
	var pitch := -0.18 + (0.73 * stride.arm_pump + 0.115 * stride.arm_lead) * stride.arm_swing
	var inward := 0.21 + 0.105 * stride.arm_pump
	var fore := Vector3(inward, sin(pitch), -cos(pitch)).normalized()
	var wrist := shoulder + elbow_axis * Plan.ARM + root * fore * Plan.FOREARM
	# Let the palm trail the forearm slightly on the upswing.
	var palm := root * Basis.looking_at(fore) * Basis.from_euler(Vector3(
			-0.04 - 0.12 * stride.arm_lead, 0.065, -0.19 - 0.13 * stride.arm_pump))
	return Transform3D(palm, wrist - palm * wrist_offset)

static func relaxed_wrist(axis: Basis, forearm: Vector3, weight: float) -> Basis:
	# Swing only, retaining the natural roll of the palm.
	var swing := Quaternion(-axis.z, forearm)
	return Basis(Quaternion.IDENTITY.slerp(swing, 0.30 * weight)) * axis
