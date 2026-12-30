class_name CharacterVisualRig
extends Node3D

# Owns character 3D model instantiation, per-surface Gen-2 daylight Genshin cel-shader &
# razor-thin inverted-hull outline wiring, per-bot material isolation, combat hit-flash decay,
# daylight-calibrated contact shadows, and crisp upward dissolve/materialization transitions.

const RESPAWN_VANISH_TIME := 0.24
const RESPAWN_RISE_TIME := 0.36
const BASE_SHADOW_OPACITY := 0.44

const Keqing = preload("res://scripts/characters/materials/keqing_material_builder.gd")
const Aha = preload("res://scripts/characters/materials/aha_material_builder.gd")
var visual_root: Node3D
var model_instance: Node3D
var skeleton: Skeleton3D
var _shader_mode: String = "keqing_glb"
var _keqing_toon_mats: Array[ShaderMaterial] = []
var _keqing_outline_mats: Array[ShaderMaterial] = []
var _keqing_rim_mats: Array[ShaderMaterial] = []
var _keqing_brow_mats: Array[ShaderMaterial] = []
var _flash_mats: Array[ShaderMaterial] = []
var _face_mats: Array[ShaderMaterial] = []
var _contact_shadow: MeshInstance3D
var _shadow_mat: ShaderMaterial
var _flash_energy: float = 0.0
static var _contact_shadow_shader: Shader

func build(spec: Dictionary, char_scene: PackedScene) -> void:
	if not _contact_shadow_shader:
		_contact_shadow_shader = load("res://shaders/contact_shadow.gdshader") as Shader
	_shader_mode = str(spec.get("shader_mode", "keqing_glb"))

	visual_root = Node3D.new()
	add_child(visual_root)
	var sh_size: Vector2 = spec.get("shadow_size", Vector2(0.84, 0.70))
	_build_contact_shadow(sh_size)

	var scene_to_use: PackedScene = char_scene
	if scene_to_use == null:
		var path := str(spec.get("scene_path", ""))
		if path != "":
			scene_to_use = load(path) as PackedScene
	if scene_to_use == null:
		return

	model_instance = scene_to_use.instantiate() as Node3D
	# Leave skeleton proportions and the parent respawn transform untouched.
	model_instance.scale *= float(spec.get("model_scale", 1.0))
	visual_root.add_child(model_instance)

	var rig_path := str(spec.get("rig_path", ""))
	if rig_path != "":
		skeleton = model_instance.get_node_or_null(rig_path) as Skeleton3D

	if _shader_mode == "nahida_fbx":
		model_instance.set_process(false)
		_isolate_materials(model_instance)
	elif _shader_mode == "keqing_glb":
		Keqing._ensure_shared_resources()
		Keqing.apply(self,model_instance)
	elif _shader_mode == "hsr_aha":
		Aha.apply(self,model_instance)
	else:
		_isolate_materials(model_instance)

func _build_contact_shadow(shadow_size: Vector2) -> void:
	_contact_shadow = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = shadow_size
	_contact_shadow.mesh = quad
	_contact_shadow.rotation.x = -PI * 0.5
	_contact_shadow.position = Vector3(0.0, 0.014, 0.015)
	_contact_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _contact_shadow_shader:
		_shadow_mat = ShaderMaterial.new()
		_shadow_mat.shader = _contact_shadow_shader
		_shadow_mat.set_shader_parameter(&"shadow_opacity", BASE_SHADOW_OPACITY)
		_contact_shadow.material_override = _shadow_mat
	add_child(_contact_shadow)

# Duplicate only material nodes. Textures and shader programs stay shared.
static func clone_chain(src: Material) -> Material:
	var local := src.duplicate() as Material
	if src.next_pass:
		local.next_pass = clone_chain(src.next_pass)
	return local

func _isolate_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			var is_face_mesh := _shader_mode == "nahida_fbx" and mi.name in [&"Face", &"Face_Eye", &"Brow"]
			for s: int in mi.mesh.get_surface_count():
				var src := mi.get_active_material(s) as ShaderMaterial
				if src == null:
					continue
				var local := clone_chain(src) as ShaderMaterial
				mi.set_surface_override_material(s, local)
				_flash_mats.append(local)
				if is_face_mesh:
					_face_mats.append(local)
					if mi.name == &"Brow" and local.next_pass is ShaderMaterial:
						var overlay := local.next_pass.next_pass as ShaderMaterial
						if overlay:
							_face_mats.append(overlay)
							_flash_mats.append(overlay)
	for child: Node in node.get_children():
		_isolate_materials(child)

func set_pose_uniforms(pose: Vector4, pose2: Vector4) -> void:
	for sm: ShaderMaterial in _keqing_toon_mats:
		sm.set_shader_parameter(&"pose", pose)
		sm.set_shader_parameter(&"pose2", pose2)
	for om: ShaderMaterial in _keqing_outline_mats:
		om.set_shader_parameter(&"pose", pose)
		om.set_shader_parameter(&"pose2", pose2)
	for rm: ShaderMaterial in _keqing_rim_mats:
		rm.set_shader_parameter(&"use_bot_pose", true)
		rm.set_shader_parameter(&"pose", pose)
		rm.set_shader_parameter(&"pose2", pose2)
	for bm: ShaderMaterial in _keqing_brow_mats:
		bm.set_shader_parameter(&"pose", pose)
		bm.set_shader_parameter(&"pose2", pose2)

func set_face_direction(facing: Vector3) -> void:
	for mat: ShaderMaterial in _face_mats:
		mat.set_shader_parameter(&"face_direction", facing)

func trigger_hit_flash(is_crit: bool) -> void:
	_flash_energy = 0.80 if is_crit else 0.56
	var fcol := Vector3(1.56, 0.86, 0.28) if is_crit else Vector3(1.30, 0.86, 0.42)
	for sm: ShaderMaterial in _flash_mats:
		sm.set_shader_parameter(&"flash_color", fcol)
		sm.set_shader_parameter(&"flash_amount", _flash_energy)

func update_visual_fx(delta: float) -> void:
	if _flash_energy <= 0.0:
		return
	_flash_energy = maxf(0.0, _flash_energy - delta * 7.8)
	if _flash_energy < 0.005:
		_flash_energy = 0.0
	for sm: ShaderMaterial in _flash_mats:
		sm.set_shader_parameter(&"flash_amount", _flash_energy)

func update_contact_shadow(stride: float, foot_spread_uv: float, alive_alpha: float) -> void:
	if _shadow_mat == null:
		return
	_contact_shadow.visible = alive_alpha > 0.01
	if not _contact_shadow.visible:
		return
	var sx := stride * 0.14
	var sz := stride * 0.06
	_shadow_mat.set_shader_parameter(&"foot_offsets", Vector4(-foot_spread_uv + sx, -0.045 - sz, foot_spread_uv + sx, 0.045 + sz))
	_shadow_mat.set_shader_parameter(&"shadow_opacity", BASE_SHADOW_OPACITY * clampf(alive_alpha, 0.0, 1.0))

func apply_death_respawn(respawn_timer: float, total_duration: float) -> void:
	var elapsed := total_duration - respawn_timer
	if elapsed < RESPAWN_VANISH_TIME:
		var v := smoothstep(0.0, RESPAWN_VANISH_TIME, elapsed)
		var xz := maxf(0.001, (1.0 - v) * (1.0 - v * 0.45))
		visual_root.visible = xz > 0.01
		visual_root.scale = Vector3(xz, maxf(0.001, (1.0 - v * 0.85) * (1.0 + v * 0.25)), xz)
		visual_root.position = Vector3(0.0, 0.26 * v, 0.0)
		visual_root.rotation = Vector3.ZERO
		update_contact_shadow(0.0, 0.14, 1.0 - v)
	elif respawn_timer < RESPAWN_RISE_TIME:
		var r := 1.0 - smoothstep(0.0, RESPAWN_RISE_TIME, respawn_timer)
		var xz := maxf(0.001, lerpf(0.55, 1.0, r) * smoothstep(0.0, 0.18, r))
		visual_root.visible = r > 0.01
		visual_root.scale = Vector3(xz, maxf(0.001, r), xz)
		visual_root.position = Vector3(0.0, -0.05 * (1.0 - r), 0.0)
		visual_root.rotation = Vector3.ZERO
		update_contact_shadow(0.0, 0.14, r)
	else:
		visual_root.visible = false
		update_contact_shadow(0.0, 0.14, 0.0)

func reset_visual_pose() -> void:
	visual_root.visible = true
	visual_root.scale = Vector3.ONE
	visual_root.position = Vector3.ZERO
	visual_root.rotation = Vector3.ZERO
	_flash_energy = 0.0
	for sm: ShaderMaterial in _flash_mats:
		sm.set_shader_parameter(&"flash_amount", 0.0)
	update_contact_shadow(0.0, 0.14, 1.0)
