extends SceneTree

# Bake once in the editor build of Godot. Only the clothing proxy of the CC0
# MakeHuman hm08 mesh is used. Geometry below is authored in millimetres.
const Plan = preload("res://scripts/characters/body_plan.gd")
const SOURCE_HASH := "8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c"
const FLEX := Color(0.022,0.027,0.032,0.4)
const RUBBER := Color(0.009,0.012,0.016,0.4)
const SHELL := Color(0.108,0.137,0.155,0.65)
const SLATE := Color(0.051,0.067,0.080,0.64)
const METAL := Color(0.16,0.183,0.185,0.8)
const BRONZE := Color(0.30,0.184,0.098,0.83)
const GLASS := Color(0.014,0.029,0.033,0.95)
const INSET := Color(0.62,0.62,0.62,0.0)
const MARK := Color(0.12,0.14,0.148,0.2)
const BACK := Vector3.BACK
const FRONT := Vector3.FORWARD
const UP := Vector3.UP

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var contours := PackedVector2Array()
var weights := PackedFloat32Array()
var joints := PackedInt32Array()
var triangles := PackedInt32Array()
var low := false
var bone := 0
var side := 1.0

func _initialize() -> void:
	var source := ProjectSettings.globalize_path("res://../tools/godot/localappdata/runner_base.obj")
	if OS.get_cmdline_user_args().size():
		source = OS.get_cmdline_user_args()[0]
	if FileAccess.get_sha256(source) != SOURCE_HASH:
		printerr("Expected the CC0 MakeHuman hm08 base.obj (see README) at ",source)
		quit(1)
		return
	for lod in 2:
		low = lod==1
		if not low:
			_liner(source)
		_core()
		for i in 2:
			side = i*2-1
			_back()
			_mask()
			_front()
			_leg(3+6*i)
			_arm(6+6*i)
		if not _save("runner_far" if low else "runner"):
			quit(1)
			return
	quit()

func _save(id: String) -> bool:
	for i in normals.size():
		normals[i] = normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = contours
	arrays[Mesh.ARRAY_BONES] = joints
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	print(id,": ",vertices.size()," vertices, ",triangles.size()/3," triangles")
	var result := ResourceSaver.save(mesh,"res://assets/models/"+id+".res",ResourceSaver.FLAG_COMPRESS)
	vertices.clear()
	normals.clear()
	colors.clear()
	contours.clear()
	joints.clear()
	weights.clear()
	triangles.clear()
	return result==OK

func _vertex(p: Vector3, c: Color, a: int, b := 0, t := 0.0, uv := Vector2.ZERO) -> void:
	vertices.append(p)
	normals.append(Vector3.ZERO)
	colors.append(c)
	contours.append(uv)
	joints.append_array(PackedInt32Array([a,b,0,0]))
	weights.append_array(PackedFloat32Array([1-t,t,0.0,0.0]))

func _triangle(a: int,b: int,c: int) -> void:
	triangles.append_array(PackedInt32Array([a,b,c]))
	var n := (vertices[c]-vertices[a]).cross(vertices[b]-vertices[a]).normalized()
	normals[a] += n
	normals[b] += n
	normals[c] += n

func _liner(source: String) -> void:
	var input := FileAccess.open(source,FileAccess.READ)
	var proxy := false
	var obj := PackedVector3Array([Vector3.ZERO])
	var refs := {}
	while not input.eof_reached():
		var line := input.get_line()
		if line.begins_with("g "):
			if proxy:
				break
			proxy = line=="g helper-tights"
		elif line.begins_with("v "):
			var v := line.split_floats(" ",false)
			obj.append(Vector3(v[1],v[2],v[3]))
		elif proxy and line.begins_with("f "):
			var face := PackedInt32Array()
			for token in line.substr(2).split(" ",false):
				var i := token.get_slice("/",0).to_int()
				if not refs.has(i):
					refs[i] = vertices.size()
					_fit(obj[i])
				face.append(refs[i])
			for k in range(2,face.size()):
				_triangle(face[0],face[k-1],face[k])

# Fit A-pose sleeves and trousers into the game's bind pose, preserving the
# original joint loops. Smooth weight transitions keep the flex zones continuous.
func _fit(raw: Vector3) -> void:
	var x := absf(raw.x)
	var y := raw.y
	var s := signf(raw.x)
	var thigh := 3 if s<0 else 9
	var arm := thigh+3
	var p := Vector3(raw.x*lerpf(0.087,0.109,smoothstep(1.3,4.7,y)),
		(y-0.486)*0.1065, (0.30-raw.z)*0.084)
	var a := 0
	var b := 1
	var t := smoothstep(1.2,3.7,y)
	if y<1.1:
		var leg := smoothstep(-0.50,0.78,0.15-y+0.43*x)
		var upper := Vector3(1.104,0.486,0.123)
		var knee := Vector3(1.581,-3.695,0.32)
		var ankle := Vector3(2.196,-7.448,-0.009)
		if y < -2.7:
			a = thigh
			b = thigh+1
			t = smoothstep(2.95,4.34,-y)
			p = _straight(raw,upper,knee,a,0.89).lerp(_straight(raw,knee,ankle,b,0.92),t)
			if y < -6.6:
				a = b
				b += 1
				t = smoothstep(6.7,7.6,-y)
				p = p.lerp(Plan.REST[b]+(raw-Vector3(s*ankle.x,ankle.y,ankle.z))*Vector3(0.1,0.098,-0.096),t)
		else:
			b = thigh
			t = leg
			p = p.lerp(_straight(raw,upper,knee,b,0.89),leg)
	elif x > 1.28:
		var shoulder := Vector3(1.677,5.246,0.146)
		var elbow := Vector3(3.129,3.493,0.132)
		var wrist := Vector3(4.312,2.452,1.757)
		var sleeve := smoothstep(1.32,2.13,x+minf(0.0,y-4.25)*0.52)
		if x>2.38:
			a = arm
			b = arm+1
			t = smoothstep(-0.64,0.64,(Vector3(x,y,raw.z)-elbow).dot(shoulder.direction_to(wrist)))
			p = _straight(raw,shoulder,elbow,a,1.17).lerp(_straight(raw,elbow,wrist,b,1.13),t)
		elif sleeve>0:
			a = 1
			b = arm
			t = sleeve
			p = p.lerp(_straight(raw,shoulder,elbow,b,1.17),sleeve)
	_vertex(p,FLEX,a,b,t,Vector2(p.x+p.z,p.y)*1.6)

func _straight(raw: Vector3, start: Vector3, end: Vector3, joint: int, radial: float) -> Vector3:
	var reflect := Vector3(signf(raw.x),1,-1)
	var d := (end-start)*reflect
	var q := Basis(Quaternion(d.normalized(),Vector3.DOWN))*((raw-start*Vector3(signf(raw.x),1,1))*Vector3(1,1,-1))
	var length: float = Plan.REST[joint].distance_to(Plan.REST[joint+1])
	return Plan.REST[joint]+q*Vector3(radial*0.1,length/d.length(),radial*0.1)

# Swept muscle and armour sections. The fourth coordinate gives half width.
# The depth axis follows the surface normal so each plate can wind around a limb.
func _sweep(curve: Array, out: Vector3, depth: float, material: Color, fluted := false) -> void:
	var steps := 8 if low else (24 if fluted else 10)
	var samples := 1 if low else (3 if fluted else 2)
	var count := (curve.size()-1)*samples
	var start := vertices.size()
	var mirror := Vector3(side,1,1)
	for j in range(count+1):
		var k := mini(j/samples,curve.size()-2)
		var f := float(j-k*samples)/samples
		var a: Vector4 = curve[maxi(k-1,0)]
		var b: Vector4 = curve[k]
		var c: Vector4 = curve[k+1]
		var d: Vector4 = curve[mini(k+2,curve.size()-1)]
		var r := b.cubic_interpolate(c,a,d,f)
		var grad := c-b+(d-c*2+b)*f*0.5+(b*2-c-a)*(1.0-f)*0.5
		var dir := (Vector3(grad.x,grad.y,grad.z)*mirror).normalized()
		var u := dir.cross(out*mirror).normalized()
		var w := u.cross(dir)
		var radius := maxf(r.w,0.15)
		for i in steps:
			var angle := TAU*i/steps
			var x := sin(angle)
			var z := cos(angle)
			var shade := lerpf(0.36,1.0,smoothstep(-0.6,0.58,z))
			if fluted and not low and z>0:
				var recess := 1.0-smoothstep(0.0,0.12,absf(absf(x)-0.707))
				z = z*(1.0-recess*0.20)+0.09*pow(z,12.0)
				shade *= 1.0-recess*0.60
			var point := Vector3(r.x,r.y,r.z)*mirror+radius*(u*x+w*z*depth)
			var color := Color(material.r*shade,material.g*shade,material.b*shade,material.a)
			var uv := Vector2(x,float(j)/count) if fluted else Vector2.ZERO
			_vertex(Plan.REST[bone]+point*0.001,color,bone,0,0.0,uv)
		if j:
			for i in steps:
				var m := start+(j-1)*steps+i
				var next := start+(j-1)*steps+(i+1)%steps
				_triangle(m,m+steps,next)
				_triangle(next,m+steps,next+steps)
	for i in range(1,steps-1):
		_triangle(start,start+i,start+i+1)
		var last := start+count*steps
		_triangle(last,last+i+1,last+i)

func _core() -> void:
	side = 1
	bone = 0
	_sweep([Vector4(0,-86,0,58),Vector4(0,-46,0,141),Vector4(0,42,0,159),Vector4(0,104,0,127),Vector4(0,186,0,95)],BACK,0.61,FLEX)
	_sweep([Vector4(0,-72,-61,19),Vector4(0,12,-89,66),Vector4(0,116,-77,44)],FRONT,0.44,SLATE,true)
	bone = 1
	_sweep([Vector4(0,-68,0,110),Vector4(0,48,0,141),Vector4(0,208,-8,182),Vector4(0,292,0,194),Vector4(0,373,0,80)],BACK,0.56,FLEX)
	_sweep([Vector4(0,303,0,75),Vector4(0,394,0,63),Vector4(0,456,-10,56)],BACK,0.96,RUBBER)
	_sweep([Vector4(0,4,74,10),Vector4(0,146,108,33),Vector4(0,285,122,28),Vector4(0,405,62,11)],BACK,0.87,RUBBER)
	if not low:
		for i in 12:
			var t := i/11.0
			var y := lerpf(27,369,t)
			var z := 98+sin(t*PI)*36-10*t
			var r := 15+sin(t*PI)*10
			_sweep([Vector4(0,y-15,z,3),Vector4(0,y+4,z+7,r),Vector4(0,y+17,z,8)],BACK,0.46,METAL)
			if i in [7,8,9]:
				_sweep([Vector4(0,y-4,z+16,0.5),Vector4(0,y+5,z+18,2.9),Vector4(0,y+11,z+17,1)],BACK,0.8,INSET)
	bone = 2
	_sweep([Vector4(0,-112,-53,23),Vector4(0,-81,-26,56),Vector4(0,-25,4,83),
		Vector4(0,41,9,92),Vector4(0,89,18,76),Vector4(0,124,31,22),Vector4(0,126,35,2)],BACK,1.21,SLATE)
	# Recessed smoked face shield and continuous sagittal seam.
	_sweep([Vector4(0,-73,-81,8),Vector4(0,-35,-90,49),Vector4(0,14,-81,84),Vector4(0,54,-77,52),
		Vector4(0,73,-73,4)],FRONT,0.34,GLASS)
	_sweep([Vector4(0,-103,-82,5),Vector4(0,-24,-110,15),Vector4(0,67,-87,24),Vector4(0,112,-32,19),
		Vector4(0,127,39,14),Vector4(0,90,111,8),Vector4(0,29,129,1)],FRONT+UP,0.44,METAL,true)

func _mask() -> void:
	bone = 2
	_sweep([Vector4(10,-94,-87,2),Vector4(36,-45,-93,21),Vector4(74,2,-67,30),
		Vector4(92,39,-3,23),Vector4(79,51,57,12),Vector4(46,37,110,2)],Vector3(1,0,-0.3),0.44,SHELL,true)
	_sweep([Vector4(9,2,-109,4),Vector4(33,47,-95,29),Vector4(47,91,-52,40),
		Vector4(41,112,18,37),Vector4(33,87,101,28),Vector4(17,-26,114,1)],UP+BACK*0.2,0.49,SHELL,true)
	_sweep([Vector4(75,-19,-41,12),Vector4(89,-1,16,32),Vector4(61,3,94,29),
		Vector4(14,-51,101,3)],Vector3(1,0,1),0.58,SLATE,true)
	_sweep([Vector4(15,-102,-75,2),Vector4(52,-71,-44,14),Vector4(77,-37,0,18),Vector4(61,-11,75,2)],Vector3(1,-0.1,0.1),0.69,METAL)
	_sweep([Vector4(15,-1,-112,0.4),Vector4(39,10,-105,3),Vector4(74,28,-76,0.5)],FRONT,0.9,INSET)
	if low:
		return
	_sweep([Vector4(19,6,-112,0.4),Vector4(46,27,-101,3.7),Vector4(79,56,-54,2.3),
		Vector4(83,75,6,1)],UP+FRONT,0.9,BRONZE)
	_sweep([Vector4(2,-59,86,0.5),Vector4(11,-22,118,3),Vector4(13,34,129,3),
		Vector4(8,97,107,1)],BACK,0.8,BRONZE)
	for i in 4:
		var z := i*12
		_sweep([Vector4(90,6,-17+z,1),Vector4(104,14,-6+z,5),Vector4(99,20,17+z,0.5)], Vector3.RIGHT,0.75,RUBBER)
		_sweep([Vector4(10,-88+i*10,-87-i*4,1),Vector4(29,-71+i*10,-84-i*5,3),
			Vector4(45,-65+i*10,-69-i*5,1)],FRONT,0.9,METAL)

func _back() -> void:
	# Trapezius, scapular plates and overlapping latissimus fibres.
	bone = 1
	_sweep([Vector4(21,376,5,46),Vector4(94,334,4,75),Vector4(163,320,2,78),
		Vector4(210,309,0,53)],UP,0.75,FLEX)
	_sweep([Vector4(26,444,20,5),Vector4(67,386,-9,54),Vector4(125,357,-21,56),
		Vector4(180,348,-7,25),Vector4(215,306,6,9)],UP+FRONT*0.6,0.59,SLATE,true)
	if not low:
		for i in 4:
			_sweep([Vector4(6,365+i*18,-81,3),Vector4(53,360+i*21,-46,10),
				Vector4(62,371+i*22,9,11),Vector4(37,395+i*18,62,5)],Vector3.RIGHT,0.59,METAL if i==0 else SLATE)
		_sweep([Vector4(44,437,-29,2),Vector4(78,390,-63,5),Vector4(139,363,-73,4),
			Vector4(183,337,-42,1)],UP+FRONT,0.75,BRONZE)
	_sweep([Vector4(34,109,105,3),Vector4(50,215,110,32),Vector4(81,323,85,57),
		Vector4(62,386,49,38),Vector4(38,455,37,2)],BACK,0.67,SLATE,true)
	_sweep([Vector4(42,68,99,4),Vector4(76,183,100,38),Vector4(126,253,88,56),
		Vector4(159,311,64,52),Vector4(183,338,30,12)],BACK,0.68,SHELL,true)
	_sweep([Vector4(34,226,123,3),Vector4(68,293,126,36),Vector4(121,349,92,47),
		Vector4(160,363,39,33),Vector4(174,332,-15,3)],BACK+UP*0.75,0.59,MARK,true)
	_sweep([Vector4(23,376,76,1),Vector4(91,384,58,24),Vector4(164,350,4,16),Vector4(185,320,-49,2)],UP,0.68,METAL,true)
	_sweep([Vector4(59,-27,84,3),Vector4(101,97,76,37),Vector4(147,184,60,43),
		Vector4(175,268,21,10)],Vector3(1,0,1),0.66,SLATE,true)
	if low:
		return
	_sweep([Vector4(29,134,122,1),Vector4(34,259,135,5),Vector4(46,327,112,6),Vector4(40,401,65,1)],BACK,0.81,BRONZE)
	_sweep([Vector4(38,198,128,1),Vector4(45,247,136,2.7),Vector4(53,280,144,0.5)],BACK,0.95,INSET)
	for i in 5:
		var y := i*26
		_sweep([Vector4(41,13+y,98+i*4,1),Vector4(81,62+y,104+i*4,11),
			Vector4(130+i*5,113+y,79+i*4,14),Vector4(153+i*5,144+y,30,2)],BACK,0.72,SLATE if i%2 else METAL)
	for i in 3:
		_sweep([Vector4(66+i*18,399-i*11,44,2),Vector4(61+i*15,342-i*8,117+i*2,8),
			Vector4(38+i*7,302-i*13,142+i*4,5),Vector4(32+i*3,266-i*23,131,1)],BACK,0.66,SLATE)
		_sweep([Vector4(25+i*9,471,31,3),Vector4(29+i*11,409,57,6),Vector4(57+i*18,353,86,1)],BACK,0.83,METAL)

func _front() -> void:
	bone = 0
	_sweep([Vector4(7,-76,-79,2),Vector4(36,-18,-101,29),Vector4(70,43,-87,41),
		Vector4(105,99,-57,11)],FRONT,0.63,SLATE,true)
	_sweep([Vector4(6,-27,98,5),Vector4(36,49,102,38),Vector4(64,120,78,30),
		Vector4(51,188,73,4)],BACK,0.74,SLATE,true)
	_sweep([Vector4(71,-73,97,2),Vector4(113,-22,83,52),Vector4(157,29,41,42),
		Vector4(149,103,4,3)],Vector3(0.85,0,1),0.58,SHELL,true)
	if not low:
		for i in 4:
			_sweep([Vector4(7,31+i*27,114-i*4,2),Vector4(62,70+i*21,104-i*4,16),
				Vector4(125,77+i*22,54,14),Vector4(134,110+i*19,-12,2)],BACK,0.65,METAL if i==0 else SLATE,true)
		_sweep([Vector4(3,27,119,2),Vector4(12,99,108,9),Vector4(9,196,93,2)],BACK,0.91,BRONZE)
		_sweep([Vector4(21,-46,-110,1),Vector4(83,42,-109,6),Vector4(129,89,-66,1)],FRONT,0.82,BRONZE)
	_sweep([Vector4(32,-52,-89,3),Vector4(112,41,-56,38),Vector4(146,82,17,26),
		Vector4(102,90,86,28),Vector4(5,52,115,8)],UP,0.68,SLATE,true)
	bone = 1
	_sweep([Vector4(7,149,-116,5),Vector4(64,221,-129,61),Vector4(115,267,-112,67),
		Vector4(150,317,-70,41),Vector4(169,350,-25,8)],FRONT,0.61,MARK,true)
	_sweep([Vector4(10,221,-143,3),Vector4(47,298,-122,34),Vector4(105,342,-85,28),Vector4(167,350,-35,4)],FRONT+UP*0.4,0.74,SHELL,true)
	_sweep([Vector4(48,-33,-82,2),Vector4(110,80,-72,40),Vector4(150,187,-68,43),
		Vector4(181,249,-29,12)],Vector3(1,0,-1),0.63,SLATE,true)
	if low:
		return
	for i in 4:
		var y := i*47
		_sweep([Vector4(7,-18+y,-90-i*9,6),Vector4(36,4+y,-111-i*9,27),
			Vector4(79,39+y,-104-i*9,13),Vector4(102,73+y,-78-i*8,2)],FRONT,0.72,SHELL,true)
		_sweep([Vector4(81,13+y,-81-i*8,1),Vector4(138,62+y,-49-i*7,15),
			Vector4(150+i*9,89+y,8,16),Vector4(132+i*10,122+y,51,2)],Vector3.RIGHT,0.77,METAL)
	_sweep([Vector4(2,166,-133,3),Vector4(21,241,-159,6),Vector4(87,321,-116,4),Vector4(147,344,-71,1)],FRONT,0.94,BRONZE)
	_sweep([Vector4(4,202,-146,1),Vector4(12,245,-161,4),Vector4(36,285,-150,1)],FRONT,0.9,INSET)

func _leg(index: int) -> void:
	bone = index
	_sweep([Vector4(0,-456,0,46),Vector4(0,-338,0,66),Vector4(0,-161,0,81),Vector4(0,-12,0,81),Vector4(0,43,0,44)],BACK,1.015,FLEX)
	_sweep([Vector4(3,-398,-48,4),Vector4(31,-284,-62,45),Vector4(52,-155,-46,61),
		Vector4(72,-62,7,39),Vector4(73,9,38,5)],Vector3(0.77,0,-1),0.70,SHELL,true)
	_sweep([Vector4(-33,-376,-43,6),Vector4(-29,-291,-64,36),Vector4(-12,-160,-91,44),
		Vector4(21,-49,-77,5)],FRONT,0.63,SLATE,true)
	_sweep([Vector4(22,-404,42,7),Vector4(34,-290,64,39),Vector4(29,-125,79,50),
		Vector4(40,-56,92,32),Vector4(30,4,85,9)],BACK,0.81,SLATE,true)
	if not low:
		_sweep([Vector4(-13,-402,45,2),Vector4(-28,-262,61,31),Vector4(-32,-124,63,31),
			Vector4(-8,-67,75,8)],BACK,0.6,SLATE,true)
		_sweep([Vector4(8,-355,-70,2),Vector4(3,-225,-95,5),Vector4(35,-102,-94,6),
			Vector4(62,-38,-74,1)],FRONT,0.8,BRONZE)
		_sweep([Vector4(46,-368,14,4),Vector4(78,-286,10,19),Vector4(103,-163,5,23),Vector4(98,-62,44,3)],Vector3.RIGHT,0.66,METAL,true)
		_sweep([Vector4(49,-336,51,1),Vector4(73,-268,46,5),Vector4(98,-151,42,3),Vector4(87,-54,69,1)],BACK,0.85,BRONZE)
		for i in 3:
			_sweep([Vector4(-29,-434+i*22,32,2),Vector4(12,-413+i*22,53,8),Vector4(45,-385+i*22,26,1)],BACK,0.61,METAL)
	bone += 1
	_sweep([Vector4(0,-439,0,38),Vector4(0,-304,4,45),Vector4(0,-174,18,60),
		Vector4(0,-76,0,52),Vector4(0,0,0,58),Vector4(0,42,0,29)],BACK,1.10,FLEX)
	_sweep([Vector4(0,-121,-42,7),Vector4(0,-43,-50,58),Vector4(0,19,-51,56),Vector4(0,54,-39,12)],FRONT,0.67,MARK,true)
	_sweep([Vector4(5,-418,-42,7),Vector4(12,-303,-41,39),Vector4(15,-149,-37,54),Vector4(34,-44,-40,5)],FRONT,0.63,SHELL,true)
	_sweep([Vector4(9,-380,42,4),Vector4(25,-243,65,35),Vector4(21,-136,69,44),Vector4(5,-47,43,3)],BACK,0.73,SHELL,true)
	if not low:
		for i in 3:
			_sweep([Vector4(-41,-18-i*18,-49,2),Vector4(3,-52-i*18,-88+i*9,10),
				Vector4(49,-17-i*18,-47,3)],FRONT,0.67,SLATE)
		_sweep([Vector4(0,9,51,4),Vector4(23,-44,48,13),Vector4(39,-103,45,16),Vector4(31,-157,62,2)],BACK,0.66,METAL)
		_sweep([Vector4(-6,-382,42,3),Vector4(-21,-203,72,29),Vector4(-19,-140,64,36),Vector4(-14,-83,42,4)],BACK,0.78,SLATE,true)
		_sweep([Vector4(43,-337,-1,1),Vector4(57,-182,12,10),Vector4(49,-68,24,3)], Vector3.RIGHT,0.85,BRONZE)
	bone += 1
	_sweep([Vector4(0,-51,68,17),Vector4(0,-28,20,55),Vector4(0,-26,-22,57),
		Vector4(0,-45,-122,61),Vector4(0,-52,-191,43),Vector4(0,-54,-203,2)],UP,0.81,SLATE,true)
	_sweep([Vector4(0,-73,71,23),Vector4(0,-75,19,57),Vector4(0,-74,-62,48),
		Vector4(0,-75,-146,64),Vector4(0,-67,-201,33)],UP,0.23,RUBBER)
	_sweep([Vector4(0,68,-27,9),Vector4(0,12,-45,48),Vector4(0,-19,-120,54),Vector4(0,-31,-161,3)],UP+FRONT*0.24,0.49,SHELL,true)
	if not low:
		_sweep([Vector4(0,79,31,5),Vector4(0,34,33,39),Vector4(0,-23,51,46),
			Vector4(0,-64,59,22)],BACK,0.47,SHELL,true)
		for i in 4:
			_sweep([Vector4(-42,33-i*24,-12-i*26,4),Vector4(0,32-i*19,-46-i*27,12),
				Vector4(42,33-i*24,-12-i*26,4)],UP+FRONT*0.4,0.48,METAL)
		for i in 6:
			_sweep([Vector4(-42,-77,-174+i*45,1),Vector4(0,-84,-169+i*45,7),Vector4(42,-77,-174+i*45,2)],Vector3.DOWN,0.67,SLATE)

func _arm(index: int) -> void:
	bone = index
	_sweep([Vector4(0,-327,0,42),Vector4(0,-154,0,58),Vector4(0,-46,0,74),Vector4(0,32,0,54)],BACK,1.09,FLEX)
	_sweep([Vector4(34,-157,-1,5),Vector4(51,-68,0,75),Vector4(40,5,0,76),
		Vector4(6,49,0,51),Vector4(-44,46,0,4)],Vector3(1,0.7,0),0.64,MARK,true)
	_sweep([Vector4(12,-284,36,5),Vector4(4,-173,45,41),Vector4(15,-84,55,42),Vector4(3,23,48,6)],BACK,0.72,SHELL,true)
	_sweep([Vector4(-14,-279,-30,2),Vector4(3,-177,-46,42),Vector4(14,-87,-61,31),Vector4(0,22,-50,7)],FRONT,0.65,SLATE,true)
	if not low:
		_sweep([Vector4(7,44,-16,3),Vector4(44,30,-36,27),Vector4(73,-16,-24,24),
			Vector4(95,-48,0,9),Vector4(69,-109,13,3)],Vector3(1,0.45,-0.26),0.41,SLATE,true)
		_sweep([Vector4(5,46,-41,1),Vector4(52,21,-64,3),Vector4(86,-35,-49,3),
			Vector4(73,-98,-4,1)],Vector3(1,0.4,-1),0.89,BRONZE)
		_sweep([Vector4(53,-203,8,2),Vector4(72,-109,29,9),Vector4(86,-49,40,10),Vector4(65,18,54,1)],Vector3(1,0,1),0.75,METAL)
		_sweep([Vector4(52,-151,45,1),Vector4(64,-87,60,4),Vector4(63,-17,66,2)],BACK,0.91,BRONZE)
		for i in 3:
			_sweep([Vector4(12,-307+i*18,33,2),Vector4(45,-271+i*18,25,10),Vector4(47,-236+i*18,-7,2)],Vector3(1,0,1),0.73,METAL)
	bone += 1
	_sweep([Vector4(0,-289,0,31),Vector4(0,-183,0,40),Vector4(0,-78,0,53),Vector4(0,19,0,42)],BACK,1.03,FLEX)
	_sweep([Vector4(10,-269,24,5),Vector4(21,-174,36,39),Vector4(28,-64,27,54),Vector4(12,30,39,9)],Vector3(0.6,0,1),0.67,SHELL,true)
	_sweep([Vector4(12,-256,-25,9),Vector4(22,-142,-34,32),Vector4(24,-59,-28,37),Vector4(34,-16,-9,4)],FRONT,0.66,SLATE,true)
	if not low:
		_sweep([Vector4(26,-261,9,1),Vector4(48,-179,24,9),Vector4(69,-77,17,9),Vector4(52,12,23,1)],Vector3.RIGHT,0.79,METAL)
		_sweep([Vector4(27,-249,12,1),Vector4(51,-170,25,3),Vector4(68,-102,23,1)],Vector3.RIGHT,0.98,INSET)
	bone += 1
	# Hands use the weapon frame, wrist at the origin, knuckles forward.
	_sweep([Vector4(0,0,23,28),Vector4(7,0,-21,40),Vector4(23,1,-66,48),Vector4(19,0,-97,32)],Vector3.RIGHT,0.75,FLEX)
	_sweep([Vector4(16,0,-4,3),Vector4(36,2,-48,36),Vector4(39,4,-92,13)],Vector3.RIGHT,0.4,SLATE,true)
	if not low:
		for i in 4:
			var y := -33+i*22
			_sweep([Vector4(32,y,-62,9),Vector4(26,y,-103,12),Vector4(-13,y,-108,11),Vector4(-27,y,-73,7)],FRONT+Vector3.LEFT*0.45,0.97,FLEX)
		_sweep([Vector4(-8,14,-3,11),Vector4(-24,29,-33,14),Vector4(-28,26,-76,6)],UP,1.08,SLATE)
