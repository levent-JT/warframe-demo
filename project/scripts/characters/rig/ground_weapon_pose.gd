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
		var loose := sprint(root, chest.origin, rear, stride, motion, leverage)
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
	var axis := root * Basis.from_euler(angles)
	var track := (root.x - torso.x) * Plan.SHOULDER * (0.20 if pistol else 0.56)
	return Transform3D(axis, shoulders + track + root * hand - axis * rear)

static func sprint(root: Basis, shoulders: Vector3, rear: Vector3, stride: Stride,
		motion: Pose, leverage: float) -> Transform3D:
	# Let the elbow lead the gun. Its forward arc is longer than the
	# backswing, while the muzzle absorbs the second beat of the stride.
	var drive := stride.arm_pump
	var swing := drive * leverage
	var beat := stride.pulse
	var load := motion.wrist_load.x
	var axis := root * Basis.from_euler(Vector3(
		-0.34 - 0.062 * swing - 0.017 * beat - 0.23 * load,
		0.19 + 0.046 * swing + 0.34 * motion.carry_turn.x, -0.16 - 0.045 * swing))
	var hand := Vector3(0.265 - 0.014 * swing,
		-0.348 - 0.033 * swing + 0.038 * drive * drive + 0.008 * beat - 0.08 * load,
		-0.205 + 0.132 * swing - 0.026 * drive * drive - 0.10 * load)
	return Transform3D(axis, shoulders + root * hand - axis * rear)

static func free_palm(pump: float, pulse: float) -> Vector3:
	# Lift toward the sternum, pass outside the belt, then open the elbow
	# behind the hip. Keep some forward reach even at the rear extreme.
	return Vector3(-0.26 + 0.044 * pump,
		-0.385 + 0.098 * pump + 0.055 * pump * pump + 0.008 * pulse,
		-0.162 - 0.27 * pump + 0.024 * pump * pump)

static func relaxed_wrist(axis: Basis, forearm: Vector3, weight: float) -> Basis:
	# Swing only, retaining the natural roll of the palm.
	var swing := Quaternion(-axis.z, forearm)
	return Basis(Quaternion.IDENTITY.slerp(swing, 0.80 * weight)) * axis
