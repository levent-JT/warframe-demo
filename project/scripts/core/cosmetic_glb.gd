extends RefCounted

# External models are binary glTF 2.0 with a single embedded buffer. Never
# use the Godot resource loader on a path supplied by an external package.
const MAX_BYTES := 32 * 1024 * 1024
const Files = preload("res://scripts/core/cosmetic_files.gd")
const EXTENSIONS := ["GODOT_single_root", "KHR_materials_unlit", "KHR_texture_transform"]

static func _valid_tree(item: Variant, depth := 0) -> bool:
	if depth > 32: return false
	if item is Dictionary:
		if item.has("uri") or item.has("script"): return false
		if item.has("extensions"):
			if not item.extensions is Dictionary: return false
			for key in item.extensions:
				if key not in EXTENSIONS: return false
		for value in item.values():
			if not _valid_tree(value,depth+1): return false
	elif item is Array:
		for value in item:
			if not _valid_tree(value,depth+1): return false
	return true

static func _valid(data: PackedByteArray, skinned: bool) -> bool:
	if data.size() < 32 or data.decode_u32(0) != 0x46546c67 or data.decode_u32(4) != 2: return false
	if data.decode_u32(8) != data.size() or data.decode_u32(16) != 0x4e4f534a: return false
	var end := 20 + data.decode_u32(12)
	if end > mini(2097152,data.size()-8) or data.decode_u32(end+4) != 0x004e4942: return false
	if end+8+data.decode_u32(end) != data.size(): return false
	var json := JSON.new()
	if json.parse(data.slice(20,end).get_string_from_utf8()) != OK or not json.data is Dictionary: return false
	var doc: Dictionary = json.data
	if not _valid_tree(doc) or doc.has("animations") or doc.has("cameras"): return false
	if doc.has("skins") != skinned: return false
	for field in ["nodes","meshes","buffers","accessors","bufferViews"]:
		if not doc.get(field) is Array or doc[field].is_empty(): return false
	if doc.nodes.size() > 512 or doc.meshes.size() > 96 or doc.buffers.size() != 1: return false
	if not doc.buffers[0] is Dictionary or not Files.number(doc.buffers[0].get("byteLength"),1,data.size()-end-8): return false
	if not doc.get("images",[]) is Array or doc.get("images",[]).size() > 16: return false
	for image in doc.get("images",[]):
		if not image is Dictionary or not image.has("bufferView") or image.get("mimeType") not in ["image/png","image/jpeg"]: return false
	var count := 0
	for accessor in doc.accessors:
		if not accessor is Dictionary or not Files.number(accessor.get("count"),1,900000): return false
		count += int(accessor.count)
		if count > 4000000: return false
	return true

static func _check_nodes(node: Node, skinned: bool) -> bool:
	if node.get_script() or not node is Node3D: return false
	if not (node is MeshInstance3D or node.get_class() == "Node3D" or skinned and node is Skeleton3D): return false
	if not node.transform.is_finite(): return false
	if node is MeshInstance3D:
		if not node.mesh or not node.mesh is ArrayMesh: return false
		for i in node.mesh.get_surface_count():
			if node.mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES: return false
			var material: Material = node.get_active_material(i)
			if material and not material is StandardMaterial3D: return false
	for child in node.get_children():
		if not _check_nodes(child,skinned): return false
	return true

static func read(path: String, skinned := false) -> Node3D:
	if path.get_extension().to_lower() != "glb" or Files.internal(path): return null
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length() > MAX_BYTES: return null
	var bytes := file.get_buffer(file.get_length())
	if not _valid(bytes,skinned): return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	state.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	if doc.append_from_buffer(bytes, "", state) != OK: return null
	var node := doc.generate_scene(state) as Node3D
	if not node: return null
	if not _check_nodes(node,skinned) or (not node is MeshInstance3D and node.find_children("*","MeshInstance3D",true,false).is_empty()):
		node.free()
		return null
	return node

# Keep the mesh hierarchy (magazines, bolts, etc.) but never import logic.
static func weapon_scene(path: String) -> PackedScene:
	var node := read(path)
	if not node: return null
	var scene := PackedScene.new()
	var triangles := 0
	var shapes := node.find_children("*","MeshInstance3D",true,false)
	if node is MeshInstance3D: shapes.append(node)
	for part: MeshInstance3D in shapes:
		var frame := part.transform
		var parent := part.get_parent() as Node3D
		while parent:
			frame = parent.transform * frame
			parent = parent.get_parent() as Node3D
		var bounds := frame * part.get_aabb()
		if not bounds.is_finite() or not AABB(Vector3(-1.5,-2,-4),Vector3(3,4,6)).encloses(bounds):
			node.free()
			return null
		for i in part.mesh.get_surface_count():
			var indices: int = part.mesh.surface_get_array_index_len(i)
			triangles += (indices if indices else part.mesh.surface_get_array_len(i)) / 3
	if triangles <= 0 or triangles > 200000:
		node.free()
		return null
	for child in node.find_children("*","",true,false): child.owner = node
	var ok := scene.pack(node) == OK
	node.free()
	return scene if ok else null
