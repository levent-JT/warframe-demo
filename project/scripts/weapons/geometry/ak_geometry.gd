extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

# Iconic AK modernized heavy assault rifle (curved banana mag, wood handguard, angled gas block, z_tip = -0.50).
static func build_into(mesh: Components) -> void:
	var tip := 0.50
	# Classic AK stamped dark steel receiver + ribbed top dust cover.
	mesh._prism(Vector3(0, 0.068, 0.028), Vector3(0.040, 0.048, 0.270), Components.ANODIZED, Vector3.ZERO, 0.14)
	mesh._prism(Vector3(0, 0.100, 0.038), Vector3(0.036, 0.024, 0.245), Components.BLACK, Vector3.ZERO, 0.26)
	# Signature warm laminated wood upper & lower handguards.
	mesh._prism(Vector3(0, 0.066, -0.195), Vector3(0.042, 0.036, 0.175), Components.WOOD, Vector3.ZERO, 0.24)
	mesh._prism(Vector3(0, 0.098, -0.188), Vector3(0.030, 0.022, 0.145), Components.WOOD, Vector3.ZERO, 0.28)
	# Iconic exposed upper gas tube + 45-degree angled AK gas block & tall front sight tower.
	mesh._cyl(Vector3(0, 0.104, -0.090), Vector3(0, 0.104, -0.345), 0.010, 0.010, Components.IRON, 10)
	mesh._prism(Vector3(0, 0.092, -0.348), Vector3(0.022, 0.038, 0.030), Components.BLACK, Vector3(0.42, 0, 0), 0.18)
	# Exposed heavy barrel + cleaning rod underneath + classic slant muzzle compensator.
	mesh._cyl(Vector3(0, 0.078, -0.110), Vector3(0, 0.078, -tip + 0.038), 0.012, 0.011, Components.IRON, 12)
	if not mesh.low:
		mesh._cyl(Vector3(0, 0.060, -0.275), Vector3(0, 0.060, -tip + 0.055), 0.0032, 0.0032, Components.EDGE, 6)
		# Classic tall AK front sight hood near muzzle.
		mesh._prism(Vector3(0, 0.106, -tip + 0.062), Vector3(0.022, 0.044, 0.022), Components.BLACK, Vector3.ZERO, 0.18)
		mesh._cyl(Vector3(0, 0.118, -tip + 0.062), Vector3(0, 0.128, -tip + 0.062), 0.0022, 0.0018, Components.EDGE, 6)
		# Right-side AK charging handle knob & long stamped fire selector lever.
		mesh._prism(Vector3(0.028, 0.088, -0.035), Vector3(0.018, 0.009, 0.014), Components.EDGE, Vector3.ZERO, 0.22)
		mesh._prism(Vector3(0.022, 0.066, 0.055), Vector3(0.004, 0.016, 0.115), Components.IRON, Vector3(0.08, 0, 0), 0.18)
	mesh._muzzle_brake(-tip, 0.078, 0, Components.CRIMSON)
	# Low-profile railed dust cover + hooded 1x reflex optic.
	mesh._rail(0.114, -0.070, 0.145)
	mesh._reflex_optic(0.028, 0.117, Components.CRIMSON, false)
	mesh._ergo_grip_and_trigger()
	# Unmistakable long deeply curved 30-round AK banana magazine.
	mesh._curved_mag(-0.024, 0.040, 0.172, 0.056, 0.028, 0.25, Components.WOOD)
	# Classic angled wood AK buttstock with dark steel buttplate.
	mesh._prism(Vector3(0, 0.056, 0.255), Vector3(0.036, 0.066, 0.180), Components.WOOD, Vector3(-0.18, 0, 0), 0.24)
	mesh._prism(Vector3(0, 0.038, 0.346), Vector3(0.038, 0.110, 0.018), Components.BLACK, Vector3.ZERO, 0.20)
