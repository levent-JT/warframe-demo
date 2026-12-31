extends "res://scripts/weapons/geometry/weapon_components.gd"

# Skin geometry uses millimetres. In the side elevation the first coordinate
# is distance along the blade, the second is height. Relief is mirrored.
const P = preload("res://scripts/weapons/geometry/rifle_profiles.gd")
const INK := Color(.009,.014,.031,.61)
const BRONZE := Color(.34,.135,.038,.83)
const GILT := Color(.96,.55,.145,.84)
const PALE := Color(.98,.86,.54,.84)
const SILVER := Color(.78,.91,1.,.85)
const STEEL := Color(.18,.26,.39,.85)
const BLOOD := Color(.39,.009,.023,.24)
const LIGHT := Color(.68,.91,1.,.03)

func band(z: float, width: float, r: float, finish: Color, rear := -1.) -> void:
	P.tube(self,finish,0,-z-width*.5,-z+width*.5,r,rear)

func _facet(a: Vector3,b: Vector3,d: Vector3,finish: Color,outer: Vector3) -> void:
	var normal := (b-a).cross(d-a)
	if normal.length_squared() < .000001: return
	var k := v.size()
	var flip := normal.dot(outer)>0.
	normal = normal.normalized() * (1. if flip else -1.)
	for p: Vector3 in [a,b,d]:
		v.append(p*.001)
		n.append(normal)
		c.append(finish)
	idx.append_array(PackedInt32Array([k,k+2,k+1] if flip else [k,k+1,k+2]))

# Convex, faceted relief with an inset face and a contrasting bevel.
func inlay(points: PackedVector2Array, base: float, height: float, rim: Color, fill: Color, inset := .7) -> void:
	var center := Vector2.ZERO
	for p in points: center += p
	center /= points.size()
	for s: float in [-1.,1.]:
		var outside := Vector3.RIGHT*s
		var peak := Vector3((height+.18)*s,center.y,-center.x)
		for i in points.size():
			var a := points[i]
			var b := points[(i+1)%points.size()]
			var p := Vector3(base*s,a.y,-a.x)
			var q := Vector3(base*s,b.y,-b.x)
			var u := Vector3(height*s,lerpf(center.y,a.y,inset),-lerpf(center.x,a.x,inset))
			var w := Vector3(height*s,lerpf(center.y,b.y,inset),-lerpf(center.x,b.x,inset))
			_facet(p,q,u,rim,outside)
			_facet(u,q,w,rim,outside)
			_facet(u,w,peak,fill,outside)
			if base>0.:
				var dir := (p+q)*.5-peak
				dir.x = 0.
				var r := Vector3(0,p.y,p.z)
				var t := Vector3(0,q.y,q.z)
				_facet(r,p,t,rim,dir)
				_facet(t,p,q,rim,dir)

func gem(z: float,y: float,w: float,h: float,x: float,col: Color) -> void:
	inlay([Vector2(z-w,y),Vector2(z,y+h),Vector2(z+w,y),Vector2(z,y-h)],x,x+3.,BRONZE,GILT,.87)
	var corners := [Vector2(z-w*.83,y),Vector2(z,y+h*.78),Vector2(z+w*.83,y),Vector2(z,y-h*.78)]
	for s: float in [-1.,1.]:
		var peak := Vector3(s*(x+minf(h*.52,16.)+4.),y,-z)
		for j in 4:
			var a: Vector2 = corners[j]
			var b: Vector2 = corners[(j+1)%4]
			var p := Vector3(s*(x+3.4),a.y,-a.x)
			var q := Vector3(s*(x+3.4),b.y,-b.x)
			var u := p.lerp(peak,.52)
			var t := q.lerp(peak,.52)
			var tint := col.lightened(.16) if j == 0 else col.darkened(.35 if j == 2 else 0.)
			_facet(p,q,t,tint,Vector3.RIGHT*s)
			_facet(p,t,u,tint,Vector3.RIGHT*s)
			_facet(u,t,peak,LIGHT if j!=2 else col,Vector3.RIGHT*s)

func wire(points: PackedVector2Array,x: float,r: float,col: Color) -> void:
	for s: float in [-1.,1.]:
		for i in range(1,points.size()):
			var a := points[i-1]
			var b := points[i]
			_cyl(Vector3(s*x,a.y,-a.x)*.001,Vector3(s*x,b.y,-b.x)*.001,r*.001,r*.001,col,8,false,false)

# Vector4(distance, centre, half width, ridge). Bands run edge to spine.
func bevel(sections: Array[Vector4], profile: Array[Vector2], colors: Array[Color]) -> void:
	for i in range(1,sections.size()):
		for s: float in [-1.,1.]:
			for k in colors.size():
				var pts: Array[Vector3] = []
				for p: Vector4 in [sections[i-1],sections[i]]:
					for j in [k,k+1]:
						var d := profile[j]
						pts.append(Vector3(s*p.w*d.y,p.y+p.z*d.x,-p.x))
				_facet(pts[0],pts[1],pts[2],colors[k],Vector3.RIGHT*s)
				_facet(pts[1],pts[3],pts[2],colors[k],Vector3.RIGHT*s)

func handle(bottom: float, wrap: Color, lining: Color) -> void:
	band((80-bottom)*.5,80+bottom,15.8,lining)
	for z in [-bottom,76.]:
		band(z,21.,18.,INK)
		for d in [-9.,0.,9.]: band(z+d,3.,19.,GILT)
	band(-bottom-17.,16.,18.,BRONZE,11.)
	band(-bottom-27.,7.,12.,GILT,5.)
	var cells := roundi((bottom+56.)/22.)
	var gap := (bottom+56.)/cells
	for j in cells:
		var z := -bottom+11.+(j+.5)*gap
		for s: float in [-1.,1.]:
			for direction: float in [-1.,1.]:
				var prev := Vector3.ZERO
				for k in 9:
					var a := PI*k/8.
					var point := Vector3(s*16.*sin(a),16.*cos(a),-z+direction*gap*.53*cos(a))*.001
					if k: _cyl(prev,point,.0039,.0039,wrap,8,false,false)
					prev = point
		if j%3 == 1: P.disc(self,GILT,0,-z,-20.,20.,2.8,8)

func tassel(z: float,y: float,length: float,color: Color,fall: float) -> void:
	var top := Vector3(0,y,-z)
	var knot := top+Vector3(0,-fall*.24,length*.19)
	_cyl(top*.001,knot*.001,.004,.004,GILT)
	_shell(knot*.001,Vector3(.022,.024,.022),GILT)
	for j in 9:
		var a := j*TAU/9.
		var b := knot+Vector3(sin(a)*6.,-fall*.24+cos(a)*8.,.26*length)
		var c1 := top+Vector3(sin(a)*14.,-fall+cos(a)*17.,length-absf(cos(a))*12.)
		_cyl(knot*.001,b*.001,.003,.005,color,8)
		_cyl(b*.001,c1*.001,.005,.0004,color if j%4 else BRONZE,8)
