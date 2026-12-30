extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")
const Pistol = preload("res://scripts/weapons/geometry/pistol_parts.gd")

static func build_into(mesh: Components) -> void:
	var p := Pistol.new(mesh)
	p.lower(Components.SUIT, Components.CRIMSON, -130, true)
	# Narrow polymer dust cover flowing into a higher rear tang.
	p.sweep(Components.SUIT,[Vector4(-150,59,76,12), Vector4(-142,53,76,14.5),
			Vector4(24,53,76,14.5), Vector4(54,40,76,15.5),
			Vector4(114,43,76,15.5), Vector4(144,45,68,14), Vector4(151,53,63,11)])
	p.sweep(Components.ANODIZED,[Vector4(-146,74,80,13),Vector4(113,74,80,13)])
	# A real cut-out over the ported barrel. The bridge and nose meet along side cheeks.
	p.sweep(Components.BLACK,[Vector4(-163,81,106,13),Vector4(-158,78,109,15),
			Vector4(-132,78,109,15)],0.12,0.80)
	p.sweep(Components.BLACK,[Vector4(-85,78,109,15),Vector4(111,78,109,15),
			Vector4(116,81,106,13)],0.12,0.80)
	p.block(Vector3(0,82.5,-108.5),Vector3(28,8,51),Components.BLACK)
	for s: float in [-1,1]:
		p.block(Vector3(11*s,93.6,-108.5),Vector3(7.9,29.8,51),Components.BLACK)
	p.turn(Vector3(0,95,-136),Vector3(0,95,-83),10,Components.IRON,24)
	p.muzzle(-180,92,9,6,Components.IRON)
	p.sights(-142,101,120,109,Components.PLATE)
	for z: int in [-133,-113,-93]:
		p.block(Vector3(0,52,z),Vector3(24,8,14),Components.ANODIZED)
	# Back plate and left-hand-only burst selector remain visible in first person.
	p.block(Vector3(0,92,116.5),Vector3(21,23,4),Components.SUIT)
	p.turn(Vector3(-14,95,95),Vector3(-18,95,95),9,Components.IRON)
	p.panel(Components.CRIMSON,-18,-21,[88,92, 88,98, 95,102, 111,88, 107,83, 94,89])
	if mesh.low:
		return
	p.turn(Vector3(-21,95,95),Vector3(-22,95,95),3.6,Components.BLACK)
	for k in 4:
		p.block(Vector3(0,86+k*3.4,118.6),Vector3(16,1.4,1.1),Components.BLACK)
		p.block(Vector3(0,104.6,-126+k*11),Vector3(9,1.2,5.5),Components.SEAL)
	# Flush ejection window with a visible barrel hood and extractor.
	p.block(Vector3(3.8,109,2),Vector3(21,1.3,49),Components.SEAL)
	p.block(Vector3(4,109.8,2),Vector3(18,1,44),Components.IRON)
	p.panel(Components.IRON,14,15.6,[-21,106, -21,93, 15,93, 25,99, 25,106])
	p.panel(Components.ANODIZED,15,16,[17,92, 21,99, 39,99, 34,92])
	for s: float in [-1,1]:
		for k in 7:
			var z := 43.0 + k*6
			p.panel(Components.SEAL,14.6*s,15.7*s,[z,82, z+3,82, z+3,105, z,105])
		p.panel(Components.BLACK,14*s,16*s,[-140,57, -137,61, -85,61, -78,57])
		p.panel(Components.BLACK,15*s,17*s,[48,50, 55,56, 86,56, 93,50])
		p.turn(Vector3(14*s,64,70), Vector3(16.5*s,64,70),3.5,Components.BLACK)
	p.panel(Components.ANODIZED,-15,-18,[71,66, 82,72, 110,72, 110,65, 95,63])
