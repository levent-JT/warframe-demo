extends RefCounted

# Slots retain the builtin rig for movement and hit testing. The optional
# character ID identifies an entire authored avatar, never a material preset.
const Files = preload("res://scripts/core/cosmetic_files.gd")
const GLB = preload("res://scripts/core/cosmetic_glb.gd")
const Roster = preload("res://scripts/characters/roster.gd")
const Layout = preload("res://scripts/characters/avatar_layout.gd")
const Arms = preload("res://scripts/characters/first_person_arm_mesh.gd")
const DEFAULT := {"id":"default", "name":"原版"}
const FIELDS := ["rig","id","name","author","description","models"]
# Hip/chest, head, left leg, left arm, right leg and right arm.
const BODY_GROUPS := [3, 1 << 2, 7 << 3, 7 << 6, 7 << 9, 7 << 12]
static var _catalog := {}
static var _custom: Array[Dictionary] = []
static var _errors: Array[String] = []
static var _checked := 0

static func list_for(hero: String) -> Array:
	if _catalog.is_empty(): _scan()
	return _catalog.get(hero, [DEFAULT])

static func all_custom() -> Array:
	if _catalog.is_empty(): _scan()
	return _custom

static func get_skin(hero: String, id: Variant) -> Dictionary:
	var choices := list_for(hero)
	if id is String:
		for entry: Dictionary in choices:
			if entry.id == id: return entry
	return choices[0]

static func validate(hero: String, id: Variant) -> String:
	return get_skin(hero, id).id

static func validate_all() -> Dictionary:
	_scan()
	return {"ok":_errors.is_empty(), "checked":_checked, "errors":_errors.duplicate()}

static func _scan() -> void:
	_catalog.clear()
	_errors.clear()
	_custom.clear()
	_checked = 0
	for hero in Roster.NAMES:
		_catalog[hero] = [{"id":"default", "rig":hero, "name":Roster.NAMES[hero]}]
	var seen := {}
	for base in Files.roots("characters"):
		for id in Files.subdirs(base):
			var folder := base.path_join(id)
			var raw := Files.read_manifest(folder.path_join("character.json"))
			_checked += 1
			var error := "duplicate character" if seen.has(id) else _prepare(raw, folder, id)
			if not error.is_empty():
				_errors.append(folder + ": " + error)
				continue
			_catalog[raw.rig].append(raw)
			_custom.append(raw)
			seen[id] = true

static func model_path(hero: String, detail: bool, desc: Dictionary) -> String:
	var quality := "detail" if detail else "play"
	return desc.get("models", {}).get(quality, "res://assets/models/" + hero + "_" + quality + ".res")

static func _prepare(raw: Dictionary, dir: String, id: String) -> String:
	if not Files.valid_id(raw.get("id")) or raw.id != id or id == "default" or Roster.NAMES.has(id):
		return "invalid, mismatched or reserved character id"
	if not Files.title(raw.get("name")): return "invalid name"
	if not raw.get("rig") is String or not Roster.NAMES.has(raw.rig): return "unknown rig"
	if not raw.get("author","") is String or not raw.get("description","") is String:
		return "expected author and description strings"
	for field in raw:
		if field not in FIELDS: return "unknown field " + field
	if not raw.get("models") is Dictionary or raw.models.size() != 2:
		return "expected both models.play and models.detail"
	var layout := Layout.new(raw.rig)
	var bundled := Files.internal(dir)
	for quality: String in ["play","detail"]:
		if not raw.models.get(quality) is String: return "missing models." + quality
		var path := Files.asset(dir, raw.models[quality])
		if bundled:
			if path.get_extension() != "res" or not ResourceLoader.exists(path, "ArrayMesh"):
				return "expected an ArrayMesh in models." + quality
		elif path.get_extension().to_lower() != "glb":
			return "expected a skinned GLB in models." + quality
		raw.models[quality] = path
	if raw.models.play == raw.models.detail: return "provide distinct play and detail meshes"
	if not bundled: raw.meshes = {}
	for detail in [false,true]:
		var path := model_path(raw.rig,detail,raw)
		var mesh: ArrayMesh
		if bundled:
			mesh = load(path) as ArrayMesh
		else:
			var imported := GLB.read(path,true)
			if not imported: return path + ": invalid embedded GLB"
			mesh = _remap_mesh(imported,layout)
			imported.free()
			if not mesh: return path + ": incompatible skeleton, mesh or material"
			raw.meshes["detail" if detail else "play"] = mesh
		var base := load(model_path(raw.rig,detail,DEFAULT)) as ArrayMesh
		var error := _check_mesh(mesh, base, layout.names.size())
		if not error.is_empty(): return path + ": " + error
		if not Arms.get_arms(raw.rig, detail, layout, raw):
			return path + ": both skinned forearms and hands must be extractable"
	return ""

# GLTFDocument can represent a bind by its name or its skeleton index.
# Neither the source bone order nor the bind order identifies a template bone.
static func _bone_map(skin: Skin, skeleton: Skeleton3D, layout: Layout) -> PackedInt32Array:
	var indices := PackedInt32Array()
	if not skin or skin.get_bind_count() > layout.names.size(): return indices
	for i in skin.get_bind_count():
		var name := skin.get_bind_name(i)
		var index := skeleton.find_bone(name) if name != &"" else skin.get_bind_bone(i)
		if index < 0 or index >= skeleton.get_bone_count(): return PackedInt32Array()
		var target := layout.names.find(String(skeleton.get_bone_name(index)))
		if target < 0 or target in indices: return PackedInt32Array()
		var rest := skeleton.get_bone_global_rest(index)
		if not rest.is_finite() or rest.origin.distance_to(layout.pivots[target]) > 0.045:
			return PackedInt32Array()
		# Our skin matrices operate on vertices in absolute rest space.
		var pose := rest * skin.get_bind_pose(i)
		if not pose.is_finite() or pose.origin.length() > 0.005 or not pose.basis.is_equal_approx(Basis.IDENTITY):
			return PackedInt32Array()
		indices.append(target)
	return indices

static func _remap_mesh(root: Node3D, layout: Layout) -> ArrayMesh:
	var out := ArrayMesh.new()
	var skeletons := root.find_children("*", "Skeleton3D", true, false)
	if root is Skeleton3D: skeletons.append(root)
	if skeletons.size() != 1: return null
	var skeleton := skeletons[0] as Skeleton3D
	var triangles := 0
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if part.skeleton.is_absolute() or part.get_node_or_null(part.skeleton) != skeleton: return null
		var node: Node3D = part
		while node:
			if not node.transform.is_equal_approx(Transform3D.IDENTITY): return null
			node = node.get_parent() as Node3D
		var mapping := _bone_map(part.skin, skeleton, layout)
		if mapping.is_empty() or part.mesh.get_blend_shape_count() != 0: return null
		for surface in part.mesh.get_surface_count():
			var material := part.get_active_material(surface) as StandardMaterial3D
			if not material or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return null
			var arrays := part.mesh.surface_get_arrays(surface)
			if arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_INDEX] == null: return null
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			if bones.size() != arrays[Mesh.ARRAY_VERTEX].size()*4: return null
			for i in bones.size():
				if bones[i] < 0 or bones[i] >= mapping.size(): return null
				bones[i] = mapping[bones[i]]
			triangles += arrays[Mesh.ARRAY_INDEX].size() / 3
			if triangles > 200000 or out.get_surface_count() >= 96: return null
			arrays[Mesh.ARRAY_BONES] = bones
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			out.surface_set_material(out.get_surface_count()-1,material)
	return out

# Surfaces are independent of the template's material order. Standard
# materials remain on the mesh, including the extracted first-person arms.
static func _check_mesh(mesh: ArrayMesh, base: ArrayMesh, bone_count: int) -> String:
	if not mesh or mesh == base or mesh.get_script() or mesh.get_surface_count() == 0:
		return "missing or invalid independent mesh"
	if not base.get_aabb().grow(0.30).encloses(mesh.get_aabb()):
		return "mesh exceeds template bounds"
	if mesh.get_aabb().size.y < base.get_aabb().size.y * 0.75:
		return "expected a complete body"
	var coverage := 0
	var same_geometry := mesh.get_surface_count() == base.get_surface_count()
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i) as StandardMaterial3D
		if not mat or mat.get_script() or mat.next_pass:
			return "each surface needs its own StandardMaterial3D without scripts or extra passes"
		if mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES or mesh.surface_get_array_index_len(i) == 0:
			return "expected indexed triangles"
		var arrays := mesh.surface_get_arrays(i)
		if same_geometry:
			same_geometry = arrays[Mesh.ARRAY_VERTEX] == base.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		if arrays[Mesh.ARRAY_NORMAL] == null or arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_WEIGHTS] == null:
			return "missing normals, bone indices or weights"
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if bones.size() != mesh.surface_get_array_len(i)*4 or weights.size() != bones.size():
			return "expected four bone influences per vertex"
		for k in bones.size():
			var bone := bones[k]
			if bone < 0 or bone >= bone_count: return "bone index outside template"
			if weights[k] > 0.05 and bone < 15: coverage |= 1 << bone
	if same_geometry: return "a recolored template is not an independent character"
	for group in BODY_GROUPS:
		if not (coverage & group): return "missing body or limb weights"
	return ""
