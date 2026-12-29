extends "res://scripts/world/maps/circuit_layout_base.gd"

# 11 / MONDSTADT — Official Genshin Impact Mondstadt City 3D Arena (170m x 232m)
# Multi-elevation medieval citadel + Cider Lake + Official Teyvat Horizon Vista +
# Playable Main Stone Bridge + 3 Animated Windmills + Verified Multi-Elevation AI Nav.

const CITY_MESH := preload("res://assets/world/mondstadt/mondstadt_city.res")
const CITY_TEX := preload("res://assets/world/mondstadt/mondstadt_city_diffuse.png")
const VISTA_MESH := preload("res://assets/world/mondstadt/mondstadt_vista.res")
const TERRAIN_TEX := [
	preload("res://assets/world/mondstadt/terrain_2_-1.png"),
	preload("res://assets/world/mondstadt/terrain_1_-1.png"),
	preload("res://assets/world/mondstadt/terrain_2_-2.png"),
	preload("res://assets/world/mondstadt/terrain_1_-2.png"),
]
const CITY_SHADER := preload("res://shaders/mondstadt_city.gdshader")
const WATER_SHADER := preload("res://shaders/cider_lake_water.gdshader")
const AMBIENT_SCRIPT := preload("res://scripts/world/maps/mondstadt_ambient.gd")
const ArenaTextures := preload("res://scripts/world/arena_texture_library.gd")

const FALLBACK_SPAWNS: Array[Vector3] = [
	Vector3(-20.0, 0.08, 90.0),   # 0: Main Gate Plaza (faces up toward Statue & Cathedral)
	Vector3(-9.0, 3.86, 56.0),    # 1: Fountain Plaza
	Vector3(32.0, 9.55, 34.0),    # 2: West Residential Terrace
	Vector3(4.0, 13.11, 22.0),    # 3: Mid Market Crossroad
	Vector3(42.0, 25.81, -26.0),  # 4: Barbatos Statue Plaza
	Vector3(46.0, 31.25, -58.0),  # 5: Favonius Cathedral Forecourt
]

func build_mondstadt(parent: Node3D, grid: AStarGrid2D) -> Dictionary:
	var root := Node3D.new()
	root.name = "MondstadtWorld"
	parent.add_child(root)

	_build_city_mesh_and_collider(root)
	_build_teyvat_vista(root)
	_build_cider_lake_and_bounds(root)
	_build_main_bridge()
	_build_windmills(root)
	_build_lantern_accents(root)

	var nav_info := _build_navigation(grid)
	return nav_info

func _build_city_mesh_and_collider(root: Node3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = CITY_SHADER
	mat.set_shader_parameter(&"albedo_tex", CITY_TEX)
	mat.set_shader_parameter(&"wall_normal_tex", ArenaTextures.CONCRETE_PANEL[1])
	mat.set_shader_parameter(&"wall_arm_tex", ArenaTextures.CONCRETE_PANEL[2])
	mat.set_shader_parameter(&"floor_normal_tex", ArenaTextures.PLAZA_FLOOR[1])
	mat.set_shader_parameter(&"floor_arm_tex", ArenaTextures.PLAZA_FLOOR[2])

	var mi := MeshInstance3D.new()
	mi.name = "MondstadtCityMesh"
	mi.mesh = CITY_MESH
	mi.material_override = mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi)

	var body := StaticBody3D.new()
	body.name = "MondstadtCityCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", "concrete")
	var shape_node := CollisionShape3D.new()
	shape_node.shape = CITY_MESH.create_trimesh_shape()
	body.add_child(shape_node)
	root.add_child(body)

func _build_teyvat_vista(root: Node3D) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "TeyvatVistaTerrain"
	mi.mesh = VISTA_MESH
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s: int in mini(VISTA_MESH.get_surface_count(), TERRAIN_TEX.size()):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = TERRAIN_TEX[s]
		mat.albedo_color = Color(1.06, 1.08, 1.04)
		mat.roughness = 0.94
		mat.metallic = 0.0
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mi.set_surface_override_material(s, mat)
	root.add_child(mi)

func _build_cider_lake_and_bounds(root: Node3D) -> void:
	var lake_mesh := PlaneMesh.new()
	lake_mesh.size = Vector2(1280.0, 1280.0)
	lake_mesh.subdivide_width = 48
	lake_mesh.subdivide_depth = 48

	var lake_mat := ShaderMaterial.new()
	lake_mat.shader = WATER_SHADER

	var lake := MeshInstance3D.new()
	lake.name = "CiderLakeWater"
	lake.mesh = lake_mesh
	lake.material_override = lake_mat
	lake.position = Vector3(0.0, -0.78, 0.0)
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lake)

	# Solid shallow lakebed safety floor + distant perimeter bounds so players never fall into void
	b.add_box_collider(Vector3(0.0, -2.1, 0.0), Vector3(540.0, 1.4, 540.0))
	b.add_box_collider(Vector3(0.0, 60.0, -240.0), Vector3(520.0, 140.0, 4.0))
	b.add_box_collider(Vector3(0.0, 60.0, 235.0), Vector3(520.0, 140.0, 4.0))
	b.add_box_collider(Vector3(-235.0, 60.0, 0.0), Vector3(4.0, 140.0, 500.0))
	b.add_box_collider(Vector3(235.0, 60.0, 0.0), Vector3(4.0, 140.0, 500.0))

func _build_main_bridge() -> void:
	# Iconic Mondstadt Stone Bridge extending across Cider Lake from the Main Gate (X=-20.5, Z=104..196)
	const BX := -20.5
	const Z0 := 105.0
	const LEN := 92.0
	const W := 9.2
	const ZC := Z0 + LEN * 0.5

	# Main cobblestone bridge deck + stone underside apron
	b.add_box(Vector3(BX, -0.45, ZC), Vector3(W, 0.90, LEN), "plaza_pad", true, false)
	b.add_box(Vector3(BX, -1.15, ZC), Vector3(W + 0.5, 0.60, LEN), "concrete", false, false)

	# Left & right stone bridge parapets + buttress piers rising out of Cider Lake
	for side: float in BOTH:
		var px := BX + side * (W * 0.5 - 0.35)
		b.add_box(Vector3(px, 0.52, ZC), Vector3(0.70, 1.04, LEN), "concrete", true, false)
		b.add_box(Vector3(px, 1.10, ZC), Vector3(0.86, 0.14, LEN), "coping", false, false)

	for i: int in 6:
		var pz := Z0 + 6.0 + float(i) * 16.0
		# Heavy stone pier submerged into Cider Lake
		b.add_chamfered_box(Vector3(BX, -2.2, pz), Vector3(W + 1.4, 3.6, 3.2), 0.18, "concrete", true, false)
		for side: float in BOTH:
			var px := BX + side * (W * 0.5 - 0.35)
			# Stone pillar pedestal + wrought-iron Mondstadt bridge lantern
			b.add_chamfered_box(Vector3(px, 0.95, pz), Vector3(1.12, 1.90, 1.12), 0.10, "white_panel", true, false)
			b.add_box(Vector3(px, 2.55, pz), Vector3(0.14, 1.35, 0.14), "dark_steel", false, false)
			b.add_box(Vector3(px, 3.30, pz), Vector3(0.42, 0.44, 0.42), "strip_gold", false, false)
			b.add_box(Vector3(px, 3.58, pz), Vector3(0.56, 0.14, 0.56), "dark_steel", false, false)

	# Bridgehead arrival plaza at far end of bridge over Cider Lake
	b.add_box(Vector3(BX, -0.45, Z0 + LEN + 8.0), Vector3(18.0, 0.90, 16.0), "plaza_pad", true, false)

func _build_windmills(root: Node3D) -> void:
	var ambient := AMBIENT_SCRIPT.new()
	ambient.name = "MondstadtWindmills"
	root.add_child(ambient)

	# 3 iconic rotating Mondstadt Windmill hubs mounted cleanly on the city's windmill towers
	var timber := StandardMaterial3D.new()
	timber.albedo_color = Color(0.38, 0.24, 0.15)
	timber.roughness = 0.85

	var sail_mat := StandardMaterial3D.new()
	sail_mat.albedo_color = Color(0.95, 0.91, 0.82)
	sail_mat.roughness = 0.78
	sail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.68, 0.24, 0.19)
	roof_mat.roughness = 0.74

	# [position, yaw_deg, blade_length, angular_speed]
	var specs: Array = [
		[Vector3(-8.6, 48.2, -21.6), 34.0, 10.8, 0.34],   # Knights HQ Grand Windmill
		[Vector3(48.5, 31.2, 20.3), -26.0, 8.6, -0.40],   # Upper West Terrace Windmill
		[Vector3(25.8, 22.8, 70.1), 16.0, 7.6, 0.38],     # Lower Town Windmill
	]

	var axle_mesh := CylinderMesh.new()
	axle_mesh.top_radius = 0.45
	axle_mesh.bottom_radius = 0.52
	axle_mesh.height = 2.6

	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.12
	cap_mesh.bottom_radius = 2.2
	cap_mesh.height = 2.4

	for idx: int in specs.size():
		var item: Array = specs[idx]
		var pos: Vector3 = item[0]
		var yaw_deg: float = float(item[1])
		var blen: float = float(item[2])
		var spd: float = float(item[3])

		var mount := Node3D.new()
		mount.name = "Windmill_%d" % idx
		mount.position = pos
		mount.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
		root.add_child(mount)

		# Small conical terracotta turret cap crowning the tower axle
		var cap := MeshInstance3D.new()
		cap.mesh = cap_mesh
		cap.material_override = roof_mat
		cap.position = Vector3(0.0, 1.1, 0.0)
		mount.add_child(cap)

		var hub := Node3D.new()
		hub.name = "SailHub"
		hub.position = Vector3(0.0, 0.0, 2.0)
		mount.add_child(hub)

		var axle := MeshInstance3D.new()
		axle.mesh = axle_mesh
		axle.material_override = timber
		axle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		axle.position = Vector3(0.0, 0.0, -0.6)
		hub.add_child(axle)

		var spar_mesh := BoxMesh.new()
		spar_mesh.size = Vector3(0.28, blen, 0.22)
		var cloth_mesh := BoxMesh.new()
		cloth_mesh.size = Vector3(1.55, blen * 0.78, 0.07)

		for k: int in 4:
			var arm := Node3D.new()
			arm.rotation_degrees = Vector3(0.0, 0.0, float(k) * 90.0 + 18.0)
			hub.add_child(arm)

			var spar := MeshInstance3D.new()
			spar.mesh = spar_mesh
			spar.material_override = timber
			spar.position = Vector3(0.0, blen * 0.5, 0.0)
			arm.add_child(spar)

			var cloth := MeshInstance3D.new()
			cloth.mesh = cloth_mesh
			cloth.material_override = sail_mat
			cloth.position = Vector3(0.88, blen * 0.56, 0.04)
			cloth.rotation_degrees = Vector3(0.0, 11.0, 0.0)
			arm.add_child(cloth)

		ambient.register_hub(hub, spd)

func _build_lantern_accents(root: Node3D) -> void:
	# Shadowless warm Mondstadt street-lantern & plaza glow accents
	var lights: Array = [
		[Vector3(-20.0, 4.8, 88.0), Color("ffe0a8"), 2.2, 26.0],   # Main Gate Plaza
		[Vector3(-9.0, 8.2, 56.0), Color("ffd89c"), 2.4, 28.0],    # Fountain Plaza
		[Vector3(4.0, 17.5, 22.0), Color("ffe3b0"), 2.0, 26.0],    # Mid Market Terrace
		[Vector3(32.0, 31.0, -26.0), Color("d6f6ff"), 2.6, 36.0],  # Barbatos Statue Anemo Aura
		[Vector3(46.0, 36.5, -58.0), Color("fff0cc"), 2.5, 32.0],  # Cathedral Forecourt
		[Vector3(-20.5, 5.5, 148.0), Color("ffd99e"), 2.0, 30.0],  # Main Bridge
	]
	for i: int in lights.size():
		var item: Array = lights[i]
		var pl := OmniLight3D.new()
		pl.name = "MondstadtLantern_%d" % i
		pl.position = item[0] as Vector3
		pl.light_color = item[1] as Color
		pl.light_energy = float(item[2])
		pl.omni_range = float(item[3])
		pl.omni_attenuation = 1.2
		pl.shadow_enabled = false
		root.add_child(pl)

func _build_navigation(grid: AStarGrid2D) -> Dictionary:
	var ox: float = float(CITY_MESH.get_meta("nav_origin_x", -90.0))
	var oz: float = float(CITY_MESH.get_meta("nav_origin_z", -120.0))
	var cell: float = float(CITY_MESH.get_meta("nav_cell", 2.5))
	var nx: int = int(CITY_MESH.get_meta("nav_nx", 73))
	var nz: int = int(CITY_MESH.get_meta("nav_nz", 93))
	var mask: String = String(CITY_MESH.get_meta("nav_mask", ""))

	grid.clear()
	grid.region = Rect2i(0, 0, nx, nz)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()

	if mask.length() == nx * nz:
		for iz: int in nz:
			var row_off := iz * nx
			for ix: int in nx:
				if mask.unicode_at(row_off + ix) != 49: # '1'
					grid.set_point_solid(Vector2i(ix, iz), true)

	var spawns: Array[Vector3] = []
	var meta_spawns: Variant = CITY_MESH.get_meta("spawns", FALLBACK_SPAWNS)
	if meta_spawns is Array:
		for s in meta_spawns:
			if s is Vector3:
				spawns.append(s)
	if spawns.size() < 6:
		spawns = FALLBACK_SPAWNS.duplicate()

	return {
		"spawns": spawns,
		"nav_origin": Vector2(ox, oz),
		"nav_cell_size": cell,
		"nav_bounds": Rect2(ox, oz, float(nx - 1) * cell, float(nz - 1) * cell),
		"has_elevation": true,
		"engage_range": 68.0,
		"shot_range": 145.0,
		"spawn_yaw": -0.42, # Main Gate (-20, 0.08, 90) facing up toward Barbatos Statue & Cathedral!
	}

static func get_landmark_name(pos: Vector3) -> String:
	if pos.z > 104.0:
		return "果酒湖大桥"
	if pos.y > 42.0:
		return "教堂尖顶 / 高空风轨"
	if pos.z < -42.0:
		return "西风大教堂"
	if pos.x > 8.0 and pos.z >= -44.0 and pos.z <= -8.0 and pos.y > 20.0:
		return "风神像广场"
	if pos.x <= 4.0 and pos.z >= -28.0 and pos.z <= 12.0 and pos.y > 14.0:
		return "西风骑士团"
	if pos.z >= 74.0:
		return "正门广场"
	if pos.x >= -24.0 and pos.x <= 14.0 and pos.z >= 40.0 and pos.z < 74.0:
		return "喷泉广场"
	return "商业街区"
