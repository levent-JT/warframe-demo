extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

# Titanfall-inspired MK5 Smart Pistol (智慧手枪): sleek matte-white slide, under-barrel
# cybernetic auto-targeting optical sensor module & extended 25-round mag (z_tip = -0.20).
static func build_into(mesh: Components) -> void:
	var tip := 0.20
	# Clean angular porcelain-white upper slide with beveled dark titanium side rails.
	mesh._prism(Vector3(0, 0.094, -0.012), Vector3(0.032, 0.034, 0.285), Components.PLATE, Vector3.ZERO, 0.20)
	mesh._prism(Vector3(0, 0.068, 0.002), Vector3(0.030, 0.026, 0.260), Components.ANODIZED, Vector3.ZERO, 0.18)
	# Recessed smart barrel + muzzle crown at z = -0.20.
	mesh._cyl(Vector3(0, 0.090, -0.145), Vector3(0, 0.090, -tip), 0.0095, 0.0095, Components.IRON, 10)
	mesh._cyl(Vector3(0, 0.090, -tip + 0.006), Vector3(0, 0.090, -tip - 0.001), 0.006, 0.006, Components.SEAL, 8)
	# Signature squared under-barrel auto-aim LIDAR / optical tracker pod.
	mesh._prism(Vector3(0, 0.044, -0.112), Vector3(0.034, 0.030, 0.145), Components.BLACK, Vector3.ZERO, 0.18)
	mesh._cyl(Vector3(0, 0.044, -0.180), Vector3(0, 0.044, -0.188), 0.0105, 0.0105, Components.LENS, 12)
	mesh._cyl(Vector3(0, 0.044, -0.186), Vector3(0, 0.044, -0.190), 0.0042, 0.0042, Components.GLOW, 8)
	if not mesh.low:
		for s: float in [-1.0, 1.0]:
			mesh._prism(Vector3(0.0175 * s, 0.094, -0.048), Vector3(0.003, 0.007, 0.165), Components.CYAN_TRIM, Vector3.ZERO, 0.20)
			mesh._cyl(Vector3(0.014 * s, 0.044, -0.182), Vector3(0.014 * s, 0.044, -0.187), 0.0032, 0.0032, Components.GLOW, 6)
		# Compact holographic target-acquisition micro hood at rear slide.
		mesh._prism(Vector3(0, 0.118, 0.072), Vector3(0.024, 0.010, 0.048), Components.BLACK, Vector3.ZERO, 0.18)
		for s: float in [-1.0, 1.0]:
			mesh._prism(Vector3(0.012 * s, 0.132, 0.070), Vector3(0.004, 0.020, 0.034), Components.CYAN_TRIM, Vector3.ZERO, 0.20)
		mesh._prism(Vector3(0, 0.132, 0.062), Vector3(0.018, 0.015, 0.0025), Components.LENS, Vector3.ZERO, 0.24)
	mesh._ergo_grip_and_trigger(true)
	# Sleek extended 25-round tactical basepad beneath pistol grip.
	mesh._prism(Vector3(0, -0.096, 0.172), Vector3(0.028, 0.042, 0.042), Components.ANODIZED, Vector3(-0.28, 0, 0), 0.20)
	mesh._prism(Vector3(0, -0.116, 0.178), Vector3(0.032, 0.010, 0.046), Components.CYAN_TRIM, Vector3(-0.28, 0, 0), 0.20)
