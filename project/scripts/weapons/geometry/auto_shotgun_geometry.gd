extends RefCounted

const C = preload("res://scripts/weapons/geometry/weapon_components.gd")
const P = preload("res://scripts/weapons/geometry/rifle_profiles.gd")

static func build_into(m: C) -> void:
	# Boxy self-loader with a shrouded fore-end, lower tube and loading gate.
	P.hull(m, C.ANODIZED, [
		Vector4(-131, 73, 18, 33), Vector4(-84, 70, 23, 43), Vector4(15, 68, 24, 46),
		Vector4(103, 69, 23, 45), Vector4(146, 75, 20, 37), Vector4(186, 81, 16, 20)])
	P.hull(m, C.IRON, [Vector4(-98, 102, 19, 10), Vector4(17, 105, 22, 11),
		Vector4(122, 104, 21, 12), Vector4(169, 97, 16, 9)])
	P.tube(m, C.BLACK, 86, -496, -94, 15, 18)
	P.tube(m, C.IRON, 86, -510, -469, 18)
	P.tube(m, C.SEAL, 86, -511, -509, 11.5)
	P.tube(m, C.CRIMSON, 86, -475, -470, 18.4)
	P.tube(m, C.ANODIZED, 49, -439, -83, 14)
	P.tube(m, C.BLACK, 49, -447, -416, 16)
	P.hull(m, C.SUIT, [Vector4(-375, 67, 19, 31), Vector4(-354, 65, 24, 36),
		Vector4(-296, 64, 25, 37), Vector4(-156, 64, 26, 38), Vector4(-110, 65, 22, 36)])
	m._prism(Vector3(0, .068, -.403), Vector3(.032, .067, .016), C.BLACK)
	m._prism(Vector3(0, .024, -.018), Vector3(.035, .008, .088), C.SEAL)
	m._prism(Vector3(0, .019, -.018), Vector3(.023, .004, .070), C.IRON)
	if m.split_actions:
		var shell: C = m.moving(&"LoadingShell")
		P.tube(shell, C.SCARLET_PLATE, 0, -32, 24, 9)
		P.tube(shell, C.GOLD, 0, 24, 33, 10)
		P.tube(shell, C.EDGE, 0, 33, 34, 3)
	m._rail(.115, -.084, .140)
	m._reflex_optic(.02, .120, C.CRIMSON, true)
	m._ergo_grip_and_trigger()
	_stock(m)
	m._receiver_detail(.085, .035, .023, C.CRIMSON)
	for side: float in [-1, 1]:
		P.disc(m, C.BLACK, 62, 112, side*21, side*25, 8)
		P.disc(m, C.IRON, 62, 112, side*25, side*26, 4)
		m._prism(Vector3(.023*side, .058, -.062), Vector3(.004, .007, .044), C.CRIMSON)
		if m.low: continue
		for j in 8:
			m._prism(Vector3(.024*side, .082, -.338+j*.027), Vector3(.004, .011, .019), C.SEAL)
		for j in 14:
			m._prism(Vector3(.025*side, .051, -.319+j*.013), Vector3(.004, .034, .005),
				C.ANODIZED, Vector3(-.18, 0, 0))
		for j in 5:
			m._prism(Vector3(.017*side, .086, -.503+j*.006), Vector3(.004, .016, .003), C.BLACK)
		for j in 3:
			P.disc(m, C.EDGE, 51, -12 + j*40, side*22, side*25, 2.6)

static func _stock(m: C) -> void:
	P.tube(m, C.IRON, 82, 156, 322, 14)
	P.hull(m, C.SUIT, [Vector4(194, 87, 16, 13), Vector4(214, 87, 19, 20),
		Vector4(295, 87, 20, 23), Vector4(321, 78, 18, 26), Vector4(339, 66, 17, 30)])
	P.hull(m, C.ANODIZED, [Vector4(188, 76, 13, 13), Vector4(214, 54, 13, 14),
		Vector4(281, 31, 12, 10), Vector4(319, 23, 13, 17), Vector4(342, 32, 16, 32)])
	P.hull(m, C.BLACK, [Vector4(330, 43, 17, 52), Vector4(338, 43, 20, 57), Vector4(356, 43, 19, 55)])
	for side: float in [-1, 1]:
		P.disc(m, C.BLACK, 74, 217, side*14, side*22, 8)
		P.disc(m, C.EDGE, 74, 217, side*22, side*23, 4)
		if m.low: continue
		m._prism(Vector3(.019*side, .086, .271), Vector3(.004, .008, .074), C.ANODIZED)
		m._prism(Vector3(.021*side, .086, .246), Vector3(.003, .004, .015), C.CRIMSON)
		for j in 9:
			m._prism(Vector3(.020*side, j*.011, .349), Vector3(.003, .005, .013), C.SUIT)
