extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

# Modern Tactical Compound Recurve Warbow (弓箭): canted split-limb riser, dual gold cams,
# glowing bowstring & nocked broadhead arrow pointed along -Z (z_tip = -0.50).
static func build_into(mesh: Components) -> void:
	var tip := 0.50
	# Cant the bow frame 36 deg around Z so the swept limbs frame the sight picture cleanly.
	var cant := Basis(Vector3.BACK, -0.62)
	var center := Vector3(0.0, 0.086, -0.220)

	# Central CNC machined carbon-titanium bow riser + integrated arrow rest & handgrip.
	mesh._prism(center + cant * Vector3(0, 0.0, 0.0), Vector3(0.024, 0.250, 0.044), Components.ANODIZED, Vector3(0, 0, -0.62), 0.24)
	mesh._prism(center + cant * Vector3(0, -0.02, 0.018), Vector3(0.028, 0.095, 0.036), Components.SUIT, Vector3(0, 0, -0.62), 0.28)
	# Swept upper & lower split tactical bow limbs + compound cam pulleys.
	for s: float in [-1.0, 1.0]:
		var p_root := center + cant * Vector3(0.0, 0.115 * s, -0.006)
		var p_mid := center + cant * Vector3(0.0, 0.285 * s, 0.042)
		var p_tip := center + cant * Vector3(0.0, 0.435 * s, 0.155)
		for dx: float in [-0.010, 0.010]:
			var off := cant * Vector3(dx, 0.0, 0.0)
			mesh._cyl(p_root + off, p_mid + off, 0.0085, 0.0072, Components.SLATE_PLATE, 8)
			mesh._cyl(p_mid + off, p_tip + off, 0.0072, 0.0052, Components.EDGE, 8)
		# Compound cam pulley wheel at each limb tip.
		var cam_axis := cant * Vector3(0.016, 0.0, 0.0)
		mesh._cyl(p_tip - cam_axis, p_tip + cam_axis, 0.022, 0.022, Components.GOLD, 12)
		mesh._cyl(p_tip - cam_axis * 1.15, p_tip + cam_axis * 1.15, 0.007, 0.007, Components.BLACK, 8)
		# Taut luminous bowstring converging to the rear nocking point at z = 0.065.
		var nock := Vector3(0.0, 0.086, 0.065)
		mesh._cyl(p_tip, nock, 0.0020, 0.0020, Components.GLOW, 6)
		if not mesh.low:
			# Auxiliary yoke bus cable to opposite riser pocket.
			var anchor := center + cant * Vector3(0.0, -0.085 * s, 0.012)
			mesh._cyl(p_tip, anchor, 0.0014, 0.0014, Components.IRON, 6)

	# Forward carbon stabilizer rod with anodized counter-weight & vibration dampener.
	mesh._cyl(center + cant * Vector3(0, -0.088, -0.015), center + cant * Vector3(0, -0.088, -0.215), 0.0065, 0.0055, Components.BLACK, 8)
	mesh._cyl(center + cant * Vector3(0, -0.088, -0.205), center + cant * Vector3(0, -0.088, -0.238), 0.0115, 0.0115, Components.GOLD, 10)

	# Nocked high-velocity carbon war-arrow resting on the sight axis along -Z to z = -0.50.
	mesh._cyl(Vector3(0, 0.086, 0.068), Vector3(0, 0.086, -tip + 0.044), 0.0040, 0.0038, Components.BLACK, 8)
	# Razor three-blade broadhead steel tip.
	mesh._cyl(Vector3(0, 0.086, -tip + 0.044), Vector3(0, 0.086, -tip), 0.0085, 0.0010, Components.EDGE, 6)
	if not mesh.low:
		for k in 3:
			var fa := float(k) * TAU / 3.0
			var f_pos := Vector3(sin(fa) * 0.007, 0.086 + cos(fa) * 0.007, 0.020)
			mesh._prism(f_pos, Vector3(0.0022, 0.012, 0.046), Components.CRIMSON if k < 2 else Components.GOLD, Vector3(0, 0, -fa), 0.25)
		# Sleek illuminated multi-pin aperture bow sight mounted cleanly above arrow axis.
		var sight_ring := Vector3(0.0, 0.132, -0.228)
		mesh._cyl(sight_ring + Vector3(0, 0, 0.012), sight_ring + Vector3(0, 0, -0.012), 0.018, 0.018, Components.ANODIZED, 12)
		mesh._cyl(sight_ring + Vector3(0, 0, 0.013), sight_ring + Vector3(0, 0, -0.013), 0.0135, 0.0135, Components.LENS, 10)
		mesh._cyl(sight_ring, sight_ring + Vector3(0, 0, -0.003), 0.0024, 0.0024, Components.GLOW, 6)
	# Subtle rear grip anchor for 3P / 1P hand alignment.
	mesh._ergo_grip_and_trigger(true)
