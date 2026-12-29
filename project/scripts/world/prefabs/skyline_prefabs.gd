extends RefCounted

var _b: MeshBatcher

func setup(batcher: MeshBatcher) -> void:
	_b = batcher

func add_stadium_perimeter_and_skyline(half_extent: float = 65.0, height: float = 20.0, thickness: float = 2.0) -> void:
	var span := half_extent * 2.0
	var cy := height * 0.5 - 1.0
	var top_y := cy + height * 0.5
	var inner := half_extent - thickness * 0.5

	# 4 exact-collision alabaster stadium containment walls
	_b.add_box(Vector3(0.0, cy, half_extent), Vector3(span, height, thickness), "concrete", true, true)
	_b.add_box(Vector3(0.0, cy, -half_extent), Vector3(span, height, thickness), "concrete", true, true)
	_b.add_box(Vector3(-half_extent, cy, 0.0), Vector3(thickness, height, span), "concrete", true, true)
	_b.add_box(Vector3(half_extent, cy, 0.0), Vector3(thickness, height, span), "concrete", true, true)

	# Upper frosted skylight glazing band, white cornice crown & disciplined brand ribbon
	for s: float in [-1.0, 1.0]:
		_add_perimeter_wall_trim(s, inner, span, top_y, thickness, true, "accent_red" if s < 0.0 else "accent_gold")
		_add_perimeter_wall_trim(s, inner, span, top_y, thickness, false, "accent_gold" if s < 0.0 else "accent_red")

	# Rhythmic sleek charcoal architectural pilasters every 13m
	for i in range(-52, 53, 13):
		var fi := float(i)
		for s: float in [-1.0, 1.0]:
			_b.add_box(Vector3(fi, 9.4, s * (inner - 0.28)), Vector3(0.55, 18.8, 0.48), "dark_steel", false, true)
			_b.add_box(Vector3(fi, 9.4, s * (inner - 0.53)), Vector3(0.16, 18.2, 0.06), "trim_metal", false, false)
			_b.add_box(Vector3(s * (inner - 0.28), 9.4, fi), Vector3(0.48, 18.8, 0.55), "dark_steel", false, true)
			_b.add_box(Vector3(s * (inner - 0.53), 9.4, fi), Vector3(0.06, 18.2, 0.16), "trim_metal", false, false)

	# 4 sculptural modern stadium corner pylons
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var px := sx * (inner - 0.4)
			var pz := sz * (inner - 0.4)
			_b.add_chamfered_box(Vector3(px, top_y + 4.5, pz), Vector3(1.6, 9.0, 1.6), 0.16, "white_panel", false, false)
			_b.add_box(Vector3(px - sx * 0.82, top_y + 5.0, pz - sz * 0.82), Vector3(0.22, 7.6, 0.22), "accent_red" if sz < 0.0 else "accent_gold", false, false)
			_b.add_box(Vector3(px - sx * 0.9, top_y + 8.4, pz - sz * 0.9), Vector3(2.8, 0.55, 2.8), "dark_steel", false, false)

	_add_horizon_skyline()

func _add_perimeter_wall_trim(s: float, inner: float, span: float, top_y: float, thickness: float, along_x: bool, ribbon_mat: String) -> void:
	var c_in := s * (inner - 0.12)
	var rows := [
		[top_y - 0.35, s * inner, span, 0.72, thickness + 0.60, "white_panel", true],
		[0.42, c_in, span - 2.0, 0.84, 0.26, "dark_steel", false],
		[13.8, c_in, span - 2.0, 0.26, 0.28, "dark_steel", false],
		[17.5, c_in, span - 2.0, 0.26, 0.28, "dark_steel", false],
		[15.65, s * (inner - 0.06), span - 2.0, 3.40, 0.08, "skyline_dark", false],
		[15.65, s * (inner - 0.18), span - 2.0, 3.40, 0.06, "glass_skylight", false],
		[13.35, s * (inner - 0.16), span - 4.0, 0.22, 0.08, ribbon_mat, false],
	]
	for item in rows:
		var r: Array = item
		var p := Vector3(0.0, float(r[0]), float(r[1])) if along_x else Vector3(float(r[1]), float(r[0]), 0.0)
		var sz := Vector3(float(r[2]), float(r[3]), float(r[4])) if along_x else Vector3(float(r[4]), float(r[3]), float(r[2]))
		_b.add_box(p, sz, String(r[5]), false, bool(r[6]))

func add_skyline_skyscraper(
	base_pos: Vector3,
	width: float,
	depth: float,
	height: float,
	facade_mat: String = "skyline_tower",
	accent_mat: String = "",
	variant: int = 0
) -> void:
	# Multi-tier THE FINALS Seoul / Skyway Stadium skyscraper silhouette (strictly visual-only, collide = false)
	var v: int = posmod(variant, 4)
	var base_y := base_pos.y
	var h1 := height * (0.70 if height >= 24.0 else 0.76)
	var h2 := maxf(3.2, height - h1)
	var shoulder_y := base_y + h1
	var top_y := shoulder_y + h2
	var glow_mat := "soffit_light"
	if accent_mat == "accent_red" or accent_mat == "strip_red":
		glow_mat = "strip_red"
	elif accent_mat == "accent_gold" or accent_mat == "strip_gold":
		glow_mat = "strip_gold"
	elif accent_mat == "strip_cyan":
		glow_mat = "strip_cyan"

	# 1. Lower main curtain-wall shaft + recessed mid-tower sky-lobby mechanical shadow floor
	_b.add_box(Vector3(base_pos.x, base_y + h1 * 0.5, base_pos.z), Vector3(width, h1, depth), facade_mat, false, false)
	if h1 >= 14.0:
		var mech_y := base_y + h1 * 0.56
		var mech_h := clampf(height * 0.032, 0.9, 1.8)
		_b.add_box(Vector3(base_pos.x, mech_y, base_pos.z), Vector3(width + 0.14, mech_h, depth + 0.14), "dark_steel", false, false)
		_b.add_box(Vector3(base_pos.x, mech_y + mech_h * 0.5 + 0.12, base_pos.z), Vector3(width + 0.34, 0.24, depth + 0.34), "trim_metal", false, false)
		_b.add_box(Vector3(base_pos.x, mech_y - mech_h * 0.5 - 0.12, base_pos.z), Vector3(width + 0.34, 0.24, depth + 0.34), "trim_metal", false, false)

	# Shoulder setback terrace cornice collar + subtle hairline horizon light
	var collar_h := clampf(height * 0.015, 0.42, 0.85)
	_b.add_box(Vector3(base_pos.x, shoulder_y + collar_h * 0.35, base_pos.z), Vector3(width + 0.54, collar_h, depth + 0.54), "white_panel", false, false)
	_b.add_box(Vector3(base_pos.x, shoulder_y - 0.18, base_pos.z), Vector3(width + 0.30, 0.26, depth + 0.30), glow_mat, false, false)

	# 2. Stepped upper crown setback volume (asymmetrical architectural step on variants 1 & 3)
	var w2 := width * (0.76 if (v % 2) == 0 else 0.72)
	var d2 := depth * (0.76 if (v % 2) == 0 else 0.80)
	var off_x := 0.0
	if v == 1:
		off_x = (width - w2) * 0.26
	elif v == 3:
		off_x = -(width - w2) * 0.26
	var cx := base_pos.x + off_x
	var cz := base_pos.z

	_b.add_box(Vector3(cx, shoulder_y + h2 * 0.5, cz), Vector3(w2, h2, d2), facade_mat, false, false)
	_b.add_box(Vector3(cx, top_y + collar_h * 0.4, cz), Vector3(w2 + 0.48, collar_h * 1.05, d2 + 0.48), "white_panel", false, false)

	# Upper crown brand fascia + crisp glowing horizontal accent band
	var band_h := clampf(height * 0.022, 0.45, 1.10)
	var glow_h := clampf(height * 0.010, 0.22, 0.48)
	var fascia_mat := accent_mat if accent_mat != "" else "dark_steel"
	_b.add_box(Vector3(cx, top_y - band_h * 0.85, cz), Vector3(w2 + 0.36, band_h, d2 + 0.36), fascia_mat, false, false)
	_b.add_box(Vector3(cx, top_y - band_h * 1.60, cz), Vector3(w2 + 0.30, glow_h, d2 + 0.30), glow_mat, false, false)

	# 3. Rooftop mechanical penthouse volume
	var ph_w := w2 * 0.54
	var ph_d := d2 * 0.50
	var ph_h := clampf(height * 0.072, 1.7, 5.0)
	var ph_base_y := top_y + collar_h * 0.9
	_b.add_box(Vector3(cx, ph_base_y + ph_h * 0.5, cz), Vector3(ph_w, ph_h, ph_d), "dark_steel", false, false)
	_b.add_box(Vector3(cx, ph_base_y + ph_h + 0.22, cz), Vector3(ph_w + 0.36, 0.44, ph_d + 0.36), "white_panel", false, false)
	_b.add_box(Vector3(cx, ph_base_y + ph_h * 0.52, cz), Vector3(ph_w + 0.14, ph_h * 0.36, ph_d + 0.14), "steel", false, false)

	# 4. Architectural open rooftop crown trusses / cantilevered sky-frames (variants 0 & 2)
	if v == 0 or v == 2:
		var truss_h := ph_h + clampf(height * 0.055, 1.5, 3.8)
		var span_x := w2 * 0.42
		var pier_w := clampf(w2 * 0.08, 0.55, 1.35)
		var truss_top := ph_base_y + truss_h
		for sx: float in [-1.0, 1.0]:
			_b.add_box(Vector3(cx + sx * span_x, ph_base_y + truss_h * 0.5, cz), Vector3(pier_w, truss_h, pier_w * 1.15), "white_panel", false, false)
		_b.add_box(Vector3(cx, truss_top + 0.28, cz), Vector3(span_x * 2.0 + pier_w * 1.4, 0.58, pier_w * 1.25), "dark_steel", false, false)
		_b.add_box(Vector3(cx, truss_top + 0.66, cz), Vector3(span_x * 1.9, 0.24, pier_w * 0.55), glow_mat, false, false)
		var beam_t := Vector2(clampf(pier_w * 0.32, 0.16, 0.38), clampf(pier_w * 0.32, 0.16, 0.38))
		_b.add_beam_between(Vector3(cx - span_x, ph_base_y + 0.4, cz), Vector3(cx, truss_top, cz), beam_t, "trim_metal", false)
		_b.add_beam_between(Vector3(cx + span_x, ph_base_y + 0.4, cz), Vector3(cx, truss_top, cz), beam_t, "trim_metal", false)

	# 5. Tapered rooftop broadcast spire / twin antennas with glowing aviation beacon
	if v != 2 or height >= 28.0:
		var sp_x := cx + ph_w * (0.24 if (v % 2) == 0 else -0.22)
		var sp_z := cz - ph_d * 0.16
		var sp_y := ph_base_y + ph_h + 0.44
		var sp_h := clampf(height * 0.18, 4.2, 14.5)
		var sp_r := clampf(width * 0.014, 0.13, 0.26)
		var mid_y := sp_y + sp_h * 0.45
		var tip_y := sp_y + sp_h
		_b.add_cylinder_between(Vector3(sp_x, sp_y, sp_z), Vector3(sp_x, mid_y, sp_z), sp_r, "dark_steel", false)
		_b.add_cylinder_between(Vector3(sp_x, mid_y, sp_z), Vector3(sp_x, tip_y, sp_z), sp_r * 0.48, "trim_metal", false)
		_b.add_box(Vector3(sp_x, sp_y + sp_h * 0.62, sp_z), Vector3(sp_r * 9.0, 0.18, 0.18), "trim_metal", false, false)
		_b.add_box(Vector3(sp_x, sp_y + sp_h * 0.80, sp_z), Vector3(0.18, 0.18, sp_r * 6.5), "trim_metal", false, false)
		var beacon_sz := clampf(sp_r * 2.2, 0.26, 0.52)
		_b.add_box(Vector3(sp_x, tip_y + beacon_sz * 0.5, sp_z), Vector3(beacon_sz, beacon_sz, beacon_sz), "strip_red" if glow_mat != "strip_gold" else "strip_gold", false, false)
		if v == 1:
			var aux_x := cx - ph_w * 0.28
			var aux_h := sp_h * 0.56
			_b.add_cylinder_between(Vector3(aux_x, sp_y, sp_z + ph_d * 0.22), Vector3(aux_x, sp_y + aux_h, sp_z + ph_d * 0.22), sp_r * 0.44, "trim_metal", false)

func _add_horizon_skyline() -> void:
	# Multi-tier THE FINALS Skyway Stadium / Seoul metropolitan horizon outside walls (visual-only)
	var towers := [
		[Vector3(-76.0, 22.0, -112.0), Vector3(20.0, 56.0, 18.0), "skyline_tower", "accent_red"],
		[Vector3(-44.0, 32.0, -126.0), Vector3(22.0, 76.0, 20.0), "skyline_tower", ""],
		[Vector3(-12.0, 38.0, -138.0), Vector3(24.0, 92.0, 22.0), "skyline_dark", "accent_gold"],
		[Vector3(24.0, 30.0, -124.0), Vector3(22.0, 74.0, 20.0), "skyline_tower", "accent_red"],
		[Vector3(58.0, 26.0, -116.0), Vector3(20.0, 64.0, 18.0), "skyline_tower", ""],
		[Vector3(90.0, 20.0, -106.0), Vector3(18.0, 52.0, 18.0), "skyline_dark", "strip_cyan"],
		[Vector3(-118.0, 26.0, -56.0), Vector3(20.0, 66.0, 24.0), "skyline_tower", "accent_gold"],
		[Vector3(-126.0, 34.0, -12.0), Vector3(22.0, 82.0, 22.0), "skyline_dark", "strip_cyan"],
		[Vector3(-114.0, 22.0, 36.0), Vector3(20.0, 56.0, 22.0), "skyline_tower", "accent_red"],
		[Vector3(-106.0, 18.0, 84.0), Vector3(22.0, 48.0, 20.0), "skyline_tower", ""],
		[Vector3(118.0, 28.0, -58.0), Vector3(20.0, 70.0, 22.0), "skyline_tower", "accent_red"],
		[Vector3(128.0, 36.0, -6.0), Vector3(22.0, 86.0, 24.0), "skyline_dark", "accent_gold"],
		[Vector3(114.0, 24.0, 44.0), Vector3(20.0, 60.0, 22.0), "skyline_tower", ""],
		[Vector3(104.0, 19.0, 88.0), Vector3(20.0, 50.0, 20.0), "skyline_tower", ""],
		[Vector3(-56.0, 24.0, 118.0), Vector3(22.0, 60.0, 20.0), "skyline_tower", ""],
		[Vector3(-10.0, 31.0, 130.0), Vector3(24.0, 76.0, 20.0), "skyline_dark", "accent_red"],
		[Vector3(44.0, 26.0, 122.0), Vector3(22.0, 66.0, 20.0), "skyline_tower", "accent_gold"],
	]
	for idx in towers.size():
		var t: Array = towers[idx]
		var p: Vector3 = t[0]
		var sz: Vector3 = t[1]
		var base_pos := Vector3(p.x, p.y - sz.y * 0.5, p.z)
		add_skyline_skyscraper(base_pos, sz.x, sz.z, sz.y, String(t[2]), String(t[3]), idx)
