extends RefCounted

# Keqing 18-surface Gen-2 daylight mapping: [part_type, ilm_slot, exp, chroma, out_w, out_z, out_col]
# (out_w <= 0 disables outline pass)
const KEQING_EYE_LINE := [3, 0, 0.70, 1.08, 0.00, 0.00, Color.BLACK]
const KEQING_SURFACE_MAP := {
	0:  [0,  0, 0.71, 1.10, 0.46, 0.14, Color(0.28, 0.17, 0.20)],
	1:  [0,  0, 0.71, 1.10, 0.00, 0.00, Color.BLACK],
	2:  [1,  0, 0.76, 1.04, 0.00, 0.00, Color.BLACK],
	3:  [2,  1, 0.86, 1.18, 0.00, 0.00, Color.BLACK],
	8:  [4,  1, 0.78, 1.14, 0.86, 0.08, Color(0.14, 0.11, 0.24)],
	9:  [5,  1, 0.78, 1.14, 0.90, 0.08, Color(0.14, 0.11, 0.24)],
	10: [6,  2, 0.80, 1.16, 0.96, 0.08, Color(0.13, 0.10, 0.22)],
	11: [7,  2, 0.82, 1.18, 0.78, 0.08, Color(0.17, 0.13, 0.21)],
	12: [8,  2, 0.84, 1.22, 0.00, 0.00, Color.BLACK],
	13: [9,  2, 0.80, 1.16, 0.82, 0.22, Color(0.13, 0.10, 0.22)],
	14: [10, 2, 0.80, 1.13, 0.88, 0.08, Color(0.16, 0.11, 0.19)],
	15: [11, 2, 0.80, 1.16, 0.92, 0.20, Color(0.13, 0.10, 0.22)],
	16: [12, 0, 0.74, 1.10, 0.76, 0.08, Color(0.28, 0.18, 0.21)],
	17: [13, 2, 0.80, 1.16, 0.88, 0.22, Color(0.13, 0.10, 0.22)],
}
static var _keqing_toon_shader: Shader
static var _keqing_outline_shader: Shader
static var _keqing_rim_shader: Shader
static var _keqing_brow_shader: Shader
static var _keqing_hair_ilm: Texture2D
static var _keqing_dress_ilm: Texture2D
static var _keqing_face_sdf: Texture2D
static var _metal_map: Texture2D

static func _ensure_shared_resources() -> void:
	if _keqing_toon_shader != null:
		return
	_keqing_toon_shader = load("res://shaders/keqing_toon.gdshader") as Shader
	_keqing_outline_shader = load("res://shaders/keqing_outline.gdshader") as Shader
	_keqing_rim_shader = load("res://shaders/rim_doublesided.gdshader") as Shader
	if ResourceLoader.exists("res://shaders/keqing_brow_showthrough.gdshader"):
		_keqing_brow_shader = load("res://shaders/keqing_brow_showthrough.gdshader") as Shader
	_keqing_hair_ilm = load("res://assets/genshin/keqing/keqing_1_ilm.png") as Texture2D
	_keqing_dress_ilm = load("res://assets/genshin/keqing/keqing_2_ilm.png") as Texture2D
	if ResourceLoader.exists("res://assets/genshin/keqing/keqing_face_sdf.png"):
		_keqing_face_sdf = load("res://assets/genshin/keqing/keqing_face_sdf.png") as Texture2D
	_metal_map = load("res://assets/textures/Avatar_Tex_MetalMap.png") as Texture2D

static func apply(rig,node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh and _keqing_toon_shader:
			for s: int in mi.mesh.get_surface_count():
				var std := mi.get_active_material(s) as StandardMaterial3D
				if std == null:
					continue
				var cfg: Array = KEQING_SURFACE_MAP.get(s, KEQING_EYE_LINE if (s >= 4 and s <= 7) else [6, 2, 0.80, 1.15, 0.92, 0.08, Color(0.13, 0.10, 0.22)])
				var scissor := std.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
				var sm := _build_keqing_mat(std, int(cfg[0]), int(cfg[1]), float(cfg[2]), float(cfg[3]), scissor)
				var out_w: float = float(cfg[4])
				if out_w > 0.0 and _keqing_outline_shader:
					var ptype := int(cfg[0])
					var om := ShaderMaterial.new()
					om.shader = _keqing_outline_shader
					om.set_shader_parameter(&"part_type", ptype)
					om.set_shader_parameter(&"outline_width", out_w)
					om.set_shader_parameter(&"outline_z_offset", float(cfg[5]))
					om.set_shader_parameter(&"outline_color", cfg[6])
					om.set_shader_parameter(&"use_alpha_scissor", scissor)
					om.set_shader_parameter(&"alpha_cutoff", 0.42)
					if std.albedo_texture:
						om.set_shader_parameter(&"albedo_tex", std.albedo_texture)
					if _keqing_rim_shader:
						var rm := _build_keqing_rim_mat(std, ptype, scissor)
						om.next_pass = rm
						rig._keqing_rim_mats.append(rm)
					sm.next_pass = om
					rig._keqing_outline_mats.append(om)
				elif s == 6 and _keqing_brow_shader:
					# Surface 6 (`眉`) is cleanly isolated eyebrows — wire HoYoverse bangs show-through.
					var bm := _build_keqing_brow_mat(std)
					sm.next_pass = bm
					rig._keqing_brow_mats.append(bm)
				mi.set_surface_override_material(s, sm)
				rig._keqing_toon_mats.append(sm)
				rig._flash_mats.append(sm)
	for child: Node in node.get_children():
		apply(rig,child)

static func _build_keqing_mat(std: StandardMaterial3D, part_type: int, ilm_slot: int, exp_v: float, chroma: float, scissor: bool) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _keqing_toon_shader
	sm.set_shader_parameter(&"part_type", part_type)
	sm.set_shader_parameter(&"albedo_exposure", exp_v)
	sm.set_shader_parameter(&"chroma_boost", chroma)
	sm.set_shader_parameter(&"use_alpha_scissor", scissor)
	sm.set_shader_parameter(&"alpha_cutoff", 0.42)
	if std.albedo_texture:
		sm.set_shader_parameter(&"albedo_tex", std.albedo_texture)
	if _metal_map:
		sm.set_shader_parameter(&"metal_map", _metal_map)
	if part_type == 0 and _keqing_face_sdf != null:
		sm.set_shader_parameter(&"face_sdf_tex", _keqing_face_sdf)
		sm.set_shader_parameter(&"use_face_sdf", true)
		sm.set_shader_parameter(&"face_sdf_offset", 0.045)
		sm.set_shader_parameter(&"face_sdf_softness", 0.026)
	else:
		sm.set_shader_parameter(&"use_face_sdf", false)
	var ilm_tex: Texture2D = _keqing_hair_ilm if ilm_slot == 1 else (_keqing_dress_ilm if ilm_slot == 2 else null)
	sm.set_shader_parameter(&"use_ilm", ilm_tex != null)
	if ilm_tex:
		sm.set_shader_parameter(&"ilm_tex", ilm_tex)
	return sm

static func _build_keqing_rim_mat(std: StandardMaterial3D, part_type: int, scissor: bool) -> ShaderMaterial:
	var rm := ShaderMaterial.new()
	rm.render_priority = 1
	rm.shader = _keqing_rim_shader
	rm.set_shader_parameter(&"part_type", part_type)
	rm.set_shader_parameter(&"use_bot_pose", false)
	rm.set_shader_parameter(&"use_alpha_scissor", scissor)
	rm.set_shader_parameter(&"alpha_cutoff", 0.42)
	if std.albedo_texture:
		rm.set_shader_parameter(&"base_map", std.albedo_texture)
	if part_type == 0:
		# Ultra-delicate cheek-only rim so face skin never gets harsh white lines on noses
		rm.set_shader_parameter(&"rim_offset", 1.6)
		rm.set_shader_parameter(&"rim_threshold", 0.30)
		rm.set_shader_parameter(&"rim_intensity", 0.055)
		rm.set_shader_parameter(&"rim_max_energy", 0.065)
		rm.set_shader_parameter(&"rim_tint", Color(1.0, 0.95, 0.90))
	elif part_type == 12:
		rm.set_shader_parameter(&"rim_offset", 1.8)
		rm.set_shader_parameter(&"rim_threshold", 0.24)
		rm.set_shader_parameter(&"rim_intensity", 0.14)
		rm.set_shader_parameter(&"rim_max_energy", 0.16)
		rm.set_shader_parameter(&"rim_tint", Color(1.0, 0.95, 0.90))
	else:
		# Razor-sharp ~2px Honkai: Star Rail / ZZZ silhouette depth rim on hair, silk, gloves & boots
		rm.set_shader_parameter(&"rim_offset", 2.0)
		rm.set_shader_parameter(&"rim_threshold", 0.22)
		rm.set_shader_parameter(&"rim_intensity", 0.24)
		rm.set_shader_parameter(&"rim_max_energy", 0.25)
		rm.set_shader_parameter(&"rim_tint", Color(0.96, 0.94, 1.0))
	return rm

static func _build_keqing_brow_mat(std: StandardMaterial3D) -> ShaderMaterial:
	var bm := ShaderMaterial.new()
	bm.render_priority = 2
	bm.shader = _keqing_brow_shader
	bm.set_shader_parameter(&"part_type", 3)
	bm.set_shader_parameter(&"alpha_cutoff", 0.42)
	bm.set_shader_parameter(&"albedo_exposure", 0.70)
	bm.set_shader_parameter(&"show_through_alpha", 0.32)
	bm.set_shader_parameter(&"show_through_max_depth", 0.14)
	if std.albedo_texture:
		bm.set_shader_parameter(&"albedo_tex", std.albedo_texture)
	return bm
