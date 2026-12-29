extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

# Iconic Glock 18C 3-Round Burst Pistol (格洛克): boxy matte-black compensated slide,
# crimson burst selector switch, polymer frame & extended 24-round magazine (z_tip = -0.18).
static func build_into(mesh: Components) -> void:
	var tip := 0.18
	# Unmistakable squared matte-black Austrian Glock slide + dark stippled polymer lower frame.
	mesh._prism(Vector3(0, 0.094, -0.022), Vector3(0.030, 0.030, 0.268), Components.BLACK, Vector3.ZERO, 0.10)
	mesh._prism(Vector3(0, 0.068, -0.012), Vector3(0.029, 0.024, 0.248), Components.SUIT, Vector3.ZERO, 0.14)
	# Recessed barrel muzzle & under-barrel tactical accessory rail.
	mesh._cyl(Vector3(0, 0.092, -0.145), Vector3(0, 0.092, -tip), 0.0088, 0.0088, Components.IRON, 10)
	mesh._cyl(Vector3(0, 0.092, -tip + 0.006), Vector3(0, 0.092, -tip - 0.001), 0.0060, 0.0060, Components.SEAL, 8)
	mesh._prism(Vector3(0, 0.052, -0.105), Vector3(0.024, 0.008, 0.072), Components.ANODIZED, Vector3.ZERO, 0.16)
	if not mesh.low:
		# Classic Glock vertical rear serrations + 18C top compensator porting slots.
		for s: float in [-1.0, 1.0]:
			for k in 6:
				mesh._prism(Vector3(0.0155 * s, 0.094, 0.058 + float(k) * 0.0075), Vector3(0.0025, 0.022, 0.0032), Components.SEAL, Vector3.ZERO, 0.12)
		for k in 2:
			mesh._prism(Vector3(0, 0.110, -0.118 - float(k) * 0.018), Vector3(0.014, 0.003, 0.010), Components.SEAL, Vector3.ZERO, 0.12)
		# Signature left-rear Glock 18C burst/auto selector switch highlighted in crimson.
		mesh._prism(Vector3(-0.0175, 0.096, 0.095), Vector3(0.006, 0.012, 0.014), Components.CRIMSON, Vector3.ZERO, 0.18)
		# High-visibility white-dot combat sights.
		mesh._prism(Vector3(0, 0.114, -0.142), Vector3(0.005, 0.009, 0.010), Components.PLATE, Vector3.ZERO, 0.16)
		mesh._prism(Vector3(0, 0.114, 0.102), Vector3(0.016, 0.009, 0.010), Components.BLACK, Vector3.ZERO, 0.16)
	mesh._ergo_grip_and_trigger(true)
	# Extended 24-round burst tactical magazine with crimson baseplate.
	mesh._prism(Vector3(0, -0.102, 0.174), Vector3(0.026, 0.056, 0.038), Components.ANODIZED, Vector3(-0.28, 0, 0), 0.18)
	mesh._prism(Vector3(0, -0.130, 0.182), Vector3(0.030, 0.012, 0.044), Components.CRIMSON, Vector3(-0.28, 0, 0), 0.18)
