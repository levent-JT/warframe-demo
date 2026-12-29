extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

static func build_into(mesh: Components) -> void:
	var tip := 0.79
	var shroud := 0.42
	# Architectural off-white sniper chassis over matte anodized aluminum spine.
	mesh._prism(Vector3(0,0.094,0.044),Vector3(0.046,0.048,0.290),Components.PLATE,Vector3.ZERO,0.18)
	mesh._prism(Vector3(0,0.054,0.056),Vector3(0.042,0.040,0.255),Components.ANODIZED,Vector3.ZERO,0.18)
	# Slender ventilated precision forend shroud with side harmonic rails.
	mesh._prism(Vector3(0,0.084,-0.258),Vector3(0.044,0.048,shroud-0.095),Components.ANODIZED,Vector3.ZERO,0.26)
	mesh._prism(Vector3(0,0.092,-0.248),Vector3(0.047,0.020,shroud-0.120),Components.PLATE,Vector3.ZERO,0.22)
	if not mesh.low:
		for s: float in [-1.0,1.0]:
			mesh._cyl(Vector3(0.024*s,0.086,-0.12),Vector3(0.022*s,0.086,-0.44),0.0038,0.0038,Components.GOLD,8)
			for k in 6:
				mesh._prism(Vector3(0.023*s,0.072,-0.135-float(k)*0.045),Vector3(0.004,0.011,0.026),Components.SEAL,Vector3.ZERO,0.18)
		# Folded twin front bipod legs tucked neatly beneath the handguard.
		mesh._prism(Vector3(0,0.054,-0.402),Vector3(0.032,0.014,0.026),Components.BLACK,Vector3.ZERO,0.20)
		for s: float in [-1.0,1.0]:
			mesh._cyl(Vector3(0.016*s,0.050,-0.398),Vector3(0.026*s,0.046,-0.215),0.0065,0.0055,Components.IRON,8)
			mesh._cyl(Vector3(0.026*s,0.046,-0.215),Vector3(0.027*s,0.046,-0.196),0.009,0.008,Components.SUIT,8)
	# Heavy free-floating fluted match barrel extending to tank brake at z = -0.79.
	mesh._cyl(Vector3(0,0.086,-shroud+0.02),Vector3(0,0.086,-tip+0.074),0.015,0.013,Components.IRON,14)
	if not mesh.low:
		for k in 4:
			var ang := float(k)*PI*0.5+PI*0.25
			var off := Vector3(cos(ang)*0.0135,sin(ang)*0.0135,0)
			mesh._cyl(Vector3(0,0.086,-shroud-0.02)+off,Vector3(0,0.086,-tip+0.095)+off,0.0022,0.0022,Components.EDGE,6)
	mesh._muzzle_brake(-tip,0.086,1,Components.GOLD)
	mesh._rail(0.120,-shroud+0.012,0.172)
	mesh._sniper_scope(0.123,Components.GOLD)
	mesh._ergo_grip_and_trigger()
	mesh._curved_mag(-0.010,0.030,0.094,0.068,0.030,0.03,Components.GOLD)
	mesh._tactical_stock(1,Components.GOLD)
	mesh._receiver_detail(0.094,0.025,0.023,Components.GOLD,true)
