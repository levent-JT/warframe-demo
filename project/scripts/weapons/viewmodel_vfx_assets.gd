extends RefCounted

# Shared geometry and textures only. Alpha and slash uniforms belong to each viewmodel.
static var shell_mesh: ArrayMesh
static var smoke_mesh: QuadMesh
static var star_quad: QuadMesh
static var plume_quad: QuadMesh
static var smoke_tex: ImageTexture
static var star_tex: ImageTexture
static var plume_tex: ImageTexture
static var slash_shader: Shader
static var inner: ArrayMesh
static var outer: ArrayMesh

static func ensure() -> void:
	if shell_mesh: return
	shell_mesh = _build_brass_casing_mesh()
	smoke_mesh = QuadMesh.new()
	smoke_mesh.size = Vector2(0.088, 0.088)
	smoke_tex = _create_soft_smoke_texture()
	star_quad = QuadMesh.new()
	star_quad.size = Vector2(0.165, 0.165)
	plume_quad = QuadMesh.new()
	plume_quad.size = Vector2(0.068, 0.185)
	slash_shader = load(WeaponSpecs.KATANA_SLASH_SHADER) as Shader
	inner = _build_crescent_ribbon_mesh(0.28, 0.56, 1.48, 36, 0.048)
	outer = _build_crescent_ribbon_mesh(0.50, 0.68, 1.56, 36, 0.028)
	star_tex = _create_muzzle_star_texture()
	plume_tex = _create_muzzle_plume_texture()

static func _create_muzzle_star_texture() -> ImageTexture:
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
			# 4 razor primary compensator jets + 2 crisp diagonal secondary spikes
			var spikes_4: float = pow(absf(cos(ang * 2.0)), 9.0) * exp(-r * 2.55)
			var spikes_diag: float = pow(absf(sin(ang * 3.0)), 12.0) * exp(-r * 3.30) * 0.68
			var core: float = exp(-r * r * 14.5)
			var halo: float = exp(-r * r * 4.8) * 0.24
			var edge_fade: float = 1.0 - smoothstep(0.72, 1.0, r)
			var val: float = clampf((core * 1.15 + spikes_4 * 0.92 + spikes_diag + halo) * edge_fade, 0.0, 1.0)
			var hot: float = clampf(core * 1.25 + spikes_4 * 0.35, 0.0, 1.0)
			var col := Color(
				1.0,
				lerpf(0.68, 0.98, hot),
				lerpf(0.24, 0.90, hot),
				val
			)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _create_muzzle_plume_texture() -> ImageTexture:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in range(sz):
		# v = 0 at muzzle base, v = 1 at forward flame tip
		var v: float = float(y) / float(sz - 1)
		var width_env: float = lerpf(0.36, 0.05, pow(v, 0.72)) * (0.65 + 0.35 * sin(v * PI))
		var base_cut: float = smoothstep(0.0, 0.08, v)
		var tip_fade: float = 1.0 - smoothstep(0.58, 1.0, v)
		for x: int in range(sz):
			var u: float = absf((float(x) / float(sz - 1)) * 2.0 - 1.0)
			var radial: float = exp(-pow(u / maxf(width_env, 0.02), 2.2) * 1.9)
			var val: float = clampf(radial * base_cut * tip_fade, 0.0, 1.0)
			var hot: float = clampf(exp(-v * 2.8) * radial, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, lerpf(0.64, 0.97, hot), lerpf(0.22, 0.88, hot), val))
	return ImageTexture.create_from_image(img)


static func _create_soft_smoke_texture() -> ImageTexture:
	var sz := 48
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r2: float = dx * dx + dy * dy
			var ang: float = atan2(dy, dx)
			var wisp: float = 0.84 + 0.16 * sin(ang * 3.0 + sqrt(r2) * 4.5) * cos(ang * 2.0 - dy * 2.2)
			var a: float = clampf((exp(-r2 * 3.8) - 0.03) * wisp, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


static func _build_brass_casing_mesh() -> ArrayMesh:
	# Bottlenecked 5.56mm brass casing profile along Y (extractor rim -> body -> shoulder -> neck)
	var profile: Array[Vector2] = [
		Vector2(-0.0135, 0.0056),
		Vector2(-0.0115, 0.0056),
		Vector2(-0.0108, 0.0046),
		Vector2(-0.0095, 0.0054),
		Vector2(0.0055, 0.0051),
		Vector2(0.0092, 0.0034),
		Vector2(0.0140, 0.0033),
	]
	var segs := 10
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r_idx: int in range(profile.size() - 1):
		var y0: float = profile[r_idx].x
		var rad0: float = profile[r_idx].y
		var y1: float = profile[r_idx + 1].x
		var rad1: float = profile[r_idx + 1].y
		for s: int in range(segs):
			var th0: float = (float(s) / float(segs)) * TAU
			var th1: float = (float(s + 1) / float(segs)) * TAU
			var a := Vector3(cos(th0) * rad0, y0, sin(th0) * rad0)
			var b := Vector3(cos(th1) * rad0, y0, sin(th1) * rad0)
			var c := Vector3(cos(th1) * rad1, y1, sin(th1) * rad1)
			var d := Vector3(cos(th0) * rad1, y1, sin(th0) * rad1)
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)
	# Close base primer cap
	var base_y: float = profile[0].x
	var base_r: float = profile[0].y
	var base_center := Vector3(0.0, base_y, 0.0)
	for s: int in range(segs):
		var th0: float = (float(s) / float(segs)) * TAU
		var th1: float = (float(s + 1) / float(segs)) * TAU
		st.add_vertex(base_center)
		st.add_vertex(Vector3(cos(th0) * base_r, base_y, sin(th0) * base_r))
		st.add_vertex(Vector3(cos(th1) * base_r, base_y, sin(th1) * base_r))
	st.generate_normals()
	return st.commit()


static func _build_crescent_ribbon_mesh(
	r_in_base: float, r_out_base: float, half_arc: float, segments: int, cup_lift: float
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_in: PackedVector3Array = []
	var ring_out: PackedVector3Array = []
	var u_coords: PackedFloat32Array = []
	for i: int in range(segments + 1):
		var u: float = float(i) / float(segments)
		var ang: float = lerpf(-half_arc, half_arc, u)
		var w_scale: float = pow(sin(u * PI), 0.55)
		var r_in: float = lerpf(r_out_base - 0.02, r_in_base, w_scale)
		ring_in.append(Vector3(sin(ang) * r_in, -cup_lift * w_scale, -cos(ang) * r_in))
		ring_out.append(Vector3(sin(ang) * r_out_base, cup_lift * w_scale, -cos(ang) * r_out_base))
		u_coords.append(u)
	for i: int in range(segments):
		var u0: float = u_coords[i]; var u1: float = u_coords[i + 1]
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(ring_in[i])
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(ring_out[i])
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(ring_in[i + 1])
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(ring_out[i])
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(ring_out[i + 1])
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(ring_in[i + 1])
	st.generate_normals()
	return st.commit()
