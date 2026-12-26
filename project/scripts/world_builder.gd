class_name WorldBuilder
extends Node3D

# Builds the COD / Titanfall styled Tactical Parkour Proving Ground using real Poly Haven CC0
# PBR texture sets (Diffuse + Normal + ARM), 2K overcast industrial HDRI sky, and real CC0 3D military props!

var mats: Dictionary = {}
var zones: Array[Dictionary] = []

var _spark_pool: Array[Dictionary] = []
var _next_spark: int = 0
var _tracer_pool: Array[Dictionary] = []
var _next_tracer: int = 0
var _ring_pool: Array[Dictionary] = []
var _next_ring: int = 0
var _hole_pool: Array[MeshInstance3D] = []
var _next_hole: int = 0

var _spark_mat_amber: StandardMaterial3D
var _spark_mat_dust: StandardMaterial3D
var _ring_mat_cyan: StandardMaterial3D
var _ring_mat_amber: StandardMaterial3D
var _sign_font: Font
var _slam_preview_ring: MeshInstance3D

func build_all(sign_font: Font = null) -> StandardMaterial3D:
	_sign_font = sign_font
	_setup_environment()
	_load_pbr_materials()
	_build_arena()
	_place_military_props()
	_spawn_target_bots()
	_build_slam_preview()
	_build_vfx_pools()

	return mats["steel"] as StandardMaterial3D

func _build_vfx_pools() -> void:
	# 100% Pre-Allocated Zero-GC VFX Pools -> ZERO Vulkan shader/material stutter on gunshot!
	var spark_mesh := BoxMesh.new(); spark_mesh.size = Vector3(0.016, 0.016, 0.095)
	_spark_mat_amber = StandardMaterial3D.new()
	_spark_mat_amber.albedo_color = Color(1.0, 0.70, 0.24)
	_spark_mat_amber.emission_enabled = true; _spark_mat_amber.emission = Color(1.0, 0.65, 0.18); _spark_mat_amber.emission_energy_multiplier = 3.6
	_spark_mat_amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_spark_mat_dust = StandardMaterial3D.new()
	_spark_mat_dust.albedo_color = Color(0.84, 0.80, 0.74)
	_spark_mat_dust.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for i in 64:
		var mi := MeshInstance3D.new()
		mi.mesh = spark_mesh
		mi.material_override = _spark_mat_amber
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_spark_pool.append({"node": mi, "vel": Vector3.ZERO, "life": 0.0, "max_life": 0.32})

	var tr_mesh := BoxMesh.new()
	tr_mesh.size = Vector3(0.011, 0.011, 1.0)
	var tr_mat := ShaderMaterial.new()
	tr_mat.shader = preload("res://shaders/tracer.gdshader")

	for i in 32:
		var tmi := MeshInstance3D.new()
		tmi.mesh = tr_mesh
		tmi.material_override = tr_mat
		tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tmi.visible = false
		add_child(tmi)
		_tracer_pool.append({"node": tmi, "life": 0.0, "origin": Vector3.ZERO,
			"axis": Vector3.ZERO, "distance": 0.0, "flight": 0.0, "tail": 0.0})

	var hole_mesh := QuadMesh.new(); hole_mesh.size = Vector2(0.095, 0.095)
	var hole_mat := StandardMaterial3D.new()
	hole_mat.albedo_color = Color(0.05, 0.05, 0.06, 0.88)
	hole_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hole_mat.roughness = 0.95
	hole_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for i in 80:
		var hmi := MeshInstance3D.new()
		hmi.mesh = hole_mesh
		hmi.material_override = hole_mat
		hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hmi.visible = false
		add_child(hmi)
		_hole_pool.append(hmi)

	var ring_mesh := TorusMesh.new(); ring_mesh.inner_radius = 0.65; ring_mesh.outer_radius = 0.92; ring_mesh.rings = 24
	_ring_mat_cyan = StandardMaterial3D.new()
	_ring_mat_cyan.albedo_color = Color(0.22, 0.85, 1.0, 0.78); _ring_mat_cyan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat_cyan.emission_enabled = true; _ring_mat_cyan.emission = Color(0.22, 0.85, 1.0); _ring_mat_cyan.emission_energy_multiplier = 3.4
	_ring_mat_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_ring_mat_amber = StandardMaterial3D.new()
	_ring_mat_amber.albedo_color = Color(1.0, 0.60, 0.14, 0.82); _ring_mat_amber.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat_amber.emission_enabled = true; _ring_mat_amber.emission = Color(1.0, 0.60, 0.14); _ring_mat_amber.emission_energy_multiplier = 3.4
	_ring_mat_amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for i in 6:
		var rmi := MeshInstance3D.new()
		rmi.mesh = ring_mesh
		rmi.material_override = _ring_mat_cyan
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rmi.visible = false
		add_child(rmi)
		_ring_pool.append({"node": rmi, "life": 0.0, "max_life": 0.3, "max_scale": 3.0})

func _build_slam_preview() -> void:
	_slam_preview_ring = MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 1.65
	t.outer_radius = 1.85
	t.rings = 32
	_slam_preview_ring.mesh = t
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.60, 0.14, 0.68)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(1.0, 0.56, 0.10)
	m.emission_energy_multiplier = 2.6
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_slam_preview_ring.material_override = m
	_slam_preview_ring.scale = Vector3(1.0, 0.25, 1.0)
	_slam_preview_ring.visible = false
	add_child(_slam_preview_ring)

func set_slam_preview(show_ring: bool, world_pos: Vector3) -> void:
	if _slam_preview_ring == null:
		return
	_slam_preview_ring.visible = show_ring
	if show_ring:
		_slam_preview_ring.position = world_pos + Vector3(0.0, 0.06, 0.0)

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := PanoramaSkyMaterial.new()
	var hdri := load("res://assets/hdri/abandoned_slipway_2k.hdr") as Texture2D
	if hdri:
		sky_mat.panorama = hdri
		sky_mat.energy_multiplier = 0.92
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 1.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.24, 0.30, 0.37)
	env.fog_density = 0.0038
	env.fog_aerial_perspective = 0.45

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Crisp overcast tactical sun with real shadows
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.95, 0.88)
	sun.light_energy = 1.65
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 135.0
	sun.rotation_degrees = Vector3(-44.0, 38.0, 0.0)
	add_child(sun)

	# Zone tactical floodlights (subtle warm industrial accents)
	var floods := [
		[Vector3(0, 11, 14), Color(1.0, 0.72, 0.36), 3.2, 28.0],
		[Vector3(-34, 9, -8), Color(0.28, 0.80, 1.0), 3.5, 28.0],
		[Vector3(34, 16, -12), Color(1.0, 0.68, 0.30), 4.0, 32.0],
		[Vector3(0, 13, -34), Color(0.32, 0.82, 0.96), 3.5, 34.0],
	]
	for fl in floods:
		var pl := OmniLight3D.new()
		pl.position = fl[0]
		pl.light_color = fl[1]
		pl.light_energy = fl[2]
		pl.omni_range = fl[3]
		pl.shadow_enabled = false
		add_child(pl)

func _make_pbr_mat(tex_id: String, scale: float, tint: Color = Color.WHITE, metallic_mult: float = 0.0, rough_mult: float = 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var base := "res://assets/textures/%s/%s" % [tex_id, tex_id]
	var diff := load(base + "_Diffuse.jpg") as Texture2D
	var nor := load(base + "_nor_gl.jpg") as Texture2D
	var arm := load(base + "_arm.jpg") as Texture2D

	mat.albedo_color = tint
	if diff:
		mat.albedo_texture = diff
	if nor:
		mat.normal_enabled = true
		mat.normal_texture = nor
		mat.normal_scale = 1.15
	if arm:
		# Poly Haven ARM packing: R = AO, G = Roughness, B = Metallic
		mat.ao_enabled = true
		mat.ao_texture = arm
		mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.ao_light_affect = 0.55

		mat.roughness = rough_mult
		mat.roughness_texture = arm
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN

		if metallic_mult > 0.01:
			mat.metallic = metallic_mult
			mat.metallic_texture = arm
			mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	else:
		mat.roughness = rough_mult
		mat.metallic = metallic_mult

	# World-space triplanar mapping = ZERO stretched UVs on any box or ramp!
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(scale, scale, scale)
	return mat

func _load_pbr_materials() -> void:
	mats["floor"] = _make_pbr_mat("asphalt_05", 0.16, Color(0.36, 0.40, 0.46), 0.05, 0.86)
	mats["concrete"] = _make_pbr_mat("concrete_block_wall_02", 0.30, Color(0.84, 0.87, 0.90), 0.0, 0.95)
	mats["ramp"] = _make_pbr_mat("brushed_concrete_03", 0.28, Color(0.82, 0.88, 0.94), 0.0, 0.88)
	mats["steel"] = _make_pbr_mat("metal_plate_02", 0.35, Color(0.76, 0.82, 0.88), 0.82, 0.82)
	mats["wall_grip"] = _make_pbr_mat("corrugated_iron_02", 0.32, Color(0.74, 0.80, 0.88), 0.72, 0.85)
	mats["grate"] = _make_pbr_mat("metal_grate_rusty", 0.45, Color(0.85, 0.85, 0.88), 0.78, 0.85)

	var hazard := StandardMaterial3D.new()
	hazard.albedo_color = Color(0.95, 0.56, 0.08)
	hazard.emission_enabled = true
	hazard.emission = Color(0.92, 0.50, 0.05)
	hazard.emission_energy_multiplier = 0.75
	hazard.roughness = 0.45
	mats["hazard"] = hazard

	var strip_amber := StandardMaterial3D.new()
	strip_amber.albedo_color = Color(1.0, 0.65, 0.14)
	strip_amber.emission_enabled = true
	strip_amber.emission = Color(1.0, 0.58, 0.10)
	strip_amber.emission_energy_multiplier = 2.4
	mats["strip_amber"] = strip_amber

	var strip_cyan := StandardMaterial3D.new()
	strip_cyan.albedo_color = Color(0.24, 0.84, 1.0)
	strip_cyan.emission_enabled = true
	strip_cyan.emission = Color(0.22, 0.82, 1.0)
	strip_cyan.emission_energy_multiplier = 2.4
	mats["strip_cyan"] = strip_cyan

func _add_box(pos: Vector3, size: Vector3, mat_key: String = "concrete", collide: bool = true) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mats[mat_key]
	mi.position = pos
	add_child(mi)

	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.set_meta("surface", "metal" if mat_key in ["steel", "wall_grip", "grate"] else "concrete")
		sb.position = pos
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		add_child(sb)

func _add_ramp(center: Vector3, size: Vector3, rise_dir: String, mat_key: String = "ramp") -> void:
	# Exact wedge PrismMesh + ConvexPolygonShape3D for smooth high-speed sliding & running!
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var h := size.y

	# Build 6 vertices of wedge with base at y=0, top ridge at y=h
	var pts := PackedVector3Array()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Bottom corners
	var b00 := Vector3(-hx, 0, -hz)
	var b10 := Vector3(hx, 0, -hz)
	var b11 := Vector3(hx, 0, hz)
	var b01 := Vector3(-hx, 0, hz)

	var t0: Vector3
	var t1: Vector3
	var low0: Vector3
	var low1: Vector3

	if rise_dir == "+z":
		t0 = Vector3(-hx, h, hz); t1 = Vector3(hx, h, hz)
		low0 = b00; low1 = b10
		# Slope face
		_tri(st, low0, low1, t1); _tri(st, low0, t1, t0)
		# Back vertical wall (+z)
		_tri(st, b11, b01, t0); _tri(st, b11, t0, t1)
		# Side triangles
		_tri(st, b01, b00, t0)
		_tri(st, b10, b11, t1)
	elif rise_dir == "-z":
		t0 = Vector3(hx, h, -hz); t1 = Vector3(-hx, h, -hz)
		low0 = b11; low1 = b01
		_tri(st, low0, low1, t1); _tri(st, low0, t1, t0)
		_tri(st, b00, b10, t0); _tri(st, b00, t0, t1)
		_tri(st, b10, b11, t0)
		_tri(st, b01, b00, t1)
	elif rise_dir == "+x":
		t0 = Vector3(hx, h, hz); t1 = Vector3(hx, h, -hz)
		low0 = b01; low1 = b00
		_tri(st, low0, low1, t1); _tri(st, low0, t1, t0)
		_tri(st, b10, b11, t0); _tri(st, b10, t0, t1)
		_tri(st, b11, b01, t0)
		_tri(st, b00, b10, t1)
	else: # "-x"
		t0 = Vector3(-hx, h, -hz); t1 = Vector3(-hx, h, hz)
		low0 = b10; low1 = b11
		_tri(st, low0, low1, t1); _tri(st, low0, t1, t0)
		_tri(st, b01, b00, t0); _tri(st, b01, t0, t1)
		_tri(st, b00, b10, t0)
		_tri(st, b11, b01, t1)

	# Bottom quad
	_tri(st, b00, b01, b11); _tri(st, b00, b11, b10)
	st.generate_normals()

	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mats[mat_key]
	mi.position = center
	add_child(mi)

	pts.append_array([b00, b10, b11, b01, t0, t1])
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = center
	var cs := CollisionShape3D.new()
	var cv := ConvexPolygonShape3D.new()
	cv.points = pts
	cs.shape = cv
	sb.add_child(cs)
	add_child(sb)

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)

func _add_sign(pos: Vector3, rot_y_deg: float, title: String, subtitle: String, accent_key: String = "strip_amber") -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = rot_y_deg
	add_child(holder)

	var bg := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(5.6, 1.55, 0.14)
	bg.mesh = bm
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.07, 0.09, 0.12)
	dark.roughness = 0.5
	dark.metallic = 0.5
	bg.material_override = dark
	holder.add_child(bg)

	var bar := MeshInstance3D.new()
	var barm := BoxMesh.new(); barm.size = Vector3(0.18, 1.56, 0.18)
	bar.mesh = barm
	bar.material_override = mats[accent_key]
	bar.position = Vector3(-2.72, 0, 0.01)
	holder.add_child(bar)

	var l1 := Label3D.new()
	l1.text = title
	if _sign_font:
		l1.font = _sign_font
	l1.font_size = 56
	l1.pixel_size = 0.0068
	l1.modulate = Color(0.96, 0.98, 1.0)
	l1.position = Vector3(-2.42, 0.24, 0.10)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	holder.add_child(l1)

	var l2 := Label3D.new()
	l2.text = subtitle
	if _sign_font:
		l2.font = _sign_font
	l2.font_size = 34
	l2.pixel_size = 0.0068
	l2.modulate = Color(0.72, 0.80, 0.88)
	l2.position = Vector3(-2.42, -0.26, 0.10)
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	holder.add_child(l2)

func _build_arena() -> void:
	# Main asphalt military tarmac floor + high concrete perimeter containment walls
	_add_box(Vector3(0, -1.0, 0), Vector3(130, 2, 130), "floor")
	_add_box(Vector3(0, 9.0, 65), Vector3(130, 20, 2), "concrete")
	_add_box(Vector3(0, 9.0, -65), Vector3(130, 20, 2), "concrete")
	_add_box(Vector3(-65, 9.0, 0), Vector3(2, 20, 130), "concrete")
	_add_box(Vector3(65, 9.0, 0), Vector3(2, 20, 130), "concrete")

	# =========================================================================
	# SECTOR 01 (CENTER): SPAWN PLAZA & MELEE COMBAT / ANYTIME CANCEL PIT
	# =========================================================================
	zones.append({"name": "SECTOR 01 // 中央广场 & 近战打断训练区", "min_x": -16.0, "max_x": 16.0, "min_z": -6.0, "max_z": 34.0})
	_add_sign(Vector3(-11.0, 4.2, -3.5), 18.0, "01 // COMBAT & CANCEL PIT", "E 近战/下砸 · Alt滑铲 · Ctrl翻滚打断", "strip_amber")

	_add_box(Vector3(-6.2, 0.72, 4.0), Vector3(4.2, 1.44, 0.9), "steel")
	_add_box(Vector3(6.2, 0.72, 4.0), Vector3(4.2, 1.44, 0.9), "steel")
	_add_box(Vector3(0.0, 0.52, 0.0), Vector3(3.6, 1.04, 3.6), "concrete")
	_add_box(Vector3(0.0, 1.06, 0.0), Vector3(3.66, 0.06, 3.66), "strip_amber", false)

	# =========================================================================
	# SECTOR 02 (WEST): DOWNHILL RAMP & LOW-CLEARANCE SLIDE TUNNEL (Alt)
	# =========================================================================
	zones.append({"name": "SECTOR 02 // Alt 滑铲通道 & 斜坡动量赛道", "min_x": -58.0, "max_x": -16.0, "min_z": -28.0, "max_z": 32.0})
	_add_sign(Vector3(-24.0, 4.8, 17.0), 26.0, "02 // SLIDE & MOMENTUM", "Alt 高速滑铲穿梁 · Alt+Space 子弹跳", "strip_cyan")

	_add_box(Vector3(-34, 2.5, 24), Vector3(10, 5, 10), "concrete")
	_add_ramp(Vector3(-34, 0, 11), Vector3(8, 5, 16), "+z", "ramp")
	_add_ramp(Vector3(-23, 0, 24), Vector3(12, 5, 6), "-x", "ramp")

	# 3 Low-Clearance Armored Slide Beams (1.32m clearance -> forces Alt slide!)
	for gz in [-2.0, -9.0, -16.0]:
		_add_box(Vector3(-39.2, 2.2, gz), Vector3(1.6, 4.4, 2.2), "steel")
		_add_box(Vector3(-28.8, 2.2, gz), Vector3(1.6, 4.4, 2.2), "steel")
		_add_box(Vector3(-34.0, 2.88, gz), Vector3(12.0, 3.10, 2.2), "concrete")
		_add_box(Vector3(-34.0, 1.38, gz + 1.13), Vector3(8.8, 0.16, 0.08), "hazard", false)
		_add_box(Vector3(-34.0, 1.38, gz - 1.13), Vector3(8.8, 0.16, 0.08), "hazard", false)

	# Launch kicker ramp right after slide tunnel!
	_add_ramp(Vector3(-34, 0, -24.5), Vector3(8, 2.5, 7.5), "-z", "ramp")

	# =========================================================================
	# SECTOR 03 (NORTH): 36m PARALLEL WALL HOP & WALL LATCH CORRIDOR
	# =========================================================================
	zones.append({"name": "SECTOR 03 // 蹬墙跳 & 贴墙吸附长廊", "min_x": -18.0, "max_x": 18.0, "min_z": -60.0, "max_z": -10.0})
	_add_sign(Vector3(0.0, 6.2, -13.5), 0.0, "03 // WALL HOP & LATCH", "贴墙按住 Space 连蹬 · 右键贴墙悬停", "strip_amber")

	_add_box(Vector3(0, 1.5, -13), Vector3(12, 3, 5), "concrete")
	_add_ramp(Vector3(0, 0, -8), Vector3(6, 3, 5), "-z", "ramp")

	_add_box(Vector3(-7.6, 6.8, -33), Vector3(1.6, 13.6, 35), "wall_grip")
	_add_box(Vector3(7.6, 6.8, -33), Vector3(1.6, 13.6, 35), "wall_grip")
	_add_box(Vector3(-6.78, 13.2, -33), Vector3(0.08, 0.16, 35), "strip_amber", false)
	_add_box(Vector3(6.78, 13.2, -33), Vector3(0.08, 0.16, 35), "strip_amber", false)

	_add_box(Vector3(0, 4.6, -33), Vector3(4.4, 0.7, 4.4), "grate")
	_add_box(Vector3(0, 5.5, -54), Vector3(15, 11, 7.5), "concrete")
	_add_box(Vector3(0, 11.05, -50.25), Vector3(15, 0.14, 0.2), "strip_cyan", false)

	# =========================================================================
	# SECTOR 04 (EAST): BULLET JUMP VERTICAL TOWER & 24m VERTICAL CLIMB WALL
	# =========================================================================
	zones.append({"name": "SECTOR 04 // 子弹跳垂直塔 & 爬墙竖井", "min_x": 18.0, "max_x": 60.0, "min_z": -30.0, "max_z": 30.0})
	_add_sign(Vector3(24.0, 5.2, 16.0), -36.0, "04 // VERTICAL TOWER", "低头 Alt+Space 冲天跳 · 垂直连蹬登顶", "strip_cyan")

	_add_box(Vector3(28, 2.5, 8), Vector3(9.5, 5, 9.5), "concrete")
	_add_box(Vector3(28, 5.05, 8), Vector3(9.6, 0.08, 9.6), "strip_amber", false)

	_add_box(Vector3(38, 5.0, -4), Vector3(9.5, 10, 9.5), "concrete")
	_add_box(Vector3(38, 10.05, -4), Vector3(9.6, 0.08, 9.6), "strip_amber", false)

	_add_box(Vector3(27, 7.5, -16), Vector3(10, 15, 10), "concrete")
	_add_box(Vector3(27, 15.05, -16), Vector3(10.1, 0.08, 10.1), "strip_cyan", false)

	_add_box(Vector3(44, 10.5, -20), Vector3(12, 21, 10), "steel")
	_add_box(Vector3(44, 21.06, -20), Vector3(12.1, 0.10, 10.1), "strip_cyan", false)

	# Sheer 24m Vertical Wall-Hop Climb Wall + Rebound Chimney!
	_add_box(Vector3(51.5, 12, -2), Vector3(2, 24, 16), "wall_grip")
	_add_box(Vector3(45.5, 11.5, 4), Vector3(1.5, 23, 6), "wall_grip")

	# =========================================================================
	# SECTOR 05 (SOUTH): LONG-GAP MOMENTUM CHAINING SKY ISLANDS
	# =========================================================================
	zones.append({"name": "SECTOR 05 // 空中动量接力跳台", "min_x": -58.0, "max_x": 58.0, "min_z": 32.0, "max_z": 62.0})
	_add_sign(Vector3(14.0, 4.6, 35.0), 180.0, "05 // AIR CHAINING", "滑铲 → 子弹跳 → 二段跳 → 空滚 → 滑翔", "strip_amber")

	_add_box(Vector3(36, 5.5, 39), Vector3(10, 1.2, 10), "grate")
	_add_box(Vector3(12, 8.0, 47), Vector3(10, 1.2, 10), "grate")
	_add_box(Vector3(-14, 10.5, 45), Vector3(11, 1.2, 11), "grate")
	_add_box(Vector3(-38, 8.0, 43), Vector3(10, 1.2, 10), "grate")

	_add_box(Vector3(36, 2.5, 39), Vector3(2.4, 5.0, 2.4), "concrete")
	_add_box(Vector3(12, 3.7, 47), Vector3(2.4, 7.4, 2.4), "wall_grip")
	_add_box(Vector3(-14, 5.0, 45), Vector3(2.4, 10.0, 2.4), "wall_grip")
	_add_box(Vector3(-38, 3.7, 43), Vector3(2.4, 7.4, 2.4), "concrete")

func _place_military_props() -> void:
	# Instantiate real Poly Haven CC0 GLTF 3D military models with static collision!
	var barrier_scene := load("res://assets/models/concrete_road_barrier_02/concrete_road_barrier_02_1k.gltf") as PackedScene
	var crate_scene := load("res://assets/models/old_military_crate/old_military_crate_1k.gltf") as PackedScene
	var ammo_scene := load("res://assets/models/ammo_box/ammo_box_1k.gltf") as PackedScene
	var barrel_scene := load("res://assets/models/Barrel_01/Barrel_01_1k.gltf") as PackedScene
	var flood_scene := load("res://assets/models/flood_lights/flood_lights_1k.gltf") as PackedScene
	var barrel3_scene := load("res://assets/models/barrel_03/barrel_03_1k.gltf") as PackedScene
	var toolbox_scene := load("res://assets/models/metal_toolbox/metal_toolbox_1k.gltf") as PackedScene

	if flood_scene:
		for sp in [[Vector3(-14.0, 0, 14.0), -135.0], [Vector3(14.0, 0, 14.0), 135.0], [Vector3(-25.0, 0, 14.0), 180.0], [Vector3(24.0, 5.0, 11.5), -45.0]]:
			_spawn_prop(flood_scene, sp[0], sp[1], Vector3(0.6, 1.8, 0.6))

	if barrel3_scene:
		for sp in [[Vector3(-6.8, 0, 12.2), 20.0], [Vector3(7.4, 0, 12.6), -35.0], [Vector3(31.5, 5.0, 4.5), 10.0]]:
			_spawn_prop(barrel3_scene, sp[0], sp[1], Vector3(0.65, 0.94, 0.65))

	if toolbox_scene:
		for sp in [[Vector3(-9.5, 0, 10.6), 30.0], [Vector3(9.8, 0, 9.6), -15.0]]:
			_spawn_prop(toolbox_scene, sp[0], sp[1], Vector3(0.45, 0.30, 0.25))

	if barrier_scene:
		var barrier_spots := [
			[Vector3(-9.5, 0, 15.0), 15.0],
			[Vector3(9.5, 0, 15.0), -15.0],
			[Vector3(-14.5, 0, 2.0), 90.0],
			[Vector3(14.5, 0, 2.0), 90.0],
			[Vector3(-25.0, 0, -2.0), 0.0],
			[Vector3(0.0, 11.0, -51.2), 0.0],
		]
		for sp in barrier_spots:
			_spawn_prop(barrier_scene, sp[0], sp[1], Vector3(2.1, 0.92, 0.72))

	if crate_scene:
		var crate_spots := [
			[Vector3(-11.5, 0, 11.0), 22.0],
			[Vector3(11.8, 0, 10.2), -28.0],
			[Vector3(28.0, 5.0, 11.2), 10.0],
			[Vector3(-34.0, 5.0, 27.2), 0.0],
		]
		for sp in crate_spots:
			_spawn_prop(crate_scene, sp[0], sp[1], Vector3(1.1, 0.65, 0.75))

	if barrel_scene:
		var barrel_spots := [
			[Vector3(-8.2, 0, 6.2), 0.0],
			[Vector3(-7.4, 0, 5.5), 40.0],
			[Vector3(8.0, 0, 6.4), 15.0],
			[Vector3(-27.2, 0, -14.5), 25.0],
			[Vector3(35.0, 10.0, -7.2), 0.0],
		]
		for sp in barrel_spots:
			_spawn_prop(barrel_scene, sp[0], sp[1], Vector3(0.65, 0.94, 0.65))

	if ammo_scene:
		var ammo_spots := [
			[Vector3(-10.8, 0, 12.2), 45.0],
			[Vector3(10.6, 0, 11.6), -35.0],
			[Vector3(41.5, 21.0, -18.0), 15.0],
		]
		for sp in ammo_spots:
			_spawn_prop(ammo_scene, sp[0], sp[1], Vector3(0.5, 0.35, 0.35))

func _spawn_prop(scene: PackedScene, pos: Vector3, rot_y_deg: float, col_size: Vector3) -> void:
	var inst := scene.instantiate()
	inst.position = pos
	inst.rotation_degrees.y = rot_y_deg
	add_child(inst)

	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos + Vector3(0, col_size.y * 0.5, 0)
	sb.rotation_degrees.y = rot_y_deg
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = col_size
	cs.shape = bs
	sb.add_child(cs)
	add_child(sb)

func _spawn_target_bots() -> void:
	# Authentic HD Genshin Impact Character Models: Keqing (刻晴) & Nahida (纳西妲)!
	var keqing_scene := load("res://assets/genshin/keqing/keqing.glb") as PackedScene
	var nahida_scene := load("res://scenes/nahida.tscn") as PackedScene

	# 10 crisp HD characters (5 Keqing + 5 Nahida) — optimal smooth FPS on Intel UHD 770!
	# Format: [kind, position, patrol_axis, patrol_dist, patrol_speed]
	var specs := [
		["keqing", Vector3(-3.2, 0.0, 9.5), Vector3.ZERO, 0.0, 0.0],
		["nahida", Vector3(3.2, 0.0, 9.5), Vector3.ZERO, 0.0, 0.0],
		["keqing", Vector3(0.0, 0.0, 5.0), Vector3(1, 0, 0), 4.2, 2.8],    # Moving Keqing strafe lane!
		["nahida", Vector3(0.0, 0.0, -2.5), Vector3(1, 0, 0), 6.2, 3.4],   # Fast moving Nahida tracking lane!
		["keqing", Vector3(-34.0, 0.0, -5.5), Vector3.ZERO, 0.0, 0.0],
		["nahida", Vector3(-34.0, 0.0, -14.0), Vector3(1, 0, 0), 2.8, 2.4],
		["keqing", Vector3(0.0, 11.0, -54.0), Vector3(1, 0, 0), 4.2, 2.3], # Elevated Wall-Latch sniping lane!
		["nahida", Vector3(28.0, 5.0, 8.0), Vector3.ZERO, 0.0, 0.0],
		["keqing", Vector3(44.0, 21.0, -20.0), Vector3.ZERO, 0.0, 0.0],
		["nahida", Vector3(12.0, 8.6, 47.0), Vector3.ZERO, 0.0, 0.0],
	]
	for sp in specs:
		var kind: String = sp[0]
		var bot := TargetBot.new()
		bot.position = sp[1]
		bot.setup(kind, nahida_scene if kind == "nahida" else keqing_scene, _sign_font, sp[2], float(sp[3]), float(sp[4]))
		bot.add_to_group("target_bots")
		add_child(bot)

func spawn_bullet_hole(point: Vector3, normal: Vector3, _surface: String) -> void:
	var mi := _hole_pool[_next_hole]
	_next_hole = (_next_hole + 1) % _hole_pool.size()
	mi.position = point + normal * 0.012
	var up_ref := Vector3.UP if absf(normal.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	mi.look_at(point + normal * 2.0, up_ref, true)
	mi.rotate_object_local(Vector3.FORWARD, randf() * TAU)
	mi.visible = true

func get_zone_name(pos: Vector3) -> String:
	for z in zones:
		if pos.x >= z["min_x"] and pos.x <= z["max_x"] and pos.z >= z["min_z"] and pos.z <= z["max_z"]:
			return z["name"]
	return "PROVING GROUND // 外围通道"

# ==============================================================================
# ZERO-ALLOCATION POOLED 3D VFX
# ==============================================================================

func spawn_tracer(start_pos: Vector3, end_pos: Vector3) -> void:
	var dist := start_pos.distance_to(end_pos)
	if dist < 0.25:
		return
	var slot: Dictionary = _tracer_pool[_next_tracer]
	_next_tracer = (_next_tracer + 1) % _tracer_pool.size()
	var mi: MeshInstance3D = slot["node"]
	var axis := (end_pos - start_pos) / dist
	var flight := clampf(dist / 420.0, 0.045, 0.24)
	slot["origin"] = start_pos
	slot["axis"] = axis
	slot["distance"] = dist
	slot["flight"] = flight
	slot["tail"] = minf(0.025, 4.2 * flight / dist)
	slot["life"] = flight + float(slot["tail"])
	mi.transform = Transform3D(Basis.looking_at(axis, Vector3.RIGHT if absf(axis.y) > 0.98 else Vector3.UP), start_pos)
	mi.visible = true
	_advance_tracer(slot, minf(0.004, float(slot["tail"]) * 0.5))

func _advance_tracer(slot: Dictionary, dt: float) -> void:
	var mi: MeshInstance3D = slot["node"]
	var life := float(slot["life"]) - dt
	slot["life"] = life
	if life <= 0.0:
		mi.visible = false
		return
	var flight: float = slot["flight"]
	var tail: float = slot["tail"]
	var elapsed := flight + tail - life
	var speed := float(slot["distance"]) / flight
	var front := minf(elapsed, flight) * speed
	var back := maxf(elapsed - tail, 0.0) * speed
	var axis: Vector3 = slot["axis"]
	var start: Vector3 = slot["origin"]
	mi.position = start + axis * ((front + back) * 0.5)
	var width := minf(1.0, life / tail) * clampf(front * 0.32, 0.38, 2.5)
	mi.scale = Vector3(width, width, maxf(0.001, front - back))

func spawn_sparks(point: Vector3, normal: Vector3, count: int = 6, col: Color = Color(1.0, 0.68, 0.22)) -> void:
	var mat := _spark_mat_amber if col.r > 0.9 else _spark_mat_dust
	for i in count:
		var slot: Dictionary = _spark_pool[_next_spark]
		_next_spark = (_next_spark + 1) % _spark_pool.size()
		var mi: MeshInstance3D = slot["node"]
		mi.material_override = mat
		mi.position = point
		mi.scale = Vector3.ONE
		mi.visible = true
		slot["vel"] = normal * randf_range(2.4, 6.2) + Vector3(randf_range(-4.0, 4.0), randf_range(0.8, 4.6), randf_range(-4.0, 4.0))
		var lf := randf_range(0.20, 0.36)
		slot["life"] = lf
		slot["max_life"] = lf

func spawn_bullet_jump_ring(pos: Vector3, dir: Vector3) -> void:
	_spawn_ring(pos + Vector3(0.0, 0.65, 0.0), dir, false, 0.26, 3.0)

func spawn_slam_shockwave(pos: Vector3) -> void:
	_spawn_ring(pos + Vector3(0.0, 0.12, 0.0), Vector3.UP, true, 0.40, 6.6)
	spawn_sparks(pos + Vector3(0.0, 0.2, 0.0), Vector3.UP, 14, Color(1.0, 0.60, 0.14))

func _spawn_ring(pos: Vector3, axis: Vector3, is_amber: bool, duration: float, max_scale: float) -> void:
	var slot: Dictionary = _ring_pool[_next_ring]
	_next_ring = (_next_ring + 1) % _ring_pool.size()
	var mi: MeshInstance3D = slot["node"]
	mi.material_override = _ring_mat_amber if is_amber else _ring_mat_cyan
	mi.position = pos
	mi.rotation = Vector3.ZERO
	if absf(axis.dot(Vector3.UP)) < 0.96:
		mi.look_at(pos + axis, Vector3.UP)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	mi.scale = Vector3(0.5, 0.35, 0.5)
	mi.visible = true
	slot["life"] = duration
	slot["max_life"] = duration
	slot["max_scale"] = max_scale

func _process(dt: float) -> void:
	for p in _spark_pool:
		var life := float(p["life"])
		if life <= 0.0: continue
		life -= dt; p["life"] = life
		var node: MeshInstance3D = p["node"]
		if life <= 0.0: node.visible = false; continue
		var v: Vector3 = p["vel"]; v.y -= 18.0 * dt; p["vel"] = v
		node.position += v * dt
		if v.length_squared() > 0.001:
			node.basis = Basis.looking_at(v, Vector3.RIGHT if absf(v.normalized().y) > 0.98 else Vector3.UP)
		node.scale = Vector3.ONE * clampf(life / float(p["max_life"]), 0.05, 1.0)

	for tr in _tracer_pool:
		if float(tr["life"]) > 0.0:
			_advance_tracer(tr, dt)

	for r in _ring_pool:
		var life := float(r["life"])
		if life <= 0.0: continue
		life -= dt; r["life"] = life
		var node: MeshInstance3D = r["node"]
		if life <= 0.0: node.visible = false; continue
		var prog := 1.0 - (life / float(r["max_life"]))
		var s := 0.5 + prog * float(r["max_scale"])
		node.scale = Vector3(s, 0.35, s)
