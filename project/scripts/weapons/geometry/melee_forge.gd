extends "res://scripts/weapons/geometry/melee_ornament.gd"

# The alpha values correspond to finishes in melee_forge.gdshader.
const POLISH := Color(.66,.685,.69,.96)
const SATIN := Color(.414,.435,.45,.82)
const BLUED := Color(.119,.134,.144,.73)
const OXIDE := Color(.038,.041,.044,.58)
const BRASS := Color(.49,.29,.106,.78)
const TARNISH := Color(.202,.112,.048,.64)
const HIDE := Color(.053,.019,.009,.14)
const CORD := Color(.013,.012,.012,.06)
const PLAIT := Color(.064,.022,.009,.27)
const ASH := Color(.241,.121,.047,.42)

# A turned or forged part along the weapon axis. Each station specifies
# distance from the hand, lateral radius, vertical radius, vertical offset.
func turned(stations: Array[Vector4], finish: Color, power := 1.) -> void:
	var sections := []
	for p in stations:
		sections.append(p*.001)
	_loft(Vector3.ZERO,sections,finish,Vector3(-PI*.5,0.,0.),32,power)

func pin(z: float, y: float, x: float, radius: float, col: Color) -> void:
	P.disc(self,col,y,-z,-x,x,radius)
	for s: float in [-1.,1.]:
		_cyl(Vector3(s*x,y,-z)*.001,Vector3(s*(x+.76),y,-z)*.001,
				radius*.001,radius*.00074,col,16)

func cord_path(points: PackedVector3Array, radius: float, finish: Color, sides := 8) -> void:
	# Share rings along bends. Individual cylinders leave slits at the outer rim.
	var last := points.size()-1
	var closed := points[0].distance_squared_to(points[last]) < .0001
	var right := Vector3.BACK if closed else Vector3.RIGHT
	for i in points.size():
		var a := points[i-1] if i else points[last-1 if closed else 0]
		var b := points[i+1] if i<last else points[1 if closed else last]
		var tangent := a.direction_to(b)
		right = right.slide(tangent).normalized()
		var across := right.cross(tangent)
		for j in sides:
			var angle := TAU*j/sides
			var normal := right*cos(angle)+across*sin(angle)
			v.append((points[i]+radius*normal)*.001)
			n.append(normal)
			c.append(finish)
		if i: _join_rings(v.size()-2*sides,sides)

# Flat wrapped strips follow an oval cross section. Rolled edges have their
# own normals and a small relief so bindings stay legible at grazing angles.
func strip(rx: float, ry: float, path: PackedVector2Array, width: float, height: float, finish: Color) -> void:
	var last: Array[Vector3] = []
	var profile := [Vector2(-.5,-.45),Vector2(-.42,.85),Vector2(0,1),Vector2(.42,.85),Vector2(.5,-.45)]
	for pos in path:
		var radial := Vector3(cos(pos.x),sin(pos.x),0)
		var row: Array[Vector3] = []
		for d: Vector2 in profile:
			var point := Vector3(rx*radial.x,ry*radial.y,-pos.y-width*d.x)
			row.append(point+radial*(d.y*height))
		if not last.is_empty():
			for k in range(1,row.size()):
				_facet(last[k-1],row[k-1],row[k],finish,radial)
				_facet(last[k-1],row[k],last[k],finish,radial)
		last = row

func spiral(start: float, end: float, radius: float, turns: int, finish: Color) -> void:
	var points := PackedVector2Array()
	var count := turns*(12 if low else 24)
	for i in range(count+1):
		var t := float(i)/count
		points.append(Vector2(t*turns*TAU,lerpf(start,end,t)))
	strip(radius,radius,points,(end-start)/turns*1.02,.67,finish)

func binding(z: float, rows: int, radius: float, finish: Color) -> void:
	for j in rows:
		var p := z+j*1.95
		band(p,1.92,radius,finish)
