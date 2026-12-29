extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

static func build_into(mesh: Components) -> void:
	var tip := 0.255
	# Compact chamfered anodized receiver with swept architectural off-white PDW side cowls.
	mesh._prism(Vector3(0,0.092,0.002),Vector3(0.040,0.046,0.340),Components.ANODIZED,Vector3.ZERO,0.20)
	mesh._prism(Vector3(0,0.056,0.022),Vector3(0.036,0.038,0.285),Components.SUIT,Vector3.ZERO,0.18)
	# Swept architectural off-white angled side cowls framing the forward shroud.
	for s: float in [-1.0,1.0]:
		mesh._prism(Vector3(0.021*s,0.084,-0.095),Vector3(0.009,0.054,0.195),Components.PLATE,Vector3(-0.08,0,0),0.22)
		if not mesh.low:
			mesh._prism(Vector3(0.026*s,0.080,-0.095),Vector3(0.0025,0.006,0.160),Components.CYAN_TRIM,Vector3(-0.08,0,0),0.22)
			for k in 4:
				var vz := -0.145+float(k)*0.024
				mesh._prism(Vector3(0.0255*s,0.092,vz),Vector3(0.003,0.018,0.008),Components.SEAL,Vector3(-0.34,0,0),0.20)
			# Hairline 2mm status indicator strip (refined, not a glowing block).
			mesh._prism(Vector3(0.023*s,0.104,0.058),Vector3(0.002,0.0035,0.036),Components.GLOW,Vector3.ZERO,0.25)
	mesh._prism(Vector3(0,0.048,-0.145),Vector3(0.028,0.016,0.095),Components.SUIT,Vector3.ZERO,0.22)
	mesh._rail(0.117,-0.168,0.156)
	mesh._cyl(Vector3(0,0.086,-0.165),Vector3(0,0.086,-tip+0.034),0.011,0.011,Components.IRON,10)
	mesh._muzzle_brake(-tip,0.086,2,Components.CYAN_TRIM)
	mesh._reflex_optic(0.018,0.120,Components.CYAN_TRIM)
	mesh._ergo_grip_and_trigger()
	# Slim extended angled PDW stick magazine with anodized charcoal/cyan bumper (ZERO glow!).
	mesh._curved_mag(-0.018,0.032,0.156,0.044,0.026,0.18,Components.CYAN_TRIM)
	mesh._tactical_stock(2,Components.CYAN_TRIM)
	mesh._receiver_detail(0.092,0.022,0.020,Components.CYAN_TRIM)
