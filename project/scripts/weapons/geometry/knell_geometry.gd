extends RefCounted

const C = preload("res://scripts/weapons/geometry/weapon_components.gd")
const Profile = preload("res://scripts/weapons/geometry/rifle_profiles.gd")
const Fittings = preload("res://scripts/weapons/geometry/precision_fittings.gd")

static func build_into(mesh: C) -> void:
	var fittings := Fittings.new(mesh)
	_frame(mesh)
	_cowl(mesh, fittings)
	_optic(mesh, fittings)
	mesh._ergo_grip_and_trigger(true)

static func _frame(mesh: C) -> void:
	# A dark continuous core shows through the split ivory shoulders.
	Profile.hull(mesh, C.ANODIZED, [
		Vector4(-93, 78, 10, 14), Vector4(-58, 70, 13, 20), Vector4(-21, 68, 16, 23),
		Vector4(34, 68, 16, 25), Vector4(60, 63, 15, 37), Vector4(113, 60, 15, 39),
		Vector4(132, 68, 14, 29), Vector4(144, 80, 9, 10)], 0.58)
	Profile.hull(mesh, C.PLATE, [
		Vector4(-114, 89, 12, 9), Vector4(-88, 93, 16, 14), Vector4(-28, 94, 18, 18),
		Vector4(37, 91, 18, 18), Vector4(79, 89, 19, 20), Vector4(115, 92, 17, 14),
		Vector4(139, 85, 10, 6)], 0.78)
	# A gold spine sweeps up and back between two ceramic petals behind the scope.
	Profile.hull(mesh, C.GOLD, [
		Vector4(64, 101, 3, 2), Vector4(103, 104, 11, 6), Vector4(124, 105, 9, 9),
		Vector4(140, 102, 6, 11), Vector4(151, 95, 3, 5), Vector4(154, 91, 1, 1)], 0.82)
	for side: float in [-1, 1]:
		Profile.hull(mesh, C.PLATE, [
			Vector4(61, 58, 2, 5), Vector4(83, 62, 4, 16), Vector4(106, 69, 5, 19),
			Vector4(126, 82, 5, 17), Vector4(137, 96, 3, 10), Vector4(144, 108, 1, 1)], 0.8, 14.5 * side)
		Profile.hull(mesh, C.GOLD, [
			Vector4(-61, 86, 1, 1), Vector4(-32, 79, 3, 4), Vector4(-7, 76, 4, 5),
			Vector4(19, 74, 3, 3), Vector4(51, 77, 3, 3), Vector4(87, 88, 3, 5),
			Vector4(113, 94, 2, 3), Vector4(132, 101, 1, 1)], 0.76, 17.5 * side)
		# Recessed side medallion with a faceted crystal.
		Profile.disc(mesh, C.GOLD, 82, -8, 14 * side, 21 * side, 16, 32)
		Profile.disc(mesh, C.BLACK, 82, -8, 20 * side, 22 * side, 12.5, 32)
		Profile.disc(mesh, C.GOLD, 82, -8, 21 * side, 23 * side, 10, 4)
		Profile.disc(mesh, C.GLOW, 82, -8, 22 * side, 23.6 * side, 6.5, 4)
		if mesh.low:
			continue
		Profile.hull(mesh, C.GOLD, [
			Vector4(78, 54, 0.6, 1), Vector4(103, 60, 2, 3),
			Vector4(121, 72, 2, 3), Vector4(134, 90, 0.6, 1)], 0.72, 17 * side)
		for i in 3:
			var z := 0.025 + 0.012 * i
			var y := 0.089 + 0.002 * i
			mesh._prism(Vector3(0.0176 * side, y, z), Vector3(0.003, 0.012, 0.004),
				C.ANODIZED, Vector3(0.52, 0, 0))
	# Inset jewel and a fine central ridge facing the player at hip fire.
	if not mesh.low:
		Profile.hull(mesh, C.BLACK, [
			Vector4(96, 109, 1, 1), Vector4(127, 113, 6, 2.5), Vector4(140, 112, 2, 2)], 0.8)
		Profile.hull(mesh, C.GLOW, [
			Vector4(108, 112, 0.6, 0.5), Vector4(127, 115, 3, 1.2), Vector4(137, 114, 1, 0.7)], 0.8)

static func _cowl(mesh: C, fittings: Fittings) -> void:
	Profile.tube(mesh, C.BLACK, 86, -237, -78, 10, 12.5)
	fittings.turn(Vector3(0, 86, 0), Vector3.BACK, C.GOLD, [
		Vector2(-233, 6), Vector2(-248, 6), Vector2(-250, 7), Vector2(-250, 10),
		Vector2(-245, 12), Vector2(-230, 12), Vector2(-228, 9)])
	Profile.tube(mesh, C.SEAL, 86, -239, -236, 7)
	# The two cheek guards part over the barrel before joining at the root.
	for side: float in [-1, 1]:
		Profile.hull(mesh, C.PLATE, [
			Vector4(-245, 84, 1, 3), Vector4(-229, 82, 4, 13), Vector4(-207, 81, 5, 17),
			Vector4(-176, 83, 5, 15), Vector4(-123, 88, 6, 16), Vector4(-84, 87, 6, 19),
			Vector4(-56, 85, 7, 17), Vector4(-32, 84, 4, 7)], 0.78, 12.5 * side)
		Profile.hull(mesh, C.GOLD, [
			Vector4(-232, 82, 0.8, 1), Vector4(-202, 85, 1.8, 3), Vector4(-158, 92, 2.2, 3),
			Vector4(-116, 95, 2.8, 4), Vector4(-78, 94, 3, 5), Vector4(-49, 88, 2.8, 4),
			Vector4(-20, 81, 1.8, 1)], 0.8, 17.2 * side)
		if not mesh.low:
			Profile.hull(mesh, C.BLACK, [
				Vector4(-178, 78, 0.7, 0.6), Vector4(-128, 81, 1.6, 4),
				Vector4(-92, 81, 1.6, 4), Vector4(-61, 78, 0.8, 0.8)], 0.85, 18 * side)
			Profile.hull(mesh, C.GLOW, [
				Vector4(-150, 80, 0.5, 0.4), Vector4(-102, 81, 0.7, 1.4),
				Vector4(-81, 80, 0.5, 0.4)], 0.8, 19.3 * side)
	# Suspended crescent leaves daylight between the barrel and its lower fairing.
	Profile.hull(mesh, C.GOLD, [
		Vector4(-223, 72, 7, 4), Vector4(-208, 60, 10, 8), Vector4(-174, 47, 8, 7),
		Vector4(-144, 44, 6, 5), Vector4(-112, 49, 7, 4), Vector4(-67, 63, 12, 9),
		Vector4(-34, 69, 8, 6)], 0.9)
	Profile.hull(mesh, C.PLATE, [
		Vector4(-203, 55, 6, 2), Vector4(-172, 42, 7, 6), Vector4(-143, 39, 6, 6),
		Vector4(-103, 46, 4, 4), Vector4(-78, 53, 1, 1)], 0.8)
	for z: float in [-213, -164, -121]:
		Profile.tube(mesh, C.GOLD, 86, z, z + 5, 12)

static func _optic(mesh: C, fittings: Fittings) -> void:
	# Twin saddle mounts leave a visible slot above the central shoulders.
	for z: float in [-62, 17]:
		Profile.hull(mesh, C.GOLD, [
			Vector4(z - 18, 108, 8, 4), Vector4(z - 8, 116, 11, 13),
			Vector4(z + 8, 115, 11, 14), Vector4(z + 18, 108, 8, 4)])
		Profile.tube(mesh, C.GOLD, 136, z - 6, z + 6, 15.8)
	var centre := Vector3(0, 136, 0)
	fittings.turn(centre, Vector3.BACK, C.PLATE, [
		Vector2(-121, 18), Vector2(-101, 18), Vector2(-85, 15), Vector2(-61, 14),
		Vector2(-15, 12), Vector2(19, 13), Vector2(43, 16), Vector2(62, 16)])
	fittings.turn(centre, Vector3.BACK, C.GOLD, [
		Vector2(-115, 14), Vector2(-127, 14), Vector2(-129, 16), Vector2(-129, 18),
		Vector2(-126, 19.5), Vector2(-114, 19.5), Vector2(-111, 17)])
	Profile.tube(mesh, C.LENS, 136, -122, -119, 14.5)
	fittings.turn(centre, Vector3.BACK, C.GOLD, [
		Vector2(48, 15), Vector2(51, 17.5), Vector2(66, 17.5),
		Vector2(69, 16), Vector2(69, 13), Vector2(66, 12.5)])
	fittings.turn(centre, Vector3.BACK, C.BLACK, [
		Vector2(64, 14), Vector2(70, 15.5), Vector2(74, 14.5),
		Vector2(74, 12.5), Vector2(70, 11.5), Vector2(67, 11.5)])
	# The convex lens apex is exactly at vm_sight, y = 136, z = 74.
	fittings.turn(centre, Vector3.BACK, C.LENS, [
		Vector2(70, 12), Vector2(72.5, 8), Vector2(73.95, 2)])
	Profile.tube(mesh, C.LENS, 136, 72, 74, 2.4)
	if mesh.low:
		return
	for z: float in [-100, -93, 43]:
		Profile.tube(mesh, C.GOLD, 136, z, z + 2, 18.2 if z < 0 else 16.6)
	for side: float in [-1, 1]:
		Profile.hull(mesh, C.GOLD, [
			Vector4(-86, 139, 1, 1), Vector4(-52, 136, 2, 3), Vector4(-14, 136, 3, 5),
			Vector4(22, 136, 2, 3), Vector4(41, 139, 1, 1)], 0.74, 13 * side)
		Profile.disc(mesh, C.BLACK, 136, -14, 14 * side, 16.6 * side, 6.8)
		Profile.disc(mesh, C.GOLD, 136, -14, 16 * side, 17 * side, 5.8, 8)
		Profile.disc(mesh, C.GLOW, 136, -14, 17 * side, 17.5 * side, 3, 4)
	for i in 16:
		var angle := TAU * float(i) / 16
		var point := Vector3(0.0175 * cos(angle), 0.136 + 0.0175 * sin(angle), 0.058)
		mesh._prism(point, Vector3(0.001, 0.0016, 0.009), C.ANODIZED, Vector3(0, 0, angle))
