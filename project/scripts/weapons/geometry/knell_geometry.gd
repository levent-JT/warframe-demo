extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

# Warframe Knell Prime (圣装丧钟): Ornate Orokin ivory-white & gold scoped precision pistol (z_tip = -0.25).
static func build_into(mesh: Components) -> void:
	var tip := 0.25
	# Sculpted Orokin porcelain-white upper carapace & dark charcoal inner receiver spine.
	mesh._prism(Vector3(0, 0.088, 0.010), Vector3(0.034, 0.042, 0.230), Components.PLATE, Vector3.ZERO, 0.26)
	mesh._prism(Vector3(0, 0.060, 0.045), Vector3(0.030, 0.038, 0.165), Components.ANODIZED, Vector3.ZERO, 0.22)
	# Elongated twin-cheeked Orokin precision shroud tapering to z = -0.25.
	mesh._prism(Vector3(0, 0.082, -0.150), Vector3(0.028, 0.046, 0.195), Components.PLATE, Vector3.ZERO, 0.24)
	mesh._cyl(Vector3(0, 0.086, -0.020), Vector3(0, 0.086, -tip), 0.011, 0.0095, Components.IRON, 12)
	mesh._cyl(Vector3(0, 0.086, -tip + 0.008), Vector3(0, 0.086, -tip - 0.001), 0.0065, 0.0065, Components.SEAL, 10)
	# Signature Orokin gilded trim wings, ceremonial front finial & void-energy crystal core.
	if not mesh.low:
		for s: float in [-1.0, 1.0]:
			mesh._prism(Vector3(0.019 * s, 0.092, -0.055), Vector3(0.005, 0.012, 0.270), Components.GOLD, Vector3(0, 0, 0.16 * s), 0.24)
			mesh._prism(Vector3(0.016 * s, 0.062, -0.155), Vector3(0.004, 0.008, 0.145), Components.GOLD, Vector3(0.06, 0, -0.12 * s), 0.22)
		# Ceremonial underside gold crest & glowing Orokin cyan micro-crystal.
		mesh._prism(Vector3(0, 0.050, -0.165), Vector3(0.014, 0.018, 0.120), Components.GOLD, Vector3(0.14, 0, 0), 0.24)
		mesh._cyl(Vector3(0, 0.096, 0.088), Vector3(0, 0.096, 0.022), 0.0055, 0.0055, Components.GLOW, 8)
		mesh._prism(Vector3(0, 0.104, 0.124), Vector3(0.018, 0.022, 0.028), Components.GOLD, Vector3(0.32, 0, 0), 0.24)
	# Built-in compact 2x Orokin optical sniper scope mounted directly atop the upper spine.
	var sy := 0.136
	mesh._prism(Vector3(0, 0.118, -0.018), Vector3(0.020, 0.022, 0.110), Components.GOLD, Vector3.ZERO, 0.22)
	mesh._cyl(Vector3(0, sy, 0.072), Vector3(0, sy, -0.128), 0.0145, 0.0175, Components.PLATE, 14)
	mesh._cyl(Vector3(0, sy, 0.066), Vector3(0, sy, 0.050), 0.017, 0.017, Components.GOLD, 12)
	mesh._cyl(Vector3(0, sy, -0.108), Vector3(0, sy, -0.124), 0.019, 0.019, Components.GOLD, 12)
	mesh._cyl(Vector3(0, sy, 0.070), Vector3(0, sy, 0.074), 0.0115, 0.0115, Components.LENS, 10)
	mesh._cyl(Vector3(0, sy, -0.125), Vector3(0, sy, -0.129), 0.0145, 0.0145, Components.LENS, 10)
	mesh._ergo_grip_and_trigger(true)
