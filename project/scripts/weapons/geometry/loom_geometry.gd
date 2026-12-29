extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

static func build_into(mesh: Components) -> void:
	var tip := 0.54
	# Slim sculpted central crossbow flight rail / stock chassis (NO rifle box mag!).
	mesh._prism(Vector3(0,0.088,-0.115),Vector3(0.036,0.036,0.585),Components.VIOLET_PLATE,Vector3.ZERO,0.22)
	mesh._prism(Vector3(0,0.062,-0.025),Vector3(0.034,0.034,0.340),Components.ANODIZED,Vector3.ZERO,0.20)
	mesh._prism(Vector3(0,0.044,-0.175),Vector3(0.032,0.022,0.155),Components.SUIT,Vector3.ZERO,0.24)
	# Twin polished brass bolt-guide flight tracks along the top deck.
	for s: float in [-1.0,1.0]:
		mesh._prism(Vector3(0.010*s,0.108,-0.210),Vector3(0.006,0.006,0.525),Components.GOLD,Vector3.ZERO,0.20)
	# CNC front riser head & angled front foot-stirrup loop.
	mesh._prism(Vector3(0,0.086,-0.412),Vector3(0.076,0.042,0.042),Components.ANODIZED,Vector3.ZERO,0.20)
	mesh._prism(Vector3(0,0.086,-0.412),Vector3(0.080,0.016,0.026),Components.GOLD,Vector3.ZERO,0.22)
	mesh._cyl(Vector3(-0.024,0.074,-0.430),Vector3(-0.038,0.074,-0.515),0.005,0.005,Components.IRON,8)
	mesh._cyl(Vector3(0.024,0.074,-0.430),Vector3(0.038,0.074,-0.515),0.005,0.005,Components.IRON,8)
	mesh._cyl(Vector3(-0.038,0.074,-0.515),Vector3(0.038,0.074,-0.515),0.0055,0.0055,Components.IRON,8)
	# Sculpted split twin recurve compound bow limbs + gold cam pulleys + taut bowstring.
	for s: float in [-1.0,1.0]:
		var root_p := Vector3(0.034*s,0.086,-0.408)
		var elbow_p := Vector3(0.152*s,0.086,-0.442)
		var tip_p := Vector3(0.252*s,0.086,-0.252)
		for dy: float in [-0.010,0.010]:
			var off := Vector3(0,dy,0)
			mesh._cyl(root_p+off,elbow_p+off,0.0095,0.0082,Components.VIOLET_PLATE,8)
			mesh._cyl(elbow_p+off,tip_p+off,0.0082,0.0058,Components.EDGE,8)
		# Compound cam pulley + limb dampener.
		mesh._cyl(tip_p-Vector3(0,0.018,0),tip_p+Vector3(0,0.018,0),0.019,0.019,Components.GOLD,12)
		mesh._cyl(tip_p-Vector3(0,0.021,0),tip_p+Vector3(0,0.021,0),0.006,0.006,Components.BLACK,8)
		# Taut bowstring drawn cleanly to trigger latch + crossing bus cables.
		mesh._cyl(tip_p+Vector3(0,0.014,0),Vector3(0,0.106,0.032),0.0022,0.0022,Components.GLOW,6)
		if not mesh.low:
			mesh._cyl(tip_p-Vector3(0,0.010,0),Vector3(-0.020*s,0.078,-0.255),0.0018,0.0018,Components.IRON,6)
	# Loaded carbon tactical bolt resting directly on the flight rail to z = -0.54.
	mesh._cyl(Vector3(0,0.108,0.032),Vector3(0,0.108,-tip+0.036),0.0042,0.0040,Components.BLACK,8)
	mesh._cyl(Vector3(0,0.108,-tip+0.036),Vector3(0,0.108,-tip),0.0078,0.0012,Components.EDGE,6)
	if not mesh.low:
		for s: float in [-1.0,1.0]:
			mesh._prism(Vector3(0.007*s,0.111,-0.012),Vector3(0.012,0.002,0.038),Components.CRIMSON,Vector3(0,0,0.35*s),0.25)
		mesh._prism(Vector3(0,0.116,-0.012),Vector3(0.002,0.011,0.038),Components.GOLD,Vector3.ZERO,0.25)
		# Right-mounted 5-bolt tactical side quiver (clear of left support hand).
		mesh._prism(Vector3(0.038,0.072,-0.235),Vector3(0.032,0.014,0.024),Components.ANODIZED,Vector3.ZERO,0.20)
		mesh._prism(Vector3(0.056,0.066,-0.295),Vector3(0.016,0.048,0.055),Components.SUIT,Vector3(0.14,0,0),0.22)
		mesh._prism(Vector3(0.056,0.086,-0.165),Vector3(0.014,0.044,0.020),Components.ANODIZED,Vector3(0.14,0,0),0.22)
		for k in 5:
			var by := 0.054+float(k)*0.0095
			var bz := -0.075+float(k)*0.005
			mesh._cyl(Vector3(0.058,by+0.024,bz),Vector3(0.058,by-0.012,bz-0.250),0.0028,0.0028,Components.BLACK,6)
			mesh._cyl(Vector3(0.058,by-0.012,bz-0.250),Vector3(0.058,by-0.016,bz-0.275),0.0055,0.001,Components.GOLD,6)
	# Elevated crossbow scope bridge & rangefinder reflex optic.
	mesh._prism(Vector3(0,0.126,0.052),Vector3(0.026,0.026,0.125),Components.ANODIZED,Vector3.ZERO,0.20)
	mesh._rail(0.140,-0.015,0.118)
	mesh._reflex_optic(0.046,0.143,Components.GOLD,true)
	mesh._ergo_grip_and_trigger()
	mesh._tactical_stock(5,Components.GOLD)
