extends RefCounted

# 01 / MONDSTADT — High-Definition Official Genshin Impact Mondstadt City 3D Arena
# 1.65M-triangle full-detail medieval citadel split across 8 frustum-culled solid district chunks +
# 4 non-solid foliage/banner/water bands + 7 authentic animated windmills (3 giant + 4 turret) +
# 49 VRAM-compressed official textures + Floating Celestia + Cider Lake + Official 3D Teyvat Vista +
# Playable Main Stone Bridge + Physics-Verified Multi-Elevation AI Navigation.

const BOTH := [-1.0, 1.0]
const CHUNK_COUNT := 8
const DECOR_COUNT := 4
const WINDMILL_COUNT := 7

const CHUNK_DIR := "res://assets/world/mondstadt/chunks/"
const TEX_DIR := "res://assets/world/mondstadt/tex/"
const NAV_RES := preload("res://assets/world/mondstadt/mondstadt_nav.res")
const VISTA_MESH := preload("res://assets/world/mondstadt/mondstadt_vista.res")
const TERRAIN_TEX := [
	preload("res://assets/world/mondstadt/terrain_2_-1.png"),
	preload("res://assets/world/mondstadt/terrain_1_-1.png"),
	preload("res://assets/world/mondstadt/terrain_2_-2.png"),
	preload("res://assets/world/mondstadt/terrain_1_-2.png"),
]
const CELESTIA_TEX := preload("res://assets/world/mondstadt/tex/Area_Celestia_SkyIsland.webp")
const WALLTROUBLE_NORM := preload("res://assets/world/mondstadt/tex/Area_MdBuild_walltrouble_n.webp")

const HD_SHADER := preload("res://shaders/mondstadt_hd.gdshader")
const FOLIAGE_SHADER := preload("res://shaders/mondstadt_foliage.gdshader")
const FOUNTAIN_WATER_SHADER := preload("res://shaders/mondstadt_fountain_water.gdshader")
const WATER_SHADER := preload("res://shaders/cider_lake_water.gdshader")
const AMBIENT_SCRIPT := preload("res://scripts/world/maps/mondstadt_ambient.gd")
const ArenaTextures := preload("res://scripts/world/arena_texture_library.gd")

const FALLBACK_SPAWNS: Array[Vector3] = [
	Vector3(0.0, 0.08, 104.0),    # 0: Main Gate Boulevard
	Vector3(0.0, 3.80, 72.0),     # 1: Fountain Approach
	Vector3(24.0, 6.20, 52.0),    # 2: East Commercial Terrace
	Vector3(-30.0, 9.50, 42.0),   # 3: West Windmill Terrace
	Vector3(-36.0, 19.20, 12.0),  # 4: Knights of Favonius HQ Courtyard
	Vector3(0.0, 25.58, -12.0),   # 5: Barbatos Statue Plaza
	Vector3(0.0, 32.00, -62.0),   # 6: Favonius Cathedral Forecourt
]

# Surface class lookup tables (0=Stone, 1=Ground, 2=Roof, 3=Cathedral/Marble, 4=Wood/Props, 5=Windows, 6=Lamps, 7=Windmills)
const SURFACE_CLASS := {
	"Area_Mdcity_Ground13_Diffuse": 1,
	"Area_Mdcity_Ground14_Diffuse": 1,
	"Area_Mdcity_Ground15_Diffuse": 1,
	"Area_Mdcity_Brick01_Diffuse": 1,
	"Area_Mdcity_Brick05_Diffuse": 1,
	"Stages_Grass_Plane_01_T4_Diffuse": 1,
	"Area_MdBuild_House_Roof03_Diffuse": 2,
	"Area_MdBuild_House_Roof04_Diffuse": 2,
	"Area_MdBuild_House_Roof05_Diffuse": 2,
	"Area_MdBuild_Church05_Diffuse": 2,
	"Stages_MdQueen01_Diffuse": 3,
	"Area_MdBuild_Church01_Diffuse": 3,
	"Area_MdBuild_Church02_Diffuse": 3,
	"Area_MdBuild_Church03_Diffuse": 3,
	"Area_MdBuild_Church04_Diffuse": 3,
	"Area_MdBuild_Column01_Diffuse": 3,
	"Area_Mdbuild_Edge01_Diffuse": 3,
	"Stages_Wood_Pillar_01_T2_Diffuse": 4,
	"Area_Ly_Tree_Common_Lc_Bark_01_Diffuse": 4,
	"Area_MdProps_AngelShare_Item01A_Diffuse": 4,
	"Indoor_MdProps_AngelShare_Item02_Diffuse": 4,
	"Area_MdProps_Store15_Diffuse": 4,
	"Area_MdProps_Store27_Diffuse": 4,
	"Area_MdBuild_Sign01_Diffuse": 4,
	"Area_MdProps_Sign01_Diffuse_1": 4,
	"Mdcity_Gadget01_Diffuse": 4,
	"Mdcity_Gadget02_Diffuse": 4,
	"Area_MdProps_Gadget_Diffuse": 4,
	"Area_MdProps_Emblem01_Diffuse": 4,
	"Area_MdBuild_Window_A_Diffuse": 5,
	"Area_MdBuild_KnightHQ02_Assembly01_Diffuse": 5,
	"Area_MdProps_Lamp11_Diffuse": 6,
	"Area_MdProps_Lamp13_Diffuse": 6,
	"Item_Gear_AlchemyTable_Diffuse": 6,
	"Area_MdBuild_Windmill01_Diffuse": 7,
}

const ARCH_ALPHA_CUTOUT := {
	"Area_MdBuild_Sign01_Diffuse": true,
	"Area_MdProps_Store27_Diffuse": true,
}

const FOLIAGE_CFG := {
	# [alpha_scissor, cutoff, wind_strength, wind_speed, translucency]
	"Area_MdProps_Tree01_Diffuse": [true, 0.42, 0.055, 1.55, 0.36],
	"Stages_MdGrass28_Diffuse": [true, 0.40, 0.068, 1.85, 0.32],
	"Mdcity_Gadget03_Diffuse": [true, 0.42, 0.048, 1.75, 0.38],
	"Area_MdBuild_Flag_Diffuse": [false, 0.0, 0.046, 2.20, 0.14],
}

var b: MeshBatcher
var p: ArenaPrefabs
var _mat_cache: Dictionary = {}

func _init(batcher: MeshBatcher, prefabs: ArenaPrefabs) -> void:
	b = batcher
	p = prefabs

func build_mondstadt(parent: Node3D, grid: AStarGrid2D) -> Dictionary:
	var root := Node3D.new()
	root.name = "MondstadtWorld"
	parent.add_child(root)

	var ambient := AMBIENT_SCRIPT.new()
	ambient.name = "MondstadtAmbient"
	root.add_child(ambient)

	_build_city_chunks_and_colliders(root)
	_build_decor_bands(root)
	_build_official_windmills(root, ambient)
	_build_celestia_island(root, ambient)
	_build_teyvat_vista(root)
	_build_cider_lake_and_bounds(root)
	_build_main_bridge()
	_build_lantern_accents(root)

	return _build_navigation(grid)

func _get_material(key: String) -> Material:
	if _mat_cache.has(key):
		return _mat_cache[key] as Material

	if key == "water":
		var wmat := ShaderMaterial.new()
		wmat.shader = FOUNTAIN_WATER_SHADER
		_mat_cache[key] = wmat
		return wmat

	var tex := ResourceLoader.load(TEX_DIR + key + ".webp") as Texture2D

	if FOLIAGE_CFG.has(key):
		var cfg: Array = FOLIAGE_CFG[key]
		var fmat := ShaderMaterial.new()
		fmat.shader = FOLIAGE_SHADER
		fmat.set_shader_parameter(&"albedo_tex", tex)
		fmat.set_shader_parameter(&"use_alpha_scissor", bool(cfg[0]))
		fmat.set_shader_parameter(&"alpha_cutoff", float(cfg[1]))
		fmat.set_shader_parameter(&"wind_strength", float(cfg[2]))
		fmat.set_shader_parameter(&"wind_speed", float(cfg[3]))
		fmat.set_shader_parameter(&"translucency", float(cfg[4]))
		_mat_cache[key] = fmat
		return fmat

	var kind: int = int(SURFACE_CLASS.get(key, 0))
	var mat := ShaderMaterial.new()
	mat.shader = HD_SHADER
	mat.set_shader_parameter(&"albedo_tex", tex)
	mat.set_shader_parameter(&"surface_kind", kind)
	if kind == 1:
		mat.set_shader_parameter(&"detail_normal_tex", ArenaTextures.PLAZA_FLOOR[1])
		mat.set_shader_parameter(&"detail_arm_tex", ArenaTextures.PLAZA_FLOOR[2])
		mat.set_shader_parameter(&"uv_micro_scale", 0.28)
		mat.set_shader_parameter(&"micro_normal_strength", 0.30)
	else:
		mat.set_shader_parameter(&"detail_normal_tex", ArenaTextures.CONCRETE_PANEL[1])
		mat.set_shader_parameter(&"detail_arm_tex", ArenaTextures.CONCRETE_PANEL[2])
		mat.set_shader_parameter(&"uv_micro_scale", 0.34)
		mat.set_shader_parameter(&"micro_normal_strength", 0.24 if kind == 0 else 0.18)

	if key == "Area_MdBuild_WallTrouble":
		mat.set_shader_parameter(&"use_custom_normal", true)
		mat.set_shader_parameter(&"custom_normal_tex", WALLTROUBLE_NORM)
	if ARCH_ALPHA_CUTOUT.has(key):
		mat.set_shader_parameter(&"use_alpha_scissor", true)
		mat.set_shader_parameter(&"alpha_cutoff", 0.45)

	_mat_cache[key] = mat
	return mat

func _apply_mesh_materials(mi: MeshInstance3D, mesh: ArrayMesh) -> void:
	for si: int in mesh.get_surface_count():
		var sname := mesh.surface_get_name(si)
		mi.set_surface_override_material(si, _get_material(sname))

static var _trimesh_cache: Dictionary = {}

func _build_city_chunks_and_colliders(root: Node3D) -> void:
	var arch_root := Node3D.new()
	arch_root.name = "MondstadtArchitecture"
	root.add_child(arch_root)

	for ci: int in CHUNK_COUNT:
		var mesh := ResourceLoader.load(CHUNK_DIR + "chunk_%d.res" % ci) as ArrayMesh
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "CityChunk_%d" % ci
		mi.mesh = mesh
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_apply_mesh_materials(mi, mesh)
		arch_root.add_child(mi)

		var body := StaticBody3D.new()
		body.name = "CityCollider_%d" % ci
		body.collision_layer = 1
		body.collision_mask = 0
		body.set_meta("surface", "concrete")
		var cs := CollisionShape3D.new()
		var shape: Shape3D = _trimesh_cache.get(ci) as Shape3D
		if shape == null:
			shape = mesh.create_trimesh_shape()
			_trimesh_cache[ci] = shape
		cs.shape = shape
		body.add_child(cs)
		arch_root.add_child(body)

func _build_decor_bands(root: Node3D) -> void:
	var decor_root := Node3D.new()
	decor_root.name = "MondstadtFoliageAndWater"
	root.add_child(decor_root)

	for di: int in DECOR_COUNT:
		var mesh := ResourceLoader.load(CHUNK_DIR + "decor_%d.res" % di) as ArrayMesh
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "DecorBand_%d" % di
		mi.mesh = mesh
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_apply_mesh_materials(mi, mesh)
		decor_root.add_child(mi)

func _build_official_windmills(root: Node3D, ambient: Node3D) -> void:
	# All 7 authentic official Genshin Impact windmills (3 giant sails + 4 perimeter wall turret vanes)
	var mills_root := Node3D.new()
	mills_root.name = "MondstadtWindmills"
	root.add_child(mills_root)

	for i: int in WINDMILL_COUNT:
		var mesh := ResourceLoader.load(CHUNK_DIR + "windmill_%d.res" % i) as ArrayMesh
		if mesh == null:
			continue
		var pivot: Vector3 = mesh.get_meta("pivot", Vector3.ZERO)
		var axis: Vector3 = mesh.get_meta("axis", Vector3.UP)
		var speed: float = float(mesh.get_meta("speed", 0.34))

		var mi := MeshInstance3D.new()
		mi.name = "OfficialWindmill_%d" % i
		mi.mesh = mesh
		mi.position = pivot
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_apply_mesh_materials(mi, mesh)
		mills_root.add_child(mi)
		ambient.register_hub(mi, speed, axis)

func _build_celestia_island(root: Node3D, ambient: Node3D) -> void:
	# Iconic floating Celestia sky island visible high above Mondstadt's western horizon
	var quad := QuadMesh.new()
	quad.size = Vector2(210.0, 105.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = CELESTIA_TEX
	mat.albedo_color = Color(0.86, 0.92, 1.0, 0.90)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.disable_fog = true

	var mi := MeshInstance3D.new()
	mi.name = "CelestiaSkyIsland"
	mi.mesh = quad
	mi.material_override = mat
	mi.position = Vector3(-420.0, 290.0, -250.0)
	mi.look_at_from_position(mi.position, Vector3(0.0, 40.0, 0.0), Vector3.UP)
	mi.rotate_object_local(Vector3.UP, PI)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	ambient.register_celestia(mi)

func _build_teyvat_vista(root: Node3D) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "TeyvatVistaTerrain"
	mi.mesh = VISTA_MESH
	mi.position = Vector3(0.0, -1.6, 0.0)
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
	lake_mesh.size = Vector2(1440.0, 1440.0)
	lake_mesh.subdivide_width = 48
	lake_mesh.subdivide_depth = 48

	var lake_mat := ShaderMaterial.new()
	lake_mat.shader = WATER_SHADER

	var lake := MeshInstance3D.new()
	lake.name = "CiderLakeWater"
	lake.mesh = lake_mesh
	lake.material_override = lake_mat
	lake.position = Vector3(0.0, -2.15, 0.0)
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lake)

	# Solid shallow lakebed safety floor + distant perimeter bounds so players never fall into void
	b.add_box_collider(Vector3(0.0, -3.5, 0.0), Vector3(580.0, 1.4, 580.0))
	b.add_box_collider(Vector3(0.0, 65.0, -250.0), Vector3(560.0, 150.0, 4.0))
	b.add_box_collider(Vector3(0.0, 65.0, 245.0), Vector3(560.0, 150.0, 4.0))
	b.add_box_collider(Vector3(-250.0, 65.0, 0.0), Vector3(4.0, 150.0, 520.0))
	b.add_box_collider(Vector3(250.0, 65.0, 0.0), Vector3(4.0, 150.0, 520.0))

func _build_main_bridge() -> void:
	# Iconic Mondstadt Stone Bridge extending seamlessly straight out of the Main Gate (X=0, Z=114..206)
	const BX := 0.0
	const Z0 := 114.5
	const LEN := 92.0
	const W := 9.4
	const ZC := Z0 + LEN * 0.5

	# Cobblestone bridge deck flush with Main Gate entry (top at Y = -0.02m) + stone arch underside
	b.add_box(Vector3(BX, -0.47, ZC), Vector3(W, 0.90, LEN), "plaza_pad", true, false)
	b.add_box(Vector3(BX, -1.25, ZC), Vector3(W + 0.5, 0.66, LEN), "concrete", false, false)

	# Left & right medieval stone bridge parapets + coping ledges
	for side: float in BOTH:
		var px := BX + side * (W * 0.5 - 0.35)
		b.add_box(Vector3(px, 0.50, ZC), Vector3(0.70, 1.04, LEN), "concrete", true, false)
		b.add_box(Vector3(px, 1.08, ZC), Vector3(0.86, 0.14, LEN), "coping", false, false)

	for i: int in 6:
		var pz := Z0 + 6.0 + float(i) * 16.0
		# Heavy stone pier submerged deep into Cider Lake
		b.add_chamfered_box(Vector3(BX, -2.6, pz), Vector3(W + 1.5, 4.4, 3.3), 0.18, "concrete", true, false)
		for side: float in BOTH:
			var px := BX + side * (W * 0.5 - 0.35)
			b.add_chamfered_box(Vector3(px, 0.93, pz), Vector3(1.12, 1.90, 1.12), 0.10, "white_panel", true, false)
			b.add_box(Vector3(px, 2.53, pz), Vector3(0.14, 1.35, 0.14), "dark_steel", false, false)
			b.add_box(Vector3(px, 3.28, pz), Vector3(0.42, 0.44, 0.42), "strip_gold", false, false)
			b.add_box(Vector3(px, 3.56, pz), Vector3(0.56, 0.14, 0.56), "dark_steel", false, false)

	# Bridgehead arrival plaza on the Cider Lake south shore
	b.add_box(Vector3(BX, -0.47, Z0 + LEN + 8.0), Vector3(18.0, 0.90, 16.0), "plaza_pad", true, false)

func _build_lantern_accents(root: Node3D) -> void:
	# Shadowless warm Mondstadt street-lantern & plaza glow accents aligned to exact HD landmarks
	var lights: Array = [
		[Vector3(0.0, 4.8, 102.0), Color("ffe0a8"), 2.2, 26.0],    # Main Gate Plaza
		[Vector3(0.0, 8.2, 62.0), Color("ffd89c"), 2.4, 28.0],     # Fountain Plaza
		[Vector3(6.0, 16.5, 22.0), Color("ffe3b0"), 2.0, 26.0],    # Mid Market Terrace
		[Vector3(-36.0, 23.5, 12.0), Color("ffe4b5"), 2.2, 28.0],  # Knights of Favonius HQ
		[Vector3(0.0, 32.0, -27.0), Color("d6f6ff"), 2.8, 38.0],   # Barbatos Statue Anemo Aura
		[Vector3(0.0, 38.5, -64.0), Color("fff0cc"), 2.6, 34.0],   # Cathedral Forecourt
		[Vector3(0.0, 5.2, 158.0), Color("ffd99e"), 2.0, 30.0],    # Main Stone Bridge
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
	var ox: float = float(NAV_RES.get_meta("nav_origin_x", -74.0))
	var oz: float = float(NAV_RES.get_meta("nav_origin_z", -136.0))
	var cell: float = float(NAV_RES.get_meta("nav_cell", 2.0))
	var nx: int = int(NAV_RES.get_meta("nav_nx", 69))
	var nz: int = int(NAV_RES.get_meta("nav_nz", 130))
	var mask: String = String(NAV_RES.get_meta("nav_mask", ""))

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
	var meta_spawns: Variant = NAV_RES.get_meta("spawns", FALLBACK_SPAWNS)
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
		"spawn_yaw": 0.0, # Main Gate (0, 0.08, 104) faces straight North (-Z) up toward Fountain, Barbatos & Cathedral!
	}

static func get_landmark_name(pos: Vector3) -> String:
	if pos.z > 115.0:
		return "果酒湖大桥"
	if pos.y > 46.0:
		return "教堂尖顶 / 高空风轨"
	if pos.z < -56.0:
		return "西风大教堂"
	if pos.z >= -56.0 and pos.z <= -6.0 and absf(pos.x) < 34.0 and pos.y > 21.0:
		return "风神像广场"
	if pos.x < -16.0 and pos.z >= -10.0 and pos.z <= 42.0 and pos.y > 14.0:
		return "西风骑士团"
	if pos.z >= 88.0:
		return "正门广场"
	if absf(pos.x) <= 22.0 and pos.z >= 44.0 and pos.z < 88.0:
		return "喷泉广场"
	return "商业街区"
