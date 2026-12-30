extends RefCounted

const C = preload("res://scripts/weapons/geometry/weapon_components.gd")
const Profile = preload("res://scripts/weapons/geometry/rifle_profiles.gd")

# Model millimetres, like rifle_profiles. All fittings write to the existing
# weapon surface so that the lens and metal finish channels survive skinning.
var mesh: C

func _init(target: C) -> void:
	mesh = target

# Revolve an open section (axial distance, radius). The contour can fold
# inwards and return along the axis to form a real hollow bezel or muzzle.
func turn(origin: Vector3, axis: Vector3, finish: Color, section: Array[Vector2], sides := 40) -> void:
	var count := 12 if mesh.low else sides
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var v := axis.cross(u)
	var radial := PackedVector3Array()
	for i in count:
		var a := TAU * float(i) / count
		radial.append(u * cos(a) + v * sin(a))
	for j in range(1, section.size()):
		var a := section[j - 1]
		var b := section[j]
		var tangent := (b - a).normalized()
		var start := mesh.v.size()
		for i in count:
			var normal := radial[i] * tangent.x - axis * tangent.y
			mesh.v.append((origin + axis * a.x + radial[i] * a.y) * 0.001)
			mesh.v.append((origin + axis * b.x + radial[i] * b.y) * 0.001)
			mesh.n.append(normal)
			mesh.n.append(normal)
			mesh.c.append(finish)
			mesh.c.append(finish)
			var k := start + i * 2
			var l := start + ((i + 1) % count) * 2
			mesh.idx.append_array(PackedInt32Array([k, k + 1, l, l, k + 1, l + 1]))

func scope(y: float, accent: Color) -> void:
	# The eyepiece centre agrees with vm_sight (z = 208) and the front
	# glass sits 32 mm behind the lip of a genuinely open sunshade.
	var at := Vector3(0, y, 0)
	turn(at, Vector3.BACK, C.ANODIZED, [
		Vector2(-246, 28), Vector2(-187, 28), Vector2(-177, 27.5),
		Vector2(-118, 17.4), Vector2(-107, 16.5), Vector2(110, 16.5),
		Vector2(126, 19), Vector2(154, 22), Vector2(185, 22)])
	turn(at, Vector3.BACK, C.BLACK, [Vector2(-242, 24), Vector2(-274, 25),
		Vector2(-276, 26), Vector2(-276, 28), Vector2(-274, 29),
		Vector2(-247, 29), Vector2(-245, 28)])
	Profile.tube(mesh, C.LENS, y, -244, -241, 24.5)
	turn(at, Vector3.BACK, C.SUIT, [Vector2(183, 21.8), Vector2(185, 23.5),
		Vector2(204, 23.5), Vector2(208, 21.5), Vector2(208, 18.5),
		Vector2(206, 17), Vector2(203, 17)])
	# Slightly convex eyepiece, with its apex exactly on the sight anchor.
	_ocular_glass(at)
	Profile.tube(mesh, accent, y, -204, -201, 28.6)
	Profile.tube(mesh, C.IRON, y, 120, 128, 20.5)
	Profile.tube(mesh, accent, y, 128.2, 131, 22)
	Profile.tube(mesh, C.BLACK, y, 131.3, 151, 23.2)
	if not mesh.low:
		turn(at, Vector3.BACK, C.IRON, [Vector2(-269, 28.8), Vector2(-268, 29.4),
			Vector2(-266, 29.4), Vector2(-265, 28.8)])
		Profile.tube(mesh, C.BLACK, y, -199, -179, 28.4, 28)
		Profile.tube(mesh, C.IRON, y, 178, 181, 22.4)
		_ticks(at + Vector3.BACK * 124, Vector3.BACK, 20.5, 24, 6)
		_ticks(at + Vector3.BACK * 141, Vector3.BACK, 23.2, 32, 16, true)
		_ticks(at + Vector3.BACK * 194, Vector3.BACK, 23.5, 40, 12, true)
		mesh._cyl(Vector3(0.008, y * 0.001 + 0.019, 0.141),
			Vector3(0.015, y * 0.001 + 0.029, 0.141), 0.004, 0.003, C.IRON, 12)
	_mounts(y)
	var hub := Vector3(0, y, -4)
	mesh._prism(hub * 0.001, Vector3(0.037, 0.037, 0.039), C.BLACK, Vector3.ZERO, 0.4)
	for axis: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.LEFT]:
		_turret(hub, axis, accent)

# Single spherical cap. Sharing the normals across rings avoids the visible
# concentric facets and overlapping flat plug at the centre of the lens.
func _ocular_glass(at: Vector3) -> void:
	var sides := 16 if mesh.low else 64
	var rings := 4 if mesh.low else 10
	var radius := 40.0
	var centre := at + Vector3.BACK * (208.0-radius)
	var base := mesh.v.size()
	for row in rings:
		var r := 17.5 * (1.0 - float(row)/rings)
		var z := sqrt(radius*radius - r*r)
		var tint := Color(0.013,0.031,0.061,0.99).lerp(Color(0.018,0.104,0.139,0.99),r/17.5)
		for i in sides:
			var a := TAU*i/sides
			var p := Vector3(r*cos(a), r*sin(a), z)
			mesh.v.append((centre+p)*0.001)
			mesh.n.append(p/radius)
			mesh.c.append(tint)
			var k := base + i
			var l := base + (i+1)%sides
			if row+1 < rings:
				mesh.idx.append_array(PackedInt32Array([k,k+sides,l, l,k+sides,l+sides]))
			else:
				mesh.idx.append_array(PackedInt32Array([k,base+sides,l]))
		base += sides
	mesh.v.append((at + Vector3.BACK*208)*0.001)
	mesh.n.append(Vector3.BACK)
	mesh.c.append(Color(0.013,0.031,0.061,0.99))

func _mounts(y: float) -> void:
	mesh._prism(Vector3(0, y - 39, 0) * 0.001, Vector3(0.029, 0.012, 0.186), C.ANODIZED)
	for z: float in [-72, 68]:
		mesh._prism(Vector3(0, y - 26, z) * 0.001, Vector3(0.023, 0.026, 0.024), C.BLACK)
		Profile.tube(mesh, C.IRON, y, z - 12, z + 12, 20.5)
		Profile.tube(mesh, C.BLACK, y, z - 9, z + 9, 21)
		if mesh.low:
			continue
		Profile.disc(mesh, C.IRON, y - 39, z, -18, 18, 4.5, 6)
		for s: float in [-1, 1]:
			for h: float in [-3, 3]:
				mesh._prism(Vector3(s * 21, y + h, z) * 0.001, Vector3(0.009, 0.0055, 0.023), C.ANODIZED)
			for dz: float in [-6, 6]:
				var p := Vector3(s * 22, y + 5, z + dz) * 0.001
				mesh._cyl(p, p + Vector3.UP * 0.002, 0.0024, 0.0024, C.IRON, 8)

func _turret(hub: Vector3, axis: Vector3, accent: Color) -> void:
	var height := 40.0 if axis == Vector3.UP else 36.0
	var cap := hub + axis * height
	mesh._cyl((hub + axis * 17) * 0.001, (cap - axis * 10) * 0.001, 0.0126, 0.0126, C.IRON, 32)
	mesh._cyl((cap - axis * 11) * 0.001, (cap - axis * 9) * 0.001, 0.013, 0.013, accent, 24)
	mesh._cyl((cap - axis * 9) * 0.001, cap * 0.001, 0.0135, 0.0135, C.BLACK, 32)
	if mesh.low:
		return
	mesh._cyl(cap * 0.001, (cap + axis * 1.3) * 0.001, 0.011, 0.010, C.ANODIZED, 32)
	mesh._cyl((cap + axis) * 0.001, (cap + axis * 1.6) * 0.001, 0.004, 0.004, C.IRON, 6)
	_ticks(cap - axis * 4.5, axis, 13.5, 20, 7, true)
	_ticks(cap - axis * 13.5, axis, 12.6, 16, 4)

# Tangential fluting catches moving highlights. Short and long enamel
# index marks occupy a separate, smooth collar below the knurled knobs.
func _ticks(at: Vector3, axis: Vector3, radius: float, count: int, length: float, fluted := false) -> void:
	var normal := Vector3.RIGHT if axis.x == 0 else Vector3.UP
	# A ridge only needs its exposed crown and two shoulders. The outer
	# samples tuck into the tube while the enamel is printed flush on it.
	var columns := [-1.0, -0.78, -0.54, 0.54, 0.78, 1.0] if fluted else [-1.0, 1.0]
	var width := radius * 1.8 / count if fluted else 0.45
	var cols := columns.size()
	for i in count:
		var r := normal.rotated(axis, TAU * float(i) / count)
		var across := axis.cross(r)
		var height := length if fluted or i % 4 == 0 else length * 0.52
		var rows := [0.0, 0.7, height - 0.7, height] if fluted else [0.0, height]
		for row in rows.size():
			var edge := -1 if row == 0 else (1 if row == rows.size() - 1 else 0)
			var offset: float = length * 0.5 - height + rows[row]
			for column in cols:
				var x: float = columns[column]
				var lift := 0.12
				var n := r
				if fluted:
					lift = -0.25 if edge != 0 or absf(x) == 1.0 else (0.62 if absf(x) > 0.6 else 0.8)
					n = (r + across * (x * x * x * 2.5) + axis * edge).normalized()
				var p := at + axis * offset + r * (radius + lift) + across * (x * width)
				mesh.v.append(p * 0.001)
				mesh.n.append(n)
				mesh.c.append(C.ANODIZED if fluted else C.PLATE)
				if row > 0 and column > 0:
					var k := mesh.v.size() - 1
					mesh.idx.append_array(PackedInt32Array([k - cols - 1, k - 1, k - cols, k - cols, k - 1, k]))

# Shared folding legs. Attachment, sleeve, telescoping stem and shoe all
# follow the same sloping axis so there are no gaps at either leg length.
func bipod(y: float, z: float, length: float, radius: float) -> void:
	mesh._prism(Vector3(0, y + 7, z) * 0.001, Vector3(0.033, 0.023, 0.033), C.BLACK)
	Profile.disc(mesh, C.IRON, y, z, -29, 29, 11)
	Profile.disc(mesh, C.BLACK, y, z, -30, 30, 7)
	for s: float in [-1, 1]:
		var origin := Vector3(21 * s, y, z)
		var axis := Vector3(10 * s, -8, length).normalized()
		var foot := origin + axis * length
		mesh._cyl(origin * 0.001, foot * 0.001, radius * 0.001, radius * 0.0007, C.IRON, 16)
		mesh._cyl((foot - axis * 20) * 0.001, foot * 0.001, radius * 0.0015, radius * 0.0013, C.SUIT, 16)
		if mesh.low:
			continue
		turn(origin, axis, C.BLACK, [Vector2(6, radius), Vector2(11, radius + 2),
			Vector2(20, radius + 2), Vector2(23, radius), Vector2(length * 0.62, radius),
			Vector2(length * 0.62 + 1, radius + 1), Vector2(length * 0.62 + 9, radius + 1),
			Vector2(length * 0.62 + 10, radius * 0.8)], 16)
		Profile.disc(mesh, C.EDGE, y, z, 29 * s, 31 * s, 4, 6)
		var brace := origin + Vector3(-s * 8, 13, 22)
		mesh._cyl(brace * 0.001, (origin + axis * 94) * 0.001, 0.002, 0.0035, C.IRON, 12)
		mesh._cyl(brace * 0.001, (origin + Vector3(-s * 8, 9, 10)) * 0.001, 0.003, 0.003, C.BLACK, 12)

func butt_pad(y: float, z: float, width: float) -> void:
	Profile.hull(mesh, C.IRON, [Vector4(z - 30, y, width - 3, 56), Vector4(z - 28, y, width, 60),
		Vector4(z - 24, y, width, 60), Vector4(z - 22, y, width - 2, 58)])
	Profile.hull(mesh, C.SUIT, [Vector4(z - 23, y, width - 1, 57), Vector4(z - 21, y, width, 60),
		Vector4(z - 6, y, width, 60), Vector4(z - 2, y, width - 3, 57)], 0.66)
	if mesh.low:
		return
	for i in range(-6, 7):
		var w := width - 3 - 0.15 * i * i
		mesh._prism(Vector3(0, y + 8 * i, z - 2) * 0.001, Vector3(w * 2, 4, 4) * 0.001, C.SEAL)

# Retain the shared palm and index anchors. The grip narrows at the
# web of the thumb, then swells into the palm and the heel stop.
func grip(finish: Color) -> void:
	mesh._loft(Vector3.ZERO, [
		Vector4(-0.079, 0.015, 0.021, 0.164), Vector4(-0.073, 0.017, 0.024, 0.163),
		Vector4(-0.062, 0.016, 0.022, 0.160), Vector4(-0.033, 0.017, 0.023, 0.151),
		Vector4(-0.012, 0.016, 0.022, 0.145), Vector4(0.009, 0.014, 0.020, 0.139),
		Vector4(0.017, 0.014, 0.021, 0.137), Vector4(0.027, 0.016, 0.027, 0.134),
		Vector4(0.041, 0.018, 0.030, 0.132)], finish, Vector3.ZERO, 24, 0.68)
	mesh._shell(Vector3(0, -0.075, 0.163), Vector3(0.036, 0.012, 0.050), C.SUIT, Vector3(-0.17, 0, 0))
	# A single bent strip encloses the trigger on three sides.
	Profile.hull(mesh, C.BLACK, [
		Vector4(62, 9, 6, 23), Vector4(65, 8, 8, 26), Vector4(68, 7, 8, 27),
		Vector4(70, -10, 8, 11), Vector4(75, -17, 8, 5.5), Vector4(84, -20, 8, 4),
		Vector4(111, -20, 8, 4), Vector4(128, -17, 8, 6), Vector4(132, -15, 7, 6)], 0.55)
	if mesh.low:
		return
	mesh._loft(Vector3.ZERO, [
		Vector4(-0.012, 0.003, 0.002, 0.091), Vector4(-0.009, 0.003, 0.003, 0.096),
		Vector4(-0.004, 0.003, 0.003, 0.099), Vector4(0.006, 0.003, 0.003, 0.102),
		Vector4(0.014, 0.003, 0.003, 0.103), Vector4(0.022, 0.004, 0.005, 0.102),
		Vector4(0.035, 0.005, 0.008, 0.101)], C.EDGE, Vector3.ZERO, 16, 0.55)
	for s: float in [-1, 1]:
		mesh._loft(Vector3(s * 0.014, 0, 0), [
			Vector4(-0.065, 0.001, 0.008, 0.160), Vector4(-0.060, 0.003, 0.013, 0.158),
			Vector4(-0.032, 0.004, 0.016, 0.151), Vector4(0.001, 0.002, 0.012, 0.142),
			Vector4(0.007, 0.001, 0.005, 0.140)], C.SUIT, Vector3.ZERO, 16, 0.67)
		for i in 7:
			var x := 17.5 - absf(i - 3) * 0.4
			var p := Vector3(s * x, -54 + i * 8, 157 - i * 2.25)
			mesh._prism(p * 0.001, Vector3(0.0016, 0.0025, 0.019), C.SEAL, Vector3(0.23, 0, 0))

# Straight-wall box with rolled lips, stamped longitudinal channels and
# a separate floor plate. The flared well overlaps the receiver below y_top.
func magazine(z: float, y_top: float, length: float, depth: float, width: float, accent: Color, receiver: C = null) -> void:
	var base := Vector3(0, y_top - length, z)
	var w := width * 0.5
	var d := depth * 0.5
	mesh._loft(base * 0.001, [Vector4(0, w - 1, d - 2, 0) * 0.001, Vector4(6, w, d, 0) * 0.001,
		Vector4(length + 2, w, d, 0) * 0.001], C.ANODIZED, Vector3.ZERO, 24, 0.26)
	var well := receiver if receiver else mesh
	well._prism((base + Vector3.UP * length) * 0.001, Vector3(width + 9, 17, depth + 13) * 0.001, C.BLACK)
	mesh._prism((base - Vector3.UP * 4) * 0.001, Vector3(width + 5, 12, depth + 6) * 0.001, C.BLACK)
	if mesh.low:
		return
	mesh._prism((base - Vector3.UP * 4) * 0.001, Vector3(width + 6, 3, depth + 7) * 0.001, accent)
	for s: float in [-1, 1]:
		for i: float in [-0.55, 0, 0.55]:
			var p := base + Vector3(w * s, length * 0.48, i * d)
			mesh._shell(p * 0.001, Vector3(4, length - 24, 10) * 0.001, C.IRON, Vector3.ZERO, 0.72, 12)
