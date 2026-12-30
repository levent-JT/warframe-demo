extends RefCounted

const C = preload("res://scripts/weapons/geometry/weapon_components.gd")
const Profile = preload("res://scripts/weapons/geometry/rifle_profiles.gd")
const Fittings = preload("res://scripts/weapons/geometry/precision_fittings.gd")

static func build_into(mesh: C) -> void:
	var parts := Fittings.new(mesh)
	_stock(mesh)
	_action(mesh)
	_barrel(mesh, parts)
	mesh._rail(0.118, -0.140, 0.170)
	parts.scope(169, C.CYAN_TRIM)
	parts.grip(C.SLATE_PLATE)
	parts.magazine(-10, 34, 88, 66, 28, C.IRON)
	parts.bipod(36, -385, 192, 6)
	parts.butt_pad(50, 359, 21)

# Continuous moulding from the tapered fore-end to the upper edge of
# the thumb opening. The return arm sweeps from the grip heel into the comb.
static func _stock(mesh: C) -> void:
	Profile.hull(mesh, C.SLATE_PLATE, [
		Vector4(-408, 62, 16, 10), Vector4(-400, 62, 21, 15),
		Vector4(-375, 62, 22, 16), Vector4(-138, 61, 23, 19),
		Vector4(-88, 58, 24, 22), Vector4(-50, 55, 24, 25),
		Vector4(36, 55, 24, 25), Vector4(98, 52, 23, 30),
		Vector4(137, 52, 21, 31), Vector4(163, 63, 19, 21),
		Vector4(189, 69, 18, 17), Vector4(240, 68, 20, 20),
		Vector4(275, 65, 21, 23), Vector4(331, 63, 20, 25)], 0.52)
	Profile.hull(mesh, C.SLATE_PLATE, [
		Vector4(155, -61, 14, 13), Vector4(174, -59, 17, 16),
		Vector4(191, -52, 16, 13), Vector4(221, -26, 14, 11),
		Vector4(242, -8, 14, 14), Vector4(259, 8, 17, 26),
		Vector4(273, 18, 20, 36), Vector4(310, 26, 20, 37),
		Vector4(332, 30, 19, 36)], 0.61)
	# Independent cheek saddle with rounded ends and two height adjusters.
	Profile.hull(mesh, C.SUIT, [
		Vector4(205, 104, 12, 4), Vector4(212, 106, 20, 10),
		Vector4(226, 107, 22, 13), Vector4(303, 107, 22, 13),
		Vector4(316, 105, 19, 11), Vector4(320, 104, 13, 6)], 0.76)
	for z: float in [229, 294]:
		mesh._cyl(Vector3(0, 0.081, z * 0.001), Vector3(0, 0.101, z * 0.001), 0.006, 0.006, C.IRON, 16)
	if mesh.low:
		return
	for s: float in [-1, 1]:
		Profile.hull(mesh, C.SUIT, [Vector4(-355, 62, 1, 3), Vector4(-344, 62, 2.5, 8),
			Vector4(-149, 62, 2.5, 8), Vector4(-136, 62, 1, 4)], 0.65, 21.5 * s)
		Profile.hull(mesh, C.ANODIZED, [Vector4(272, 20, 1, 3), Vector4(277, 24, 2, 8),
			Vector4(312, 30, 2, 8), Vector4(316, 31, 1, 3)], 0.8, 19.5 * s)
		for p: Vector3 in [Vector3(22, 63, -380), Vector3(24, 58, -93), Vector3(24, 52, 30),
				Vector3(22, 50, 120), Vector3(20, 70, 230), Vector3(21, 69, 294)]:
			Profile.disc(mesh, C.BLACK, p.y, p.z, (p.x - 3) * s, (p.x + 1) * s, 5)
			Profile.disc(mesh, C.IRON, p.y, p.z, (p.x + 0.5) * s, (p.x + 1.7) * s, 3.3, 6)
	mesh._cyl(Vector3(0, -0.020, 0.301), Vector3(0, 0.007, 0.301), 0.008, 0.008, C.BLACK, 16)
	mesh._cyl(Vector3(0, -0.025, 0.301), Vector3(0, -0.017, 0.301), 0.011, 0.011, C.SUIT, 16)

static func _action(mesh: C) -> void:
	Profile.hull(mesh, C.BLACK, [Vector4(-146, 93, 15, 16), Vector4(-137, 94, 19, 22),
		Vector4(142, 94, 21, 22), Vector4(164, 94, 19, 22), Vector4(174, 94, 14, 17)], 0.48)
	Profile.tube(mesh, C.IRON, 94, 168, 183, 15, 12)
	Profile.tube(mesh, C.BLACK, 94, 183, 192, 12, 10)
	# Polished carrier in its dark raceway, bolt knuckle and swept handle.
	Profile.hull(mesh, C.SEAL, [Vector4(-48, 94, 2, 6), Vector4(-42, 94, 3, 10),
		Vector4(61, 94, 3, 10), Vector4(69, 94, 2, 6)], 0.7, 19)
	mesh._cyl(Vector3(0.017, 0.094, -0.041), Vector3(0.017, 0.094, 0.052), 0.008, 0.008, C.EDGE, 24)
	Profile.disc(mesh, C.IRON, 94, 110, 16, 27, 10)
	mesh._cyl(Vector3(0.024, 0.094, 0.110), Vector3(0.050, 0.065, 0.124), 0.006, 0.0045, C.IRON, 16)
	mesh._loft(Vector3(0.050, 0.065, 0.124), [
		Vector4(-0.012, 0.003, 0.003, 0), Vector4(-0.009, 0.008, 0.008, 0),
		Vector4(-0.004, 0.011, 0.011, 0), Vector4(0.004, 0.011, 0.011, 0),
		Vector4(0.009, 0.008, 0.008, 0), Vector4(0.012, 0.003, 0.003, 0)], C.BLACK, Vector3.ZERO, 24, 1.0)
	if not mesh.low:
		Profile.hull(mesh, C.ANODIZED, [Vector4(-109, 94, 2, 4), Vector4(-93, 94, 3, 11),
			Vector4(81, 94, 3, 11), Vector4(95, 94, 2, 4)], 0.54, -19)
		Profile.disc(mesh, C.CYAN_TRIM, 93, 121, -19, -22, 5.5)

static func _barrel(mesh: C, parts: Fittings) -> void:
	if mesh.low:
		Profile.tube(mesh, C.IRON, 86, -739, -136, 12.5, 15)
	else:
		_fluted_tube(mesh)
	Profile.tube(mesh, C.BLACK, 86, -199, -139, 17, 18)
	Profile.tube(mesh, C.ANODIZED, 86, -747, -728, 16, 14)
	Profile.tube(mesh, C.CYAN_TRIM, 86, -740, -737, 16.2)
	# Open side ports between the baffles, and a recessed bore at the tip.
	for h: float in [-12, 12]:
		mesh._prism(Vector3(0, 86 + h, -764) * 0.001, Vector3(0.022, 0.007, 0.042), C.BLACK)
	Profile.tube(mesh, C.BLACK, 86, -767, -760, 15)
	parts.turn(Vector3(0, 86, -790), Vector3.BACK, C.IRON, [
		Vector2(9, 6), Vector2(1, 6), Vector2(0, 7), Vector2(0, 14), Vector2(1, 15), Vector2(9, 15)])
	Profile.tube(mesh, C.SEAL, 86, -782, -781, 14.9)

# Eight shallow flutes fade into the shoulder and the thread collar.
# Derive normals from the actual grooves so their highlights travel
# with the viewing angle instead of painting bright strips on the barrel.
static func _fluted_tube(mesh: C) -> void:
	var stations: Array[Vector2] = [
		Vector2(-739, 0), Vector2(-717, 0), Vector2(-712, 0.8),
		Vector2(-705, 1.6), Vector2(-433, 1.6), Vector2(-427, 0.8),
		Vector2(-422, 0), Vector2(-136, 0)]
	var groove := PackedFloat32Array([1, 0.83, 0.35, 0, 0, 0, 0.35, 0.83])
	var steps := groove.size() * 8
	var start := mesh.v.size()
	for section in stations:
		var radius := remap(section.x, -739, -136, 12.5, 15)
		for i in steps:
			var angle := TAU * float(i) / steps
			var r := radius - section.y * groove[i % groove.size()]
			mesh.v.append(Vector3(cos(angle) * r, 86 + sin(angle) * r, section.x) * 0.001)
			mesh.c.append(C.IRON)
	for j in stations.size():
		var base := start + j * steps
		for i in steps:
			var k := base + i
			var l := base + (i + 1) % steps
			var across := mesh.v[l] - mesh.v[base + posmod(i - 1, steps)]
			var axial := mesh.v[k + steps if j < stations.size() - 1 else k] - mesh.v[k - steps if j > 0 else k]
			mesh.n.append(across.cross(axial).normalized())
			if j > 0:
				mesh.idx.append_array(PackedInt32Array([k - steps, k, l - steps, l - steps, k, l]))
