extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

# Iconic Arctic Warfare Police (AWP) bolt-action precision sniper chassis (3x scope, z_tip = -0.79).
static func build_into(mesh: Components) -> void:
	var tip := 0.79
	var shroud := 0.41
	# Iconic AWP olive-slate thumbhole stock chassis & black steel action receiver.
	mesh._prism(Vector3(0, 0.094, 0.044), Vector3(0.044, 0.044, 0.280), Components.BLACK, Vector3.ZERO, 0.18)
	mesh._prism(Vector3(0, 0.056, 0.058), Vector3(0.046, 0.044, 0.290), Components.SLATE_PLATE, Vector3.ZERO, 0.20)
	# Sleek square-profiled AWP polymer forend extending beneath the free-floating barrel.
	mesh._prism(Vector3(0, 0.064, -0.242), Vector3(0.044, 0.038, shroud - 0.080), Components.SLATE_PLATE, Vector3.ZERO, 0.24)
	mesh._prism(Vector3(0, 0.088, -0.180), Vector3(0.034, 0.022, 0.180), Components.ANODIZED, Vector3.ZERO, 0.20)
	if not mesh.low:
		for s: float in [-1.0, 1.0]:
			for k in 5:
				mesh._prism(Vector3(0.023 * s, 0.066, -0.130 - float(k) * 0.046), Vector3(0.004, 0.010, 0.026), Components.SEAL, Vector3.ZERO, 0.18)
		# Folded front Harris-style bipod tucked neatly below the forend tip.
		mesh._prism(Vector3(0, 0.042, -0.390), Vector3(0.030, 0.014, 0.026), Components.BLACK, Vector3.ZERO, 0.20)
		for s: float in [-1.0, 1.0]:
			mesh._cyl(Vector3(0.016 * s, 0.038, -0.386), Vector3(0.026 * s, 0.034, -0.210), 0.006, 0.005, Components.IRON, 8)
			mesh._cyl(Vector3(0.026 * s, 0.034, -0.210), Vector3(0.027 * s, 0.034, -0.192), 0.0085, 0.0075, Components.SUIT, 8)
	# Heavy free-floating fluted match barrel to precision muzzle brake at z = -0.79.
	mesh._cyl(Vector3(0, 0.086, -0.10), Vector3(0, 0.086, -tip + 0.062), 0.0155, 0.013, Components.IRON, 14)
	if not mesh.low:
		for k in 4:
			var ang := float(k) * PI * 0.5 + PI * 0.25
			var off := Vector3(cos(ang) * 0.0138, sin(ang) * 0.0138, 0.0)
			mesh._cyl(Vector3(0, 0.086, -0.36) + off, Vector3(0, 0.086, -tip + 0.085) + off, 0.0022, 0.0022, Components.EDGE, 6)
	mesh._muzzle_brake(-tip, 0.086, 0, Components.CYAN_TRIM)
	mesh._rail(0.118, -0.140, 0.170)
	mesh._sniper_scope(0.121, Components.CYAN_TRIM)
	mesh._ergo_grip_and_trigger()
	# Compact 5-round precision detachable box magazine.
	mesh._curved_mag(-0.010, 0.034, 0.088, 0.066, 0.028, 0.02, Components.IRON)
	# AWP iconic thumbhole buttstock with cheek rest & rear monopod.
	mesh._prism(Vector3(0, 0.082, 0.258), Vector3(0.038, 0.034, 0.175), Components.SLATE_PLATE, Vector3.ZERO, 0.20)
	mesh._prism(Vector3(0, 0.108, 0.264), Vector3(0.036, 0.016, 0.110), Components.SUIT, Vector3.ZERO, 0.24)
	mesh._prism(Vector3(0, 0.024, 0.262), Vector3(0.032, 0.024, 0.158), Components.SLATE_PLATE, Vector3(-0.14, 0, 0), 0.20)
	mesh._prism(Vector3(0, 0.050, 0.348), Vector3(0.040, 0.120, 0.022), Components.SUIT, Vector3.ZERO, 0.20)
	mesh._receiver_detail(0.094, 0.025, 0.023, Components.CYAN_TRIM, true)
