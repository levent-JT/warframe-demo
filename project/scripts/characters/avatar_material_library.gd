extends RefCounted

const Roster = preload("res://scripts/characters/roster.gd")
const Obstacles = preload("res://scripts/characters/garment_obstacles.gd")
const Official = preload("res://scripts/characters/materials/official_material_builder.gd")
static var _templates := {}

# Store only the source surface order, names and unmodified pass chains.
static func _slots(source_id: String) -> Array[Dictionary]:
	if _templates.has(source_id):
		return _templates[source_id]
	var source := CharacterVisualRig.new()
	source.build(CharacterRegistry.get_spec(source_id),null)
	var slots: Array[Dictionary] = []
	for mesh: MeshInstance3D in source.model_instance.find_children("*","MeshInstance3D",true,false):
		if not mesh.visible or not mesh.mesh: continue
		for s in mesh.mesh.get_surface_count():
			slots.append({"node":mesh.name, "surface":s, "material":mesh.get_active_material(s)})
	source.free()
	_templates[source_id] = slots
	return slots

static func apply(model: MeshInstance3D, id: String, small: bool,
		acting: Array[ShaderMaterial], faces: Array[ShaderMaterial], obstacles: Obstacles) -> void:
	acting.clear()
	faces.clear()
	if Official.has_character(id):
		Official.apply_baked(model, id, faces, obstacles)
		return
	var n := 0
	for slot in _slots(Roster.source(id)):
		var src := slot.material as ShaderMaterial
		if not src:
			n += 1
			continue
		var mat := CharacterVisualRig.clone_chain(src) as ShaderMaterial
		model.set_surface_override_material(n,mat)
		n += 1
		if id == "keqing":
			mat.set_shader_parameter("player_skin",true)
			if mat.next_pass is ShaderMaterial:
				(mat.next_pass as ShaderMaterial).set_shader_parameter("player_skin",true)
			# Keep the facial surface, outline, rim and brow overlay in the same pose.
			if int(mat.get_shader_parameter(&"part_type")) < 4:
				var layer := mat
				while layer:
					acting.append(layer)
					layer = layer.next_pass as ShaderMaterial
		if id != "keqing" and not small and slot.node == &"Face":
			faces.append(mat)
		elif small and slot.node in [&"Face",&"Face_Eye",&"Brow"]:
			faces.append(mat)
	if small:
		var liner := StandardMaterial3D.new()
		liner.vertex_color_use_as_albedo = true
		liner.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		liner.specular_mode = BaseMaterial3D.SPECULAR_TOON
		liner.roughness = 0.78
		liner.metallic = 0.04
		liner.albedo_color = Color(0.86, 0.94, 0.88)
		liner.cull_mode = BaseMaterial3D.CULL_DISABLED
		model.set_surface_override_material(n,liner)
	obstacles.bind(model)
