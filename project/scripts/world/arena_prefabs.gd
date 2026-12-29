class_name ArenaPrefabs
extends "res://scripts/world/prefabs/parkour_prefabs.gd"

var _skyline := preload("res://scripts/world/prefabs/skyline_prefabs.gd").new()

func setup(batcher: MeshBatcher) -> void:
	super.setup(batcher)
	_skyline.setup(batcher)

func add_clean_building(pos: Vector3, size: Vector3, mat_key: String, accent_key: String = "", opts: Dictionary = {}) -> void:
	# Exact gameplay collision + chamfered architectural volume
	_b.add_chamfered_box(pos, size, 0.14, mat_key, true, true)
	var h := size * 0.5
	var base_y := pos.y - h.y
	var top_y := pos.y + h.y

	# Recessed charcoal architectural base plinth + floor curb highlight + 5m floor-line reveal bands
	var plinth_h := minf(0.42, size.y * 0.14)
	_b.add_box(Vector3(pos.x, base_y + 0.03, pos.z), Vector3(size.x + 0.24, 0.06, size.z + 0.24), "trim_metal", false, false)
	_b.add_box(Vector3(pos.x, base_y + plinth_h * 0.5, pos.z), Vector3(size.x + 0.12, plinth_h, size.z + 0.12), "dark_steel", false, true)

	# Sleek vertical dark-titanium corner guard ribs framing the chamfered corners (visual-only)
	var rib_h := maxf(0.6, size.y - plinth_h - 0.34)
	var rib_y := base_y + plinth_h + rib_h * 0.5
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_b.add_box(Vector3(pos.x + sx * (h.x - 0.05), rib_y, pos.z + sz * (h.z - 0.05)), Vector3(0.18, rib_h, 0.18), "dark_steel", false, false)

	var band_y := base_y + 5.0
	while band_y < top_y - 1.2:
		_b.add_box(Vector3(pos.x, band_y, pos.z), Vector3(size.x + 0.10, 0.18, size.z + 0.10), "dark_steel", false, false)
		_b.add_box(Vector3(pos.x, band_y + 0.11, pos.z), Vector3(size.x + 0.14, 0.05, size.z + 0.14), "trim_metal", false, false)
		band_y += 5.0

	# Cantilevered white parapet cornice + brushed aluminum cap trim + clean brand accent rim
	_b.add_chamfered_box(Vector3(pos.x, top_y - 0.14, pos.z), Vector3(size.x + 0.28, 0.28, size.z + 0.28), 0.06, "white_panel", false, true)
	_b.add_box(Vector3(pos.x, top_y - 0.015, pos.z), Vector3(size.x + 0.18, 0.045, size.z + 0.18), "trim_metal", false, false)
	_b.add_box(Vector3(pos.x, top_y - 0.32, pos.z), Vector3(size.x + 0.14, 0.09, size.z + 0.14), "dark_steel", false, false)
	if accent_key != "":
		_add_edge_accent_rim(pos, size, top_y - 0.04, 0.15, accent_key)

	# Frosted-glass & charcoal rooftop balustrades (wide open parkour jump gaps)
	_add_perimeter_rails(pos, size, top_y, opts.get("rail_sides", []), 1.04, float(opts.get("rail_gap", 4.0)))

	# Minimalist THE FINALS rooftop sky-frame arch & tapered broadcast spire
	if opts.get("add_sky_crown", false):
		var corner: Vector2 = opts.get("crown_corner", Vector2(1.0, -1.0))
		var rx := pos.x + corner.x * (h.x - 1.35)
		var rz := pos.z + corner.y * (h.z - 1.35)
		_b.add_box(Vector3(rx - 0.85, top_y + 1.35, rz), Vector3(0.18, 2.70, 0.24), "white_panel", false, true)
		_b.add_box(Vector3(rx + 0.85, top_y + 1.35, rz), Vector3(0.18, 2.70, 0.24), "white_panel", false, true)
		_b.add_box(Vector3(rx, top_y + 2.66, rz), Vector3(2.05, 0.22, 0.30), "dark_steel", false, true)
		_b.add_box(Vector3(rx, top_y + 2.81, rz), Vector3(1.80, 0.08, 0.14), accent_key if accent_key != "" else "accent_red", false, false)

		var sx := pos.x + corner.x * (h.x - 0.48)
		var sz := pos.z + corner.y * (h.z - 0.48)
		_b.add_cylinder_between(Vector3(sx, top_y, sz), Vector3(sx, top_y + 5.2, sz), 0.048, "dark_steel", false)
		_b.add_box(Vector3(sx, top_y + 3.6, sz), Vector3(0.95, 0.05, 0.05), "trim_metal", false, false)
		_b.add_box(Vector3(sx, top_y + 5.26, sz), Vector3(0.14, 0.14, 0.14), "strip_red", false, false)

func _add_edge_accent_rim(pos: Vector3, size: Vector3, y: float, outset: float, accent_key: String) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	_b.add_box(Vector3(pos.x, y, pos.z + hz + outset), Vector3(size.x + 0.20, 0.09, 0.05), accent_key, false, false)
	_b.add_box(Vector3(pos.x, y, pos.z - hz - outset), Vector3(size.x + 0.20, 0.09, 0.05), accent_key, false, false)
	_b.add_box(Vector3(pos.x + hx + outset, y, pos.z), Vector3(0.05, 0.09, size.z + 0.20), accent_key, false, false)
	_b.add_box(Vector3(pos.x - hx - outset, y, pos.z), Vector3(0.05, 0.09, size.z + 0.20), accent_key, false, false)

func add_stadium_perimeter_and_skyline(half_extent: float = 65.0, height: float = 20.0, thickness: float = 2.0) -> void:
	_skyline.add_stadium_perimeter_and_skyline(half_extent,height,thickness)

func add_skyline_skyscraper(
	base_pos: Vector3,
	width: float,
	depth: float,
	height: float,
	facade_mat: String = "skyline_tower",
	accent_mat: String = "",
	variant: int = 0
) -> void:
	_skyline.add_skyline_skyscraper(base_pos,width,depth,height,facade_mat,accent_mat,variant)

func add_architectural_pier(pos: Vector3, size: Vector3, mat_key: String = "dark_steel") -> void:
	# Exact original support column collision + clean tapered architectural V-struts
	_b.add_chamfered_box(pos, size, 0.12, mat_key, true, true)
	var h := size * 0.5
	var top_y := pos.y + h.y
	_b.add_chamfered_box(Vector3(pos.x, pos.y - h.y + 0.30, pos.z), Vector3(size.x + 0.72, 0.60, size.z + 0.72), 0.08, "white_panel", false, true)
	var flare_drop := minf(2.4, size.y * 0.45)
	for sx: float in [-1.0, 1.0]:
		_b.add_beam_between(Vector3(pos.x + sx * h.x, top_y - flare_drop, pos.z), Vector3(pos.x + sx * (h.x + 2.4), top_y + 0.08, pos.z), Vector2(0.24, 0.24), "dark_steel", true)
	for sz: float in [-1.0, 1.0]:
		_b.add_beam_between(Vector3(pos.x, top_y - flare_drop, pos.z + sz * h.z), Vector3(pos.x, top_y + 0.08, pos.z + sz * (h.z + 2.4)), Vector2(0.24, 0.24), "dark_steel", true)

func add_athletic_court_markings() -> void:
	# Clean THE FINALS / Olympic athletic range court slabs & crisp lane markings (ZERO rust!)
	var pads := [
		[Vector3(0.0, 0.008, 16.0), Vector3(13.5, 0.016, 8.8)],
		[Vector3(0.0, 0.008, 2.5), Vector3(17.5, 0.016, 13.5)],
		[Vector3(-34.0, 0.008, -9.0), Vector3(10.8, 0.016, 22.0)],
		[Vector3(0.0, 0.008, -33.0), Vector3(13.4, 0.016, 35.0)],
		[Vector3(34.0, 0.008, -5.0), Vector3(24.0, 0.016, 26.0)],
	]
	for item in pads:
		var p: Array = item
		_b.add_box(p[0] as Vector3, p[1] as Vector3, "plaza_pad", false, false)

	_b.add_box(Vector3(0.0, 0.018, 12.0), Vector3(13.4, 0.010, 0.24), "paint_red", false, false)
	_b.add_box(Vector3(0.0, 0.018, 20.2), Vector3(13.4, 0.010, 0.16), "paint_white", false, false)
	for sx: float in [-6.6, 6.6]:
		_b.add_box(Vector3(sx, 0.018, 16.1), Vector3(0.16, 0.010, 8.4), "paint_white", false, false)
	for rz: float in [9.5, 5.0, -2.5]:
		_b.add_box(Vector3(0.0, 0.018, rz), Vector3(14.0, 0.008, 0.12), "paint_white", false, false)
	for sx: float in [-8.4, 8.4]:
		_b.add_box(Vector3(sx, 0.018, 2.5), Vector3(0.16, 0.008, 13.2), "paint_slate", false, false)

	_b.add_box(Vector3(-34.0, 0.018, -9.0), Vector3(0.24, 0.008, 20.0), "paint_gold", false, false)
	for sx: float in [-38.1, -29.9]:
		_b.add_box(Vector3(sx, 0.018, -9.0), Vector3(0.14, 0.008, 20.8), "paint_white", false, false)
	_b.add_box(Vector3(0.0, 0.018, -33.0), Vector3(0.22, 0.008, 32.0), "paint_red", false, false)
