extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

# Warframe Latron (拉特龙): Sleek Tenno long-barrel semi-auto marksman rifle (z_tip = -0.58).
static func build_into(mesh: Components) -> void:
	var tip := 0.58
	# Organic sculpted Tenno porcelain-white upper carapace over matte dark alloy spine.
	mesh._prism(Vector3(0, 0.094, 0.018), Vector3(0.042, 0.044, 0.300), Components.PLATE, Vector3.ZERO, 0.26)
	mesh._prism(Vector3(0, 0.058, 0.036), Vector3(0.036, 0.038, 0.250), Components.ANODIZED, Vector3.ZERO, 0.22)
	# Swept elongated Tenno handguard shroud tapering forward along the long barrel.
	mesh._prism(Vector3(0, 0.082, -0.228), Vector3(0.038, 0.044, 0.260), Components.PLATE, Vector3.ZERO, 0.28)
	mesh._prism(Vector3(0, 0.062, -0.215), Vector3(0.034, 0.024, 0.220), Components.SLATE_PLATE, Vector3.ZERO, 0.24)
	if not mesh.low:
		for s: float in [-1.0, 1.0]:
			mesh._prism(Vector3(0.021 * s, 0.088, -0.115), Vector3(0.004, 0.010, 0.340), Components.GOLD, Vector3(0, 0, 0.14 * s), 0.22)
			for k in 4:
				mesh._prism(Vector3(0.020 * s, 0.070, -0.145 - float(k) * 0.048), Vector3(0.004, 0.009, 0.026), Components.SEAL, Vector3.ZERO, 0.18)
		mesh._cyl(Vector3(0, 0.114, -0.060), Vector3(0, 0.114, -0.165), 0.0038, 0.0038, Components.GLOW, 8)
	# Long slender free-floating precision marksman barrel + refined brake to z = -0.58.
	mesh._cyl(Vector3(0, 0.086, -0.340), Vector3(0, 0.086, -tip + 0.048), 0.0125, 0.0105, Components.IRON, 12)
	mesh._muzzle_brake(-tip, 0.086, 0, Components.GOLD)
	mesh._rail(0.118, -0.260, 0.148)
	mesh._reflex_optic(0.020, 0.121, Components.GOLD, true)
	mesh._ergo_grip_and_trigger()
	# Sleek 15-round semi-auto marksman magazine.
	mesh._curved_mag(-0.018, 0.036, 0.118, 0.056, 0.026, 0.08, Components.GOLD)
	mesh._tactical_stock(0, Components.GOLD)
	mesh._receiver_detail(0.094, 0.018, 0.021, Components.GOLD, false)
