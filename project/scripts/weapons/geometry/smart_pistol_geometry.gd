extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")
const Pistol = preload("res://scripts/weapons/geometry/pistol_parts.gd")

static func build_into(mesh: Components) -> void:
	var p := Pistol.new(mesh)
	p.lower(Components.ANODIZED, Components.CYAN_TRIM, -116, true)
	# Central pressure tube runs through independent front and rear ceramic shells.
	p.sweep(Components.ANODIZED,[Vector4(-168,63,78,12), Vector4(-149,53,82,15),
			Vector4(-24,53,82,15),Vector4(38,44,82,17), Vector4(125,44,82,17),
			Vector4(153,56,68,11)])
	p.sweep(Components.BLACK,[Vector4(-184,76,102,13), Vector4(-172,68,104,15),
			Vector4(105,67,105,16), Vector4(138,76,95,13)])
	p.sweep(Components.PLATE,[Vector4(-164,80,104,13),Vector4(-155,74,111,18),
			Vector4(-39,74,111,18),Vector4(-17,89,109,17)],0.30,0.67)
	p.sweep(Components.PLATE,[Vector4(3,75,94,16),Vector4(31,75,112,18),
			Vector4(110,75,112,18),Vector4(130,79,101,15)],0.31,0.7)
	p.muzzle(-200,90,10,6.4,Components.IRON)
	p.turn(Vector3(0,90,-190),Vector3(0,90,-178),13,Components.ANODIZED)
	p.turn(Vector3(0,90,-188),Vector3(0,90,-185),13.6,Components.CYAN_TRIM)
	for s: float in [-1,1]:
		p.panel(Components.ANODIZED,16*s,19*s,[-150,84, -142,96, -43,96, -58,84])
		p.panel(Components.CYAN_TRIM,18*s,19.5*s,[-145,86, -141,91, -53,91, -60,86])
		p.panel(Components.IRON,15*s,18*s,[-31,79, -14,96, 3,96, 14,80, 2,68, -17,68])
		p.turn(Vector3(18*s,82,-7),Vector3(20*s,82,-7),9,Components.BLACK)
		p.turn(Vector3(20*s,82,-7),Vector3(21*s,82,-7),5.8,Components.CYAN_TRIM)
	_tracker(p)
	_sight(p)
	if mesh.low:
		return
	p.block(Vector3(0,86,137),Vector3(20,16,6),Components.BLACK)
	for i in 3:
		p.block(Vector3(0,82+i*4,140),Vector3(12-i*2,1.5,1.2),
				Components.GLOW if i == 2 else Components.CYAN_TRIM)
	for s: float in [-1,1]:
		p.panel(Components.BLACK,17*s,19*s,[51,78, 62,89, 118,89, 111,78])
		for i in 5:
			var z := 63+i*10
			p.panel(Components.IRON,18*s,20*s,[z,79, z+4,79, z+11,88, z+7,88])
		p.panel(Components.CYAN_TRIM,16*s,18.6*s,[65,94, 117,94, 123,99, 76,99])
		p.panel(Components.PLATE,15*s,17.8*s,[16,60, 61,60, 77,44, 60,43, 45,52])

static func _tracker(p: Pistol) -> void:
	# Separate ranging apertures flank the coated objective.
	p.sweep(Components.BLACK,[Vector4(-180,29,59,19),Vector4(-155,24,63,20),
			Vector4(-65,24,63,20),Vector4(-28,45,60,12)])
	p.turn(Vector3(0,44,-188),Vector3(0,44,-175),14,Components.IRON,24)
	p.turn(Vector3(0,44,-189),Vector3(0,44,-188),11,Components.LENS,24)
	p.turn(Vector3(0,44,-190),Vector3(0,44,-189),4,Components.GLOW)
	for s: float in [-1,1]:
		p.turn(Vector3(15*s,44,-185),Vector3(15*s,44,-178),3.5,Components.CYAN_TRIM)
		p.panel(Components.PLATE,18*s,21*s,[-167,52, -154,32, -116,32, -104,42,
				-84,42, -72,52])
		if not p.mesh.low:
			p.turn(Vector3(15*s,44,-186),Vector3(15*s,44,-185),2.4,Components.GLOW)
			p.panel(Components.ANODIZED,20*s,21.6*s,[-154,48, -148,38, -123,38, -112,48])
			p.panel(Components.CYAN_TRIM,21*s,22*s,[-146,45, -143,42, -125,42, -122,45])

static func _sight(p: Pistol) -> void:
	# The lock markers belong to the HUD. Keep the viewing channel empty at Y=146.
	p.sweep(Components.BLACK,[Vector4(36,110,114,11),Vector4(50,110,120,16),
			Vector4(96,110,120,16),Vector4(105,110,116,13)])
	for s: float in [-1,1]:
		p.panel(Components.ANODIZED,12*s,17*s,[46,117, 66,150, 79,156, 89,155,
				85,130, 99,118])
		p.panel(Components.CYAN_TRIM,16*s,18*s,[58,121, 72,147, 82,151, 74,129, 68,121])
		if not p.mesh.low:
			p.block(Vector3(14.5*s,145,87.8),Vector3(4,1.7,2),Components.GLOW)
			p.turn(Vector3(17*s,124,84),Vector3(20*s,124,84),4,Components.IRON)
	p.sweep(Components.BLACK,[Vector4(69,151,155,13),Vector4(78,154,158,17),
			Vector4(89,154,157,17)])
