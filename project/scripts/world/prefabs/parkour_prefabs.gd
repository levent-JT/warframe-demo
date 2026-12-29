extends RefCounted

var _b: MeshBatcher

func setup(batcher: MeshBatcher) -> void:
	_b = batcher

func add_glass_guardrail(start: Vector3, end: Vector3, height: float = 1.04, gap_center_width: float = 0.0) -> void:
	var delta := end - start
	var length := delta.length()
	if length < 0.7:
		return
	if gap_center_width > 0.2 and length > gap_center_width + 1.4:
		var dir := delta / length
		var seg := (length - gap_center_width) * 0.5
		add_glass_guardrail(start, start + dir * seg, height, 0.0)
		add_glass_guardrail(end - dir * seg, end, height, 0.0)
		return

	_b.add_beam_between(start + Vector3(0.0, 0.06, 0.0), end + Vector3(0.0, 0.06, 0.0), Vector2(0.07, 0.10), "dark_steel", false)
	_b.add_beam_between(start + Vector3(0.0, height, 0.0), end + Vector3(0.0, height, 0.0), Vector2(0.065, 0.055), "trim_metal", false)
	_b.add_beam_between(start + Vector3(0.0, height * 0.53, 0.0), end + Vector3(0.0, height * 0.53, 0.0), Vector2(0.032, height - 0.18), "glass_rail", false)

	var posts := maxi(2, int(ceil(length / 2.6)) + 1)
	for i in posts:
		var p := start.lerp(end, float(i) / float(posts - 1))
		_b.add_box(p + Vector3(0.0, height * 0.5, 0.0), Vector3(0.065, height, 0.065), "dark_steel", false, false)

func _add_perimeter_rails(pos: Vector3, size: Vector3, top_y: float, rail_sides: Array, height: float, gap_w: float) -> void:
	var hx := size.x * 0.5 - 0.18
	var hz := size.z * 0.5 - 0.18
	for side in rail_sides:
		if side == "+z":
			add_glass_guardrail(Vector3(pos.x - hx, top_y, pos.z + hz), Vector3(pos.x + hx, top_y, pos.z + hz), height, gap_w)
		elif side == "-z":
			add_glass_guardrail(Vector3(pos.x - hx, top_y, pos.z - hz), Vector3(pos.x + hx, top_y, pos.z - hz), height, gap_w)
		elif side == "+x":
			add_glass_guardrail(Vector3(pos.x + hx, top_y, pos.z - hz), Vector3(pos.x + hx, top_y, pos.z + hz), height, gap_w)
		elif side == "-x":
			add_glass_guardrail(Vector3(pos.x - hx, top_y, pos.z - hz), Vector3(pos.x - hx, top_y, pos.z + hz), height, gap_w)

func add_clean_cover(pos: Vector3, size: Vector3) -> void:
	# Exact Sector 01 ballistic cover collision + chamfered alabaster stadium barricade
	_b.add_box_collider(pos, size, "concrete")
	var base_y := pos.y - size.y * 0.5
	var top_y := pos.y + size.y * 0.5
	var hx := size.x * 0.5
	var hz := size.z * 0.5

	# Floor perimeter curb highlight + recessed charcoal plinth (visual-only)
	_b.add_box(Vector3(pos.x, base_y + 0.025, pos.z), Vector3(size.x + 0.22, 0.05, size.z + 0.24), "trim_metal", false, false)
	_b.add_box(Vector3(pos.x, base_y + 0.15, pos.z), Vector3(size.x + 0.12, 0.26, size.z + 0.16), "dark_steel", false, true)
	_b.add_chamfered_box(Vector3(pos.x, pos.y + 0.08, pos.z), Vector3(size.x, size.y - 0.16, size.z), 0.10, "white_panel", false, true)
	# Crisp aluminum top chamfer coping collar
	_b.add_box(Vector3(pos.x, top_y - 0.03, pos.z), Vector3(size.x - 0.16, 0.075, size.z - 0.12), "trim_metal", false, false)
	# Recessed dark-titanium vertical corner bumper guards at all 4 corners
	var guard_h := maxf(0.42, size.y - 0.36)
	var guard_y := base_y + 0.24 + guard_h * 0.5
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_b.add_box(Vector3(pos.x + sx * (hx - 0.04), guard_y, pos.z + sz * (hz - 0.04)), Vector3(0.14, guard_h, 0.14), "dark_steel", false, false)
			_b.add_box(Vector3(pos.x + sx * (hx - 0.04), base_y + 0.34, pos.z + sz * (hz - 0.04)), Vector3(0.165, 0.065, 0.165), "trim_metal", false, false)
	for rx: float in [-1.35, 0.0, 1.35]:
		_b.add_box(Vector3(pos.x + rx, pos.y + 0.04, pos.z), Vector3(0.09, size.y - 0.28, size.z + 0.04), "dark_steel", false, false)
	for sz: float in [-1.0, 1.0]:
		_b.add_box(Vector3(pos.x, top_y - 0.20, pos.z + sz * (hz + 0.02)), Vector3(size.x - 0.28, 0.09, 0.04), "accent_red", false, false)
		# Recessed dark-steel louver maintenance vent insets flanking the center rib
		if size.x >= 2.8:
			for vx: float in [-0.68, 0.68]:
				_b.add_box(Vector3(pos.x + vx, base_y + 0.68, pos.z + sz * (hz + 0.012)), Vector3(0.86, 0.44, 0.028), "steel", false, false)
				_b.add_box(Vector3(pos.x + vx, base_y + 0.68, pos.z + sz * (hz + 0.022)), Vector3(0.76, 0.34, 0.024), "wall_grip", false, false)

func add_center_dais(pos: Vector3, size: Vector3) -> void:
	# Exact collision matching Sector 01 center dais (0, 0.52, 0), size (3.6, 1.04, 3.6)
	_b.add_chamfered_box(pos, size, 0.10, "white_panel", true, true)
	var h := size * 0.5
	var top_y := pos.y + h.y
	_b.add_box(Vector3(pos.x, pos.y - h.y + 0.14, pos.z), Vector3(size.x + 0.20, 0.28, size.z + 0.20), "dark_steel", false, true)
	_b.add_box(Vector3(pos.x, top_y + 0.012, pos.z), Vector3(size.x - 0.52, 0.024, size.z - 0.52), "plaza_pad", false, false)
	for s: float in [-1.0, 1.0]:
		_b.add_box(Vector3(pos.x, top_y - 0.14, pos.z + s * (h.z + 0.02)), Vector3(size.x - 0.20, 0.09, 0.04), "accent_red", false, false)
		_b.add_box(Vector3(pos.x + s * (h.x + 0.02), top_y - 0.14, pos.z), Vector3(0.04, 0.09, size.z - 0.20), "accent_gold", false, false)

func add_slide_arch(cx: float, cz: float) -> void:
	# 100% EXACT Sector 02 slide-gate collision boxes (exact 1.32m Alt-slide clearance!)
	_b.add_chamfered_box(Vector3(cx - 5.2, 2.2, cz), Vector3(1.6, 4.4, 2.2), 0.12, "white_panel", true, true)
	_b.add_chamfered_box(Vector3(cx + 5.2, 2.2, cz), Vector3(1.6, 4.4, 2.2), 0.12, "white_panel", true, true)
	_b.add_chamfered_box(Vector3(cx, 2.88, cz), Vector3(12.0, 3.10, 2.2), 0.12, "white_panel", true, true)

	for sx: float in [-1.0, 1.0]:
		var px := cx + sx * 5.2
		_b.add_box(Vector3(px, 0.18, cz), Vector3(1.86, 0.36, 2.42), "dark_steel", false, true)
		_b.add_box(Vector3(px - sx * 0.81, 0.72, cz), Vector3(0.06, 1.28, 2.02), "dark_steel", false, false)
		_b.add_box(Vector3(px + sx * 0.84, 2.20, cz), Vector3(0.10, 3.80, 0.42), "dark_steel", false, false)

	_b.add_chamfered_box(Vector3(cx, 4.52, cz), Vector3(12.40, 0.28, 2.48), 0.07, "dark_steel", false, true)
	for dz: float in [-1.13, 1.13]:
		_b.add_box(Vector3(cx, 1.48, cz + dz), Vector3(8.8, 0.28, 0.08), "accent_gold", false, false)
		_b.add_box(Vector3(cx, 1.66, cz + dz), Vector3(8.8, 0.06, 0.09), "strip_gold", false, false)
		_b.add_box(Vector3(cx, 4.18, cz + dz), Vector3(11.4, 0.10, 0.08), "trim_metal", false, false)
	for lx: float in [-2.6, 2.6]:
		_b.add_box(Vector3(cx + lx, 1.34, cz), Vector3(1.5, 0.04, 0.48), "soffit_light", false, false)

func add_wall_run_panel(pos: Vector3, size: Vector3, inward_x_sign: float, accent_key: String, chevron_mat: String, is_vertical_climb: bool = false) -> void:
	# 100% EXACT collision box for smooth wall-hop & wall-latch physics
	_b.add_box(pos, size, "wall_grip", true, true)
	var h := size * 0.5
	var base_y := pos.y - h.y
	var top_y := pos.y + h.y
	var in_x := pos.x + inward_x_sign * h.x
	var out_x := pos.x - inward_x_sign * h.x

	_b.add_box(Vector3(pos.x, base_y + 0.26, pos.z), Vector3(size.x + 0.24, 0.52, size.z + 0.24), "white_panel", false, true)
	_b.add_chamfered_box(Vector3(pos.x, top_y - 0.22, pos.z), Vector3(size.x + 0.30, 0.48, size.z + 0.30), 0.08, "white_panel", false, true)
	_b.add_box(Vector3(in_x + inward_x_sign * 0.05, top_y - 0.56, pos.z), Vector3(0.08, 0.18, size.z - 0.2), accent_key, false, false)

	var num_ribs := maxi(2, int(floor(size.z / 5.5)))
	for i in range(num_ribs + 1):
		var rz := pos.z - h.z + (float(i) / float(num_ribs)) * size.z
		_b.add_box(Vector3(in_x + inward_x_sign * 0.03, pos.y, rz), Vector3(0.08, size.y - 0.5, 0.26), "white_panel", false, false)
		if i > 0 and i < num_ribs:
			_b.add_box(Vector3(out_x - inward_x_sign * 0.26, pos.y, rz), Vector3(0.52, size.y - 0.4, 0.44), "white_panel", false, true)

	var tracks: PackedFloat32Array = PackedFloat32Array([4.2, 8.6]) if not is_vertical_climb else PackedFloat32Array([5.5, 11.5, 17.5])
	for ty: float in tracks:
		if ty < size.y - 1.2:
			_b.add_box(Vector3(in_x + inward_x_sign * 0.03, base_y + ty, pos.z), Vector3(0.05, 0.12, size.z - 0.3), "trim_metal", false, false)

	if chevron_mat != "":
		if not is_vertical_climb:
			var rot_deg := Vector3(0.0, 90.0, 0.0) if inward_x_sign > 0.0 else Vector3(0.0, -90.0, 180.0)
			for cz_off: float in [-11.0, 0.0, 11.0]:
				if absf(cz_off) < h.z - 3.5:
					_b.add_chevron_panel(Vector3(in_x + inward_x_sign * 0.04, base_y + 6.4, pos.z + cz_off), Vector2(3.6, 0.78), rot_deg, chevron_mat)
		else:
			var rot_deg := Vector3(0.0, -90.0, 90.0) if inward_x_sign < 0.0 else Vector3(0.0, 90.0, 90.0)
			for cy_off: float in [5.5, 12.5, 19.0]:
				if cy_off < size.y - 2.0:
					_b.add_chevron_panel(Vector3(in_x + inward_x_sign * 0.04, base_y + cy_off, pos.z), Vector2(3.2, 0.85), rot_deg, chevron_mat)

func add_sky_truss_arch(cx: float, cz: float, span_width: float, bottom_y: float, accent_key: String = "accent_red") -> void:
	# Light, airy white-and-aluminum stadium sky-arch keeping Sector 03 sunlit and open
	var half_span := span_width * 0.5
	var top_y := bottom_y + 1.15
	_b.add_chamfered_box(Vector3(cx, top_y, cz), Vector3(span_width, 0.32, 0.62), 0.06, "white_panel", false, true)
	_b.add_box(Vector3(cx, bottom_y, cz), Vector3(span_width, 0.16, 0.28), "dark_steel", false, false)
	_b.add_box(Vector3(cx, top_y + 0.19, cz), Vector3(span_width - 1.2, 0.08, 0.16), accent_key, false, false)

	var bays := 6
	var bay_w := span_width / float(bays)
	for i in bays:
		var x0 := cx - half_span + float(i) * bay_w
		var up := (i % 2) == 0
		_b.add_beam_between(Vector3(x0, bottom_y if up else top_y, cz), Vector3(x0 + bay_w, top_y if up else bottom_y, cz), Vector2(0.08, 0.08), "trim_metal", false)

func add_floating_platform(pos: Vector3, size: Vector3, accent_key: String, rail_sides: Array = []) -> void:
	# Exact collision floating stadium platform + chamfered alabaster slab + frosted glass guardrails
	_b.add_chamfered_box(pos, size, 0.12, "white_panel", true, true)
	var h := size * 0.5
	var top_y := pos.y + h.y
	_b.add_box(Vector3(pos.x, top_y + 0.012, pos.z), Vector3(size.x - 0.85, 0.024, size.z - 0.85), "grate", false, false)
	_b.add_box(Vector3(pos.x, pos.y - h.y - 0.10, pos.z), Vector3(size.x - 0.65, 0.20, size.z - 0.65), "dark_steel", false, false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_b.add_box(Vector3(pos.x + sx * (h.x + 0.02), top_y - 0.06, pos.z + sz * (h.z - 0.65)), Vector3(0.08, 0.10, 1.50), accent_key, false, false)
			_b.add_box(Vector3(pos.x + sx * (h.x - 0.65), top_y - 0.06, pos.z + sz * (h.z + 0.02)), Vector3(1.50, 0.10, 0.08), accent_key, false, false)
	_add_perimeter_rails(pos, size, top_y, rail_sides, 1.02, 5.2)
