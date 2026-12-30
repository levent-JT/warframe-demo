extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")
const Pistol = preload("res://scripts/weapons/geometry/pistol_parts.gd")

static func build_into(mesh: Components) -> void:
	var p := Pistol.new(mesh)
	p.lower(Components.EDGE, Components.GOLD, -80.0, false, false)
	_magazine(Pistol.new(mesh.moving(&"Magazine")))
	# Fixed triangular barrel with a separate ventilated sight rib.
	p.sweep(Components.EDGE, [Vector4(-205,69,111,16), Vector4(-201,65,116,18),
			Vector4(-95,65,116,18), Vector4(-75,70,116,19), Vector4(5,70,116,19)], 0.52, 0.41)
	p.muzzle(-210,92,13,9.4,Components.IRON)
	p.sweep(Components.IRON, [Vector4(-203,118,122,8), Vector4(-198,118,124,10),
			Vector4(-5,118,124,10), Vector4(2,117,121,8)])
	for z: int in [-196, -166, -136, -106, -76, -46, -16]:
		p.block(Vector3(0,116,z), Vector3(13,8,13), Components.EDGE)
	# Recoil housing, slab-sided bolt carrier and stepped stainless frame.
	p.sweep(Components.EDGE, [Vector4(-110,59,71,12), Vector4(-92,48,73,16),
			Vector4(24,48,73,16), Vector4(61,40,73,18), Vector4(127,43,73,18),
			Vector4(157,50,67,14), Vector4(162,58,64,10)])
	# Chamber and rails remain visible in the open action.
	p.turn(Vector3(0,93,0), Vector3(0,93,54), 12, Components.IRON, 28)
	p.turn(Vector3(0,93,5), Vector3(0,93,12), 13, Components.BLACK, 28)
	p.panel(Components.BLACK, -2.8, 2.8, [-203,122, -196,140, -186,140, -185,122])
	p.turn(Vector3(0,136,-186), Vector3(0,136,-184), 1.7, Components.GLOW)
	# Cocked hammer nestles under the moving rear of the slide.
	p.panel(Components.BLACK,-5,5,[128,56, 138,54, 160,65, 171,66, 171,70, 155,70, 140,65])
	p.turn(Vector3(-7,61,143),Vector3(7,61,143),6,Components.IRON)
	if not mesh.low:
		for i in 5:
			p.block(Vector3(0,69.8,160+i*2.3),Vector3(11,1.2,1.3),Components.IRON)
		for s: float in [-1,1]:
			p.panel(Components.IRON,16*s,18.5*s,[-196,74, -181,81, -104,81, -117,74])
			p.panel(Components.EDGE,17*s,18.9*s,[-185,75, -174,78, -120,78, -125,75])
			p.panel(Components.IRON,16*s,19*s,[20,55, 32,63, 86,63, 94,58, 86,54])
			p.turn(Vector3(18*s,58,84), Vector3(20*s,58,84),5,Components.BLACK)
			p.turn(Vector3(16*s,-31,149),Vector3(18*s,-31,149),9,Components.BLACK)
			p.turn(Vector3(18*s,-31,149),Vector3(18.6*s,-31,149),6,Components.GOLD)
			p.panel(Components.IRON,18.4*s,19*s,[145,-29, 149,-31, 153,-29, 149,-35])
	_slide(Pistol.new(mesh.moving(&"Slide")))

static func _magazine(p: Pistol) -> void:
	p.block(Vector3(0,-74,164), Vector3(34,9,49), Components.BLACK, -0.28)
	p.block(Vector3(0,-29,151), Vector3(23,95,35), Components.IRON, -0.28)
	p.block(Vector3(0,-79,165), Vector3(29,3,42), Components.IRON, -0.28)
	if not p.mesh.low:
		for i in 6:
			var at := Vector3(0,-8-i*10,163+i*2.88)
			p.turn(at, at + Vector3.BACK*1.8, 1.7, Components.SEAL)
		p.turn(Vector3(0,12,124), Vector3(0,12,152), 5.5, Components.GOLD)

static func _slide(p: Pistol) -> void:
	p.sweep(Components.IRON, [Vector4(4,71,114,17.8), Vector4(134,71,114,17.8)])
	p.sweep(Components.EDGE, [Vector4(7,74,117,20), Vector4(38,74,117,20),
			Vector4(51,74,121,20), Vector4(128,74,121,20), Vector4(136,77,113,16)], 0.28, 0.49)
	# Bevel the back plate around an inset firing pin and recessed notch.
	p.sweep(Components.IRON, [Vector4(134,76,113,15), Vector4(138,78,110,14),
			Vector4(140,80,109,12)], 0.22, 0.65)
	p.sweep(Components.BLACK, [Vector4(103,119,129,10), Vector4(112,119,134,15),
			Vector4(124,117,134,15), Vector4(126,117,133,14)])
	for s: float in [-1,1]:
		p.panel(Components.BLACK,4.8*s,14*s,[110,131, 116,140, 125,140, 126,132])
		p.turn(Vector3(9*s,136,125),Vector3(9*s,136,126),1.55,Components.PLATE)
	if p.mesh.low:
		return
	p.turn(Vector3(0,94,139),Vector3(0,94,141),8,Components.BLACK,32)
	p.turn(Vector3(0,94,141),Vector3(0,94,141.7),5.7,Components.IRON,28)
	p.turn(Vector3(0,94,141.7),Vector3(0,94,142),2.5,Components.SEAL)
	for i in 4:
		p.block(Vector3(0,120+i*2.8,125.8),Vector3(25,1.15,1.2),Components.IRON)
	for i in 10:
		p.block(Vector3(0,121,54+i*4.8),Vector3(15,0.9,1.7),Components.IRON)
	for s: float in [-1,1]:
		p.turn(Vector3(14*s,125,118),Vector3(16*s,125,118),3.6,Components.IRON)
		p.turn(Vector3(16*s,125,118),Vector3(16.5*s,125,118),1.7,Components.SEAL,6)
		for k in 8:
			var z := 56.0 + k*5.8
			p.panel(Components.IRON,19.6*s,20.6*s,[z,77, z+2.4,77, z+8,105, z+5.6,105])
		p.turn(Vector3(19*s,96,112), Vector3(22*s,96,112),8,Components.BLACK)
		p.panel(Components.GOLD,21*s,25*s,[106,93, 110,101, 132,109, 138,105, 133,100, 115,92])
		p.turn(Vector3(25*s,97,113),Vector3(26*s,97,113),3.5,Components.IRON)
		for k in 4:
			p.block(Vector3(25*s,102+k,123+k*2.6),Vector3(1.1,4,1.2),Components.IRON, -0.42)
	# Chamber visible on the right, not mirrored onto the other side.
	p.panel(Components.BLACK,17,20.6,[11,92, 17,86, 40,86, 45,91, 45,103, 11,103])
	p.panel(Components.IRON,20,21,[14,93, 19,89, 40,89, 43,93, 43,102, 14,102])
