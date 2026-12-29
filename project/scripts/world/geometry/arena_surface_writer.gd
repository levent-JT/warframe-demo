extends RefCounted

class _MeshBucket:
	var mat_key: String
	var cast_shadow: bool
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tangents := PackedFloat32Array()
	var indices := PackedInt32Array()

static func _push_world_vert(b: _MeshBucket, p: Vector3, n_in: Vector3) -> void:
	var n := n_in.normalized()
	var ax := absf(n.x)
	var ay := absf(n.y)
	var az := absf(n.z)
	var uv: Vector2
	var u_axis: Vector3
	var v_axis: Vector3
	if ay >= ax and ay >= az:
		if n.y >= 0.0:
			uv = Vector2(p.x, p.z)
			u_axis = Vector3.RIGHT
			v_axis = Vector3.BACK
		else:
			uv = Vector2(p.x, -p.z)
			u_axis = Vector3.RIGHT
			v_axis = Vector3.FORWARD
	elif ax >= az:
		if n.x >= 0.0:
			uv = Vector2(-p.z, -p.y)
			u_axis = Vector3.FORWARD
			v_axis = Vector3.DOWN
		else:
			uv = Vector2(p.z, -p.y)
			u_axis = Vector3.BACK
			v_axis = Vector3.DOWN
	else:
		if n.z >= 0.0:
			uv = Vector2(p.x, -p.y)
			u_axis = Vector3.RIGHT
			v_axis = Vector3.DOWN
		else:
			uv = Vector2(-p.x, -p.y)
			u_axis = Vector3.LEFT
			v_axis = Vector3.DOWN
	_write(b,p,n,uv,u_axis,v_axis)

# Invert the two UV gradients in the tangent plane. Increasing U follows
# a constant-V contour. nor_gl uses the negative V derivative as bitangent.
static func _write(b: _MeshBucket,p: Vector3,n: Vector3,uv: Vector2,du: Vector3,dv: Vector3) -> void:
	var t := dv.cross(n).normalized()
	if t.dot(du)<0.0: t = -t
	var sign_w := 1.0 if n.cross(t).dot(-dv)>=0.0 else -1.0
	b.verts.append(p)
	b.norms.append(n)
	b.uvs.append(uv)
	b.tangents.append(t.x)
	b.tangents.append(t.y)
	b.tangents.append(t.z)
	b.tangents.append(sign_w)

static func _emit_tri(b: _MeshBucket, p0: Vector3, p1: Vector3, p2: Vector3, normal: Vector3) -> void:
	var base := b.verts.size()
	var n := normal.normalized()
	# Godot 4 front faces use clockwise winding: (v1 - v0) x (v2 - v0) dots < 0 with outward normal
	var v1 := p1
	var v2 := p2
	if (p1 - p0).cross(p2 - p0).dot(n) > 0.0:
		v1 = p2
		v2 = p1
	_push_world_vert(b, p0, n)
	_push_world_vert(b, v1, n)
	_push_world_vert(b, v2, n)
	b.indices.append(base); b.indices.append(base + 1); b.indices.append(base + 2)

static func _emit_quad(b: _MeshBucket, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, normal: Vector3) -> void:
	var base := b.verts.size()
	var n := normal.normalized()
	var flip := (p1 - p0).cross(p2 - p0).dot(n) > 0.0
	_push_world_vert(b, p0, n)
	_push_world_vert(b, p1, n)
	_push_world_vert(b, p2, n)
	_push_world_vert(b, p3, n)
	_quad_indices(b,base,flip)

static func _quad_indices(b: _MeshBucket,base: int,flip: bool) -> void:
	if not flip:
		b.indices.append(base); b.indices.append(base + 1); b.indices.append(base + 2)
		b.indices.append(base); b.indices.append(base + 2); b.indices.append(base + 3)
	else:
		b.indices.append(base); b.indices.append(base + 2); b.indices.append(base + 1)
		b.indices.append(base); b.indices.append(base + 3); b.indices.append(base + 2)

static func _emit_ramp_surface(b: _MeshBucket,p0: Vector3,p1: Vector3,p2: Vector3,p3: Vector3,n: Vector3) -> void:
	var base := b.verts.size()
	var u := p0.direction_to(p1)
	var v := p0.direction_to(p3)
	for p: Vector3 in [p0,p1,p2,p3]:
		_write(b,p,n,Vector2(u.dot(p),v.dot(p)),u,v)
	var flip := u.cross(v).dot(n)>0.0
	_quad_indices(b,base,flip)

static func cylinder(b: _MeshBucket,a: Vector3,end: Vector3,radius: float,axes: Basis) -> void:
	const SEGMENTS := 10
	var length := a.distance_to(end)
	var base := b.verts.size()
	# Duplicate the closing column at exactly the same position, with U = circumference.
	for i in SEGMENTS+1:
		var angle := TAU*(i%SEGMENTS)/SEGMENTS
		var n := axes.x*sin(angle)+axes.z*cos(angle)
		var t := axes.x*cos(angle)-axes.z*sin(angle)
		var arc := TAU*radius*i/SEGMENTS
		_write(b,a+n*radius,n,Vector2(arc,length),t,-axes.y)
		_write(b,end+n*radius,n,Vector2(arc,0.0),t,-axes.y)
		if i<SEGMENTS:
			var j := base+i*2
			b.indices.append(j)
			b.indices.append(j+1)
			b.indices.append(j+3)
			b.indices.append(j)
			b.indices.append(j+3)
			b.indices.append(j+2)
	for side in 2:
		var center := a if side==0 else end
		var normal := -axes.y if side==0 else axes.y
		var dv := -axes.z if side==0 else axes.z
		var cap := b.verts.size()
		_write(b,center,normal,Vector2.ZERO,axes.x,dv)
		for i in SEGMENTS:
			var p := b.verts[base+2*i+side]
			var offset := p-center
			_write(b,p,normal,Vector2(offset.dot(axes.x),offset.dot(dv)),axes.x,dv)
			var next := cap+1+(i+1)%SEGMENTS
			b.indices.append(cap)
			b.indices.append(cap+1+i if side==0 else next)
			b.indices.append(next if side==0 else cap+1+i)
