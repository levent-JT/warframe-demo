extends RefCounted

static var ring_mesh: TorusMesh
static var bj_ring_mesh: ArrayMesh
static var bj_helix_mesh: ArrayMesh
static var bj_slipstream_mesh: ArrayMesh
static var bj_ring_mat: ShaderMaterial
static var bj_vortex_mat: ShaderMaterial
static var preview_mesh: TorusMesh
static var preview_mat: StandardMaterial3D
static var ring_mat_cyan: StandardMaterial3D
static var ring_mat_crimson: StandardMaterial3D
static var slash_arc_mesh: ArrayMesh
const SLASH_SHADER := preload("res://shaders/katana_slash.gdshader")

static func ensure() -> void:
	if ring_mesh: return
	ring_mesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.68
	ring_mesh.outer_radius = 0.92
	ring_mesh.rings = 24

	ring_mat_cyan = StandardMaterial3D.new()
	ring_mat_cyan.albedo_color = Color(0.20, 0.78, 1.0, 0.80)
	ring_mat_cyan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat_cyan.emission_enabled = true
	ring_mat_cyan.emission = Color(0.18, 0.76, 1.0)
	ring_mat_cyan.emission_energy_multiplier = 2.6
	ring_mat_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	ring_mat_crimson = StandardMaterial3D.new()
	ring_mat_crimson.albedo_color = Color(0.92, 0.16, 0.28, 0.82)
	ring_mat_crimson.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat_crimson.emission_enabled = true
	ring_mat_crimson.emission = Color(0.92, 0.16, 0.28)
	ring_mat_crimson.emission_energy_multiplier = 2.6
	ring_mat_crimson.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	bj_ring_mesh = _build_bullet_jump_ring_mesh()
	bj_helix_mesh = _build_bullet_jump_helix_mesh()
	bj_slipstream_mesh = _build_bullet_jump_slipstream_mesh()
	bj_ring_mat = _build_bullet_jump_ring_material()
	bj_vortex_mat = _build_bullet_jump_vortex_material()
	slash_arc_mesh = _build_slash_arc_mesh()

	preview_mesh = TorusMesh.new()
	preview_mesh.inner_radius = 1.68
	preview_mesh.outer_radius = 1.85
	preview_mesh.rings = 32
	preview_mat = StandardMaterial3D.new()
	preview_mat.albedo_color = Color(0.92, 0.16, 0.28, 0.72)
	preview_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	preview_mat.emission_enabled = true
	preview_mat.emission = Color(0.94, 0.18, 0.28)
	preview_mat.emission_energy_multiplier = 2.2
	preview_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

static func _build_slash_arc_mesh() -> ArrayMesh:
	# Sculpted 200-deg world-space curved blade crescent ribbon (UV.x = arc sweep, UV.y = inner->outer edge)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 24
	var inner_r := 0.52
	var outer_r := 1.18
	var span := deg_to_rad(205.0)
	var start_a := -span * 0.5
	for i: int in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var a0: float = start_a + u0 * span
		var a1: float = start_a + u1 * span
		var d0 := Vector3(sin(a0), 0.0, -cos(a0))
		var d1 := Vector3(sin(a1), 0.0, -cos(a1))
		var p_in0 := d0 * inner_r
		var p_out0 := d0 * outer_r
		var p_out1 := d1 * outer_r
		var p_in1 := d1 * inner_r
		st.set_normal(Vector3.UP); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p_in0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p_out0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p_out1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p_in0)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p_out1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p_in1)
	return st.commit()

static func _build_bullet_jump_ring_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/bullet_jump_ring.gdshader")
	return mat


static func _build_bullet_jump_vortex_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/bullet_jump_vortex.gdshader")
	return mat


static func _build_bullet_jump_ring_mesh() -> ArrayMesh:
	# Aerodynamic dished shockwave disc in XY plane perpendicular to launch dir (-Z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 32
	var inner_r := 0.76
	var outer_r := 1.00
	var inner_z := 0.06
	var outer_z := -0.07
	for i: int in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var th0: float = u0 * TAU
		var th1: float = u1 * TAU
		var d0 := Vector3(cos(th0), sin(th0), 0.0)
		var d1 := Vector3(cos(th1), sin(th1), 0.0)
		var p_in0 := Vector3(d0.x * inner_r, d0.y * inner_r, inner_z)
		var p_out0 := Vector3(d0.x * outer_r, d0.y * outer_r, outer_z)
		var p_out1 := Vector3(d1.x * outer_r, d1.y * outer_r, outer_z)
		var p_in1 := Vector3(d1.x * inner_r, d1.y * inner_r, inner_z)
		var n0 := Vector3(d0.x * 0.35, d0.y * 0.35, -0.94).normalized()
		var n1 := Vector3(d1.x * 0.35, d1.y * 0.35, -0.94).normalized()
		st.set_normal(n0); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p_in0)
		st.set_normal(n0); st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p_out0)
		st.set_normal(n1); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p_out1)
		st.set_normal(n0); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p_in0)
		st.set_normal(n1); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p_out1)
		st.set_normal(n1); st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p_in1)
	return st.commit()


static func _build_bullet_jump_helix_mesh() -> ArrayMesh:
	# Twin opposite corkscrew helical air-vortex ribbons spiralling along launch axis (-Z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 26
	var turns := 1.35
	var z_start := 0.42
	var z_end := -1.96
	for strand: int in range(2):
		var phase_off: float = float(strand) * PI
		for i: int in range(steps):
			var t0: float = float(i) / float(steps)
			var t1: float = float(i + 1) / float(steps)
			var th0: float = phase_off + t0 * turns * TAU
			var th1: float = phase_off + t1 * turns * TAU
			var rad0: float = lerpf(0.38, 0.62, t0)
			var rad1: float = lerpf(0.38, 0.62, t1)
			var w0: float = lerpf(0.032, 0.082, sin(t0 * PI))
			var w1: float = lerpf(0.032, 0.082, sin(t1 * PI))
			var z0: float = lerpf(z_start, z_end, t0)
			var z1: float = lerpf(z_start, z_end, t1)

			var rdir0 := Vector3(cos(th0), sin(th0), 0.0)
			var rdir1 := Vector3(cos(th1), sin(th1), 0.0)
			var side0 := Vector3(rdir0.x * 0.82, rdir0.y * 0.82, 0.57).normalized()
			var side1 := Vector3(rdir1.x * 0.82, rdir1.y * 0.82, 0.57).normalized()
			var c0 := Vector3(rdir0.x * rad0, rdir0.y * rad0, z0)
			var c1 := Vector3(rdir1.x * rad1, rdir1.y * rad1, z1)

			var a := c0 - side0 * w0
			var b := c0 + side0 * w0
			var c := c1 + side1 * w1
			var d := c1 - side1 * w1
			st.set_normal(rdir0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(a)
			st.set_normal(rdir0); st.set_uv(Vector2(1.0, t0)); st.add_vertex(b)
			st.set_normal(rdir1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(c)
			st.set_normal(rdir0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(a)
			st.set_normal(rdir1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(c)
			st.set_normal(rdir1); st.set_uv(Vector2(0.0, t1)); st.add_vertex(d)
	return st.commit()


static func _build_bullet_jump_slipstream_mesh() -> ArrayMesh:
	# 6 radially distributed crossed-fin slipstream air-vortex streaks aligned to launch dir (-Z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var streak_count := 6
	var segs := 6
	for s_idx: int in range(streak_count):
		var base_ang: float = (float(s_idx) / float(streak_count)) * TAU + 0.28
		var r_base: float = 0.44 + 0.12 * float(s_idx % 2) + 0.05 * float(s_idx % 3)
		var z0_st: float = 0.32 - 0.14 * float(s_idx % 3)
		var z1_st: float = -1.92 - 0.18 * float((s_idx + 1) % 3)
		var twist_span: float = 0.34
		for fin: int in range(2):
			for i: int in range(segs):
				var t0: float = float(i) / float(segs)
				var t1: float = float(i + 1) / float(segs)
				var a0: float = base_ang + t0 * twist_span
				var a1: float = base_ang + t1 * twist_span
				var rad0: float = r_base + t0 * 0.16
				var rad1: float = r_base + t1 * 0.16
				var c0 := Vector3(cos(a0) * rad0, sin(a0) * rad0, lerpf(z0_st, z1_st, t0))
				var c1 := Vector3(cos(a1) * rad1, sin(a1) * rad1, lerpf(z0_st, z1_st, t1))
				var r0 := Vector3(cos(a0), sin(a0), 0.0)
				var r1 := Vector3(cos(a1), sin(a1), 0.0)
				var tvec0 := Vector3(-sin(a0), cos(a0), 0.0)
				var tvec1 := Vector3(-sin(a1), cos(a1), 0.0)
				var w0: float = 0.036 * (0.28 + 0.72 * sin(t0 * PI))
				var w1: float = 0.036 * (0.28 + 0.72 * sin(t1 * PI))
				var off0 := (r0 if fin == 0 else tvec0) * w0
				var off1 := (r1 if fin == 0 else tvec1) * w1
				var n0 := tvec0 if fin == 0 else r0
				var n1 := tvec1 if fin == 0 else r1
				st.set_normal(n0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(c0 - off0)
				st.set_normal(n0); st.set_uv(Vector2(1.0, t0)); st.add_vertex(c0 + off0)
				st.set_normal(n1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(c1 + off1)
				st.set_normal(n0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(c0 - off0)
				st.set_normal(n1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(c1 + off1)
				st.set_normal(n1); st.set_uv(Vector2(0.0, t1)); st.add_vertex(c1 - off1)
	return st.commit()
