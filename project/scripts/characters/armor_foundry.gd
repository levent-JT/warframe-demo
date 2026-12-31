extends "res://scripts/weapons/weapon_mesh_builder.gd"

# Hard-surface weapon foundry (3rd-person + procedural 1st-person).
# Data-driven via WeaponSkinRegistry: supports L1 palette skins, L2 custom shaders,
# and L3 custom procedural geometry scripts or external GLB models with zero hardcoding.

const Handling = preload("res://scripts/weapons/weapon_handling.gd")
const OpticMount = preload("res://scripts/weapons/geometry/optic_mount.gd")
const OpticFittings = preload("res://scripts/weapons/geometry/optic_fittings.gd")
const GUN_FINISH = preload("res://shaders/weapon_finish.gdshader")
const ALLOY = preload("res://shaders/runner_alloy.gdshader")
const Geometry = preload("res://scripts/weapons/weapon_geometry.gd")
const BowGeometry = preload("res://scripts/weapons/geometry/bow_geometry.gd")
const SkinRegistry = preload("res://scripts/weapons/weapon_skin_registry.gd")

var _uv := PackedVector2Array()
var _tangents := PackedFloat32Array()

static var cache := {}
static var mat_cache := {}
# Keep recent packed scenes alive across loadout previews. Instances own
# their animation state, while the heavy texture resources stay shared.
# Bound the cache for bundled and drop-in skins. Only load on demand.
const SKIN_CACHE_SIZE := 8
static var cache_revision := 0
static var _skin_scenes := {}

static func _skin_scene(path: String) -> PackedScene:
	var scene := _skin_scenes.get(path) as PackedScene
	if scene:
		_skin_scenes.erase(path)
	else:
		scene = load(path) as PackedScene
		if not scene:
			return null
		if _skin_scenes.size() >= SKIN_CACHE_SIZE:
			_skin_scenes.erase(_skin_scenes.keys()[0])
	_skin_scenes[path] = scene
	return scene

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

static func uses_native_glb(weapon_id: String, skin_id: String = "") -> bool:
	if not (WeaponSpecs.STATS.has(weapon_id) or WeaponSpecs.is_melee_weapon(weapon_id)):
		return false
	var desc := WeaponSpecs.get_skin_descriptor(weapon_id, skin_id)
	return (
		String(desc.get("glb", "")) != ""
		and bool(desc.get("use_glb_materials", true))
		and String(desc.get("shader", "")) == ""
	)

static func instantiate_glb_skin(weapon_id: String, skin_id: String = "", viewmodel := false) -> Node3D:
	var desc := WeaponSpecs.get_skin_descriptor(weapon_id, skin_id)
	var glb_path := String(desc.get("glb", ""))
	if glb_path == "" or not ResourceLoader.exists(glb_path):
		return null
	var scene := _skin_scene(glb_path)
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null
	inst.scale = Vector3.ONE * float(desc.get("glb_scale", 1.0))
	inst.position = desc.get("glb_offset", Vector3.ZERO) as Vector3
	inst.rotation_degrees = desc.get("glb_rot_deg", Vector3.ZERO) as Vector3
	var profile := String(desc.get("grip_profile", ""))
	var capability: String = SkinRegistry.GRIP_CAPABILITIES.get(profile, "")
	if capability != "" and WeaponSpecs.STATS.has(weapon_id) and WeaponSpecs.STATS[weapon_id].has(capability) \
			and inst.transform.is_equal_approx(Transform3D.IDENTITY):
		var handling := Handling.new()
		if handling.setup(profile, inst, material_for_skin(weapon_id, desc.id)):
			inst.set_meta(&"handling", handling)
	if desc.get("mount_optic",false) and (WeaponSpecs.uses_optic_1x(weapon_id) or WeaponSpecs.is_scoped(weapon_id)):
		var hardware := MeshInstance3D.new()
		hardware.name = "MountedOptic"
		hardware.mesh = _mounted_optic(weapon_id,viewmodel)
		hardware.material_override = optic_material()
		inst.add_child(hardware)
		hardware.transform = inst.transform.affine_inverse()
	return inst

static func optic_material() -> ShaderMaterial:
	if not mat_cache.has("|optic"):
		var coating := ShaderMaterial.new()
		coating.shader = GUN_FINISH
		mat_cache["|optic"] = coating
	return mat_cache["|optic"]

static func _mounted_optic(weapon_id: String, viewmodel: bool) -> ArrayMesh:
	var spec := WeaponSpecs.get_gun_spec(weapon_id)
	var separate := viewmodel and WeaponSpecs.uses_optic_1x(weapon_id)
	var key := weapon_id+"|mount"+("|view" if separate else "")
	if not cache.has(key):
		var mount := OpticMount.new()
		mount.generate(spec,WeaponSpecs.is_scoped(weapon_id))
		if separate or not WeaponSpecs.uses_optic_1x(weapon_id):
			cache[key] = mount.commit_mesh()
		else:
			var world = new()
			world.append_geometry(mount)
			world.append_accessories(spec)
			cache[key] = world.commit_mesh()
	return cache[key]

static func _standard_finish(gun_id: String, desc: Dictionary) -> ShaderMaterial:
	if not WeaponSpecs.STATS.has(gun_id) or WeaponSpecs.is_bow(gun_id):
		return finish(false)
	var mat := ShaderMaterial.new()
	mat.shader = GUN_FINISH
	var spec: Dictionary = WeaponSpecs.GUN_SPECS.get(gun_id, {})
	if spec.has("atlas") and not desc.get("glb", "") and not desc.get("mesh_script", ""):
		mat.set_shader_parameter("use_atlas",true)
		for parameter: String in spec.atlas:
			mat.set_shader_parameter(parameter,spec.atlas[parameter])
		var palette: Dictionary = desc.get("palette",{})
		for slot: String in ["primary","secondary"]:
			if palette.has(slot):
				var value: Variant = palette[slot]
				if value is Dictionary:
					value = value.get("color","")
				mat.set_shader_parameter("tint_"+slot,true)
				mat.set_shader_parameter(slot,SkinRegistry.parse_color(value))
	return mat

static func material_for_skin(gun_id: String, skin_id: String = "", enemy := false) -> ShaderMaterial:
	if enemy or not (WeaponSpecs.STATS.has(gun_id) or WeaponSpecs.is_melee_weapon(gun_id)):
		return finish(enemy)
	var sid := WeaponSpecs.get_weapon_skin(gun_id) if skin_id == "" else WeaponSpecs.Skins.validate_weapon_skin(gun_id, skin_id)
	var desc := WeaponSpecs.get_skin_descriptor(gun_id, sid)
	var ckey := gun_id + "|" + sid
	if mat_cache.has(ckey):
		return mat_cache[ckey]

	var mat: ShaderMaterial
	var shader_path := String(desc.get("shader", ""))
	if shader_path != "" and ResourceLoader.exists(shader_path):
		var sh := load(shader_path) as Shader
		if sh != null:
			mat = ShaderMaterial.new()
			mat.shader = sh
			SkinRegistry.apply_shader_params(mat, desc)
	if mat == null:
		mat = _standard_finish(gun_id,desc)
		var lc_raw := String(desc.get("light_color", ""))
		if lc_raw == "":
			var pal: Dictionary = desc.get("palette", {})
			if pal.has("glow"):
				var glow_v: Variant = pal["glow"]
				lc_raw = String(glow_v.get("color", "")) if glow_v is Dictionary else String(glow_v)
		if lc_raw != "":
			mat.set_shader_parameter("light_color", SkinRegistry.parse_color(lc_raw, Color("83d7cc")))
		var en_raw := String(desc.get("enamel", ""))
		if en_raw != "":
			var ec := SkinRegistry.parse_color(en_raw, Color.WHITE)
			mat.set_shader_parameter("enamel", Vector3(ec.r, ec.g, ec.b))
	mat_cache[ckey] = mat
	return mat

static func clear_caches() -> void:
	cache_revision += 1
	cache.clear()
	mat_cache.clear()
	_skin_scenes.clear()

static func optic_fittings() -> ArrayMesh:
	if not cache.has("|optic"):
		var builder := OpticFittings.new()
		builder.generate()
		cache["|optic"] = builder.commit_mesh()
	return cache["|optic"]

static func _commit_parts(builder: RefCounted, mesh: ArrayMesh, palette: Dictionary) -> void:
	if builder.actions.is_empty():
		return
	var parts := {}
	for id in builder.actions:
		parts[id] = SkinRegistry.remap_vertex_colors(builder.actions[id].commit_mesh(), palette)
	mesh.set_meta(&"moving_parts", parts)

static func fittings(spec: Dictionary, gun_id: String, skin_id: String) -> ArrayMesh:
	var key := gun_id+"|fittings|"+skin_id
	if not cache.has(key):
		var builder = spec.fittings.new()
		builder.split_actions = true
		builder.generate()
		var mesh: ArrayMesh = builder.commit_mesh()
		var desc := WeaponSpecs.get_skin_descriptor(gun_id,skin_id)
		cache[key] = SkinRegistry.remap_vertex_colors(mesh,desc.get("palette",{}))
		_commit_parts(builder, cache[key], desc.get("palette", {}))
	return cache[key]

func build(part: String, distant := false, variant := "", viewmodel := false) -> ArrayMesh:
	var resolved_part := WeaponSpecs.resolve_melee_id(part) if WeaponSpecs.is_melee(part) else part
	var supports_skin := WeaponSpecs.STATS.has(resolved_part) or WeaponSpecs.is_melee_weapon(resolved_part)
	var resolved_variant := variant
	var desc := {}
	if supports_skin:
		if resolved_variant == "":
			resolved_variant = WeaponSpecs.get_weapon_skin(resolved_part)
		desc = WeaponSpecs.get_skin_descriptor(resolved_part, resolved_variant)
	var is_default := desc.is_empty() or bool(desc.get("is_default", true))
	var sid := String(desc.get("id", "")) if not is_default else ""
	var spec: Dictionary = WeaponSpecs.GUN_SPECS.get(resolved_part,{})
	# Atlas guns retain the same textured silhouette on both sides of the LOD switch.
	if spec.has("atlas") and not desc.get("mesh_script","") and not desc.get("glb",""):
		distant = false
	var key := resolved_part + ("_" + sid if sid != "" else "") + ("_lod" if distant else "")
	# A first-person optic has a separate transparent lens. Never reuse its
	# receiver for the world model, which includes an opaque distant sight.
	var separate_optic := viewmodel and WeaponSpecs.uses_optic_1x(resolved_part)
	var draw_bow := WeaponSpecs.is_bow(resolved_part)
	if viewmodel:
		key += "|view"
	if cache.has(key):
		return cache[key]
	low = distant
	var mesh: ArrayMesh
	var geometry: Geometry
	var mesh_script := String(desc.get("mesh_script", ""))
	var custom_glb := String(desc.get("glb", ""))
	if mesh_script != "" and ResourceLoader.exists(mesh_script):
		var sc := load(mesh_script) as Script
		if sc != null:
			var builder = sc.new()
			if builder != null and builder.has_method("generate") and builder.has_method("commit_mesh"):
				builder.low = distant
				builder.generate()
				mesh = builder.commit_mesh()
	if mesh == null and custom_glb != "" and ResourceLoader.exists(custom_glb):
		_import_parts_xform(
			custom_glb,
			desc.get("glb_offset", Vector3.ZERO) as Vector3,
			float(desc.get("glb_scale", 1.0)),
			desc.get("glb_rot_deg", Vector3.ZERO) as Vector3
		)
		mesh = commit_mesh()
	if mesh == null and draw_bow:
		# Apply the skin before building the string's blend shape.
		mesh = BowGeometry.draw_mesh(desc.get("palette", {}), viewmodel, distant)
		cache[key] = mesh
		return mesh
	if mesh == null:
		if not spec.is_empty() and not distant:
			_import_parts(spec.glb_path, spec.glb_offset, spec.glb_scale, false, spec.has("atlas"))
			append_accessories(spec)
			if spec.has("fittings"):
				# Append unpainted fittings before the shared world palette pass.
				var builder = spec.fittings.new()
				builder.generate()
				append_geometry(builder)
			if not _uv.is_empty():
				var first := _uv.size()
				_uv.resize(v.size())
				_tangents.resize(v.size()*4)
				for i in range(first,v.size()):
					_uv[i] = Vector2(-1.0,0.0)
					_tangents[4*i] = 1.0
					_tangents[4*i+3] = 1.0
			mesh = commit_mesh(_uv,_tangents)
			_uv.clear()
			_tangents.clear()
		else:
			geometry = Geometry.new()
			geometry.split_actions = viewmodel
			geometry.low = distant
			geometry.separate_optic = separate_optic
			if WeaponSpecs.is_melee(resolved_part):
				geometry.blade(WeaponSpecs.resolve_melee_id(resolved_part))
			else:
				geometry.generate(resolved_part)
			mesh = geometry.commit_mesh()
	var palette: Dictionary = desc.get("palette", {})
	if mesh != null and not palette.is_empty():
		mesh = SkinRegistry.remap_vertex_colors(mesh, palette)
	if geometry and viewmodel:
		_commit_parts(geometry, mesh, palette)
	cache[key] = mesh
	return mesh

func append_accessories(spec: Dictionary) -> void:
	var optic := WeaponSpecs.OPTIC_EOTECH_GLB if spec.optic_type == "eotech" else WeaponSpecs.OPTIC_GHOST_GLB
	_import_parts(optic, spec.sight, spec.optic_scale, spec.eotech_riser)
	if spec.optic_type == "eotech":
		var details := OpticFittings.new()
		details.generate()
		append_geometry(details,spec.sight,spec.optic_scale)
	if spec.peq_enabled:
		_import_parts(WeaponSpecs.PEQ15_GLB, spec.peq_pos, spec.peq_scale)

# Flatten articulated high-poly GLB models into one cached world mesh
# with clean tactical shading and zero oversized emissive blobs.
func _import_parts(path: String, at: Vector3, scale: float, riser := false, atlas := false) -> void:
	var scene := (load(path) as PackedScene).instantiate() as Node3D
	var frame := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale), at)
	_collect(scene, frame, riser, atlas)
	scene.free()

func _import_parts_xform(path: String, at: Vector3, scale: float, rot_deg: Vector3) -> void:
	var packed := _skin_scene(path)
	if packed == null:
		return
	var scene := packed.instantiate() as Node3D
	if scene == null:
		return
	var rot_rad := Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z))
	var frame := Transform3D(Basis.from_euler(rot_rad).scaled(Vector3.ONE * scale), at)
	_collect(scene, frame, true)
	scene.free()

func _collect(node: Node3D, parent: Transform3D, riser: bool, atlas := false) -> void:
	var frame := parent * node.transform
	if node is MeshInstance3D and node.mesh and (riser or node.name != &"CarbineRiser"):
		var mesh := node.mesh as Mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			var mat_name := mat.resource_name if mat else ""
			var color := IRON
			match mat_name:
				"eotech_glass": continue
				"gun_dark_chamber": color = SEAL
				"gun_titanium": color = ANODIZED
				"gun_polymer", "hardware_pbr": color = SUIT
				"gun_steel": color = IRON
				"gun_chrome": color = EDGE
				"gun_white": color = PLATE
				"gun_brass": color = GOLD
				"gun_accent_crimson", "gun_shell_red": color = CRIMSON
				"gun_accent_gold": color = AMBER
				"gun_accent_cyan": color = CYAN_TRIM
				"tritium_glow", "peq_led": color = GLOW
			var arr := mesh.surface_get_arrays(i)
			if atlas:
				_uv.append_array(arr[Mesh.ARRAY_TEX_UV])
				_tangents.append_array(arr[Mesh.ARRAY_TANGENT])
			var base := v.size()
			var points: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for k in points.size():
				v.append(frame * points[k])
				n.append((frame.basis * normals[k]).normalized())
				c.append(color)
			if arr[Mesh.ARRAY_INDEX] == null:
				for k in points.size():
					idx.append(base + k)
			else:
				for k: int in arr[Mesh.ARRAY_INDEX]:
					idx.append(base + k)
	for child in node.get_children():
		if child is Node3D:
			_collect(child, frame, riser, atlas)
