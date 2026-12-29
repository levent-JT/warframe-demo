extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

static func build_into(mesh: Components) -> void:
	var tip := 0.17
	# Sculpted heavy top strap & receiver frame around revolving cylinder.
	mesh._prism(Vector3(0,0.108,0.034),Vector3(0.028,0.016,0.176),Components.ANODIZED,Vector3.ZERO,0.22)
	mesh._prism(Vector3(0,0.064,0.108),Vector3(0.034,0.078,0.064),Components.ANODIZED,Vector3.ZERO,0.20)
	mesh._prism(Vector3(0,0.036,0.032),Vector3(0.030,0.020,0.104),Components.IRON,Vector3.ZERO,0.20)
	mesh._prism(Vector3(0,0.074,0.096),Vector3(0.038,0.042,0.042),Components.PLATE,Vector3.ZERO,0.22)
	# True 6-chamber fluted revolver cylinder at z = 0.032.
	mesh._cyl(Vector3(0,0.072,0.064),Vector3(0,0.072,-0.002),0.025,0.025,Components.IRON,16)
	mesh._cyl(Vector3(0,0.072,0.066),Vector3(0,0.072,-0.006),0.007,0.007,Components.GOLD,10)
	if not mesh.low:
		for k in 6:
			var ang := float(k)*TAU/6.0+PI/6.0
			var fy := 0.072+0.0235*cos(ang)
			var fx := 0.0235*sin(ang)
			mesh._cyl(Vector3(fx,fy,0.054),Vector3(fx,fy,0.006),0.0052,0.0052,Components.SEAL,8)
			var cy := 0.072+0.014*cos(ang)
			var cx := 0.014*sin(ang)
			mesh._cyl(Vector3(cx,cy,0.063),Vector3(cx,cy,0.0665),0.0046,0.0046,Components.GOLD,6)
	# Heavy vented full-underlug precision barrel shroud to z = -0.17.
	mesh._prism(Vector3(0,0.074,-0.088),Vector3(0.032,0.062,0.162),Components.ANODIZED,Vector3.ZERO,0.24)
	mesh._prism(Vector3(0,0.082,-0.084),Vector3(0.035,0.028,0.146),Components.PLATE,Vector3.ZERO,0.22)
	mesh._cyl(Vector3(0,0.086,-0.004),Vector3(0,0.086,-tip),0.013,0.013,Components.IRON,12)
	mesh._cyl(Vector3(0,0.086,-tip+0.008),Vector3(0,0.086,-tip-0.001),0.0085,0.0085,Components.SEAL,10)
	mesh._cyl(Vector3(0,0.054,-0.004),Vector3(0,0.054,-tip+0.016),0.007,0.0065,Components.EDGE,10)
	if not mesh.low:
		for k in 3:
			var vz := -0.035-float(k)*0.036
			mesh._prism(Vector3(0,0.105,vz),Vector3(0.034,0.009,0.020),Components.SEAL,Vector3.ZERO,0.18)
		for s: float in [-1.0,1.0]:
			mesh._prism(Vector3(0.018*s,0.074,-0.084),Vector3(0.0025,0.005,0.135),Components.GOLD,Vector3.ZERO,0.22)
		# Exposed machined hammer spur & front fiber-optic iron sight.
		mesh._prism(Vector3(0,0.098,0.146),Vector3(0.009,0.022,0.022),Components.EDGE,Vector3(0.45,0,0),0.22)
		mesh._prism(Vector3(0,0.114,-0.154),Vector3(0.006,0.014,0.018),Components.BLACK,Vector3(0.28,0,0),0.20)
		mesh._cyl(Vector3(0,0.118,-0.148),Vector3(0,0.118,-0.145),0.0022,0.0022,Components.GLOW,6)
	# Compact micro reflex dot mounted cleanly atop the rear strap.
	mesh._prism(Vector3(0,0.121,0.068),Vector3(0.022,0.009,0.040),Components.BLACK,Vector3.ZERO,0.20)
	for s: float in [-1.0,1.0]:
		mesh._prism(Vector3(0.011*s,0.135,0.066),Vector3(0.004,0.020,0.028),Components.ANODIZED,Vector3.ZERO,0.22)
	mesh._prism(Vector3(0,0.145,0.066),Vector3(0.025,0.004,0.026),Components.ANODIZED,Vector3.ZERO,0.22)
	mesh._prism(Vector3(0,0.135,0.058),Vector3(0.016,0.014,0.0025),Components.LENS,Vector3.ZERO,0.25)
	mesh._ergo_grip_and_trigger(true)
