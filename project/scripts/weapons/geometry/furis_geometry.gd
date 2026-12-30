extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")
const Pistol = preload("res://scripts/weapons/geometry/pistol_parts.gd")

static func build_into(mesh: Components) -> void:
	var p := Pistol.new(mesh)
	p.lower(Components.SLATE_PLATE, Components.CYAN_TRIM, -182)
	# Tapered ventral keel and a floating fore-end around the heat sink.
	p.sweep(Components.SLATE_PLATE,[Vector4(-191,59,74,7), Vector4(-163,50,78,12),
			Vector4(-126,48,80,14), Vector4(-66,56,86,15), Vector4(13,51,85,15),
			Vector4(67,38,83,17), Vector4(111,39,81,17), Vector4(145,56,76,13),
			Vector4(157,65,71,6)],0.23,0.60)
	p.turn(Vector3(0,88,-206),Vector3(0,88,-118),11.5,Components.IRON,24)
	p.muzzle(-220,88,11,6.8,Components.ANODIZED)
	p.sweep(Components.ANODIZED,[Vector4(-211,73,106,13),Vector4(-202,62,112,17),
			Vector4(-190,62,112,17),Vector4(-179,68,106,13)],0.35,0.60)
	p.sights(-198,110,125,111,Components.GLOW)
	# Overlapping enamel shells: a slim forward spine and swept rear fairing.
	p.sweep(Components.ANODIZED,[Vector4(-134,71,101,13), Vector4(-103,68,103,16),
			Vector4(74,65,106,17), Vector4(135,73,98,14), Vector4(145,78,91,9)])
	p.sweep(Components.PLATE,[Vector4(-195,99,106,8),Vector4(-174,100,111,12),
			Vector4(-136,93,113,14),Vector4(-103,85,116,18),Vector4(-63,89,115,18),
			Vector4(12,98,109,11),Vector4(45,103,106,5)],0.35,0.58)
	p.sweep(Components.PLATE,[Vector4(-30,85,97,13),Vector4(23,79,108,17),
			Vector4(75,72,115,18),Vector4(110,81,114,17),
			Vector4(129,91,108,13),Vector4(141,99,104,7)],0.35,0.64)
	for s: float in [-1,1]:
		p.panel(Components.CYAN_TRIM,14*s,18.7*s,[-138,92, -100,81, -51,79, 31,97,
				69,103, 36,102, -50,86, -100,86])
		p.panel(Components.SLATE_PLATE,14*s,19*s,[22,79, 77,70, 114,76, 136,88,
				106,84, 79,80, 44,81])
		# A fork surrounds the muzzle collar. Air gaps expose its heat sink.
		p.panel(Components.PLATE,12*s,17*s,[-210,76, -202,62, -163,56, -109,61,
				-86,72, -133,65, -165,64, -194,71, -205,85])
	p.turn(Vector3(0,85,133),Vector3(0,85,146),8,Components.BLACK)
	p.turn(Vector3(0,85,146),Vector3(0,85,147),5.8,Components.CYAN_TRIM)
	if mesh.low:
		return
	p.turn(Vector3(0,85,147),Vector3(0,85,148),3,Components.GLOW)
	for i in 5:
		var z := -176 + i*9
		p.turn(Vector3(0,88,z), Vector3(0,88,z+4.5),14,Components.BLACK)
		p.turn(Vector3(0,88,z), Vector3(0,88,z+1),14.5,Components.IRON)
	p.turn(Vector3(0,88,-209),Vector3(0,88,-205),15,Components.CYAN_TRIM)
	for s: float in [-1,1]:
		p.panel(Components.GLOW,18.5*s,19*s,[-94,83, -55,82, -21,88, -56,84])
		for i in 4:
			var z := 53 + i*10
			p.panel(Components.CYAN_TRIM,16*s,18.8*s,[z,89, z+4,89, z+15,103, z+11,103])
		p.panel(Components.CYAN_TRIM,13*s,17.5*s,[-124,55, -67,61, 11,57, -69,65])
		p.panel(Components.SLATE_PLATE,13*s,17*s,[121,40, 145,58, 144,45, 127,21])
		p.panel(Components.CYAN_TRIM,12*s,13.8*s,[177,-88, 182,-88, 203,-165, 198,-165])
