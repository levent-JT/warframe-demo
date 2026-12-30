extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")
const Palette = preload("res://scripts/weapons/weapon_skin_palette.gd")

const STRING_TRAVEL := 0.155
const DRAW_SHAPE := &"StringDraw"
const VIEW_SIGHT := Vector3(0.0, 0.182, -0.228)

# Normalized target positions keep the arrow rigid and the two string ends
# attached to the nock. Shared meshes remain immutable across viewports.
static func draw_mesh(palette: Dictionary, first_person: bool, distant: bool) -> ArrayMesh:
	var relaxed := Components.new()
	var drawn := Components.new()
	relaxed.low = distant
	drawn.low = distant
	build_into(relaxed, first_person)
	build_into(drawn, first_person, STRING_TRAVEL)
	var base := []
	base.resize(Mesh.ARRAY_MAX)
	base[Mesh.ARRAY_VERTEX] = relaxed.v
	base[Mesh.ARRAY_NORMAL] = relaxed.n
	base[Mesh.ARRAY_COLOR] = Palette.remap_colors(relaxed.c, palette)
	base[Mesh.ARRAY_INDEX] = relaxed.idx
	var target := []
	target.resize(Mesh.ARRAY_MAX)
	target[Mesh.ARRAY_VERTEX] = drawn.v
	target[Mesh.ARRAY_NORMAL] = drawn.n
	var result := ArrayMesh.new()
	result.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	result.add_blend_shape(DRAW_SHAPE)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base, [target])
	return result

# A custom skin without the string shape keeps its original socket.
static func string_index(instance: MeshInstance3D) -> int:
	if not instance or not instance.mesh or instance.get_blend_shape_count() == 0:
		return -1
	return instance.find_blend_shape_by_name(DRAW_SHAPE)

static func apply_draw(instance: MeshInstance3D, draw: float) -> float:
	var shape := string_index(instance)
	if shape < 0:
		return 0.0
	instance.set_blend_shape_value(shape, draw)
	return STRING_TRAVEL * draw

# Canted split-limb bow with dual cams and a nocked arrow along -Z.
static func build_into(mesh: Components, first_person := false, draw := 0.0) -> void:
	var tip := 0.50 - draw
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
		var nock := Vector3(0.0, 0.086, 0.065 + draw)
		mesh._cyl(p_tip, nock, 0.0020, 0.0020, Components.GLOW, 6)
		if not mesh.low:
			# Auxiliary yoke bus cable to opposite riser pocket.
			var anchor := center + cant * Vector3(0.0, -0.085 * s, 0.012)
			mesh._cyl(p_tip, anchor, 0.0014, 0.0014, Components.IRON, 6)

	# Forward carbon stabilizer rod with anodized counter-weight & vibration dampener.
	mesh._cyl(center + cant * Vector3(0, -0.088, -0.015), center + cant * Vector3(0, -0.088, -0.215), 0.0065, 0.0055, Components.BLACK, 8)
	mesh._cyl(center + cant * Vector3(0, -0.088, -0.205), center + cant * Vector3(0, -0.088, -0.238), 0.0115, 0.0115, Components.GOLD, 10)

	# Nocked high-velocity carbon war-arrow resting on the sight axis along -Z to z = -0.50.
	mesh._cyl(Vector3(0, 0.086, 0.068 + draw), Vector3(0, 0.086, -tip + 0.044), 0.0040, 0.0038, Components.BLACK, 8)
	# Razor three-blade broadhead steel tip.
	mesh._cyl(Vector3(0, 0.086, -tip + 0.044), Vector3(0, 0.086, -tip), 0.0085, 0.0010, Components.EDGE, 6)
	if not mesh.low:
		for k in 3:
			var fa := float(k) * TAU / 3.0
			var f_pos := Vector3(sin(fa) * 0.007, 0.086 + cos(fa) * 0.007, 0.020 + draw)
			mesh._prism(f_pos, Vector3(0.0022, 0.012, 0.046), Components.CRIMSON if k < 2 else Components.GOLD, Vector3(0, 0, -fa), 0.25)
		# Sleek illuminated multi-pin aperture bow sight mounted cleanly above arrow axis.
		# Keep the aperture above the draw hand and wide costume cuffs.
		var sight_ring := VIEW_SIGHT if first_person else Vector3(0.0, 0.132, -0.228)
		if first_person:
			# An actual aperture leaves the target visible through the ring.
			for i in 20:
				var a := TAU * i / 20.0
				var b := TAU * (i + 1) / 20.0
				var start := sight_ring + Vector3(cos(a), sin(a), 0) * 0.016
				var end := sight_ring + Vector3(cos(b), sin(b), 0) * 0.016
				mesh._cyl(start, end, 0.0022, 0.0022, Components.ANODIZED, 8)
			mesh._cyl(sight_ring + Vector3.RIGHT * 0.016, center + cant * Vector3.UP * 0.056, 0.0025, 0.0025, Components.GOLD, 8)
			return
		mesh._cyl(sight_ring + Vector3(0, 0, 0.012), sight_ring + Vector3(0, 0, -0.012), 0.018, 0.018, Components.ANODIZED, 12)
		mesh._cyl(sight_ring + Vector3(0, 0, 0.013), sight_ring + Vector3(0, 0, -0.013), 0.0135, 0.0135, Components.LENS, 10)
		mesh._cyl(sight_ring, sight_ring + Vector3(0, 0, -0.003), 0.0024, 0.0024, Components.GLOW, 6)
