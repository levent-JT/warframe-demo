extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

static func build_into(mesh: Components) -> void:
	var tip := 0.57
	var shroud := 0.39
	# Sculpted two-tone upper (architectural off-white) & lower (anodized charcoal) receiver.
	mesh._prism(Vector3(0,0.096,0.042),Vector3(0.044,0.046,0.280),Components.PLATE,Vector3.ZERO,0.20)
	mesh._prism(Vector3(0,0.056,0.056),Vector3(0.040,0.042,0.244),Components.ANODIZED,Vector3.ZERO,0.18)
	mesh._prism(Vector3(0,0.036,-0.012),Vector3(0.042,0.028,0.072),Components.ANODIZED,Vector3.ZERO,0.16)
	# Fluted ventilated octagonal free-float handguard.
	mesh._prism(Vector3(0,0.086,-0.245),Vector3(0.042,0.050,shroud-0.095),Components.ANODIZED,Vector3.ZERO,0.28)
	mesh._prism(Vector3(0,0.094,-0.235),Vector3(0.045,0.022,shroud-0.115),Components.PLATE,Vector3.ZERO,0.24)
	if not mesh.low:
		for s: float in [-1.0,1.0]:
			mesh._prism(Vector3(0.0225*s,0.078,-0.240),Vector3(0.003,0.0055,0.255),Components.GOLD,Vector3.ZERO,0.22)
			for k in 6:
				var vz := -0.125-float(k)*0.044
				mesh._prism(Vector3(0.0215*s,0.088,vz),Vector3(0.004,0.011,0.026),Components.SEAL,Vector3.ZERO,0.20)
		mesh._prism(Vector3(0,0.058,-0.220),Vector3(0.024,0.009,0.210),Components.SUIT,Vector3.ZERO,0.22)
	# Segmented top Picatinny rail, free-floating fluted barrel & dual-chamber brake.
	mesh._rail(0.121,-shroud+0.010,0.168)
	mesh._cyl(Vector3(0,0.086,-shroud+0.02),Vector3(0,0.086,-tip+0.052),0.0115,0.0105,Components.IRON,12)
	mesh._cyl(Vector3(0,0.106,-shroud+0.01),Vector3(0,0.106,-0.10),0.0035,0.0035,Components.EDGE,6)
	mesh._prism(Vector3(0,0.094,-shroud-0.016),Vector3(0.022,0.032,0.026),Components.BLACK,Vector3.ZERO,0.20)
	mesh._muzzle_brake(-tip,0.086,0,Components.GOLD)
	# Hooded tactical reflex optic + compact inline magnifier behind it.
	mesh._reflex_optic(-0.048,0.124,Components.GOLD)
	mesh._cyl(Vector3(0,0.160,0.072),Vector3(0,0.160,0.012),0.016,0.015,Components.ANODIZED,12)
	mesh._cyl(Vector3(0,0.160,0.071),Vector3(0,0.160,0.074),0.012,0.012,Components.LENS,10)
	mesh._prism(Vector3(0,0.134,0.042),Vector3(0.020,0.020,0.026),Components.BLACK,Vector3.ZERO,0.20)
	mesh._ergo_grip_and_trigger()
	mesh._curved_mag(-0.012,0.030,0.126,0.058,0.030,0.06,Components.GOLD)
	mesh._tactical_stock(0,Components.GOLD)
	mesh._receiver_detail(0.096,0.028,0.022,Components.GOLD)
