extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")
const Pistol = preload("res://scripts/weapons/geometry/pistol_parts.gd")

static func build_into(mesh: Components) -> void:
	var p := Pistol.new(mesh)
	p.lower(Components.PLATE, Components.GOLD)
	# Fixed triangular barrel with a separate ventilated sight rib.
	p.sweep(Components.EDGE, [Vector4(-205,69,111,16), Vector4(-201,65,116,18),
			Vector4(-95,65,116,18), Vector4(-75,70,116,19), Vector4(5,70,116,19)], 0.52, 0.41)
	p.muzzle(-210,92,13,9.4,Components.IRON)
	p.sweep(Components.IRON, [Vector4(-203,118,122,8), Vector4(-198,118,124,10),
			Vector4(-5,118,124,10), Vector4(2,117,121,8)])
	for z: int in [-196, -166, -136, -106, -76, -46, -16]:
		p.block(Vector3(0,116,z), Vector3(13,8,13), Components.EDGE)
	# Recoil housing, slab-sided bolt carrier and stepped stainless frame.
	p.sweep(Components.PLATE, [Vector4(-110,59,71,12), Vector4(-92,48,73,16),
			Vector4(24,48,73,16), Vector4(61,40,73,18), Vector4(127,43,73,18),
			Vector4(157,50,67,14), Vector4(162,58,64,10)])
	p.sweep(Components.IRON, [Vector4(4,71,114,17.8), Vector4(134,71,114,17.8)])
	p.sweep(Components.EDGE, [Vector4(7,74,117,20), Vector4(38,74,117,20),
			Vector4(51,74,121,20), Vector4(128,74,121,20), Vector4(136,77,113,16)], 0.28, 0.49)
	p.sights(-192,117,141,120,Components.PLATE,15)
	# External hammer rises from the beavertail. Leave clearance behind the notch.
	p.panel(Components.BLACK,-5,5,[126,75, 144,77, 147,94, 161,103,
			158,111, 145,108, 134,98])
	p.turn(Vector3(-7,90,139),Vector3(7,90,139),7,Components.IRON)
	if mesh.low:
		return
	for i in 4:
		p.block(Vector3(0,105+i*1.4,159-i*0.5),Vector3(11,0.8,3),Components.IRON,0.38)
	for s: float in [-1,1]:
		# Swept flutes under the barrel, an exposed safety cam and scalloped grip badge.
		p.panel(Components.IRON,16*s,18.5*s,[-196,74, -181,81, -104,81, -117,74])
		p.panel(Components.EDGE,17*s,18.9*s,[-185,75, -174,78, -120,78, -125,75])
		p.panel(Components.IRON,16*s,19*s,[20,55, 32,63, 86,63, 94,58, 86,54])
		p.turn(Vector3(18*s,58,84), Vector3(20*s,58,84),5,Components.BLACK)
		for k in 8:
			var z := 56.0 + k*5.8
			p.panel(Components.IRON,19.6*s,20.6*s,[z,77, z+2.4,77, z+8,105, z+5.6,105])
		p.turn(Vector3(19*s,96,112), Vector3(22*s,96,112),8,Components.BLACK)
		p.panel(Components.GOLD,21*s,25*s,[106,93, 110,101, 132,109, 138,105, 133,100, 115,92])
		p.turn(Vector3(25*s,97,113),Vector3(26*s,97,113),3.5,Components.IRON)
		p.turn(Vector3(16*s,-31,149),Vector3(18*s,-31,149),9,Components.BLACK)
		p.turn(Vector3(18*s,-31,149),Vector3(18.6*s,-31,149),6,Components.GOLD)
		p.panel(Components.IRON,18.4*s,19*s,[145,-29, 149,-31, 153,-29, 149,-35])
	# Chamber visible on the right, not mirrored onto the other side.
	p.panel(Components.BLACK,17,20.6,[11,92, 17,86, 40,86, 45,91, 45,103, 11,103])
	p.panel(Components.IRON,20,21,[14,93, 19,89, 40,89, 43,93, 43,102, 14,102])
