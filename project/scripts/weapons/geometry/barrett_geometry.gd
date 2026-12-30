extends RefCounted

const C = preload("res://scripts/weapons/geometry/weapon_components.gd")
const Profile = preload("res://scripts/weapons/geometry/rifle_profiles.gd")
const Fittings = preload("res://scripts/weapons/geometry/precision_fittings.gd")

static func build_into(mesh: C) -> void:
	var parts := Fittings.new(mesh)
	_receiver(mesh)
	_jacket(mesh)
	_brake(mesh, parts)
	_stock(mesh)
	mesh._rail(0.126, -0.460, 0.195)
	parts.scope(177, C.AMBER)
	parts.grip(C.ANODIZED)
	var mag := Fittings.new(mesh.moving(&"Magazine"))
	mag.magazine(-22, 30, 118, 92, 34, C.AMBER, mesh)
	if not mesh.low:
		_eyepiece(mesh, parts)
		_receiver_detail(mesh)
	parts.bipod(48, -452, 230, 7.5)
	parts.butt_pad(74, 367, 24)

static func _receiver(mesh: C) -> void:
	# Folded upper with a split lower and swept magazine-well shoulders.
	Profile.hull(mesh, C.ANODIZED, [
		Vector4(-237, 94, 24, 28), Vector4(-231, 94, 26, 30),
		Vector4(185, 94, 26, 30), Vector4(203, 94, 23, 27)], 0.25)
	Profile.hull(mesh, C.IRON, [
		Vector4(-202, 66, 22, 7), Vector4(-119, 59, 24, 14),
		Vector4(-80, 50, 24, 23), Vector4(58, 50, 24, 23),
		Vector4(138, 50, 22, 23), Vector4(166, 56, 22, 17),
		Vector4(204, 64, 21, 9)], 0.37)
	for s: float in [-1, 1]:
		Profile.hull(mesh, C.BLACK, [Vector4(-235, 68, 2, 3), Vector4(-225, 68, 3, 5),
			Vector4(178, 68, 3, 5), Vector4(191, 68, 2, 3)], 0.4, 24 * s)
		Profile.hull(mesh, C.IRON, [Vector4(-206, 112, 1, 2), Vector4(-194, 112, 3, 4),
			Vector4(147, 112, 3, 4), Vector4(164, 112, 1, 2)], 0.72, 25 * s)
		Profile.disc(mesh, C.BLACK, 49, 117, 20 * s, 26 * s, 7)
		mesh._prism(Vector3(0.026 * s, 0.046, 0.126), Vector3(0.004, 0.007, 0.027), C.AMBER, Vector3(0.33, 0, 0))
	# Recess with visible carrier and a narrower track for the charging handle.
	Profile.hull(mesh, C.SEAL, [
		Vector4(-76, 92, 2, 6), Vector4(-69, 92, 3, 12), Vector4(35, 92, 3, 12),
		Vector4(43, 92, 3, 6), Vector4(151, 92, 3, 6), Vector4(155, 92, 2, 3)], 0.5, 25)
	var bolt: C = mesh.moving(&"BoltCarrier")
	Profile.hull(bolt, C.IRON, [Vector4(-66,92,1,6), Vector4(-63,92,2,9),
		Vector4(32,92,2,9), Vector4(40,92,1,5), Vector4(57,92,1,4)], 0.4, 28)
	Profile.disc(bolt, C.EDGE, 92, 52, 25, 49, 4.5)
	Profile.disc(bolt, C.BLACK, 92, 52, 36, 55, 7.5)
	for x in [38, 42, 46, 50]:
		Profile.disc(bolt, C.IRON, 92, 52, x, x+1.8, 7.9)
	if mesh.low:
		return
	Profile.hull(mesh, C.BLACK, [Vector4(-159, 90, 1, 3), Vector4(-141, 90, 2, 9),
		Vector4(10, 90, 2, 9), Vector4(27, 90, 1, 3)], 0.6, -25.5)
	for z: float in [-198, -95, 90, 172]:
		Profile.disc(mesh, C.BLACK, 90, z, -28, -24, 6)
		Profile.disc(mesh, C.IRON, 90, z, -29, -27, 4, 6)
	# Folded tubular carrying handle on the right shoulder of the receiver.
	for z: float in [-163, -45]:
		Profile.disc(mesh, C.BLACK, 110, z, 23, 33, 8)
		mesh._cyl(Vector3(30, 110, z) * 0.001, Vector3(49, 140, z) * 0.001, 0.005, 0.004, C.IRON, 16)
	mesh._cyl(Vector3(0.049, 0.140, -0.167), Vector3(0.049, 0.140, -0.041), 0.005, 0.005, C.IRON, 16)
	mesh._cyl(Vector3(0.049, 0.140, -0.157), Vector3(0.049, 0.140, -0.051), 0.008, 0.008, C.SUIT, 24)

static func _eyepiece(mesh: C, parts: Fittings) -> void:
	# Recessed retaining ring around the clear aperture, soft rolled lip.
	var at := Vector3(0,177,0)
	parts.turn(at, Vector3.BACK, C.BLACK, [Vector2(200,23.3), Vector2(202,24.4),
		Vector2(207,24.4), Vector2(210,23), Vector2(211,20), Vector2(210,17.7),
		Vector2(209,17), Vector2(205,16.9)], 64)
	parts.turn(at, Vector3.BACK, C.IRON, [Vector2(206,17),Vector2(209,17.2),
		Vector2(209.5,16.7), Vector2(207,16.3)], 64)
	parts.turn(at, Vector3.BACK, C.AMBER, [Vector2(181,22),Vector2(181.5,22.7),
		Vector2(183,22.7), Vector2(183.5,22)], 48)
	for i in 12:
		var angle := i*TAU/12
		var mark := Vector3(0,21,210.6).rotated(Vector3.BACK, angle)
		mesh._prism((at+mark)*0.001, Vector3(1.1,3 if i%3 == 0 else 1.6,1)*0.001,
				C.AMBER if i == 0 else C.IRON, Vector3(0,0,angle))

static func _receiver_detail(mesh: C) -> void:
	# Rear rail stop, transverse locking pins and a stamped inset panel.
	Profile.hull(mesh,C.BLACK,[Vector4(179,123,15,2),Vector4(185,123,14,4),
		Vector4(192,122,13,3)],0.4)
	for s: float in [-1,1]:
		Profile.disc(mesh,C.BLACK,104,155,24*s,29*s,5.6)
		Profile.disc(mesh,C.IRON,104,155,29*s,30*s,4.4)
		Profile.disc(mesh,C.SEAL,104,155,30*s,30.5*s,2.4,6)
		Profile.hull(mesh,C.BLACK,[Vector4(198,91,1,13),Vector4(204,91,3,17),
			Vector4(211,91,2,16)],0.55,21*s)
		for j in 6:
			mesh._prism(Vector3(20*s,120,234+j*11)*0.001, Vector3(5,2,4)*0.001,
				C.SUIT, Vector3(0,0,-s*0.55))
	for z in [42,110]:
		Profile.disc(mesh,C.BLACK,90,z,-27.5,-25,3)
		Profile.disc(mesh,C.IRON,90,z,-28,-27,1.8,6)
	mesh._prism(Vector3(-26,90,76)*0.001, Vector3(2,19,61)*0.001, C.BLACK)
	mesh._prism(Vector3(-27,90,76)*0.001, Vector3(1,16,58)*0.001, C.IRON)
	for i in 15:
		mesh._prism(Vector3(-27.6,92,55+i*2.2)*0.001, Vector3(0.5,7,1.3 if i%3 else 0.6)*0.001,C.SEAL)
	mesh._prism(Vector3(-27.6,86,71)*0.001, Vector3(0.6,1,33)*0.001,C.BLACK)
	for i in 3:
		mesh._prism(Vector3(-27.6,90,92+i*4)*0.001, Vector3(0.6,9,2)*0.001,
			C.AMBER if i == 0 else C.BLACK, Vector3(-0.32,0,0))

# The webs join only at the top and bottom flanges. Each of the six
# windows exposes the inner barrel and stays open from oblique angles.
static func _jacket(mesh: C) -> void:
	Profile.tube(mesh, C.IRON, 88, -760, -472, 16.5, 18.5)
	Profile.tube(mesh, C.BLACK, 88, -476, -225, 18.5, 19)
	Profile.hull(mesh, C.ANODIZED, [Vector4(-478, 114, 17, 6), Vector4(-470, 114, 23, 10),
		Vector4(-233, 114, 23, 10)], 0.4)
	Profile.hull(mesh, C.BLACK, [Vector4(-478, 68, 17, 5), Vector4(-470, 68, 23, 8),
		Vector4(-233, 68, 23, 8)], 0.4)
	Profile.hull(mesh, C.IRON, [Vector4(-486, 91, 19, 22), Vector4(-478, 91, 24, 26),
		Vector4(-463, 91, 24, 26)], 0.45)
	for s: float in [-1, 1]:
		for i in 7:
			var p := Vector3(20, 90, -465 + i * 38)
			p.x *= s
			mesh._loft(p * 0.001, [
				Vector4(-0.018, 0.004, 0.015, 0), Vector4(-0.011, 0.004, 0.007, 0),
				Vector4(-0.007, 0.004, 0.005, 0), Vector4(0.007, 0.004, 0.005, 0),
				Vector4(0.011, 0.004, 0.007, 0), Vector4(0.018, 0.004, 0.015, 0)],
				C.ANODIZED, Vector3.ZERO, 12, 0.42)
		if not mesh.low:
			mesh._prism(Vector3(0.023 * s, 0.115, -0.351), Vector3(0.003, 0.0025, 0.212), C.AMBER)
	Profile.tube(mesh, C.BLACK, 88, -507, -482, 20, 21)
	Profile.tube(mesh, C.AMBER, 88, -502, -499, 20.7)

static func _brake(mesh: C, parts: Fittings) -> void:
	# Two open chambers between swept baffles, held together by the
	# tapered top and bottom plates. The nose terminates at z = -840.
	Profile.tube(mesh, C.BLACK, 88, -776, -755, 21, 18)
	Profile.tube(mesh, C.IRON, 88, -761, -756, 19.5)
	for h: float in [-16, 16]:
		Profile.hull(mesh, C.ANODIZED, [Vector4(-836, 88 + h, 15, 3),
			Vector4(-824, 88 + h, 32, 4), Vector4(-808, 88 + h, 31, 4),
			Vector4(-783, 88 + h, 24, 4), Vector4(-770, 88 + h, 13, 3)], 0.31)
	for s: float in [-1, 1]:
		for i in 2:
			var x := 15.5 - i * 2
			mesh._prism(Vector3(x * s, 88, -829 + i * 27) * 0.001,
				Vector3(2 * x + 4, 32, 8) * 0.001, C.IRON, Vector3(0, -0.4 * s, 0))
	parts.turn(Vector3(0, 88, -840), Vector3.BACK, C.BLACK, [
		Vector2(5, 8), Vector2(1, 8), Vector2(0, 9), Vector2(0, 14), Vector2(1, 15), Vector2(6, 15)])
	Profile.tube(mesh, C.SEAL, 88, -836, -834, 14.9)

static func _stock(mesh: C) -> void:
	Profile.hull(mesh, C.ANODIZED, [Vector4(193, 89, 23, 30), Vector4(211, 87, 22, 28),
		Vector4(302, 85, 22, 30), Vector4(330, 76, 22, 42), Vector4(341, 74, 22, 49)], 0.33)
	Profile.hull(mesh, C.SUIT, [Vector4(213, 115, 17, 3), Vector4(226, 116, 23, 9),
		Vector4(301, 116, 23, 9), Vector4(320, 115, 19, 4)], 0.68)
	Profile.hull(mesh, C.BLACK, [Vector4(271, 58, 12, 5), Vector4(302, 52, 17, 17),
		Vector4(326, 48, 15, 17)], 0.58)
	mesh._cyl(Vector3(0, 0.009, 0.311), Vector3(0, 0.049, 0.311), 0.007, 0.008, C.IRON, 16)
	mesh._cyl(Vector3(0, 0.005, 0.311), Vector3(0, 0.014, 0.311), 0.012, 0.012, C.SUIT, 16)
	for s: float in [-1, 1]:
		Profile.hull(mesh, C.BLACK, [Vector4(216, 84, 1, 3), Vector4(229, 84, 2, 7),
			Vector4(293, 84, 2, 7), Vector4(306, 84, 1, 3)], 0.53, 21.5 * s)
		Profile.disc(mesh, C.IRON, 79, 320, 20 * s, 25 * s, 8)
		Profile.disc(mesh, C.SEAL, 79, 320, 24 * s, 26 * s, 5)
