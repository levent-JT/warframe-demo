extends "res://scripts/weapons/weapon_mesh_builder.gd"

# Hard-surface third-person weapon foundry. One shared indexed mesh per weapon and LOD.
const ALLOY = preload("res://shaders/runner_alloy.gdshader")
const M200_PHANTOM = preload("res://shaders/m200_phantom.gdshader")
const Geometry = preload("res://scripts/weapons/weapon_geometry.gd")
const Phantom = preload("res://scripts/weapons/phantom_geometry.gd")

static var cache := {}

static func finish(enemy := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ALLOY
	mat.set_shader_parameter("light_color", Color("ff5125") if enemy else Color("83d7cc"))
	mat.set_shader_parameter("enamel", Vector3(3.4,0.34,0.22) if enemy else Vector3(1.0,1.0,1.0))
	return mat

static func suit_finish(enemy: bool, distant: bool) -> ShaderMaterial:
	var mat := finish(enemy)
	mat.set_shader_parameter(&"has_uv",true)
	mat.set_shader_parameter(&"far_suit",distant)
	return mat

static func finish_m200_phantom() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = M200_PHANTOM
	mat.set_shader_parameter("core_color_a", Color(0.10, 0.85, 1.0))
	mat.set_shader_parameter("core_color_b", Color(0.24, 0.52, 1.0))
	mat.set_shader_parameter("crest_color", Color(1.0, 0.30, 0.42))
	mat.set_shader_parameter("gold_accent", Color(0.95, 0.76, 0.30))
	mat.set_shader_parameter("pulse_speed", 4.2)
	return mat

static func material_for_skin(gun_id: String, skin_id: String = "", enemy := false) -> ShaderMaterial:
	if not enemy and WeaponSpecs.STATS.has(gun_id):
		var desc := WeaponSpecs.get_skin_descriptor(gun_id, skin_id)
		if String(desc.get("shader", "")) == "m200_phantom":
			return finish_m200_phantom()
	return finish(enemy)

func build(part: String, distant := false, variant := "") -> ArrayMesh:
	var resolved_variant := variant
	var mesh_variant := ""
	if WeaponSpecs.STATS.has(part):
		if resolved_variant == "":
			resolved_variant = WeaponSpecs.get_weapon_skin(part)
		var desc := WeaponSpecs.get_skin_descriptor(part, resolved_variant)
		mesh_variant = String(desc.get("mesh_variant", ""))
	var key := part + ("_" + mesh_variant if mesh_variant != "" else "") + ("_lod" if distant else "")
	if cache.has(key):
		return cache[key]
	low = distant
	var mesh: ArrayMesh
	if mesh_variant == "m200_phantom":
		var phantom := Phantom.new()
		phantom.low = distant
		phantom.generate()
		mesh = phantom.commit_mesh()
	elif not distant and WeaponSpecs.GUN_SPECS.has(part):
		var spec: Dictionary = WeaponSpecs.GUN_SPECS[part]
		_import_parts(spec.glb_path,spec.glb_offset,spec.glb_scale)
		var optic := WeaponSpecs.OPTIC_EOTECH_GLB if spec.optic_type=="eotech" else WeaponSpecs.OPTIC_GHOST_GLB
		_import_parts(optic,spec.sight,spec.optic_scale,spec.eotech_riser)
		if spec.peq_enabled:
			_import_parts(WeaponSpecs.PEQ15_GLB,spec.peq_pos,spec.peq_scale)
		mesh = commit_mesh()
	else:
		var geometry := Geometry.new()
		geometry.low = distant
		if WeaponSpecs.is_melee(part):
			geometry.blade(WeaponSpecs.resolve_melee_id(part))
		else:
			geometry.generate(part)
		mesh = geometry.commit_mesh()
	cache[key] = mesh
	return mesh

# Flatten the articulated high-poly GLB viewmodels into one cached world mesh
# with clean tactical shading and zero oversized emissive blobs.
func _import_parts(path: String,at: Vector3,scale: float,riser := false) -> void:
	var scene := (load(path) as PackedScene).instantiate() as Node3D
	var frame := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale),at)
	_collect(scene,frame,riser)
	scene.free()

func _collect(node: Node3D,parent: Transform3D,riser: bool) -> void:
	var frame := parent*node.transform
	if node is MeshInstance3D and node.mesh and (riser or node.name!=&"CarbineRiser"):
		var mesh := node.mesh as Mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			var mat_name := mat.resource_name if mat else ""
			var color := IRON
			match mat_name:
				"eotech_glass": continue
				"gun_dark_chamber": color = SEAL
				"gun_titanium": color = ANODIZED
				"gun_polymer","hardware_pbr": color = SUIT
				"gun_steel": color = IRON
				"gun_chrome": color = EDGE
				"gun_white": color = PLATE
				"gun_brass": color = GOLD
				"gun_accent_crimson","gun_shell_red": color = CRIMSON
				"gun_accent_gold": color = AMBER
				"gun_accent_cyan": color = CYAN_TRIM
				"tritium_glow","peq_led": color = GLOW
			var arr := mesh.surface_get_arrays(i)
			var base := v.size()
			var points: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for k in points.size():
				v.append(frame*points[k])
				n.append((frame.basis*normals[k]).normalized())
				c.append(color)
			if arr[Mesh.ARRAY_INDEX]==null:
				for k in points.size():
					idx.append(base+k)
			else:
				for k: int in arr[Mesh.ARRAY_INDEX]:
					idx.append(base+k)
	for child in node.get_children():
		if child is Node3D:
			_collect(child,frame,riser)
