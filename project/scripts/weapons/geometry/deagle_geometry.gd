extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

# Iconic Desert Eagle .50 AE (沙漠之鹰): heavy brushed chrome/silver triangular barrel shroud,
# massive ventilated top rib, large flat-sided slide & rubberized grip (z_tip = -0.21).
static func build_into(mesh: Components) -> void:
	var tip := 0.21
	# Heavy fixed trapezoidal brushed-steel barrel assembly extending to z = -0.21.
	mesh._prism(Vector3(0, 0.092, -0.098), Vector3(0.036, 0.044, 0.222), Components.EDGE, Vector3.ZERO, 0.16)
	mesh._prism(Vector3(0, 0.116, -0.094), Vector3(0.022, 0.010, 0.210), Components.IRON, Vector3.ZERO, 0.18)
	# Iconic massive rear reciprocating Desert Eagle slide + stainless lower frame.
	mesh._prism(Vector3(0, 0.096, 0.068), Vector3(0.038, 0.042, 0.132), Components.EDGE, Vector3.ZERO, 0.16)
	mesh._prism(Vector3(0, 0.064, 0.015), Vector3(0.035, 0.030, 0.225), Components.PLATE, Vector3.ZERO, 0.18)
	# Large .50 AE recessed muzzle bore.
	mesh._cyl(Vector3(0, 0.092, -tip + 0.012), Vector3(0, 0.092, -tip - 0.001), 0.0105, 0.0105, Components.SEAL, 12)
	if not mesh.low:
		# Classic slanted rear slide serrations & large exposed combat hammer.
		for s: float in [-1.0, 1.0]:
			for k in 5:
				mesh._prism(Vector3(0.0195 * s, 0.095, 0.088 + float(k) * 0.009), Vector3(0.003, 0.026, 0.004), Components.SEAL, Vector3(0.16, 0, 0), 0.16)
		mesh._prism(Vector3(0, 0.100, 0.142), Vector3(0.011, 0.024, 0.022), Components.BLACK, Vector3(0.42, 0, 0), 0.20)
		# Crisp tall triangular front sight blade & rear combat notch.
		mesh._prism(Vector3(0, 0.128, -tip + 0.018), Vector3(0.007, 0.016, 0.022), Components.BLACK, Vector3(0.24, 0, 0), 0.18)
		mesh._prism(Vector3(0, 0.124, 0.118), Vector3(0.020, 0.012, 0.014), Components.BLACK, Vector3.ZERO, 0.18)
		# Gold accent safety lever & grip medallion.
		for s: float in [-1.0, 1.0]:
			mesh._prism(Vector3(0.020 * s, 0.104, 0.112), Vector3(0.005, 0.010, 0.024), Components.GOLD, Vector3(0.22, 0, 0), 0.20)
	mesh._ergo_grip_and_trigger(true)
