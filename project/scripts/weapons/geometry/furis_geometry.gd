extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

# Warframe Furis (弗里斯): Sleek Tenno full-auto machine pistol with forward-swept
# compensator shroud & high-capacity 50-round extended stick magazine (z_tip = -0.22).
static func build_into(mesh: Components) -> void:
	var tip := 0.22
	# Swept organic Tenno upper slide & lower alloy chassis.
	mesh._prism(Vector3(0, 0.094, -0.015), Vector3(0.032, 0.036, 0.290), Components.PLATE, Vector3.ZERO, 0.26)
	mesh._prism(Vector3(0, 0.064, 0.004), Vector3(0.030, 0.030, 0.255), Components.SLATE_PLATE, Vector3.ZERO, 0.22)
	# Forward-angled compact muzzle compensator shroud extending to z = -0.22.
	mesh._prism(Vector3(0, 0.084, -0.175), Vector3(0.028, 0.044, 0.090), Components.ANODIZED, Vector3.ZERO, 0.22)
	mesh._cyl(Vector3(0, 0.088, -0.130), Vector3(0, 0.088, -tip), 0.0095, 0.0095, Components.IRON, 10)
	mesh._cyl(Vector3(0, 0.088, -tip + 0.006), Vector3(0, 0.088, -tip - 0.001), 0.0065, 0.0065, Components.SEAL, 8)
	if not mesh.low:
		for s: float in [-1.0, 1.0]:
			mesh._prism(Vector3(0.0175 * s, 0.094, -0.045), Vector3(0.004, 0.009, 0.215), Components.CYAN_TRIM, Vector3(0, 0, 0.10 * s), 0.22)
			for k in 3:
				mesh._prism(Vector3(0.0155 * s, 0.088, -0.155 - float(k) * 0.018), Vector3(0.003, 0.012, 0.008), Components.SEAL, Vector3.ZERO, 0.16)
		mesh._cyl(Vector3(0, 0.114, 0.035), Vector3(0, 0.114, -0.040), 0.0032, 0.0032, Components.GLOW, 6)
		# Sleek low-profile iron blade & glowing rear tritium dot.
		mesh._prism(Vector3(0, 0.118, -tip + 0.022), Vector3(0.006, 0.012, 0.016), Components.BLACK, Vector3.ZERO, 0.18)
		mesh._prism(Vector3(0, 0.116, 0.114), Vector3(0.018, 0.010, 0.014), Components.BLACK, Vector3.ZERO, 0.18)
	mesh._ergo_grip_and_trigger(true)
	# Signature long 50-round extended Furis high-capacity stick magazine.
	mesh._prism(Vector3(0, -0.128, 0.182), Vector3(0.026, 0.110, 0.038), Components.ANODIZED, Vector3(-0.28, 0, 0), 0.20)
	mesh._prism(Vector3(0, -0.182, 0.198), Vector3(0.030, 0.014, 0.042), Components.CYAN_TRIM, Vector3(-0.28, 0, 0), 0.20)
