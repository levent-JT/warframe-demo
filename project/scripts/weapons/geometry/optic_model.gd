extends RefCounted

# Read only the static mesh data. Never instantiate a supplied scene or attach
# its nodes to the viewmodel. Flatten child transforms into the sight's frame.
const Files = preload("res://scripts/core/cosmetic_files.gd")
const MAX_NODES := 24
const MAX_SURFACES := 16
const MAX_TRIANGLES := 5000

static func read(folder: String, file: String, scoped: bool) -> ArrayMesh:
	if not Files.internal(folder): return null
	var path := Files.asset(folder, file)
	if path.get_extension().to_lower() != "glb" or not ResourceLoader.exists(path, "PackedScene"):
		return null
	var scene := load(path) as PackedScene
	if not scene or scene.get_script(): return null
	return from_state(scene.get_state(), scoped)

static func from_state(state: SceneState, scoped: bool) -> ArrayMesh:
	if state.get_node_count() > MAX_NODES or state.get_connection_count() != 0:
		return null
	var mesh := ArrayMesh.new()
	var frames := {}
	var triangles := 0
	for i in state.get_node_count():
		var type := state.get_node_type(i)
		if type not in [&"Node3D", &"MeshInstance3D"] or state.get_node_instance(i):
			return null
		var frame := Transform3D.IDENTITY
		var source: ArrayMesh
		for j in state.get_node_property_count(i):
			var prop := state.get_node_property_name(i, j)
			var value: Variant = state.get_node_property_value(i, j)
			match prop:
				&"transform":
					if not value is Transform3D or not value.is_finite(): return null
					frame = value
				&"mesh":
					if not value is ArrayMesh or value.get_script(): return null
					source = value
				&"skeleton":
					if not value is NodePath or not value.is_empty(): return null
				_: return null
		var path := String(state.get_node_path(i))
		if i == 0:
			if not frame.is_equal_approx(Transform3D.IDENTITY): return null
		else:
			var parent := path.get_base_dir()
			if not frames.has(parent): return null
			frame = frames[parent] * frame
		if not frame.is_finite() or frame.basis.determinant() < 0.0000001: return null
		frames[path] = frame
		if type == &"Node3D": continue
		if not source or source.get_blend_shape_count() != 0: return null
		for s in source.get_surface_count():
			if mesh.get_surface_count() >= MAX_SURFACES: return null
			if source.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: return null
			var mat := source.surface_get_material(s)
			if mat and (not mat is StandardMaterial3D or mat.get_script() or mat.next_pass
					or mat.no_depth_test or mat.grow or mat.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED):
				return null
			var arrays := source.surface_get_arrays(s)
			if arrays[Mesh.ARRAY_BONES] != null or arrays[Mesh.ARRAY_WEIGHTS] != null: return null
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var count := vertices.size() if indices.is_empty() else indices.size()
			if count == 0 or count % 3 != 0 or vertices.size() > MAX_TRIANGLES * 3: return null
			triangles += count / 3
			if triangles > MAX_TRIANGLES: return null
			vertices = frame * vertices
			if not _outside_aperture(vertices, indices, scoped): return null
			arrays[Mesh.ARRAY_VERTEX] = vertices
			_rotate_surface(arrays, frame.basis)
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(mesh.get_surface_count()-1, mat)
	return mesh if triangles > 0 else null

static func _outside_aperture(points: PackedVector3Array, indices: PackedInt32Array, scoped: bool) -> bool:
	var count := points.size() if indices.is_empty() else indices.size()
	var extent := Vector3(0.055, 0.065, 0.28 if scoped else 0.08)
	var lens := Vector2(0.014, 0.014) if scoped else Vector2(0.0208, 0.0197)
	# Conservative triangle bounds keep the full window free, including
	# broad polygons whose three corners lie outside the centre.
	for p in points:
		if not p.is_finite() or p.abs() != p.abs().min(extent): return false
	for k in range(0, count, 3):
		var a := points[k if indices.is_empty() else indices[k]]
		var b := points[k+1 if indices.is_empty() else indices[k+1]]
		var c := points[k+2 if indices.is_empty() else indices[k+2]]
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		if lo.x < lens.x and hi.x > -lens.x and lo.y < lens.y and hi.y > -lens.y:
			return false
	return true

static func _rotate_surface(arrays: Array, basis: Basis) -> void:
	if basis == Basis.IDENTITY: return
	if arrays[Mesh.ARRAY_NORMAL] != null:
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var inverse := basis.inverse().transposed()
		for i in normals.size():
			normals[i] = (inverse * normals[i]).normalized()
		arrays[Mesh.ARRAY_NORMAL] = normals
	if arrays[Mesh.ARRAY_TANGENT] != null:
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for i in range(0,tangents.size(),4):
			var t := (basis * Vector3(tangents[i], tangents[i+1], tangents[i+2])).normalized()
			tangents[i] = t.x
			tangents[i+1] = t.y
			tangents[i+2] = t.z
		arrays[Mesh.ARRAY_TANGENT] = tangents
