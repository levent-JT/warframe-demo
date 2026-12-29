extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

# Iconic Barrett M82A1 semi-auto .50 BMG anti-materiel sniper rifle (3x scope, z_tip = -0.84).
static func build_into(mesh: Components) -> void:
	var tip := 0.84
	# Massive squared stamped steel upper & lower anti-materiel receiver.
	mesh._prism(Vector3(0, 0.096, -0.020), Vector3(0.052, 0.056, 0.440), Components.ANODIZED, Vector3.ZERO, 0.14)
	mesh._prism(Vector3(0, 0.052, 0.042), Vector3(0.048, 0.042, 0.300), Components.IRON, Vector3.ZERO, 0.14)
	# Long perforated ventilated barrel shroud & cooling jacket.
	mesh._prism(Vector3(0, 0.088, -0.345), Vector3(0.046, 0.048, 0.260), Components.BLACK, Vector3.ZERO, 0.18)
	if not mesh.low:
		for s: float in [-1.0, 1.0]:
			for k in 6:
				mesh._prism(Vector3(0.024 * s, 0.090, -0.235 - float(k) * 0.038), Vector3(0.005, 0.014, 0.022), Components.SEAL, Vector3.ZERO, 0.16)
			mesh._prism(Vector3(0.027 * s, 0.096, -0.020), Vector3(0.003, 0.008, 0.380), Components.AMBER, Vector3.ZERO, 0.20)
		# Signature side folding carry handle on top-right receiver.
		mesh._cyl(Vector3(0.026, 0.118, -0.155), Vector3(0.044, 0.142, -0.155), 0.004, 0.004, Components.IRON, 8)
		mesh._cyl(Vector3(0.026, 0.118, -0.035), Vector3(0.044, 0.142, -0.035), 0.004, 0.004, Components.IRON, 8)
		mesh._cyl(Vector3(0.044, 0.142, -0.160), Vector3(0.044, 0.142, -0.030), 0.007, 0.007, Components.SUIT, 8)
		# Heavy folded twin front bipod legs.
		mesh._prism(Vector3(0, 0.056, -0.455), Vector3(0.038, 0.016, 0.032), Components.BLACK, Vector3.ZERO, 0.18)
		for s: float in [-1.0, 1.0]:
			mesh._cyl(Vector3(0.020 * s, 0.052, -0.452), Vector3(0.030 * s, 0.046, -0.235), 0.0075, 0.0065, Components.IRON, 8)
			mesh._prism(Vector3(0.031 * s, 0.045, -0.222), Vector3(0.018, 0.016, 0.028), Components.SUIT, Vector3.ZERO, 0.20)
	# Heavy fluted .50 BMG barrel + signature massive arrowhead dual-chamber tank muzzle brake.
	mesh._cyl(Vector3(0, 0.088, -0.460), Vector3(0, 0.088, -tip + 0.078), 0.0185, 0.0165, Components.IRON, 14)
	mesh._muzzle_brake(-tip, 0.088, 1, Components.AMBER)
	# Full-length top rail & high-mount 3x precision scope.
	mesh._rail(0.126, -0.460, 0.195)
	mesh._sniper_scope(0.129, Components.AMBER)
	mesh._ergo_grip_and_trigger()
	# Wide 8-round .50 BMG rectangular box magazine.
	mesh._curved_mag(-0.022, 0.030, 0.118, 0.092, 0.034, 0.01, Components.AMBER)
	# Heavy inline M82A1 recoil-absorbing buttstock directly off the rear receiver.
	mesh._prism(Vector3(0, 0.088, 0.270), Vector3(0.044, 0.054, 0.165), Components.ANODIZED, Vector3.ZERO, 0.16)
	mesh._prism(Vector3(0, 0.074, 0.354), Vector3(0.048, 0.118, 0.026), Components.SUIT, Vector3.ZERO, 0.18)
	mesh._cyl(Vector3(0, 0.010, 0.312), Vector3(0, 0.062, 0.312), 0.008, 0.008, Components.IRON, 8)
	mesh._receiver_detail(0.098, 0.015, 0.026, Components.AMBER, false)
