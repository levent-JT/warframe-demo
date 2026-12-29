extends RefCounted

# Vertex color alpha maps directly into runner_alloy.gdshader finishes:
#   <0.12 emissive micro-dot | 0.22 enamel plate | 0.40 matte polymer
#   0.58 anodized charcoal   | 0.80-0.86 brushed metal | 0.96 coated optic lens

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

func commit_mesh() -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	v.clear()
	n.clear()
	c.clear()
	idx.clear()
	return mesh

# Hard-surface chamfered rectangular prism with crisp 45-degree beveled corners.
func _prism(center: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO, chamfer := 0.16) -> void:
	var b := Basis.from_euler(rot)
	var hx := size.x*0.5
	var hy := size.y*0.5
	var hz := size.z*0.5
	var ch := minf(minf(hx,hz)*clampf(chamfer,0.04,0.40),hy*0.35)
	if low:
		_loft(center,[Vector4(-hy,hx,hz,0.0),Vector4(hy,hx,hz,0.0)],col,rot,4,0.25)
		return
	var prof: Array[Vector2] = [
		Vector2(hx,hz-ch),Vector2(hx-ch,hz),
		Vector2(-hx+ch,hz),Vector2(-hx,hz-ch),
		Vector2(-hx,-hz+ch),Vector2(-hx+ch,-hz),
		Vector2(hx-ch,-hz),Vector2(hx,-hz+ch)]
	var pnorm: Array[Vector2] = [
		Vector2(0.92,0.38),Vector2(0.38,0.92),
		Vector2(-0.38,0.92),Vector2(-0.92,0.38),
		Vector2(-0.92,-0.38),Vector2(-0.38,-0.92),
		Vector2(0.38,-0.92),Vector2(0.92,-0.38)]
	var ys := PackedFloat32Array([-hy,-hy+ch,hy-ch,hy])
	var sc := PackedFloat32Array([1.0-ch/maxf(hx,0.002)*0.45,1.0,1.0,1.0-ch/maxf(hx,0.002)*0.45])
	var sz := PackedFloat32Array([1.0-ch/maxf(hz,0.002)*0.45,1.0,1.0,1.0-ch/maxf(hz,0.002)*0.45])
	var start := v.size()
	for j in 4:
		var ny := -0.45 if j==0 else (0.45 if j==3 else 0.0)
		for i in 8:
			var pt := prof[i]
			v.append(center+b*Vector3(pt.x*sc[j],ys[j],pt.y*sz[j]))
			var pn := pnorm[i]
			n.append((b*Vector3(pn.x,ny,pn.y)).normalized())
			c.append(col)
		if j>0:
			for i in 8:
				var k := start+(j-1)*8+i
				var l := start+(j-1)*8+(i+1)%8
				idx.append_array(PackedInt32Array([k,l,k+8,l,l+8,k+8]))
	for end_i: int in [0,3]:
		var base := v.size()
		for i in 8:
			v.append(v[start+end_i*8+i])
			n.append(b.y if end_i==3 else -b.y)
			c.append(col)
		for i in range(1,7):
			idx.append_array(PackedInt32Array([base,base+i,base+i+1] if end_i==3 else [base,base+i+1,base+i]))

# Tapered hard-surface cylinder / cone with true conical normals and flat machined end caps.
func _cyl(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, sides := 12, cap_a := true, cap_b := true) -> void:
	var delta := b-a
	var length := delta.length()
	if length<0.0002: return
	var up := delta/length
	var ref := Vector3.RIGHT if absf(up.x)<0.85 else Vector3.FORWARD
	var right := up.cross(ref).normalized()
	var fwd := right.cross(up).normalized()
	var steps := maxi(6,sides/2) if low else sides
	var slope := (ra-rb)/length
	var start := v.size()
	for end_i in 2:
		var org := a if end_i==0 else b
		var r := ra if end_i==0 else rb
		for i in steps:
			var ang := TAU*float(i)/steps
			var radial := right*cos(ang)+fwd*sin(ang)
			v.append(org+radial*r)
			n.append((radial+up*slope).normalized())
			c.append(col)
	for i in steps:
		var k := start+i
		var l := start+(i+1)%steps
		idx.append_array(PackedInt32Array([k,l,k+steps,l,l+steps,k+steps]))
	if cap_a and ra>0.0002:
		var base := v.size()
		for i in steps:
			v.append(v[start+i])
			n.append(-up)
			c.append(col)
		for i in range(1,steps-1):
			idx.append_array(PackedInt32Array([base,base+i+1,base+i]))
	if cap_b and rb>0.0002:
		var base := v.size()
		for i in steps:
			v.append(v[start+steps+i])
			n.append(up)
			c.append(col)
		for i in range(1,steps-1):
			idx.append_array(PackedInt32Array([base,base+i,base+i+1]))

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
