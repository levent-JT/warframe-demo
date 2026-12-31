extends RefCounted

const C = preload("res://scripts/weapons/geometry/weapon_components.gd")
const P = preload("res://scripts/weapons/geometry/rifle_profiles.gd")
const INK := Color(0.045, 0.055, 0.135, 0.58)
const ICE := Color(0.275, 0.365, 0.44, 0.58)

static func build_into(m: C) -> void:
	# A ceramic spine bridges a suspended luminous core and split emitter.
	P.hull(m, INK, [Vector4(-314, 79, 17, 37), Vector4(-214, 78, 28, 48),
		Vector4(-79, 74, 33, 54), Vector4(28, 72, 32, 56), Vector4(108, 72, 25, 51),
		Vector4(189, 81, 19, 28), Vector4(306, 70, 17, 24)])
	P.hull(m, ICE, [Vector4(153, 97, 16, 9), Vector4(212, 95, 23, 16),
		Vector4(293, 92, 23, 17), Vector4(333, 60, 21, 37)])
	P.hull(m, C.BLACK, [Vector4(315, 42, 17, 44), Vector4(335, 40, 21, 61), Vector4(358, 39, 20, 59)])
	m._ergo_grip_and_trigger()
	P.tube(m, C.GLOW, 86, -638, -272, 10)
	for i in 6:
		var z := -567.0 + i * 47.0
		P.tube(m, C.BLACK, 86, z, z + 24, 23)
		P.tube(m, C.GOLD, 86, z + 3, z + 8, 24)
		P.tube(m, C.CYAN_TRIM, 86, z + 14, z + 17, 24)
	for sign_y: float in [-1, 1]:
		P.hull(m, ICE, [Vector4(-680, 86 + sign_y*18, 10, 5),
			Vector4(-616, 86 + sign_y*30, 18, 11), Vector4(-493, 86 + sign_y*33, 20, 9),
			Vector4(-313, 86 + sign_y*29, 22, 10), Vector4(-240, 86 + sign_y*25, 18, 8)])
		P.hull(m, INK, [Vector4(-647, 86 + sign_y*27, 11, 4),
			Vector4(-619, 86 + sign_y*34, 19, 10), Vector4(-584, 86 + sign_y*36, 19, 9)])
		P.tube(m, C.GLOW, 86 + sign_y*20, -671, -609, 3)
	for side: float in [-1, 1]:
		P.hull(m, ICE, [Vector4(-302, 96, 3, 14), Vector4(-184, 88, 9, 33),
			Vector4(-97, 88, 11, 40), Vector4(-44, 101, 9, 27), Vector4(17, 116, 3, 9)], .5, side*24)
		P.hull(m, ICE, [Vector4(39, 46, 4, 8), Vector4(85, 67, 8, 31),
			Vector4(142, 84, 6, 25), Vector4(190, 83, 2, 13)], .5, side*22)
		for layer in [[C.BLACK, 31, 35, 23], [C.GOLD, 35, 37, 18], [INK, 37, 39, 14], [C.GLOW, 39, 40, 9]]:
			P.disc(m, layer[0], 71, -15, side*layer[1], side*layer[2], layer[3], 32)
		if m.low: continue
		P.hull(m, INK, [Vector4(-633, 118, 2, 3), Vector4(-587, 119, 2, 5),
			Vector4(-339, 116, 2, 4), Vector4(-313, 115, 2, 2)], .47, side*18)
		for j in 6:
			var z := -.558 + j*.047
			m._prism(Vector3(.020*side, .118, z), Vector3(.004, .006, .022), C.CYAN_TRIM)
			m._prism(Vector3(.019*side, .054, z), Vector3(.004, .006, .021), C.IRON)
		P.hull(m, C.IRON, [Vector4(-241, 88, 2, 4), Vector4(-225, 85, 4, 13),
			Vector4(-172, 81, 4, 16), Vector4(-99, 72, 3, 11), Vector4(-76, 72, 2, 3)], .51, side*30)
		for j in 9:
			m._prism(Vector3(.034*side, .084, -.206+j*.014), Vector3(.004, .023, .005),
				C.BLACK, Vector3(.36, 0, 0))
		for j in 3:
			P.disc(m, C.GOLD, 94, 254+j*15, side*21, side*24, 3.4)
		for j in 4:
			P.disc(m, C.GLOW, 90, 99+j*9, side*25, side*31, 2.2)
	_optics(m)

static func _optics(m: C) -> void:
	for z: float in [-.067, .070]:
		m._prism(Vector3(0, .138, z), Vector3(.035, .039, .023), C.BLACK)
		P.tube(m, C.GOLD, 180, z*1000 - 5, z*1000 + 5, 27)
	P.tube(m, INK, 180, -132, 149, 23)
	P.tube(m, ICE, 180, -156, -97, 36, 23)
	P.tube(m, C.BLACK, 180, -166, -153, 36)
	P.tube(m, C.LENS, 180, -167, -165, 30)
	P.tube(m, C.BLACK, 180, 104, 156, 30)
	P.tube(m, C.LENS, 180, 155, 157, 24)
	P.disc(m, C.IRON, 180, 0, -32, 32, 12)
	for z: float in [111, 118, 125, 132, 139, 146]:
		P.tube(m, C.IRON, 180, z, z + 2, 31)
