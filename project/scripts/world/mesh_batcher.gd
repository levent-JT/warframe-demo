class_name MeshBatcher
extends RefCounted

# Static ArrayMesh material-batched geometry & collision builder.
# Supports boxes, true 26-face chamfered architectural boxes (45-deg beveled edges),
# rotated boxes, beams, cylinders, closed convex ramps, and chevron panels.

var collision_only := false
var geo_root: Node3D
var col_root: Node3D
var detail_root: Node3D

# Circuit footprint is 70 m square. Training retains the original material batches.
const CELL_SIZE := 28.0
var navigation_bounds: Array[AABB] = []
var partition_circuit := false

var _mats: Dictionary
var _buckets: Dictionary = {}

var _box_v: PackedVector3Array
var _box_n: PackedVector3Array
var _box_uv: PackedVector2Array
var _box_i: PackedInt32Array

const Writer = preload("res://scripts/world/geometry/arena_surface_writer.gd")
const Ramps = preload("res://scripts/world/geometry/arena_ramp_builder.gd")
const _MeshBucket = Writer._MeshBucket

func setup(parent: Node3D, mats: Dictionary) -> void:
	navigation_bounds.clear()
	partition_circuit = false
	_mats = mats
	_buckets.clear()

	geo_root = Node3D.new()
	geo_root.name = "ArchitectureGeometry"
	parent.add_child(geo_root)

	col_root = Node3D.new()
	col_root.name = "ArchitectureCollision"
	parent.add_child(col_root)

	detail_root = Node3D.new()
	detail_root.name = "ArchitectureDetails"
	parent.add_child(detail_root)

	_cache_primitives()

func _cache_primitives() -> void:
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	var ba := bm.get_mesh_arrays()
	_box_v = ba[Mesh.ARRAY_VERTEX]
	_box_n = ba[Mesh.ARRAY_NORMAL]
	_box_uv = ba[Mesh.ARRAY_TEX_UV]
	_box_i = ba[Mesh.ARRAY_INDEX] if ba[Mesh.ARRAY_INDEX] != null else PackedInt32Array()

func _sector(pos: Vector3, size: Vector3, mat_key: String) -> String:
	# Keep distant towers and their trim out of gameplay AABBs, in four broad groups.
	if maxf(absf(pos.x),absf(pos.z)) > 42.0:
		if absf(pos.x) > absf(pos.z):
			return "_east" if pos.x > 0.0 else "_west"
		return "_south" if pos.z > 0.0 else "_north"
	# Small trim, transparent surfaces and arena-spanning slabs stay consolidated.
	var span := maxf(size.x,size.z)
	if (span < 2.0 and size.y < 3.0) or span > CELL_SIZE or mat_key.begins_with("glass_"):
		return ""
	if size.x*size.y*size.z < 1.0:
		return ""
	return "_%d_%d" % [floori(pos.x/CELL_SIZE+0.5),floori(pos.z/CELL_SIZE+0.5)]

func _get_bucket(mat_key: String, cast_shadow: bool, pos: Vector3, size: Vector3) -> _MeshBucket:
	var key := "%s|%d" % [mat_key, 1 if cast_shadow else 0]
	if partition_circuit:
		key += _sector(pos,size,mat_key)
	var bucket: _MeshBucket = _buckets.get(key)
	if bucket == null:
		bucket = _MeshBucket.new()
		bucket.mat_key = mat_key
		bucket.cast_shadow = cast_shadow
		_buckets[key] = bucket
	return bucket

func _append_primitive(xform: Transform3D, src_v: PackedVector3Array, src_n: PackedVector3Array, _src_uv: PackedVector2Array, src_i: PackedInt32Array, mat_key: String, cast_shadow: bool) -> void:
	var bucket := _get_bucket(mat_key, cast_shadow, xform.origin, xform.basis.get_scale().abs())
	var base := bucket.verts.size()
	var norm_mat := xform.basis.inverse().transposed()
	var n_count := src_v.size()
	for i in n_count:
		var wp := xform * src_v[i]
		var wn := (norm_mat * src_n[i]).normalized()
		Writer._push_world_vert(bucket, wp, wn)
	if src_i.size() > 0:
		for idx in src_i:
			bucket.indices.append(base + idx)
	else:
		for i in n_count:
			bucket.indices.append(base + i)

func flush() -> void:
	for key in _buckets.keys():
		var b: _MeshBucket = _buckets[key]
		if b.verts.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b.verts
		arr[Mesh.ARRAY_NORMAL] = b.norms
		arr[Mesh.ARRAY_TEX_UV] = b.uvs
		arr[Mesh.ARRAY_TANGENT] = b.tangents
		arr[Mesh.ARRAY_INDEX] = b.indices

		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

		var mi := MeshInstance3D.new()
		mi.name = "Batch_%s_%s" % [b.mat_key, "Sh" if b.cast_shadow else "NoSh"]
		mi.mesh = am
		mi.material_override = _mats[b.mat_key]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if b.cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geo_root.add_child(mi)
	_buckets.clear()

func add_box(pos: Vector3, size: Vector3, mat_key: String = "concrete", collide: bool = true, cast_shadow: bool = true) -> void:
	if collision_only:
		if collide:
			add_box_collider(pos, size, mat_key)
		return
	var xform := Transform3D(Basis.from_scale(size), pos)
	_append_primitive(xform, _box_v, _box_n, _box_uv, _box_i, mat_key, cast_shadow)
	if collide:
		add_box_collider(pos, size, mat_key)

func add_chamfered_box(pos: Vector3, size: Vector3, bevel: float = 0.12, mat_key: String = "concrete", collide: bool = true, cast_shadow: bool = true) -> void:
	if collision_only:
		if collide:
			add_box_collider(pos, size, mat_key)
		return
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var max_bv := maxf(0.002, minf(hx, minf(hy, hz)) * 0.40)
	var bv := clampf(bevel, 0.002, max_bv)
	var ix := hx - bv
	var iy := hy - bv
	var iz := hz - bv
	var b := _get_bucket(mat_key, cast_shadow, pos, size)

	# 6 main flat architectural faces
	Writer._emit_quad(b, pos + Vector3(hx, -iy, -iz), pos + Vector3(hx, iy, -iz), pos + Vector3(hx, iy, iz), pos + Vector3(hx, -iy, iz), Vector3.RIGHT)
	Writer._emit_quad(b, pos + Vector3(-hx, -iy, iz), pos + Vector3(-hx, iy, iz), pos + Vector3(-hx, iy, -iz), pos + Vector3(-hx, -iy, -iz), Vector3.LEFT)
	Writer._emit_quad(b, pos + Vector3(-ix, hy, -iz), pos + Vector3(ix, hy, -iz), pos + Vector3(ix, hy, iz), pos + Vector3(-ix, hy, iz), Vector3.UP)
	Writer._emit_quad(b, pos + Vector3(-ix, -hy, iz), pos + Vector3(ix, -hy, iz), pos + Vector3(ix, -hy, -iz), pos + Vector3(-ix, -hy, -iz), Vector3.DOWN)
	Writer._emit_quad(b, pos + Vector3(-ix, -iy, hz), pos + Vector3(-ix, iy, hz), pos + Vector3(ix, iy, hz), pos + Vector3(ix, -iy, hz), Vector3.BACK)
	Writer._emit_quad(b, pos + Vector3(ix, -iy, -hz), pos + Vector3(ix, iy, -hz), pos + Vector3(-ix, iy, -hz), pos + Vector3(-ix, -iy, -hz), Vector3.FORWARD)

	# 12 crisp 45-degree beveled edge strips
	for sy: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			Writer._emit_quad(b, pos + Vector3(-ix, sy * hy, sz * iz), pos + Vector3(ix, sy * hy, sz * iz), pos + Vector3(ix, sy * iy, sz * hz), pos + Vector3(-ix, sy * iy, sz * hz), Vector3(0.0, sy, sz))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			Writer._emit_quad(b, pos + Vector3(sx * hx, -iy, sz * iz), pos + Vector3(sx * hx, iy, sz * iz), pos + Vector3(sx * ix, iy, sz * hz), pos + Vector3(sx * ix, -iy, sz * hz), Vector3(sx, 0.0, sz))
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			Writer._emit_quad(b, pos + Vector3(sx * hx, sy * iy, -iz), pos + Vector3(sx * hx, sy * iy, iz), pos + Vector3(sx * ix, sy * hy, iz), pos + Vector3(sx * ix, sy * hy, -iz), Vector3(sx, sy, 0.0))

	# 8 triangular corner chamfers
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				Writer._emit_tri(b, pos + Vector3(sx * hx, sy * iy, sz * iz), pos + Vector3(sx * ix, sy * hy, sz * iz), pos + Vector3(sx * ix, sy * iy, sz * hz), Vector3(sx, sy, sz))

	if collide:
		add_box_collider(pos, size, mat_key)

func add_box_collider(pos: Vector3, size: Vector3, mat_key: String = "concrete") -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	var is_metal := mat_key in ["steel", "dark_steel", "trim_metal", "grate"]
	sb.set_meta("surface", "metal" if is_metal else "concrete")
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	col_root.add_child(sb)
	if partition_circuit: navigation_bounds.append(AABB(pos-size*0.5,size))

func add_rotated_box(pos: Vector3, size: Vector3, rot_deg: Vector3, mat_key: String, cast_shadow: bool = true) -> void:
	var rot_basis := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	var xform := Transform3D(rot_basis * Basis.from_scale(size), pos)
	_append_primitive(xform, _box_v, _box_n, _box_uv, _box_i, mat_key, cast_shadow)

func add_beam_between(a: Vector3, b: Vector3, thickness: Vector2, mat_key: String = "dark_steel", cast_shadow: bool = true) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.01:
		return
	var dir := delta / length
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	var basis := Basis.looking_at(dir, up_ref)
	var xform := Transform3D(basis * Basis.from_scale(Vector3(thickness.x, thickness.y, length)), (a + b) * 0.5)
	_append_primitive(xform, _box_v, _box_n, _box_uv, _box_i, mat_key, cast_shadow)

func add_cylinder_between(a: Vector3, b: Vector3, radius: float, mat_key: String = "dark_steel", cast_shadow: bool = false) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.01:
		return
	var y_axis := delta / length
	var ref := Vector3.RIGHT if absf(y_axis.dot(Vector3.RIGHT)) < 0.95 else Vector3.FORWARD
	var x_axis := y_axis.cross(ref).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	if radius<=0.0: return
	var size := Vector3(2.0*radius,length,2.0*radius)
	Writer.cylinder(_get_bucket(mat_key,cast_shadow,(a+b)*0.5,size),a,b,radius,Basis(x_axis,y_axis,z_axis))

func add_ramp(center: Vector3, size: Vector3, rise_dir: String, mat_key: String = "ramp", accent_key: String = "accent_red") -> void:
	if partition_circuit:
		navigation_bounds.append(AABB(center-Vector3(size.x,0.0,size.z)*0.5,size))
	Ramps.build(self,center,size,rise_dir,mat_key,accent_key)

func add_chevron_panel(pos: Vector3, size: Vector2, rot_deg: Vector3, mat_key: String = "chevron_red") -> void:
	add_rotated_box(pos, Vector3(size.x + 0.14, size.y + 0.12, 0.06), rot_deg, "dark_steel", false)
	var qm := QuadMesh.new()
	qm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = _mats[mat_key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rot_basis := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	mi.transform = Transform3D(rot_basis, pos + rot_basis.z * 0.038)
	detail_root.add_child(mi)
