extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

static func build_into(mesh: Components) -> void:
	var tip := 0.66
	# Heavy squared LMG receiver + hinged feed tray cover.
	mesh._prism(Vector3(0,0.094,0.034),Vector3(0.052,0.052,0.295),Components.IRON,Vector3.ZERO,0.16)
	mesh._prism(Vector3(0,0.123,0.032),Vector3(0.046,0.014,0.250),Components.ANODIZED,Vector3.ZERO,0.18)
	mesh._prism(Vector3(0,0.054,0.048),Vector3(0.046,0.042,0.245),Components.ANODIZED,Vector3.ZERO,0.16)
	# Sculpted twin-saddle drum magazine with amber anodized end caps.
	mesh._prism(Vector3(0,0.012,0.015),Vector3(0.038,0.052,0.062),Components.BLACK,Vector3.ZERO,0.18)
	for s: float in [-1.0,1.0]:
		mesh._cyl(Vector3(0.014*s,-0.026,0.015),Vector3(0.084*s,-0.026,0.015),0.048,0.046,Components.SUIT,14)
		mesh._cyl(Vector3(0.082*s,-0.026,0.015),Vector3(0.092*s,-0.026,0.015),0.042,0.038,Components.AMBER,14)
		mesh._cyl(Vector3(0.090*s,-0.026,0.015),Vector3(0.096*s,-0.026,0.015),0.024,0.022,Components.IRON,10)
	# Perforated cooling shroud + tri-barrel rotary cluster + stabilizer rails.
	mesh._prism(Vector3(0,0.084,-0.250),Vector3(0.052,0.052,0.285),Components.ANODIZED,Vector3.ZERO,0.24)
	mesh._prism(Vector3(0,0.046,-0.205),Vector3(0.034,0.022,0.145),Components.SUIT,Vector3.ZERO,0.22)
	for k in 3:
		var ang := float(k)*TAU/3.0+PI/6.0
		var off := Vector3(cos(ang)*0.013,sin(ang)*0.013,0)
		mesh._cyl(Vector3(0,0.086,-0.12)+off,Vector3(0,0.086,-tip+0.062)+off,0.0075,0.0072,Components.EDGE if k==0 else Components.IRON,10)
	for j in 5:
		var cz := -0.22-float(j)*0.086
		mesh._cyl(Vector3(0,0.086,cz+0.010),Vector3(0,0.086,cz-0.010),0.027,0.027,Components.AMBER if j==4 else Components.BLACK,14)
	for s: float in [-1.0,1.0]:
		mesh._cyl(Vector3(0.030*s,0.072,-0.115),Vector3(0.030*s,0.072,-0.565),0.0055,0.0055,Components.IRON,8)
		if not mesh.low:
			mesh._prism(Vector3(0.028*s,0.094,0.030),Vector3(0.003,0.008,0.220),Components.AMBER,Vector3.ZERO,0.22)
	mesh._muzzle_brake(-tip,0.086,3,Components.AMBER)
	mesh._rail(0.132,-0.340,0.148)
	mesh._reflex_optic(0.005,0.135,Components.AMBER,true)
	mesh._ergo_grip_and_trigger()
	mesh._tactical_stock(4,Components.AMBER)
	mesh._receiver_detail(0.094,0.038,0.026,Components.AMBER)
