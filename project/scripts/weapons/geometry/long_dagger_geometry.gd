extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

# Sculpted tactical Long Dagger (长匕首):
# Ergonomic wrapped hilt + lanyard pommel ring + swept asymmetric crossguard +
# 42 cm compound-bevel spear-tanto blade with central fuller & luminous edge core,
# pinned cleanly from hilt z = +0.128 to needle point at (0, -0.018, -0.560).
static func build_into(mesh: Components) -> void:
	# 1. Tactical pommel cap + open karambit-inspired balance ring (z = +0.128 to +0.088)
	mesh._cyl(Vector3(0, 0, 0.118), Vector3(0, 0, 0.096), 0.0135, 0.0155, Components.GOLD, 12)
	mesh._prism(Vector3(0, -0.004, 0.130), Vector3(0.011, 0.028, 0.024), Components.ANODIZED, Vector3.ZERO, 0.38)
	mesh._cyl(Vector3(-0.007, -0.004, 0.132), Vector3(0.007, -0.004, 0.132), 0.007, 0.007, Components.SEAL, 10)

	# 2. Contoured tactical wrapped grip (z = +0.096 to -0.072)
	mesh._loft(Vector3.ZERO, [
		Vector4(0.096, 0.0125, 0.0165, 0.0),
		Vector4(0.040, 0.0140, 0.0190, 0.0),
		Vector4(-0.018, 0.0135, 0.0185, 0.0),
		Vector4(-0.068, 0.0142, 0.0195, 0.0),
	], Components.ANODIZED, Vector3(PI * 0.5, 0.0, 0.0), 12, 0.70)
	if not mesh.low:
		for k in 7:
			var z := 0.082 - float(k) * 0.022
			mesh._prism(Vector3(0, 0, z), Vector3(0.027, 0.038, 0.012), Components.SUIT, Vector3(0, 0, 0.20 if k % 2 == 0 else -0.20), 0.28)
			mesh._prism(Vector3(0, 0.0185, z - 0.008), Vector3(0.007, 0.0035, 0.006), Components.GOLD, Vector3.ZERO, 0.24)
	mesh._cyl(Vector3(0, 0, -0.064), Vector3(0, 0, -0.080), 0.0165, 0.0180, Components.GOLD, 12)

	# 3. Swept geometric crossguard / bolster with forward quillons & glowing energy core (z = -0.086)
	mesh._prism(Vector3(0, 0.001, -0.086), Vector3(0.032, 0.082, 0.015), Components.ANODIZED, Vector3.ZERO, 0.30)
	mesh._prism(Vector3(0, 0.001, -0.088), Vector3(0.036, 0.064, 0.008), Components.GOLD, Vector3.ZERO, 0.26)
	# Swept upper & lower guard fins angled slightly forward toward blade
	mesh._prism(Vector3(0, 0.044, -0.100), Vector3(0.016, 0.026, 0.034), Components.ANODIZED, Vector3(0.46, 0.0, 0.0), 0.28)
	mesh._prism(Vector3(0, -0.046, -0.104), Vector3(0.018, 0.030, 0.040), Components.ANODIZED, Vector3(-0.52, 0.0, 0.0), 0.28)
	if not mesh.low:
		for s: float in [-1.0, 1.0]:
			mesh._prism(Vector3(0.016 * s, 0.0, -0.090), Vector3(0.004, 0.022, 0.014), Components.CYAN_TRIM, Vector3.ZERO, 0.20)
	# Machined brass ricasso collar
	mesh._prism(Vector3(0, -0.001, -0.108), Vector3(0.013, 0.034, 0.032), Components.GOLD, Vector3.ZERO, 0.20)

	# 4. Sculpted 44 cm compound-bevel Long Dagger blade sweeping to exact needle tip (0, -0.018, -0.560)
	# 6-vertex diamond-ridge cross-section: razor spine + dual beveled edges + subtle forward-drop leaf profile.
	const STATIONS := 12
	var start := mesh.v.size()
	for j in STATIONS:
		var t := float(j) / float(STATIONS - 1)
		var z := lerpf(-0.118, -0.538, t)
		var drop := -0.016 * pow(t, 1.55)
		# Slight tactical waist near ricasso -> broad belly at t=0.35 -> sleek needle taper to tip
		var profile_w := 1.0 + 0.14 * sin(PI * clampf(t * 1.25, 0.0, 1.0)) - smoothstep(0.62, 1.0, t) * 0.78
		var half_w := 0.0215 * profile_w
		var spine_t := lerpf(0.0044, 0.0020, t) * (1.0 - smoothstep(0.75, 1.0, t) * 0.55)
		var ridge_t := lerpf(0.0068, 0.0028, t) * (1.0 - smoothstep(0.75, 1.0, t) * 0.55)
		var top_y := drop + half_w * 0.88
		var ridge_y := drop + half_w * 0.14
		var edge_y := drop - half_w * 1.12

		var ring_pts: Array[Vector3] = [
			Vector3(0.0, top_y, z),
			Vector3(spine_t, top_y - half_w * 0.26, z),
			Vector3(ridge_t, ridge_y, z),
			Vector3(0.0, edge_y, z),
			Vector3(-ridge_t, ridge_y, z),
			Vector3(-spine_t, top_y - half_w * 0.26, z),
		]
		var ring_nrm: Array[Vector3] = [
			Vector3(0.0, 1.0, 0.0),
			Vector3(0.84, 0.54, 0.0),
			Vector3(0.96, -0.28, 0.0),
			Vector3(0.0, -1.0, 0.0),
			Vector3(-0.96, -0.28, 0.0),
			Vector3(-0.84, 0.54, 0.0),
		]
		var ring_col: Array[Color] = [
			Components.IRON,
			Components.ANODIZED,
			Components.EDGE,
			Components.EDGE,
			Components.EDGE,
			Components.ANODIZED,
		]
		for i in 6:
			mesh.v.append(ring_pts[i])
			mesh.n.append(ring_nrm[i])
			mesh.c.append(ring_col[i])
		if j > 0:
			for i in 6:
				var k := start + (j - 1) * 6 + i
				var l := start + (j - 1) * 6 + (i + 1) % 6
				mesh.idx.append_array(PackedInt32Array([k, k + 6, l, l, k + 6, l + 6]))

	# Close razor needle tip cleanly at exact (0, -0.018, -0.560)
	var tip_idx := mesh.v.size()
	mesh.v.append(Vector3(0.0, -0.018, -0.560))
	mesh.n.append(Vector3(0.0, -0.06, -0.998))
	mesh.c.append(Components.EDGE)
	var last_ring := start + (STATIONS - 1) * 6
	for i in 6:
		mesh.idx.append_array(PackedInt32Array([last_ring + i, tip_idx, last_ring + (i + 1) % 6]))

	# Recessed luminous energy fuller along the central spine ridge
	if not mesh.low:
		for j in 6:
			var t0 := lerpf(0.06, 0.72, float(j) / 6.0)
			var t1 := lerpf(0.06, 0.72, float(j + 1) / 6.0)
			var p0 := Vector3(0.0, -0.016 * pow(t0, 1.55) + 0.0038, lerpf(-0.118, -0.538, t0))
			var p1 := Vector3(0.0, -0.016 * pow(t1, 1.55) + 0.0038, lerpf(-0.118, -0.538, t1))
			mesh._cyl(p0, p1, 0.0020, 0.0018, Components.GLOW, 6, false, false)
