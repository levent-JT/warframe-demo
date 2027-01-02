extends RefCounted

# Bake once per costume and quality. Only compact, immutable arm surfaces and
# their material chains remain cached, never the full character or a pose.
const Materials = preload("res://scripts/characters/avatar_material_library.gd")
const Layout = preload("res://scripts/characters/avatar_layout.gd")
const Obstacles = preload("res://scripts/characters/garment_obstacles.gd")
const STRIDE := 6 # Forearm, hand, grip pair, index pair.
# Rest-space reach of the wide cuffs and hanging sleeve panels on Outfit0.
const SLEEVE_RADIUS := {"hutao": 0.11, "acheron": 0.20}
static var _cache := {}

static func get_arms(id: String, detail: bool, layout: Layout, desc: Dictionary = {"id":"default"}) -> ArrayMesh:
	var key := id + ("_detail" if detail else "_play") + "/" + String(desc.id)
	if _cache.has(key):
		return _cache[key]
	var quality := "detail" if detail else "play"
	var path: String = desc.get("models", {}).get(quality, "res://assets/models/" + id + "_" + quality + ".res")
	if not desc.has("meshes") and (not path.begins_with("res://") or not ResourceLoader.exists(path)): return null
	var source := MeshInstance3D.new()
	source.mesh = desc.meshes[quality] if desc.has("meshes") else load(path)
	var acting: Array[ShaderMaterial] = []
	var faces: Array[ShaderMaterial] = []
	# Apply in the original slot order before dropping non-arm surfaces.
	if desc.id == "default":
		Materials.apply(source, id, layout.small, acting, faces, Obstacles.new())
	var mesh := ArrayMesh.new()
	var palette := _bone_map(layout)
	var used_sides := 0
	for s in source.mesh.get_surface_count():
		var arrays := source.mesh.surface_get_arrays(s)
		if arrays[Mesh.ARRAY_BONES] == null:
			continue
		var surface := (source.mesh as ArrayMesh).surface_get_name(s)
		var sleeve := float(SLEEVE_RADIUS.get(id, 0.0)) if surface == "Outfit0" else 0.0
		var sides := _extract(arrays, layout, palette, sleeve)
		if sides == 0:
			continue
		used_sides |= sides
		var idx := mesh.get_surface_count()
		# Preserve both smooth-normal and garment custom channel formats.
		var fmt := (source.mesh as ArrayMesh).surface_get_format(s)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, fmt)
		mesh.surface_set_name(idx, surface)
		mesh.surface_set_material(idx, source.get_active_material(s))
	# Detach the shared avatar mesh before releasing its temporary material
	# overrides. The in-world mesh may still be using the same resource.
	source.mesh = null
	source.free()
	if used_sides != 3:
		return null
	if _cache.size() >= 24: _cache.erase(_cache.keys()[0])
	_cache[key] = mesh
	return mesh

# Zero is excluded. Elbow seam vertices can share upper-arm influences.
static func _bone_map(layout: Layout) -> PackedInt32Array:
	var map := PackedInt32Array()
	map.resize(layout.names.size())
	for side in 2:
		var hand := 8 + 6 * side
		var start := STRIDE * side + 1
		map[hand - 2] = start
		map[hand - 1] = start
		map[hand] = start + 1
		for j in 4:
			map[layout.names.size() - 8 + side * 4 + j] = start + 2 + j
	return map

static func _extract(arrays: Array, layout: Layout, palette: PackedInt32Array, sleeve: float) -> int:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var influence_count := bones.size() / vertices.size()
	var sides := PackedByteArray()
	sides.resize(vertices.size())
	var wrist := layout.pivots[8]
	var back := wrist.direction_to(layout.pivots[7])
	var length := wrist.distance_to(layout.pivots[7])
	var radius_sq := maxf(0.009, sleeve * sleeve)
	# Some trailing fabric inherits arm weights even below the waist. Gate by
	# distance to the rest limb as well as weight, retaining cuffs and bracelets.
	for i in vertices.size():
		var p := vertices[i]
		var side := 0 if p.x > 0.0 else 1
		p.x = absf(p.x)
		var d := p - wrist
		var along := d.dot(back)
		var radial := d.slide(back)
		if along > length * 1.65 or along < -0.21 or radial.length_squared() > radius_sq:
			continue
		var start := side * STRIDE + 1
		var first := i * influence_count
		var total := 0.0
		var upper := 0.0
		for j in range(first, first + influence_count):
			var bone := palette[bones[j]]
			if bones[j] == 6 + side * 6:
				upper += weights[j]
			if bone >= start and bone < start + STRIDE:
				total += weights[j]
				bones[j] = bone - 1
			else:
				weights[j] = 0.0
				bones[j] = 0
		if total < 0.50 or (radial.length_squared() > 0.0121 and total - upper < 0.50):
			continue
		# Long panels hang down the forearm in the raised pose. Keep the
		# wrist attachment fixed and let the hem leave the view below the elbow.
		if sleeve > 0.11 and radial.length_squared() > 0.078 * 0.078:
			var drop := (back * 0.32 - radial * 0.62) * smoothstep(0.078, 0.169, radial.length())
			if side == 1:
				drop.x = -drop.x
			vertices[i] += drop
		for j in range(first, first + influence_count):
			weights[j] /= total
		sides[i] = 1 << side
	var selected := PackedInt32Array()
	var lookup := PackedInt32Array()
	lookup.resize(vertices.size())
	lookup.fill(-1)
	var used := 0
	var count := 0
	for i in range(0, indices.size(), 3):
		var mask := sides[indices[i]] & sides[indices[i+1]] & sides[indices[i+2]]
		if mask == 0:
			continue
		used |= mask
		for j in range(i, i+3):
			var old := indices[j]
			if lookup[old] == -1:
				lookup[old] = selected.size()
				selected.append(old)
			indices[count] = lookup[old]
			count += 1
	if used == 0:
		return 0
	indices.resize(count)
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	# Compact every attribute with the same vertex map, including UV2, vertex
	# colors, tangents and custom channels with more than one scalar per vertex.
	for channel in Mesh.ARRAY_INDEX:
		if arrays[channel] == null:
			continue
		var data: Variant = arrays[channel]
		var width: int = data.size() / vertices.size()
		var compact: Variant = data.slice(0, 0)
		compact.resize(selected.size() * width)
		var dst := 0
		for vertex in selected:
			for k in range(vertex * width, (vertex + 1) * width):
				compact[dst] = data[k]
				dst += 1
		arrays[channel] = compact
	return used
