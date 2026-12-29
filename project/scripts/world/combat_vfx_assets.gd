extends RefCounted

# All animation is per node (including instance uniforms). Never mutate these resources in flight.
const TRACER_SHADER := preload("res://shaders/tracer.gdshader")
static var spark_mesh: ArrayMesh
static var flash_quad: QuadMesh
static var tr_mesh: ArrayMesh
static var tr_mat: ShaderMaterial
static var hole_mesh: QuadMesh
static var hole_mat: StandardMaterial3D
static var spark_mat_gold: StandardMaterial3D
static var spark_mat_armor: StandardMaterial3D
static var spark_mat_chip: StandardMaterial3D
static var flash_mat_metal: StandardMaterial3D
static var flash_mat_armor: StandardMaterial3D
static var flash_mat_concrete: StandardMaterial3D

static func ensure() -> void:
	if spark_mesh: return
	spark_mesh = _build_spark_mesh()

	spark_mat_gold = StandardMaterial3D.new()
	spark_mat_gold.albedo_color = Color(1.0, 0.92, 0.56)
	spark_mat_gold.emission_enabled = true
	spark_mat_gold.emission = Color(1.0, 0.80, 0.24)
	spark_mat_gold.emission_energy_multiplier = 4.4
	spark_mat_gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	spark_mat_armor = StandardMaterial3D.new()
	spark_mat_armor.albedo_color = Color(1.0, 0.72, 0.26)
	spark_mat_armor.emission_enabled = true
	spark_mat_armor.emission = Color(1.0, 0.44, 0.10)
	spark_mat_armor.emission_energy_multiplier = 4.8
	spark_mat_armor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	spark_mat_chip = StandardMaterial3D.new()
	spark_mat_chip.albedo_color = Color(0.22, 0.25, 0.30)
	spark_mat_chip.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	flash_quad = QuadMesh.new()
	flash_quad.size = Vector2(0.24, 0.24)
	var flash_tex := _create_impact_flash_texture()

	flash_mat_metal = _make_impact_flash_mat(flash_tex, Color(1.0, 0.92, 0.62, 0.96), Color(1.0, 0.80, 0.30), 4.8)
	flash_mat_armor = _make_impact_flash_mat(flash_tex, Color(1.0, 0.76, 0.36, 0.98), Color(1.0, 0.46, 0.10), 5.4)
	flash_mat_concrete = _make_impact_flash_mat(flash_tex, Color(1.0, 0.88, 0.58, 0.86), Color(1.0, 0.74, 0.28), 3.4)

	tr_mesh = _build_tracer_bolt_mesh()
	tr_mat = ShaderMaterial.new()
	tr_mat.shader = TRACER_SHADER

	hole_mesh = QuadMesh.new()
	hole_mesh.size = Vector2(0.095, 0.095)
	hole_mat = StandardMaterial3D.new()
	hole_mat.albedo_texture = _create_bullet_hole_texture()
	hole_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.94)
	hole_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hole_mat.roughness = 0.92
	hole_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	hole_mat.render_priority = 1
	hole_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

static func _build_tracer_bolt_mesh() -> ArrayMesh:
	# Sleek 6-sided tapered ballistic needle along Z (-0.5 leading tip -> +0.5 wake tail)
	var rings: Array[Vector2] = [
		Vector2(-0.50, 0.0022),
		Vector2(-0.36, 0.0155),
		Vector2(-0.05, 0.0105),
		Vector2(0.50, 0.0018),
	]
	return _build_z_spindle_mesh(rings, 6)


static func _build_spark_mesh() -> ArrayMesh:
	# Compact tapered ember streak along Z (-0.068 bright tip -> +0.068 fine tail)
	var rings: Array[Vector2] = [
		Vector2(-0.068, 0.0012),
		Vector2(-0.036, 0.0072),
		Vector2(0.068, 0.0008),
	]
	return _build_z_spindle_mesh(rings, 4)


static func _build_z_spindle_mesh(rings: Array[Vector2], segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r_idx: int in range(rings.size() - 1):
		var z0: float = rings[r_idx].x
		var rad0: float = rings[r_idx].y
		var z1: float = rings[r_idx + 1].x
		var rad1: float = rings[r_idx + 1].y
		var v0: float = clampf(0.5 - z0, 0.0, 1.0)
		var v1: float = clampf(0.5 - z1, 0.0, 1.0)
		for s: int in range(segs):
			var th0: float = (float(s) / float(segs)) * TAU
			var th1: float = (float(s + 1) / float(segs)) * TAU
			var n0 := Vector3(cos(th0), sin(th0), 0.0)
			var n1 := Vector3(cos(th1), sin(th1), 0.0)
			var a := Vector3(n0.x * rad0, n0.y * rad0, z0)
			var b := Vector3(n0.x * rad1, n0.y * rad1, z1)
			var c := Vector3(n1.x * rad1, n1.y * rad1, z1)
			var d := Vector3(n1.x * rad0, n1.y * rad0, z0)
			st.set_normal(n0); st.set_uv(Vector2(0.0, v0)); st.add_vertex(a)
			st.set_normal(n0); st.set_uv(Vector2(0.0, v1)); st.add_vertex(b)
			st.set_normal(n1); st.set_uv(Vector2(1.0, v1)); st.add_vertex(c)
			st.set_normal(n0); st.set_uv(Vector2(0.0, v0)); st.add_vertex(a)
			st.set_normal(n1); st.set_uv(Vector2(1.0, v1)); st.add_vertex(c)
			st.set_normal(n1); st.set_uv(Vector2(1.0, v0)); st.add_vertex(d)
	return st.commit()


static func _make_impact_flash_mat(tex: Texture2D, alb: Color, em: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = alb
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission = em
	mat.emission_energy_multiplier = energy
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return mat


static func _create_impact_flash_texture() -> ImageTexture:
	var sz := 48
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			if r >= 1.0:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var ang: float = atan2(dy, dx)
			var rays: float = pow(absf(cos(ang * 3.0 + 0.35)), 7.0) * exp(-r * 2.8) * 0.85
			var rays2: float = pow(absf(sin(ang * 4.0)), 10.0) * exp(-r * 3.4) * 0.55
			var core: float = exp(-r * r * 12.0)
			var edge: float = 1.0 - smoothstep(0.70, 1.0, r)
			var a: float = clampf((core * 1.15 + rays + rays2) * edge, 0.0, 1.0)
			var hot: float = clampf(core * 1.2 + rays * 0.25, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, lerpf(0.70, 1.0, hot), lerpf(0.28, 0.94, hot), a))
	return ImageTexture.create_from_image(img)


static func _create_bullet_hole_texture() -> ImageTexture:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			if r >= 1.0:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var ang: float = atan2(dy, dx)
			var jag: float = 0.06 * sin(ang * 7.0 + 0.6) + 0.04 * cos(ang * 11.0 - 1.1)
			var rr: float = r + jag
			# Deep pitch-black inner crater + irregular dark scorched collar + hairline cracks
			var crater: float = 1.0 - smoothstep(0.26, 0.39, rr)
			var scorch: float = (1.0 - smoothstep(0.30, 0.78, rr)) * 0.68
			var cracks: float = pow(absf(sin(ang * 5.0 + r * 2.4)), 18.0) * (1.0 - smoothstep(0.34, 0.94, r)) * 0.52
			var rim_bright: float = exp(-pow((rr - 0.42) * 14.0, 2.0)) * 0.16
			var a: float = clampf(maxf(crater * 0.98, maxf(scorch, cracks)), 0.0, 1.0)
			var shade: float = lerpf(0.14 + rim_bright, 0.03, crater)
			img.set_pixel(x, y, Color(shade, shade * 1.05, shade * 1.15, a))
	return ImageTexture.create_from_image(img)
