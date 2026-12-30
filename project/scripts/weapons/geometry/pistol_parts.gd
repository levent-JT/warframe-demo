extends RefCounted

const Components = preload("res://scripts/weapons/geometry/weapon_components.gd")
var mesh: Components

func _init(target: Components) -> void:
	mesh = target

# All pistol profiles use millimetres in weapon space. +Z points at the player.
func block(center: Vector3, size: Vector3, color: Color, rake := 0.0) -> void:
	mesh._prism(center * 0.001, size * 0.001, color, Vector3(rake, 0, 0), 0.24)

func turn(a: Vector3, b: Vector3, radius: float, color: Color, sides := 16) -> void:
	mesh._cyl(a * 0.001, b * 0.001, radius * 0.001, radius * 0.001, color, sides)

# Clockwise front faces. Duplicate edges only between hard planes.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var normal := (c - a).cross(d - b).normalized()
	var base := mesh.v.size()
	for pos: Vector3 in [a, b, c, d]:
		mesh.v.append(pos * 0.001)
		mesh.n.append(normal)
		mesh.c.append(color)
	mesh.idx.append_array(PackedInt32Array([base, base+2, base+1, base, base+3, base+2]))

# Sweep an octagonal section, stations = (Z, floor, roof, half width).
# Shoulder heights and the width of the flat top control the slide silhouette.
func sweep(color: Color, stations: Array[Vector4], shoulder := 0.22, crown := 0.74) -> void:
	var prev := PackedVector3Array()
	for st in stations:
		var z := st.x
		var floor_y := st.y
		var roof := st.z
		var w := st.w
		var top := roof - (roof - floor_y) * shoulder
		var bottom := floor_y + minf(0.17 * (roof - floor_y), w * 0.28)
		var ring := PackedVector3Array([
			Vector3(-0.78*w, floor_y, z), Vector3(0.78*w, floor_y, z),
			Vector3(w, bottom, z), Vector3(w, top, z),
			Vector3(crown*w, roof, z), Vector3(-crown*w, roof, z),
			Vector3(-w, top, z), Vector3(-w, bottom, z)])
		if not prev.is_empty():
			for i in 8:
				var j := (i + 1) % 8
				_quad(prev[i], prev[j], ring[j], ring[i], color)
		else:
			_end_face(ring, Vector3.FORWARD, color)
		prev = ring
	_end_face(prev, Vector3.BACK, color)

func _end_face(ring: PackedVector3Array, normal: Vector3, color: Color) -> void:
	var base := mesh.v.size()
	for pos in ring:
		mesh.v.append(pos * 0.001)
		mesh.n.append(normal)
		mesh.c.append(color)
	for i in range(1, ring.size() - 1):
		if normal.z < 0:
			mesh.idx.append_array(PackedInt32Array([base, base+i, base+i+1]))
		else:
			mesh.idx.append_array(PackedInt32Array([base, base+i+1, base+i]))

# Extrude a side elevation (z,y pairs) along X. Concave edges allow open guards.
func panel(color: Color, x0: float, x1: float, zy: PackedFloat32Array) -> void:
	var path := PackedVector2Array()
	for i in range(0, zy.size(), 2):
		path.append(Vector2(zy[i], zy[i+1]))
	if Geometry2D.is_polygon_clockwise(path):
		path.reverse()
	var indices := Geometry2D.triangulate_polygon(path)
	assert(not indices.is_empty())
	var left := minf(x0, x1)
	var right := maxf(x0, x1)
	for x: float in [left, right]:
		var base := mesh.v.size()
		for pt in path:
			mesh.v.append(Vector3(x, pt.y, pt.x) * 0.001)
			mesh.n.append(Vector3.RIGHT if x == right else Vector3.LEFT)
			mesh.c.append(color)
		for i in range(0, indices.size(), 3):
			var a := base + indices[i]
			var b := base + indices[i+1]
			var c := base + indices[i+2]
			mesh.idx.append_array(PackedInt32Array([a,b,c] if x == right else [a,c,b]))
	for i in path.size():
		var a := path[i]
		var b := path[(i+1) % path.size()]
		_quad(Vector3(left,a.y,a.x), Vector3(right,a.y,a.x),
				Vector3(right,b.y,b.x), Vector3(left,b.y,b.x), color)

# Flared backstrap, palm swell and heel tied to the existing hand/reload sockets.
func lower(frame: Color, trim: Color, magazine_end := -80.0, square := false, fixed_plate := true) -> void:
	panel(frame, -13, 13, [28,57, 135,60, 150,50, 141,27, 110,9, 95,20, 76,26, 55,28])
	mesh._loft(Vector3.ZERO, [
		Vector4(-0.075,0.016,0.023,0.164), Vector4(-0.067,0.0156,0.023,0.162),
		Vector4(-0.038,0.0165,0.0245,0.153), Vector4(-0.012,0.0158,0.023,0.145),
		Vector4(0.016,0.0148,0.021,0.135), Vector4(0.036,0.016,0.024,0.131),
		Vector4(0.052,0.015,0.029,0.134)], Components.SUIT, Vector3.ZERO, 24, 0.57)
	if fixed_plate:
		block(Vector3(0,-74,164), Vector3(34,9,49), Components.BLACK, -0.28)
	if magazine_end < -82:
		var h := -magazine_end - 70
		var middle := Vector3(0, -70 - h*0.5, 163 + h*0.144)
		block(middle, Vector3(26,h*1.05,39), Components.ANODIZED, -0.28)
		block(middle + Vector3(0,-h*0.5,h*0.144), Vector3(32,12,45), trim, -0.28)
		if not mesh.low:
			for s: float in [-1,1]:
				block(middle + Vector3(13*s,0,-8), Vector3(1.6,h-14,4), Components.IRON, -0.28)
			for i in range(86, int(-magazine_end)-11, 10):
				var pt := Vector3(0,-i,163+(i-70)*0.288+20)
				turn(pt, pt + Vector3.BACK*1.2, 1.8, Components.SEAL, 10)
	if square:
		panel(frame,-6,6,[55,34, 70,32, 71,-8, 76,-14, 114,-14, 125,-3, 128,-22,
				69,-22, 62,-15, 62,17, 55,24])
	else:
		panel(frame,-6,6,[51,34, 74,30, 69,16, 70,1, 77,-10, 91,-15, 107,-14,
				119,-7, 125,2, 129,-20, 111,-22, 89,-22, 72,-16, 64,-5, 61,14, 58,24])
	panel(Components.BLACK,-4,4,[95,26, 110,23, 105,12, 102,2, 100,-5, 92,-11,
			89,-9, 95,-2, 96,6, 93,14])
	if mesh.low:
		return
	panel(trim,-1.6,1.6,[95,14, 98,11, 98,-1, 91,-10, 89,-7, 93,2])
	for s: float in [-1,1]:
		panel(Components.ANODIZED,13*s,16.8*s,[119,19, 130,17, 166,-65, 147,-66])
		for i in 8:
			var y := -7.0 - i*7.4
			var z := 135.0 + i*2.7
			panel(Components.BLACK,16*s,17.4*s,[z,y, z+11,y+4, z+12,y+1, z+1,y-3])
		turn(Vector3(12*s,26,117), Vector3(17*s,26,117), 5, Components.BLACK)
		turn(Vector3(17*s,26,117), Vector3(17.8*s,26,117), 3.4, Components.IRON)

# An actual recessed bore, with a tapered metal lip and dark inside wall.
func muzzle(z: float, y: float, outer: float, inner: float, color: Color) -> void:
	var steps := 12 if mesh.low else 32
	var at := Vector3(0,y,z)
	mesh._cyl((at + Vector3.BACK*28)*0.001, at*0.001, outer*0.001,
			outer*0.001, color, 24 if mesh.low else steps, true, false)
	turn(at + Vector3.BACK*5, at + Vector3.BACK*4, inner+0.3, Components.SEAL, steps)
	for i in steps:
		var a := Vector3.RIGHT.rotated(Vector3.BACK, TAU*i/steps)
		var b := Vector3.RIGHT.rotated(Vector3.BACK, TAU*(i+1)/steps)
		var lip := at + Vector3.BACK*0.7
		_quad(at+a*outer, lip+a*inner, lip+b*inner, at+b*outer, color)
		_quad(lip+a*inner, lip+a*inner+Vector3.BACK*4, lip+b*inner+Vector3.BACK*4,
				lip+b*inner, Components.BLACK)

# Unobstructed central channel, with a real front blade just below vm_sight.
func sights(z_front: float, z_rear: float, line: float, base: float, dots: Color, width := 13.0) -> void:
	panel(Components.BLACK, -2.8, 2.8, [z_front-11,base-1, z_front-4,line-1,
			z_front+6,line-1, z_front+7,base-1])
	sweep(Components.BLACK,[Vector4(z_rear-12,base-1,line-6,width-3),
			Vector4(z_rear+6,base-1,line-6,width)])
	for s: float in [-1,1]:
		panel(Components.BLACK,4.8*s,width*s,[z_rear-10,line-7, z_rear-3,line-1,
				z_rear+6,line-1, z_rear+6,line-7])
		if not mesh.low:
			turn(Vector3(8.4*s,line-3.5,z_rear+6), Vector3(8.4*s,line-3.5,z_rear+6.6), 1.45, dots)
	if not mesh.low:
		turn(Vector3(0,line-3.5,z_front+6), Vector3(0,line-3.5,z_front+7), 1.65, dots)
