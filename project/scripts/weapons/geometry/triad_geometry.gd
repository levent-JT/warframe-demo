extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

static func build_into(mesh: Components) -> void:
	var tip := 0.51
	var shroud := 0.39
	# Slate-teal enameled upper chassis over dark matte anodized lower.
	mesh._prism(Vector3(0,0.096,0.040),Vector3(0.044,0.046,0.275),Components.SLATE_PLATE,Vector3.ZERO,0.20)
	mesh._prism(Vector3(0,0.056,0.052),Vector3(0.040,0.040,0.242),Components.ANODIZED,Vector3.ZERO,0.18)
	# Twin-prong ventilated harmonic barrel shroud.
	mesh._prism(Vector3(0,0.084,-0.235),Vector3(0.040,0.048,shroud-0.098),Components.ANODIZED,Vector3.ZERO,0.26)
	for s: float in [-1.0,1.0]:
		mesh._prism(Vector3(0.023*s,0.086,-0.215),Vector3(0.010,0.044,0.265),Components.PLATE,Vector3(-0.04,0,0),0.22)
		mesh._cyl(Vector3(0.019*s,0.108,-0.145),Vector3(0.019*s,0.106,-0.435),0.005,0.0045,Components.EDGE,8)
		if not mesh.low:
			mesh._prism(Vector3(0.0285*s,0.080,-0.215),Vector3(0.0025,0.0055,0.230),Components.CYAN_TRIM,Vector3(-0.04,0,0),0.22)
			for k in 3:
				mesh._prism(Vector3(0.0285*s,0.094,-0.165-float(k)*0.036),Vector3(0.003,0.018,0.009),Components.SEAL,Vector3(0.42,0,0),0.20)
			mesh._prism(Vector3(0.023*s,0.104,0.064),Vector3(0.002,0.0035,0.042),Components.GLOW,Vector3.ZERO,0.25)
	mesh._rail(0.121,-shroud+0.012,0.162)
	mesh._cyl(Vector3(0,0.086,-shroud+0.02),Vector3(0,0.086,-tip+0.050),0.0115,0.011,Components.IRON,12)
	mesh._muzzle_brake(-tip,0.086,0,Components.CYAN_TRIM)
	mesh._reflex_optic(-0.016,0.124,Components.CYAN_TRIM,true)
	mesh._ergo_grip_and_trigger()
	mesh._curved_mag(-0.010,0.030,0.146,0.056,0.030,0.14,Components.CYAN_TRIM)
	mesh._tactical_stock(0,Components.CYAN_TRIM)
	mesh._receiver_detail(0.096,0.026,0.022,Components.CYAN_TRIM)
