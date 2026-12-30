extends RefCounted

const C = preload("res://scripts/weapons/geometry/weapon_components.gd")
const Profile = preload("res://scripts/weapons/geometry/rifle_profiles.gd")
const Fittings = preload("res://scripts/weapons/geometry/precision_fittings.gd")

static func build_into(mesh: C) -> void:
	_chassis(mesh)
	_forearm(mesh)
	_barrel(mesh)
	_stock(mesh)
	_magazine(mesh)
	mesh._rail(0.118, -0.105, 0.148)
	mesh._reflex_optic(0.020, 0.121, C.GOLD, true)
	mesh._ergo_grip_and_trigger()

static func _chassis(mesh: C) -> void:
	# Split the receiver along the rising seam. The dark selector pocket stays
	# visible between the long ivory bridge and the lower grip frame.
	Profile.hull(mesh, C.ANODIZED, [
		Vector4(-140, 78, 16, 21), Vector4(-78, 72, 18, 27), Vector4(-49, 68, 18, 31),
		Vector4(10, 67, 18, 32), Vector4(40, 72, 17, 27), Vector4(70, 61, 16, 39),
		Vector4(123, 61, 16, 39), Vector4(152, 67, 16, 32), Vector4(184, 74, 13, 15)], 0.53)
	Profile.hull(mesh, C.PLATE, [
		Vector4(-159, 92, 15, 11), Vector4(-122, 96, 19, 17), Vector4(-95, 99, 21, 18),
		Vector4(-51, 100, 21, 17), Vector4(12, 101, 20, 16), Vector4(60, 98, 21, 19),
		Vector4(96, 95, 22, 22), Vector4(134, 94, 21, 23), Vector4(159, 94, 19, 18),
		Vector4(187, 89, 14, 9)], 0.62)
	# Rear plate and a short transverse latch sit below the optical axis.
	Profile.hull(mesh, C.SLATE_PLATE, [
		Vector4(146, 95, 19, 18), Vector4(158, 94, 21, 20),
		Vector4(167, 92, 20, 18), Vector4(174, 91, 16, 13)], 0.51)
	Profile.hull(mesh, C.GOLD, [
		Vector4(163, 94, 21, 17), Vector4(166, 93, 22, 18), Vector4(169, 92, 20, 16)], 0.53)
	for side: float in [-1, 1]:
		Profile.hull(mesh, C.SLATE_PLATE, [
			Vector4(-114, 69, 2, 4), Vector4(-73, 60, 4, 10), Vector4(-35, 57, 4, 13),
			Vector4(3, 59, 4, 11), Vector4(47, 69, 3, 6), Vector4(75, 77, 2, 2)], 0.55, side * 16)
		Profile.hull(mesh, C.GOLD, [
			Vector4(-145, 86, 1, 1), Vector4(-95, 86, 2.7, 4), Vector4(-28, 90, 3, 4),
			Vector4(15, 92, 3, 3), Vector4(54, 89, 3, 3), Vector4(98, 81, 4, 4),
			Vector4(132, 79, 4, 4), Vector4(165, 87, 1, 1)], 0.62, side * 19.4)
		Profile.disc(mesh, C.BLACK, 62, 100, 13 * side, 20 * side, 13)
		Profile.disc(mesh, C.GOLD, 62, 100, 19 * side, 21 * side, 10, 24)
		Profile.disc(mesh, C.IRON, 62, 100, 21 * side, 22 * side, 7)
		if mesh.low:
			continue
		Profile.hull(mesh, C.BLACK, [
			Vector4(68, 98, 1, 1), Vector4(83, 98, 2, 6), Vector4(124, 98, 2, 6),
			Vector4(141, 98, 1, 1)], 0.57, side * 21)
		for j in 4:
			mesh._prism(Vector3(0.023 * side, 0.098, 0.088 + j * 0.010),
				Vector3(0.0014, 0.006, 0.004), C.GLOW if j < 3 else C.IRON, Vector3(0.45, 0, 0))
		Profile.hull(mesh, C.GOLD, [
			Vector4(95, 62, 0.9, 2), Vector4(102, 62, 1.6, 3),
			Vector4(125, 57, 2, 2.5), Vector4(132, 54, 0.5, 1)], 0.4, 21 * side)
	if not mesh.low:
		# The support side has an uninterrupted charcoal web, the ejection
		# side has a stepped opening and a brushed sliding surface.
		Profile.hull(mesh, C.BLACK, [
			Vector4(-50, 76, 1, 3), Vector4(-41, 77, 2, 7),
			Vector4(12, 77, 2, 7), Vector4(22, 77, 1, 4)], 0.47, 18)
		mesh._prism(Vector3(0.020, 0.079, -0.019), Vector3(0.002, 0.007, 0.045), C.EDGE)
		mesh._prism(Vector3(0.022, 0.077, 0.012), Vector3(0.008, 0.011, 0.012), C.IRON, Vector3(0, 0.38, 0))
		Profile.tube(mesh, C.BLACK, 101, 164, 176, 6)
		Profile.tube(mesh, C.GOLD, 101, 175, 177, 4)
		Profile.tube(mesh, C.GLOW, 101, 176, 177.5, 2)

static func _forearm(mesh: C) -> void:
	# A narrow spine and suspended lower cradle leave through-slots between
	# the swept vanes. Keep the lower surface at the existing support palm.
	Profile.hull(mesh, C.ANODIZED, [
		Vector4(-376, 86, 12, 12), Vector4(-344, 86, 14, 14), Vector4(-224, 86, 14, 15),
		Vector4(-138, 86, 16, 16), Vector4(-96, 86, 16, 15)], 0.78)
	Profile.hull(mesh, C.PLATE, [
		Vector4(-377, 89, 12, 6), Vector4(-345, 94, 17, 11), Vector4(-302, 98, 18, 10),
		Vector4(-182, 102, 18, 10), Vector4(-127, 103, 19, 11), Vector4(-105, 100, 19, 11)], 0.55)
	Profile.hull(mesh, C.SLATE_PLATE, [
		Vector4(-356, 78, 10, 5), Vector4(-324, 65, 15, 8), Vector4(-286, 60, 17, 8),
		Vector4(-212, 57, 17, 8), Vector4(-156, 57, 17, 9), Vector4(-108, 62, 17, 13),
		Vector4(-75, 65, 15, 11)], 0.65)
	for side: float in [-1, 1]:
		for j in 5:
			var z := -324.0 + j * 41.0
			var rise := 3.0 - j * 1.2
			Profile.hull(mesh, C.PLATE, [
				Vector4(z - 18, 65 + rise, 1, 1), Vector4(z - 6, 69 + rise, 3, 8),
				Vector4(z + 5, 82, 4.2, 11), Vector4(z + 16, 92, 4, 9),
				Vector4(z + 25, 99, 1, 1)], 0.64, 15 * side)
		Profile.hull(mesh, C.GOLD, [
			Vector4(-354, 94, 0.8, 1), Vector4(-313, 99, 1.8, 2.5),
			Vector4(-177, 103, 2, 3), Vector4(-139, 104, 1, 1)], 0.65, side * 17.5)
		if not mesh.low:
			Profile.hull(mesh, C.BLACK, [
				Vector4(-314, 60, 1, 1), Vector4(-288, 59, 1.8, 3.5),
				Vector4(-164, 57, 1.8, 4), Vector4(-129, 60, 1, 1)], 0.7, side * 16)
			Profile.hull(mesh, C.GOLD, [
				Vector4(-285, 59, 0.5, 0.6), Vector4(-254, 58, 1, 1.2),
				Vector4(-185, 57, 1, 1.2), Vector4(-149, 58, 0.5, 0.6)], 0.74, side * 17.6)
	if not mesh.low:
		Profile.hull(mesh, C.BLACK, [
			Vector4(-322, 105, 2, 1), Vector4(-271, 109, 7, 2),
			Vector4(-144, 113, 7, 2.5), Vector4(-112, 114, 3, 2)])
		Profile.hull(mesh, C.GLOW, [
			Vector4(-277, 110, 1, 0.5), Vector4(-224, 112, 2, 1.1), Vector4(-142, 115, 1, 1)])

static func _barrel(mesh: C) -> void:
	Profile.tube(mesh, C.IRON, 86, -544, -357, 10, 12.5)
	Profile.tube(mesh, C.BLACK, 86, -403, -370, 12, 16)
	Profile.tube(mesh, C.GOLD, 86, -380, -373, 16.5)
	Profile.tube(mesh, C.GOLD, 86, -407, -400, 13)
	var fittings := Fittings.new(mesh)
	fittings.turn(Vector3(0, 86, 0), Vector3.BACK, C.BLACK, [
		Vector2(-538, 7), Vector2(-578, 7), Vector2(-580, 8.5), Vector2(-580, 12),
		Vector2(-576, 14), Vector2(-546, 14), Vector2(-532, 12), Vector2(-532, 9)])
	Profile.tube(mesh, C.SEAL, 86, -550, -542, 7.5)
	Profile.tube(mesh, C.GOLD, 86, -545, -539, 14.5)
	if mesh.low:
		return
	for i in 6:
		var angle := TAU * float(i) / 6
		var radial := Vector3(cos(angle), sin(angle), 0)
		mesh._prism(Vector3(0, 0.086, -0.563) + radial * 0.014,
			Vector3(0.003, 0.006, 0.026), C.SLATE_PLATE, Vector3(0, 0, angle))
		mesh._prism(Vector3(0, 0.086, -0.564) + radial * 0.0155,
			Vector3(0.001, 0.003, 0.016), C.BLACK, Vector3(0, 0, angle))
	for z: float in [-530, -522, -416]:
		Profile.tube(mesh, C.ANODIZED, 86, z, z + 4, 12.5)

static func _stock(mesh: C) -> void:
	# The cheek rest and lower hoop meet only at the heel and the grip socket.
	Profile.hull(mesh, C.SLATE_PLATE, [
		Vector4(147, 76, 15, 17), Vector4(189, 81, 16, 15), Vector4(245, 84, 14, 13),
		Vector4(308, 83, 15, 16), Vector4(337, 72, 16, 19)], 0.67)
	Profile.hull(mesh, C.SUIT, [
		Vector4(183, 91, 11, 3), Vector4(204, 96, 17, 9), Vector4(249, 97, 18, 10),
		Vector4(307, 96, 17, 10), Vector4(332, 89, 14, 6)], 0.71)
	Profile.hull(mesh, C.PLATE, [
		Vector4(144, 58, 14, 13), Vector4(171, 50, 14, 15), Vector4(197, 34, 12, 11),
		Vector4(231, 23, 11, 8), Vector4(277, 18, 11, 8), Vector4(314, 16, 14, 11),
		Vector4(336, 19, 15, 15)], 0.67)
	Profile.hull(mesh, C.PLATE, [
		Vector4(292, 73, 8, 5), Vector4(308, 62, 14, 16), Vector4(324, 48, 17, 43),
		Vector4(338, 46, 17, 51)], 0.64)
	Profile.hull(mesh, C.BLACK, [
		Vector4(335, 46, 17, 51), Vector4(345, 46, 19, 54), Vector4(353, 46, 18, 52),
		Vector4(356, 46, 15, 47)], 0.61)
	for side: float in [-1, 1]:
		Profile.hull(mesh, C.GOLD, [
			Vector4(168, 80, 1, 1), Vector4(200, 82, 2, 3), Vector4(263, 84, 2, 2.5),
			Vector4(302, 81, 2, 3), Vector4(321, 73, 1, 1)], 0.67, 15 * side)
		if not mesh.low:
			Profile.disc(mesh, C.BLACK, 48, 327, 15 * side, 18 * side, 10, 24)
			Profile.disc(mesh, C.GOLD, 48, 327, 18 * side, 19 * side, 7.5, 24)
			Profile.disc(mesh, C.ANODIZED, 48, 327, 19 * side, 20 * side, 5.5, 12)
			Profile.hull(mesh, C.SLATE_PLATE, [
				Vector4(180, 43, 1, 1), Vector4(200, 33, 2, 4),
				Vector4(236, 23, 2, 3), Vector4(275, 18, 1.5, 2), Vector4(300, 17, 1, 1)], 0.7, 10.5 * side)

static func _magazine(mesh: C) -> void:
	mesh._loft(Vector3.ZERO, [
		Vector4(-0.081, 0.014, 0.026, -0.031), Vector4(-0.066, 0.014, 0.028, -0.028),
		Vector4(0.010, 0.013, 0.028, -0.019), Vector4(0.047, 0.013, 0.028, -0.018)],
		C.SUIT, Vector3.ZERO, 24, 0.41)
	mesh._prism(Vector3(0, -0.081, -0.031), Vector3(0.032, 0.015, 0.058), C.SLATE_PLATE)
	mesh._prism(Vector3(0, -0.075, -0.031), Vector3(0.033, 0.003, 0.059), C.GOLD)
	mesh._prism(Vector3(0, 0.029, -0.018), Vector3(0.035, 0.022, 0.068), C.ANODIZED)
	if mesh.low:
		return
	for side: float in [-1, 1]:
		mesh._prism(Vector3(0.013 * side, -0.028, -0.023), Vector3(0.004, 0.078, 0.035),
			C.SLATE_PLATE, Vector3(0.12, 0, 0))
		for i in 3:
			mesh._prism(Vector3(0.015 * side, -0.028, -0.023 + (i - 1) * 0.009),
				Vector3(0.002, 0.064, 0.004), C.BLACK, Vector3(0.12, 0, 0))
