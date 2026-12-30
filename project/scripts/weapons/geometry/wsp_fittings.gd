extends "res://scripts/weapons/weapon_mesh_builder.gd"

# smg.glb local millimetres. Leave the left charging slot, right ejection port
# and the PEQ rail exposed. The original articulated parts remain independent.
func generate() -> void:
	# The end cap carries both sliding rails. Keep the stock visibly open below them.
	_profile(ANODIZED, 0, [Vector4(137,67,19,23), Vector4(144,66,22,28),
			Vector4(154,65,22,27), Vector4(162,63,18,19)])
	_profile(SUIT, 0, [Vector4(186,75,13,3), Vector4(204,78,19,9),
			Vector4(230,80,20,12), Vector4(273,80,20,12), Vector4(289,77,17,10)])
	_profile(BLACK, 0, [Vector4(266,48,13,6), Vector4(276,44,17,15),
			Vector4(288,33,19,35), Vector4(296,31,17,36)])
	for side: float in [-1,1]:
		_profile(IRON, 16.5*side, [Vector4(149,72,6,8), Vector4(166,72,6.5,7),
				Vector4(174,72,5.5,5.5)])
		_profile(BLACK, 16.5*side, [Vector4(148,48,6,7), Vector4(166,48,5,5)])
		_profile(ANODIZED, 19*side, [Vector4(201,76,2,3), Vector4(220,79,3,7),
				Vector4(270,79,3,7), Vector4(284,76,2,4)])
		# Fluted lower receiver and the lower edge of the vented handguard.
		_profile(IRON, 19*side, [Vector4(-241,49,2,2), Vector4(-220,47,4,3),
				Vector4(-97,47,4,3), Vector4(-75,49,2,2)])
		_profile(ANODIZED, 20*side, [Vector4(-76,57,2,9), Vector4(-66,58,4,12),
				Vector4(-34,58,4,12), Vector4(-12,63,3.5,6)])
		_profile(SUIT, 20*side, [Vector4(-55,23,2,13), Vector4(-46,21,3,17),
				Vector4(-15,21,3,17), Vector4(-5,25,2,11)])
		_profile(BLACK, 21.5*side, [Vector4(67,60,2,4), Vector4(78,60,2.5,8),
				Vector4(123,60,2.5,8), Vector4(142,64,2,5)])
		if low:
			continue
		_profile(CYAN_TRIM, 21.7*side, [Vector4(221,80,1,1), Vector4(270,80,1,1.8)])
		for z: int in [-46,-35,-24]:
			_prism(Vector3(23*side,21,z)*0.001, Vector3(0.002,0.023,0.003), BLACK, Vector3(-0.31,0,0))
		for z: int in [113,120,127,134]:
			_prism(Vector3(23*side,61,z)*0.001, Vector3(0.003,0.012,0.003), IRON, Vector3(0.32,0,0))
		for pivot: Vector2 in [Vector2(65,149),Vector2(47,283)]:
			var at := Vector3(0,pivot.x,pivot.y)*0.001
			var axis := Vector3.RIGHT*side*0.001
			_cyl(at+axis*17, at+axis*23, 0.007,0.007,BLACK,20)
			_cyl(at+axis*23, at+axis*24, 0.004,0.004,IRON,6)
	# Asymmetric inspection cover opposite the moving bolt, outlined by a gasket.
	_profile(BLACK, -22, [Vector4(-10,63,1,5), Vector4(1,63,3,8),
			Vector4(56,63,3,8), Vector4(70,61,1,4)])
	_profile(IRON, -24, [Vector4(-2,63,1,3), Vector4(7,63,1.6,5),
			Vector4(51,63,1.6,5), Vector4(59,62,1,3)])

# z, height, lateral and vertical radii. Rotate a superelliptic loft along Z.
func _profile(finish: Color, x: float, stations: Array[Vector4]) -> void:
	var rings: Array[Vector4] = []
	for s in stations:
		rings.append(Vector4(s.x,s.z,s.w,-s.y)*0.001)
	_loft(Vector3(x*0.001,0,0), rings, finish, Vector3(PI/2,0,0), 20, 0.52)
