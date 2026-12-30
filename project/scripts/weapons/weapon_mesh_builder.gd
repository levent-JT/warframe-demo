extends RefCounted

# Vertex color alpha maps directly into runner_alloy.gdshader finishes:
#   <0.12 emissive micro-dot | 0.22 enamel plate | 0.40 matte polymer
#   0.58 anodized charcoal   | 0.80-0.86 brushed metal | 0.96 lens, 0.99 coated ocular

const SUIT := Color(0.018, 0.024, 0.032, 0.40)
const SEAL := Color(0.005, 0.007, 0.011, 0.40)
const ANODIZED := Color(0.034, 0.040, 0.049, 0.58)
const IRON := Color(0.072, 0.084, 0.098, 0.80)
const EDGE := Color(0.24, 0.26, 0.28, 0.85)
const GOLD := Color(0.32, 0.185, 0.075, 0.82)
const CRIMSON := Color(0.42, 0.042, 0.052, 0.82)
const CYAN_TRIM := Color(0.048, 0.26, 0.34, 0.82)
const AMBER := Color(0.42, 0.22, 0.045, 0.82)
const PLATE := Color(0.44, 0.47, 0.50, 0.22)
const SLATE_PLATE := Color(0.10, 0.19, 0.22, 0.22)
const SCARLET_PLATE := Color(0.34, 0.062, 0.042, 0.22)
const VIOLET_PLATE := Color(0.14, 0.095, 0.24, 0.22)
const WOOD := Color(0.14, 0.068, 0.034, 0.40)
const LENS := Color(0.025, 0.085, 0.135, 0.96)
const GLOW := Color(0.72, 0.96, 0.94, 0.04)
const BLACK := Color(0.015, 0.021, 0.030, 0.86)

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var idx := PackedInt32Array()
var low := false

# World geometry batches everything. A viewmodel keeps moving groups in
# weapon space so the same profiles can follow the existing animation rig.
var split_actions := false
var actions := {}

func moving(part: StringName) -> RefCounted:
	if not split_actions:
		return self
	if not actions.has(part):
		actions[part] = get_script().new()
		actions[part].low = low
	return actions[part]

func append_geometry(other: RefCounted, origin := Vector3.ZERO, scale := 1.0) -> void:
	var base := v.size()
	for point: Vector3 in other.v:
		v.append(origin+point*scale)
	n.append_array(other.n)
	c.append_array(other.c)
	for index: int in other.idx:
		idx.append(base+index)

func commit_mesh(uv := PackedVector2Array(), tangents := PackedFloat32Array()) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	if not uv.is_empty():
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TANGENT] = tangents
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	v.clear()
	n.clear()
	c.clear()
	idx.clear()
	return mesh

# Tangent arcs meet flat sides with identical normals. The two end fillets
# contract about the corner centres, so long rails keep a constant edge width.
func _prism(center: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO, chamfer := 0.16) -> void:
	var b := Basis.from_euler(rot)
	var h := size * 0.5
	if low:
		_loft(center,[Vector4(-h.y,h.x,h.z,0.0),Vector4(h.y,h.x,h.z,0.0)],col,rot,8,0.25)
		return
	var radius := minf(minf(h.x,h.z)*clampf(chamfer,0.04,0.40),h.y*0.6)
	var edge := minf(radius*0.72,0.0016)
	var segments := 3 if radius >= 0.001 else 2
	var steps := 4*(segments+1)
	var start := v.size()
	for ring in 6:
		var tilt := float(ring-2 if ring<3 else ring-3)*PI/4.0
		var radial := cos(tilt)
		var ny := sin(tilt)
		var y := (-1.0 if ring<3 else 1.0)*(h.y-edge)+ny*edge
		var r := radius-edge*(1.0-radial)
		for corner in 4:
			var x := (h.x-radius)*(-1.0 if corner in [1,2] else 1.0)
			var z := (h.z-radius)*(1.0 if corner<2 else -1.0)
			for j in segments+1:
				var angle := (corner+float(j)/segments)*PI*0.5
				var axis := Vector3(cos(angle),0,sin(angle))
				v.append(center+b*(Vector3(x,y,z)+axis*r))
				n.append(b*(axis*radial+Vector3.UP*ny))
				c.append(col)
		if ring>0:
			_join_rings(v.size()-2*steps,steps)
	_cap(start,steps,false)
	_cap(start+5*steps,steps,true)

func _join_rings(start: int, steps: int, gap := 0) -> void:
	if gap == 0:
		gap = steps
	for i in steps:
		var k := start+i
		var l := start+(i+1)%steps
		idx.append_array(PackedInt32Array([k,l,k+gap,l,l+gap,k+gap]))

func _cap(base: int, steps: int, upper: bool) -> void:
	for i in range(1,steps-1):
		idx.append_array(PackedInt32Array([base,base+i,base+i+1] if upper else [base,base+i+1,base+i]))

# Keep authored flats on screw heads. Turn a small lip on capped round parts,
# leaving open ends exactly on their mating planes.
func _cyl(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, sides := 12, cap_a := true, cap_b := true) -> void:
	var delta := b-a
	var length := delta.length()
	if length<0.0002: return
	var up := delta/length
	var ref := Vector3.RIGHT if absf(up.x)<0.85 else Vector3.FORWARD
	var right := up.cross(ref).normalized()
	var fwd := right.cross(up).normalized()
	var steps := maxi(6,sides/2) if low else sides
	var largest := maxf(ra,rb)
	var turned := not low and sides>=10
	if turned:
		steps = maxi(steps,32 if largest>=0.014 else (24 if largest>=0.007 else 16))
	var slope := (ra-rb)/length
	var start := v.size()
	var gap := steps
	for end_i in 2:
		var org := a if end_i==0 else b
		var r := ra if end_i==0 else rb
		var capped := (cap_a if end_i==0 else cap_b) and r>0.0002
		var axis := -up if end_i==0 else up
		var edge := minf(0.00065,minf(length*0.20,r*0.09)) if turned and capped and absf(slope)<0.5 else 0.0
		for i in steps:
			var ang := TAU*float(i)/steps
			var radial := right*cos(ang)+fwd*sin(ang)
			v.append(org+radial*r-axis*edge)
			n.append((radial+up*slope).normalized())
			c.append(col)
		if capped:
			var base := v.size()
			for i in steps:
				var radial := (v[base-steps+i]-org+axis*edge).normalized()
				v.append(org+radial*(r-edge))
				n.append(axis)
				c.append(col)
			_cap(base,steps,end_i==1)
			if edge>0.0:
				for i in steps:
					var k := base+i
					var l := base+(i+1)%steps
					if end_i==0:
						idx.append_array(PackedInt32Array([k,l,k-steps,l,l-steps,k-steps]))
					else:
						idx.append_array(PackedInt32Array([k-steps,l-steps,k,l-steps,l,k]))
		if end_i==0 and capped:
			gap += steps
	_join_rings(start,steps,gap)

# Each station is (height, lateral radius, depth radius, swept centre).
func _loft(at: Vector3, rings: Array, color: Color, rot := Vector3.ZERO, count := 16, power := 0.68) -> void:
	var b := Basis.from_euler(rot)
	var steps := 8 if low else count
	var start := v.size()
	for j in rings.size():
		var r: Vector4 = rings[j]
		var d: Vector4 = rings[mini(j+1, rings.size()-1)] - rings[maxi(0, j-1)]
		for i in steps:
			var a := TAU * float(i) / steps
			var x := signf(cos(a)) * pow(absf(cos(a)), power)
			var z := signf(sin(a)) * pow(absf(sin(a)), power)
			v.append(at + b * Vector3(r.y*x, r.x, r.z*z + r.w))
			var nx := signf(x) * pow(absf(x), 2.0/power-1.0) / maxf(r.y, 0.001)
			var nz := signf(z) * pow(absf(z), 2.0/power-1.0) / maxf(r.z, 0.001)
			var ny := -(nx*x*d.y + nz*(z*d.z + d.w)) / maxf(d.x, 0.0001)
			n.append(b * Vector3(nx,ny,nz).normalized())
			c.append(color)
			if j > 0:
				var k := start + (j-1)*steps + i
				var l := start + (j-1)*steps + (i+1)%steps
				idx.append_array(PackedInt32Array([k,l,k+steps,l,l+steps,k+steps]))
	for end_i: int in [0, rings.size()-1]:
		var base := v.size()
		for i in steps:
			v.append(v[start + end_i*steps+i])
			n.append(b.y if end_i else -b.y)
			c.append(color)
		for i in range(1, steps-1):
			idx.append_array(PackedInt32Array([base,base+i,base+i+1] if end_i else [base,base+i+1,base+i]))

func _shell(p: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO, power := 0.57, steps := 16) -> void:
	var h := size.y*0.5
	var x := size.x*0.5
	var z := size.z*0.5
	_loft(p,[Vector4(-h,x*0.78,z*0.78,0),Vector4(-h*0.72,x,z,0),
		Vector4(h*0.66,x,z,0),Vector4(h,x*0.82,z*0.82,0)],col,rot,steps,power)

func _rod(a: Vector3, b: Vector3, radius: float, col: Color, power := 1.0) -> void:
	if power>=0.95:
		_cyl(a,b,radius,radius,col,10)
		return
	var r := Basis(Quaternion(Vector3.UP, (b-a).normalized()))
	_shell((a+b)*0.5, Vector3(2*radius,a.distance_to(b),2*radius),col,r.get_euler(),power,10)

# Segmented top Picatinny rail with machined cross-slot teeth.
func _rail(y: float, z_front: float, z_back: float, width := 0.022, col := BLACK) -> void:
	var length := z_back-z_front
	if length<=0.01: return
	_prism(Vector3(0,y,(z_front+z_back)*0.5),Vector3(width*0.78,0.0055,length),ANODIZED,Vector3.ZERO,0.22)
	if low:
		_prism(Vector3(0,y+0.0045,(z_front+z_back)*0.5),Vector3(width,0.0045,length),col,Vector3.ZERO,0.22)
		return
	var pitch := 0.0115
	var count := int(length/pitch)
	var z0 := z_back-0.006
	for i in count:
		var z := z0-float(i)*pitch
		if z<z_front+0.004: break
		_prism(Vector3(0,y+0.0048,z),Vector3(width,0.0045,0.0058),col,Vector3.ZERO,0.20)

# Contoured ergonomic pistol grip, open trigger guard & curved trigger.
func _ergo_grip_and_trigger(is_revolver := false) -> void:
	var grip_w := 0.031 if not is_revolver else 0.029
	var rake := -0.28 if not is_revolver else -0.32
	_prism(Vector3(0,-0.012,0.145),Vector3(grip_w,0.132,0.044),SUIT,Vector3(rake,0,0),0.26)
	_prism(Vector3(0,-0.075,0.163),Vector3(grip_w+0.003,0.011,0.048),BLACK,Vector3(rake,0,0),0.24)
	if not low:
		for j in 5:
			var t := float(j)
			_prism(Vector3(0,-0.062+t*0.012,0.161-t*0.0035),Vector3(grip_w+0.002,0.0035,0.045),ANODIZED,Vector3(rake,0,0),0.25)
		var arc: Array[Vector3] = [
			Vector3(0,-0.019,0.125),Vector3(0,-0.023,0.092),Vector3(0,-0.020,0.074),
			Vector3(0,-0.010,0.066),Vector3(0,0.024,0.066)]
		for i in arc.size()-1:
			_cyl(arc[i],arc[i+1],0.0038,0.0038,IRON,8)
		_cyl(Vector3(0,0.022,0.103),Vector3(0,-0.004,0.099),0.0036,0.0032,EDGE,8)
		_cyl(Vector3(0,-0.004,0.099),Vector3(0,-0.012,0.091),0.0032,0.0024,GOLD,8)
