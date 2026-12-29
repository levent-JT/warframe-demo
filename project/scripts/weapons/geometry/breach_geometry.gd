extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

static func build_into(mesh: Components) -> void:
	var tip := 0.42
	# Sculpted break-action breech receiver with crimson side plates & locking hinge (NO box mag!).
	mesh._prism(Vector3(0,0.080,0.082),Vector3(0.074,0.056,0.165),Components.SCARLET_PLATE,Vector3.ZERO,0.20)
	mesh._prism(Vector3(0,0.068,0.095),Vector3(0.064,0.044,0.140),Components.ANODIZED,Vector3.ZERO,0.18)
	mesh._cyl(Vector3(-0.039,0.064,0.008),Vector3(0.039,0.064,0.008),0.008,0.008,Components.EDGE,10)
	# Twin side-by-side heavy shotgun barrels + ported brass choke tubes + recessed twin bores.
	for s: float in [-1.0,1.0]:
		var bx := 0.0195*s
		mesh._cyl(Vector3(bx,0.086,0.016),Vector3(bx,0.086,-tip+0.032),0.0165,0.0155,Components.IRON,14)
		mesh._cyl(Vector3(bx,0.086,-tip+0.032),Vector3(bx,0.086,-tip),0.0168,0.0165,Components.GOLD,14)
		mesh._cyl(Vector3(bx,0.086,-tip+0.006),Vector3(bx,0.086,-tip-0.001),0.012,0.012,Components.SEAL,12)
		if not mesh.low:
			mesh._prism(Vector3(0.038*s,0.080,0.082),Vector3(0.003,0.010,0.115),Components.GOLD,Vector3.ZERO,0.22)
	# Ventilated top break-action sighting rib + front fiber-optic bead + rear ghost aperture.
	mesh._prism(Vector3(0,0.106,-0.195),Vector3(0.012,0.0055,0.405),Components.BLACK,Vector3.ZERO,0.18)
	if not mesh.low:
		for k in 10:
			var rz := -0.015-float(k)*0.038
			mesh._prism(Vector3(0,0.099,rz),Vector3(0.009,0.010,0.012),Components.IRON,Vector3.ZERO,0.20)
		mesh._cyl(Vector3(0,0.112,-tip+0.016),Vector3(0,0.112,-tip+0.008),0.0032,0.0032,Components.GLOW,6)
		# Top break-action thumb release lever & twin crimson brass-head side-saddle shells.
		mesh._prism(Vector3(0,0.112,0.122),Vector3(0.010,0.007,0.044),Components.EDGE,Vector3(-0.08,0.18,0),0.22)
		for k in 2:
			var sz := 0.048+float(k)*0.025
			mesh._cyl(Vector3(0.043,0.062,sz),Vector3(0.043,0.104,sz),0.0085,0.0085,Components.CRIMSON,10)
			mesh._cyl(Vector3(0.043,0.100,sz),Vector3(0.043,0.110,sz),0.0092,0.0092,Components.GOLD,10)
	mesh._prism(Vector3(0,0.114,0.065),Vector3(0.022,0.014,0.016),Components.ANODIZED,Vector3.ZERO,0.20)
	# Sculpted ergonomic twin-barrel forend cradling support hand at z = -0.178.
	mesh._prism(Vector3(0,0.062,-0.175),Vector3(0.076,0.038,0.168),Components.WOOD,Vector3.ZERO,0.28)
	mesh._prism(Vector3(0,0.072,-0.096),Vector3(0.078,0.036,0.014),Components.IRON,Vector3.ZERO,0.24)
	mesh._ergo_grip_and_trigger()
	mesh._tactical_stock(3,Components.GOLD)
