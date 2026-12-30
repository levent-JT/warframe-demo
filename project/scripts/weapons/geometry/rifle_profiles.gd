extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")

# Profiles are in model millimetres, with stations running from muzzle to heel.
# Vector4(z, centre height, half width, half height). Power 1 gives an ellipse.
static func hull(mesh: Components, finish: Color, sections: Array[Vector4], power := 0.48, x := 0.0) -> void:
	var rings: Array[Vector4] = []
	for s in sections:
		rings.append(Vector4(s.x, s.z, s.w, -s.y) * 0.001)
	mesh._loft(Vector3(x * 0.001, 0, 0), rings, finish, Vector3(PI / 2, 0, 0), 24, power)

static func tube(mesh: Components, finish: Color, y: float, front: float, rear: float, r: float, back_r := -1.0) -> void:
	mesh._cyl(Vector3(0, y, front) * 0.001, Vector3(0, y, rear) * 0.001,
		r * 0.001, (r if back_r < 0 else back_r) * 0.001, finish, 32)

static func disc(mesh: Components, finish: Color, y: float, z: float, start: float, end: float, radius: float, sides := 20) -> void:
	mesh._cyl(Vector3(start, y, z) * 0.001, Vector3(end, y, z) * 0.001,
		radius * 0.001, radius * 0.001, finish, sides)
