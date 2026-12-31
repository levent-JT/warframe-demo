extends RefCounted

const C = preload("res://scripts/weapons/geometry/weapon_components.gd")
const P = preload("res://scripts/weapons/geometry/rifle_profiles.gd")
const WALNUT := Color(0.116, 0.044, 0.021, 0.40)

static func build_into(m: C) -> void:
	_barrels(m.moving(&"BarrelPair"))
	P.hull(m, C.IRON, [
		Vector4(-40, 78, 20, 37), Vector4(-26, 75, 21, 40), Vector4(21, 72, 22, 43),
		Vector4(72, 67, 21, 45), Vector4(112, 63, 18, 37), Vector4(143, 69, 15, 23)])
	P.hull(m, WALNUT, [
		Vector4(105, 69, 17, 24), Vector4(135, 66, 19, 30), Vector4(176, 55, 17, 30),
		Vector4(211, 47, 17, 34), Vector4(242, 48, 20, 44), Vector4(331, 28, 21, 57)], .69)
	P.hull(m, C.SUIT, [Vector4(329, 28, 21, 57), Vector4(336, 28, 22, 58), Vector4(353, 28, 20, 56)])
	m._ergo_grip_and_trigger()
	P.disc(m, C.IRON, 109, 56, -6, 6, 7)
	m._prism(Vector3(.006, .113, .078), Vector3(.012, .007, .063), C.BLACK, Vector3(0, .22, 0))
	for side: float in [-1, 1]:
		P.disc(m, C.BLACK, 66, -36, side*18, side*23, 13)
		P.disc(m, C.GOLD, 66, -36, side*23, side*24, 9)
		P.disc(m, C.IRON, 66, -36, side*24, side*25, 5)
		if m.low: continue
		P.hull(m, C.BLACK, [Vector4(-13, 74, 1, 4), Vector4(12, 73, 2, 23),
			Vector4(54, 68, 2, 24), Vector4(95, 64, 1, 5)], .66, side*20)
		for j in 3:
			P.disc(m, C.GOLD, 72 - j*3, 17 + j*21, side*21, side*23, 6 - j)
		for j in 8:
			m._prism(Vector3(.021*side, -.011+j*.011, .345), Vector3(.003, .004, .014), C.BLACK)

static func _barrels(m: C) -> void:
	# Dark stacked barrels, silver action, vented top rib and a single bead.
	for y: float in [72, 100]:
		P.tube(m, C.ANODIZED, y, -618, -40, 13, 15)
		P.tube(m, C.IRON, y, -620, -604, 14)
		P.tube(m, C.SEAL, y, -621, -619, 10.5)
		P.tube(m, C.BLACK, y, -131, -40, 15.7)
		P.tube(m, C.GOLD, y, -42, -38, 11)
		P.tube(m, C.SEAL, y, -39, -37, 9)
	m._prism(Vector3(0, .086, -.341), Vector3(.010, .009, .552), C.BLACK)
	m._prism(Vector3(0, .118, -.333), Vector3(.010, .003, .562), C.IRON)
	for i in 12:
		m._prism(Vector3(0, .113, -.059 - i * .049), Vector3(.008, .009, .013), C.ANODIZED)
	m._prism(Vector3(0, .121, -.601), Vector3(.005, .006, .014), C.BLACK)
	P.tube(m, C.GLOW, 124, -608, -596, 2.1)
	P.hull(m, WALNUT, [
		Vector4(-345, 65, 8, 8), Vector4(-323, 63, 19, 19), Vector4(-261, 61, 23, 23),
		Vector4(-153, 61, 24, 25), Vector4(-83, 65, 22, 24), Vector4(-71, 67, 17, 19)], .73)
	if m.low: return
	for side: float in [-1, 1]:
		for j in 18:
			m._prism(Vector3(.023*side, .061, -.247+j*.008), Vector3(.002, .022, .002),
				C.WOOD, Vector3(.42, 0, 0))
