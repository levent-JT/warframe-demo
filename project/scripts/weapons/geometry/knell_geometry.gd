extends RefCounted

# The filename follows the legacy loadout key. All profile stations are millimetres.
const C = preload("res://scripts/weapons/geometry/weapon_components.gd")
const P = preload("res://scripts/weapons/geometry/rifle_profiles.gd")
const Fittings = preload("res://scripts/weapons/geometry/precision_fittings.gd")
const IVORY := Color(0.53, 0.50, 0.42, 0.22)
const AURUM := Color(0.63, 0.346, 0.085, 0.82)
const BLUE := Color(0.018, 0.043, 0.055, 0.58)

static func build_into(mesh: C) -> void:
	_barrel(mesh)
	_receiver(mesh)
	_stock(mesh)
	_action(mesh)
	if not mesh.low:
		_inlays(mesh)
	mesh._reflex_optic(0.020, 0.121, AURUM, true)

static func _barrel(m: C) -> void:
	P.tube(m, BLUE, 86, -672, -91, 10, 15)
	P.tube(m, C.BLACK, 59, -573, -328, 7.5, 10)
	Fittings.new(m).turn(Vector3(0,86,0), Vector3.BACK, AURUM, [
		Vector2(-670,6),Vector2(-693,6),Vector2(-695,8),Vector2(-695,13),
		Vector2(-691,16),Vector2(-682,16),Vector2(-660,12),Vector2(-652,13),Vector2(-648,10)])
	P.tube(m, C.SEAL, 86, -676,-674,7)
	for z: float in [-645,-634,-571,-452,-417]:
		P.tube(m, AURUM, 86, z,z+4,13.5)
	# The long fore-end separates into an underbarrel rib and two tapered cheeks.
	P.hull(m, IVORY, [Vector4(-586,86,10,6),Vector4(-573,75,13,24),Vector4(-556,65,12,17),
		Vector4(-497,57,10,10),Vector4(-440,56,12,10),Vector4(-397,60,14,15),Vector4(-326,70,14,23)])
	P.hull(m, BLUE, [Vector4(-424,80,12,10),Vector4(-382,74,17,29),Vector4(-277,71,18,31),
		Vector4(-182,70,18,34),Vector4(-90,78,20,32),Vector4(-38,78,20,29)])
	P.hull(m, IVORY, [Vector4(-387,56,11,4),Vector4(-331,51,16,11),Vector4(-262,48,19,14),
		Vector4(-171,46,19,16),Vector4(-114,47,20,14),Vector4(-77,57,19,8)])
	for s: float in [-1,1]:
		P.hull(m, AURUM, [Vector4(-679,88,1,1),Vector4(-644,83,3,5),Vector4(-599,79,3,5),
			Vector4(-560,68,3,7),Vector4(-506,57,2,3),Vector4(-418,56,1,1)],0.82,11*s)
		P.hull(m, IVORY, [Vector4(-478,99,1,1),Vector4(-438,94,3,5),Vector4(-392,89,5,10),
			Vector4(-326,87,5,9),Vector4(-242,89,5,7),Vector4(-107,96,6,14),Vector4(-52,94,5,6)],0.78,15*s)
		P.hull(m, AURUM, [Vector4(-438,97,1,1),Vector4(-360,81,2,4),Vector4(-286,76,3,3),
			Vector4(-196,76,3,3),Vector4(-121,85,3,6),Vector4(-75,89,2,3)],0.85,18*s)
		if m.low: continue
		for i in 9:
			m._prism(Vector3(0.018*s,0.048,-0.268+0.014*i),Vector3(0.003,0.022,0.004),
				BLUE,Vector3(-0.45,0,0))
		for i in 5:
			m._prism(Vector3(0.018*s,0.068,-0.335+0.018*i),Vector3(0.002,0.004,0.011),C.GLOW)

static func _receiver(m: C) -> void:
	P.hull(m, BLUE, [Vector4(-126,79,16,28),Vector4(-84,73,21,38),Vector4(-44,69,23,44),
		Vector4(38,69,22,44),Vector4(71,68,20,49),Vector4(123,68,19,46),
		Vector4(165,72,18,37),Vector4(202,78,14,18)],0.54)
	P.hull(m, IVORY, [Vector4(-162,99,14,4),Vector4(-90,100,18,15),Vector4(-52,104,20,15),
		Vector4(72,106,21,14),Vector4(131,100,20,16),Vector4(186,91,15,10)],0.62)
	P.hull(m, C.BLACK, [Vector4(-47,117,12,3),Vector4(-24,119,15,5),
		Vector4(62,119,15,5),Vector4(84,117,12,3)])
	for s: float in [-1,1]:
		P.hull(m, IVORY, [Vector4(-135,76,1,2),Vector4(-92,62,4,13),Vector4(-48,54,5,21),
			Vector4(16,51,5,19),Vector4(46,51,4,21),Vector4(105,71,3,8),Vector4(148,93,1,2)],0.74,19*s)
		P.hull(m, AURUM, [Vector4(-160,88,1,1),Vector4(-81,80,4,4),Vector4(-22,66,4,7),
			Vector4(29,64,4,5),Vector4(71,78,3,6),Vector4(140,105,1,1)],0.88,22*s)
		P.disc(m,AURUM,47,59,16*s,25*s,18,32)
		P.disc(m,BLUE,47,59,24*s,26*s,13,32)
		P.disc(m,AURUM,47,59,25*s,27*s,8,8)
		P.disc(m,C.GLOW,47,59,27*s,27.4*s,4,4)
		if m.low: continue
		for i in 3:
			P.disc(m,BLUE,49,-65+i*20,22*s,25*s,6,6)
			P.disc(m,AURUM,49,-65+i*20,25*s,26*s,3,6)
		P.hull(m,AURUM,[Vector4(69,105,1,1),Vector4(109,94,3,4),
			Vector4(149,90,3,4),Vector4(179,96,1,1)],0.8,19*s)
		P.hull(m,C.GLOW,[Vector4(-102,102,1,1),Vector4(-60,105,2,2),
			Vector4(-16,108,1,1)],0.8,20*s)

static func _stock(m: C) -> void:
	# A raised comb and open heel keep the stock below the sight line.
	P.hull(m, BLUE, [Vector4(118,68,16,25),Vector4(167,70,18,29),Vector4(223,71,15,20),
		Vector4(283,68,17,26),Vector4(329,59,18,38),Vector4(374,39,19,58)],0.72)
	P.hull(m, IVORY, [Vector4(157,84,13,11),Vector4(204,87,17,15),Vector4(263,91,19,16),
		Vector4(332,89,20,17),Vector4(372,84,18,14)],0.7)
	# Recess the comb in a dark cheek pad, framed by two narrow brass seams.
	P.hull(m, BLUE, [Vector4(170,96,2,2),Vector4(208,101,11,5),Vector4(268,105,15,7),
		Vector4(326,104,15,7),Vector4(361,98,10,4),Vector4(374,95,3,2)],0.75)
	for s: float in [-1,1]:
		P.hull(m, AURUM, [Vector4(182,97,0.6,1),Vector4(229,103,2,3),
			Vector4(279,106,2,3),Vector4(324,105,2,3),Vector4(357,99,0.6,1)],0.87,12*s)
	P.hull(m, AURUM, [Vector4(161,53,13,8),Vector4(208,29,11,7),Vector4(273,8,10,5),
		Vector4(341,-6,14,9),Vector4(377,-5,18,18)],0.85)
	P.hull(m, IVORY, [Vector4(296,32,3,2),Vector4(332,26,14,21),
		Vector4(363,31,19,46),Vector4(378,32,20,58)],0.7)
	P.hull(m, C.SEAL, [Vector4(375,38,19,60),Vector4(387,38,21,63),Vector4(392,38,18,58)])
	P.hull(m, AURUM, [Vector4(373,37,21,62),Vector4(378,37,21,63)])
	for s: float in [-1,1]:
		P.hull(m,AURUM,[Vector4(128,54,1,1),Vector4(173,69,3,6),Vector4(233,75,3,4),
			Vector4(283,70,3,5),Vector4(332,47,4,8),Vector4(376,-17,1,2)],0.84,18*s)
		if m.low: continue
		P.hull(m,AURUM,[Vector4(289,70,1,1),Vector4(331,63,3,4),
			Vector4(362,68,2,3),Vector4(376,74,1,1)],0.82,19*s)
		P.hull(m,C.GLOW,[Vector4(182,91,1,1),Vector4(230,94,2,2),
			Vector4(301,96,1,1)],0.8,18*s)

static func _inlays(m: C) -> void:
	# Etched bands, a low vented saddle and paired leaf-shaped insets.
	P.hull(m, BLUE, [Vector4(73,114,5,2),Vector4(91,117,11,4),Vector4(122,113,12,5),
		Vector4(170,107,11,10),Vector4(181,104,9,12),Vector4(202,99,5,4)])
	for s: float in [-1,1]:
		P.hull(m, AURUM, [Vector4(85,119,1,1),Vector4(115,117,2,2),
			Vector4(170,115,2,2),Vector4(192,106,1,1)],0.8,8*s)
	for i in 3:
		m._prism(Vector3(0,0.1115,0.262+0.016*i),Vector3(0.019,0.002,0.003),C.IRON)
	for z: float in [-676,-669,-627,-622,-604,-599]:
		P.tube(m,C.IRON,86,z,z+2,13 if z < -650 else 11)
	for s: float in [-1,1]:
		P.hull(m, AURUM, [Vector4(-393,98,1,1),Vector4(-312,91,2,2),
			Vector4(-228,90,2,2),Vector4(-111,104,1,1)],0.9,19*s)
		P.hull(m, BLUE, [Vector4(-353,89,1,1),Vector4(-288,86,1.5,2),
			Vector4(-205,87,1,1)],0.8,20*s)
		P.hull(m, AURUM, [Vector4(141,99,1,1),Vector4(222,86,2,3),
			Vector4(314,84,2,3),Vector4(359,94,1,1)],0.9,19*s)
		P.hull(m, BLUE, [Vector4(225,91,1,1),Vector4(287,93,2,3),
			Vector4(345,94,1,1)],0.9,19*s)
		P.hull(m, AURUM, [Vector4(6,116,1,1),Vector4(45,114,1.5,2),
			Vector4(95,108,1,1)],0.82,20*s)
		for i in 4:
			m._prism(Vector3(0.022*s,0.074,0.096+0.009*i),
				Vector3(0.003,0.016,0.003),AURUM,Vector3(0.6,0,0))
		for i in 5:
			m._prism(Vector3(0.017*s,-0.047+0.016*i,0.156-0.0053*i),
				Vector3(0.002,0.002,0.028),BLUE,Vector3(-0.32,0,0))
		if not m.separate_optic:
			P.disc(m,AURUM,158,10,22*s,24*s,6,16)
			P.disc(m,C.BLACK,158,10,24*s,25*s,4,8)
			P.disc(m,C.GLOW,158,10,25*s,25.5*s,1.5,4)

static func _action(m: C) -> void:
	var bolt := m.moving(&"BoltCarrier") as C
	bolt._prism(Vector3(0,0.118,0.116),Vector3(0.013,0.008,0.012),C.BLACK)
	bolt._prism(Vector3(0,0.122,0.116),Vector3(0.008,0.002,0.003),C.GLOW)
	bolt._prism(Vector3(0.022,0.088,0.018),Vector3(0.005,0.021,0.088),C.IRON)
	bolt._prism(Vector3(0.024,0.088,0.045),Vector3(0.002,0.015,0.021),AURUM)
	var mag := m.moving(&"Magazine") as C
	mag._prism(Vector3(0,0.014,-0.027),Vector3(0.034,0.063,0.074),BLUE,Vector3(0.08,0,0))
	mag._prism(Vector3(0,-0.014,-0.029),Vector3(0.039,0.01,0.081),AURUM,Vector3(0.08,0,0))
	if not m.low:
		for s: float in [-1,1]:
			for i in 5:
				mag._prism(Vector3(0.017*s,0.006,-0.049+0.011*i),Vector3(0.002,0.020,0.003),C.IRON,Vector3(-0.35,0,0))
		for i in 4:
			bolt._prism(Vector3(0.024,0.088,-0.014+0.009*i),Vector3(0.002,0.014,0.003),C.BLACK,Vector3(-0.32,0,0))
	m._prism(Vector3(0,-0.012,0.145),Vector3(0.031,0.137,0.044),BLUE,Vector3(-0.32,0,0),0.32)
	m._prism(Vector3(0,-0.076,0.166),Vector3(0.034,0.010,0.048),AURUM,Vector3(-0.32,0,0))
	for s: float in [-1,1]:
		m._prism(Vector3(s*0.015,-0.013,0.144),Vector3(0.004,0.10,0.032),IVORY,Vector3(-0.32,0,0),0.36)
	m._cyl(Vector3(0,0.025,0.105),Vector3(0,-0.008,0.096),0.004,0.003,AURUM)
	var lever := m.moving(&"Lever") as C
	var path := [Vector2(59,47),Vector2(51,5),Vector2(55,-16),Vector2(73,-24),
		Vector2(103,-24),Vector2(116,-18),Vector2(126,3),Vector2(128,27)]
	for i in path.size()-1:
		var a := Vector3(0,path[i].y,path[i].x)*0.001
		var b := Vector3(0,path[i+1].y,path[i+1].x)*0.001
		var overlap := a.direction_to(b)*0.0015
		lever._cyl(a-overlap,b+overlap,0.005,0.005,AURUM,16)
