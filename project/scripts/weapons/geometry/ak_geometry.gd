extends RefCounted

const C = preload("res://scripts/weapons/geometry/weapon_components.gd")
const Profile = preload("res://scripts/weapons/geometry/rifle_profiles.gd")
const Fittings = preload("res://scripts/weapons/geometry/precision_fittings.gd")

static func build_into(mesh: C) -> void:
	_receiver(mesh)
	_furniture(mesh)
	_barrel(mesh)
	_magazine(mesh)
	mesh._rail(0.114, -0.070, 0.145)
	mesh._reflex_optic(0.028, 0.117, C.CRIMSON)
	mesh._ergo_grip_and_trigger()

static func _receiver(mesh: C) -> void:
	# The lower stamping flares around the magazine well, then steps down to the trigger guard.
	Profile.hull(mesh, C.ANODIZED, [
		Vector4(-112, 69, 17, 19), Vector4(-104, 68, 20, 23), Vector4(-76, 66, 20, 25),
		Vector4(-60, 62, 20, 29), Vector4(12, 62, 20, 29), Vector4(28, 66, 20, 25),
		Vector4(146, 66, 20, 25), Vector4(165, 69, 18, 21)], 0.32)
	Profile.hull(mesh, C.BLACK, [
		Vector4(45, 38, 9, 3), Vector4(63, 32, 10, 12), Vector4(128, 33, 14, 13),
		Vector4(151, 41, 13, 5)], 0.4)
	Profile.hull(mesh, C.BLACK, [
		Vector4(-98, 95, 15, 12), Vector4(-86, 95, 19, 17), Vector4(142, 95, 19, 17),
		Vector4(156, 94, 18, 15), Vector4(165, 91, 15, 11)], 0.72)
	# Shoulder ribs follow the rolled crown and disappear under the rail.
	for z: float in [-68, 28, 86, 139]:
		Profile.hull(mesh, C.ANODIZED, [
			Vector4(z - 4, 95, 18.5, 16.5), Vector4(z - 2, 95, 19.8, 17.9),
			Vector4(z + 2, 95, 19.8, 17.9), Vector4(z + 4, 95, 18.5, 16.5)], 0.72)
	if mesh.low:
		return
	# Recoil spring catch faces the player, between the hinge and the comb.
	Profile.tube(mesh, C.SEAL, 95, 157, 166, 9)
	Profile.tube(mesh, C.IRON, 95, 165, 171, 7, 6)
	for i in range(-2, 3):
		mesh._prism(Vector3(0, 0.095 + i * 0.0018, 0.171), Vector3(0.009, 0.0008, 0.001), C.BLACK)
	for side: float in [-1, 1]:
		Profile.hull(mesh, C.IRON, [
			Vector4(-55, 53, 0.6, 2), Vector4(-47, 53, 1.8, 6), Vector4(-13, 53, 1.8, 6),
			Vector4(-5, 53, 0.6, 2)], 0.65, side * 19.7)
		for p: Vector2 in [Vector2(71, -90), Vector2(56, -83), Vector2(55, 67), Vector2(71, 142), Vector2(56, 133)]:
			Profile.disc(mesh, C.BLACK, p.x, p.y, 19 * side, 21.2 * side, 4.1)
			Profile.disc(mesh, C.IRON, p.x, p.y, 21 * side, 22 * side, 3)
	# Left optics dovetail and right carrier have different silhouettes.
	Profile.hull(mesh, C.BLACK, [
		Vector4(-4, 67, 1, 3), Vector4(8, 67, 3, 9), Vector4(107, 67, 3, 9),
		Vector4(122, 67, 1, 3)], 0.4, -21)
	mesh._prism(Vector3(-0.024, 0.067, 0.058), Vector3(0.003, 0.005, 0.096), C.IRON)
	mesh._prism(Vector3(0.0195, 0.086, -0.024), Vector3(0.003, 0.019, 0.084), C.SEAL)
	mesh._prism(Vector3(0.021, 0.087, -0.028), Vector3(0.002, 0.012, 0.064), C.IRON)
	Profile.disc(mesh, C.EDGE, 87, -36, 20, 34, 4)
	Profile.disc(mesh, C.ANODIZED, 87, -36, 32, 40, 6.5)
	Profile.hull(mesh, C.IRON, [
		Vector4(-3, 64, 1.6, 4), Vector4(6, 64, 2, 9), Vector4(31, 64, 2, 7),
		Vector4(105, 68, 2, 5), Vector4(116, 68, 1, 4)], 0.38, 21.3)
	Profile.disc(mesh, C.BLACK, 68, 109, 19, 24.5, 8)
	Profile.disc(mesh, C.IRON, 68, 109, 24, 25.5, 5)
	mesh._prism(Vector3(0.025, 0.057, 0.009), Vector3(0.009, 0.003, 0.022), C.BLACK)
	mesh._prism(Vector3(0.0202, 0.056, 0.036), Vector3(0.001, 0.003, 0.008), C.CRIMSON)

static func _furniture(mesh: C) -> void:
	# Continuous wrist, raised comb, flared heel. Subtle laminations keep the grip finish.
	var wood_start := mesh.v.size()
	Profile.hull(mesh, C.WOOD, [
		Vector4(167, 66, 17, 20), Vector4(182, 65, 16, 19), Vector4(201, 63, 15, 17),
		Vector4(221, 62, 16, 19), Vector4(236, 62, 17.5, 25), Vector4(247, 62, 18, 31),
		Vector4(271, 57, 19, 36), Vector4(315, 45, 19, 47), Vector4(344, 39, 18, 52)], 0.69)
	Profile.hull(mesh, C.WOOD, [
		Vector4(-282, 68, 17, 14), Vector4(-266, 67, 20, 16), Vector4(-241, 65, 21.5, 18),
		Vector4(-217, 64, 22, 19), Vector4(-193, 64, 21.5, 19), Vector4(-163, 65, 21, 18),
		Vector4(-135, 65, 21, 18), Vector4(-111, 66, 19, 17)], 0.61)
	Profile.hull(mesh, C.WOOD, [
		Vector4(-264, 103, 13, 11), Vector4(-252, 103, 16.5, 13),
		Vector4(-225, 103, 17, 13), Vector4(-190, 103, 17, 13),
		Vector4(-152, 103, 17, 13), Vector4(-134, 103, 14, 11)], 0.73)
	for i in range(wood_start, mesh.v.size()):
		var p := mesh.v[i]
		var grain := sin(530.0 * p.y + 22.0 * p.z + 1.4 * sin(53.0 * p.z))
		var tint := C.WOOD * (1.24 + 0.21 * grain + 0.07 * sin(827.0 * p.y))
		tint.a = C.WOOD.a
		mesh.c[i] = tint
	Profile.hull(mesh, C.IRON, [Vector4(159, 66, 19, 23), Vector4(169, 66, 18, 21)], 0.55)
	Profile.hull(mesh, C.BLACK, [
		Vector4(341, 39, 18.8, 53), Vector4(351, 39, 19, 54), Vector4(355, 39, 16, 51)], 0.59)
	for z: float in [-280, -112]:
		Profile.hull(mesh, C.BLACK, [
			Vector4(z - 5, 68, 20, 18), Vector4(z + 5, 68, 20.5, 19)], 0.53)
	if mesh.low:
		return
	Profile.hull(mesh, C.IRON, [Vector4(342, 39, 19.4, 53.8), Vector4(344, 39, 19.4, 53.8)], 0.59)
	for side: float in [-1, 1]:
		Profile.hull(mesh, C.WOOD.darkened(0.43), [
			Vector4(-249, 68, 0.9, 1), Vector4(-235, 68, 1.6, 4),
			Vector4(-162, 68, 1.6, 4), Vector4(-149, 68, 0.9, 1)], 0.75, side * 20.5)
		Profile.disc(mesh, C.BLACK, 52, 304, 17 * side, 20 * side, 7)
		Profile.disc(mesh, C.IRON, 52, 304, 19 * side, 21 * side, 4)
		for j in 4:
			var z := -0.248 + j * 0.031
			mesh._prism(Vector3(0.014 * side, 0.086, z), Vector3(0.004, 0.013, 0.007), C.WOOD)

static func _barrel(mesh: C) -> void:
	Profile.tube(mesh, C.IRON, 86, -457, -108, 10, 11)
	Profile.tube(mesh, C.BLACK, 105, -339, -89, 8, 9)
	Profile.tube(mesh, C.ANODIZED, 105, -278, -258, 10, 12)
	Profile.tube(mesh, C.ANODIZED, 105, -140, -98, 12, 13)
	Profile.tube(mesh, C.BLACK, 86, -362, -338, 13.5)
	mesh._prism(Vector3(0, 0.097, -0.342), Vector3(0.019, 0.041, 0.020), C.ANODIZED, Vector3(0.78, 0, 0))
	Profile.tube(mesh, C.BLACK, 86, -446, -420, 14)
	Profile.hull(mesh, C.ANODIZED, [
		Vector4(-444, 104, 8, 11), Vector4(-433, 104, 8, 11), Vector4(-419, 97, 7, 4)])
	for side: float in [-1, 1]:
		mesh._prism(Vector3(0.008 * side, 0.120, -0.437), Vector3(0.003, 0.016, 0.014),
			C.BLACK, Vector3(0, 0, -0.18 * side))
	# The narrow bridges leave two open ports on either side of the brake.
	var fittings := Fittings.new(mesh)
	var centre := Vector3(0, 86, 0)
	for z: float in [-500, -484, -468]:
		fittings.turn(centre, Vector3.BACK, C.BLACK, [
			Vector2(z + 7, 7), Vector2(z, 7), Vector2(z, 12), Vector2(z + 1, 13),
			Vector2(z + 6, 13), Vector2(z + 7, 12), Vector2(z + 7, 7)])
	Profile.tube(mesh, C.ANODIZED, 86, -462, -445, 12, 14)
	Profile.tube(mesh, C.SEAL, 86, -463, -460, 7.5)
	Profile.tube(mesh, C.CRIMSON, 86, -451, -448, 14)
	for side: float in [-1, 1]:
		mesh._prism(Vector3(0, 0.086 + side * 0.010, -0.479), Vector3(0.010, 0.005, 0.038), C.BLACK)
	if mesh.low:
		return
	mesh._cyl(Vector3(0, 0.111, -0.437), Vector3(0, 0.125, -0.437), 0.0024, 0.0013, C.EDGE)
	Profile.tube(mesh, C.IRON, 64, -441, -275, 2.6)
	for z: float in [-435, -351]:
		Profile.tube(mesh, C.BLACK, 64, z - 5, z + 5, 5.5)
		mesh._prism(Vector3(0, 0.071, z * 0.001), Vector3(0.009, 0.015, 0.009), C.BLACK)
	for z: float in [-334, -326, -285, -123]:
		Profile.tube(mesh, C.IRON, 105, z, z + 4, 10)

static func _magazine(mesh: C) -> void:
	# The ribs follow the same changing tangent as the body, including the flare at the foot.
	var rings: Array[Vector4] = [
		Vector4(-0.131, 0.014, 0.030, -0.083), Vector4(-0.111, 0.014, 0.030, -0.067),
		Vector4(-0.085, 0.014, 0.029, -0.050), Vector4(-0.054, 0.014, 0.028, -0.037),
		Vector4(-0.018, 0.014, 0.028, -0.028), Vector4(0.018, 0.014, 0.028, -0.024),
		Vector4(0.043, 0.014, 0.028, -0.024)]
	mesh._loft(Vector3.ZERO, rings, C.BLACK, Vector3.ZERO, 24, 0.35)
	mesh._prism(Vector3(0, -0.128, -0.081), Vector3(0.033, 0.012, 0.066), C.ANODIZED, Vector3(-0.10, 0, 0))
	if mesh.low:
		return
	for side: float in [-1, 1]:
		for j in range(-2, 3):
			var rib: Array[Vector4] = []
			for r in rings:
				rib.append(Vector4(r.x, 0.0016, 0.0023, r.w + j * 0.009))
			mesh._loft(Vector3(0.0136 * side, 0, 0), rib, C.ANODIZED, Vector3.ZERO, 12, 0.65)
	for y: float in [0.008, 0.019, 0.030]:
		mesh._prism(Vector3(0, y, -0.024), Vector3(0.031, 0.005, 0.058), C.IRON)
