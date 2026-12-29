extends RefCounted

# Art-directed Forward+ HoYoverse cel-shader, smooth-normal outline, silhouette rim &
# bangs eyebrow show-through material builder for official HSR & Genshin Impact characters.

const Shared = preload("res://scripts/characters/materials/keqing_material_builder.gd")
static var _official_shader: Shader

const CHAR_CONFIGS := {
	"firefly": {
		"dir": "res://assets/hsr/firefly/",
		"face_u": 0.470, "eye_y": 1.493,
		"hair_sh": Color(0.60, 0.62, 0.78), "outfit_sh": Color(0.52, 0.62, 0.72),
		"hair_out": Color(0.24, 0.24, 0.34), "outfit_out": Color(0.12, 0.24, 0.26),
		"tex": {
			"Face0": "face.png", "Eyelash0": "face.png", "EyeSclera0": "face.png",
			"EyeIris0": "face.png", "Mouth0": "face.png",
			"Hair0": "hair.png", "Skin0": "body.png", "Outfit0": "body.png",
		},
	},
	"kafka": {
		"dir": "res://assets/hsr/kafka/",
		"face_u": 0.500, "eye_y": 1.551,
		"hair_sh": Color(0.54, 0.28, 0.46), "outfit_sh": Color(0.46, 0.32, 0.48),
		"hair_out": Color(0.24, 0.08, 0.18), "outfit_out": Color(0.16, 0.08, 0.16),
		"tex": {
			"Face0": "face.png", "Eyelash0": "face.png", "EyeSclera0": "face.png",
			"EyeIris0": "face.png", "Mouth0": "face.png",
			"Hair0": "hair.png", "Skin0": "body.png", "Outfit0": "body.png",
			"Coat0": "coat.png", "CoatIn0": "coat_in.png",
		},
	},
	"acheron": {
		"dir": "res://assets/hsr/acheron/",
		"face_u": 0.465, "eye_y": 1.589,
		"hair_sh": Color(0.50, 0.44, 0.72), "outfit_sh": Color(0.46, 0.36, 0.62),
		"hair_out": Color(0.18, 0.14, 0.32), "outfit_out": Color(0.14, 0.10, 0.22),
		"tex": {
			"Face0": "face.png", "Eyelash0": "face.png", "EyeSclera0": "face.png",
			"EyeIris0": "face.png", "EyeHighlight0": "face.png", "Mouth0": "face.png",
			"Hair0": "hair.png", "Skin0": "body.png",
			"Outfit0": "body.png", "OutfitIn0": "body_in.png",
		},
	},
	"furina": {
		"dir": "res://assets/genshin/furina/",
		"face_u": 0.500, "eye_y": 1.393,
		"hair_sh": Color(0.58, 0.68, 0.88), "outfit_sh": Color(0.44, 0.56, 0.84),
		"hair_out": Color(0.18, 0.26, 0.44), "outfit_out": Color(0.10, 0.16, 0.32),
		"tex": {
			"Face0": "face.png", "Eyelash0": "face.png", "EyeSclera0": "face.png",
			"EyeIris0": "hair.png", "EyeHighlight0": "face.png", "Mouth0": "face.png",
			"Hair0": "hair.png", "Hair20": "hair2.png", "Skin0": "hair.png",
			"Outfit0": "body.png", "Outfit20": "hair.png",
		},
	},
	"raiden": {
		"dir": "res://assets/genshin/raiden/",
		"face_u": 0.509, "eye_y": 1.558,
		"hair_sh": Color(0.48, 0.40, 0.76), "outfit_sh": Color(0.46, 0.40, 0.74),
		"hair_out": Color(0.16, 0.11, 0.30), "outfit_out": Color(0.14, 0.10, 0.26),
		"tex": {
			"Face0": "face.png", "Eyelash0": "face.png", "EyeSclera0": "face.png",
			"EyeIris0": "hair.png", "EyeHighlight0": "face.png", "Mouth0": "face.png",
			"Hair0": "hair.png", "Skin0": "skin.png",
			"Outfit0": "body.png", "Outfit20": "hair.png",
		},
	},
	"hutao": {
		"dir": "res://assets/genshin/hutao/",
		"face_u": 0.498, "eye_y": 1.357,
		"hair_sh": Color(0.52, 0.32, 0.34), "outfit_sh": Color(0.48, 0.30, 0.34),
		"hair_out": Color(0.22, 0.10, 0.12), "outfit_out": Color(0.18, 0.08, 0.10),
		"tex": {
			"Face0": "face.png", "Eyelash0": "face.png", "EyeSclera0": "face.png",
			"EyeIris0": "hair.png", "EyeHighlight0": "face.png", "Mouth0": "face.png",
			"Hair0": "hair.png", "Skin0": "body.png",
			"Outfit0": "body.png", "Outfit20": "hair.png",
		},
	},
}

static func has_character(id: String) -> bool:
	return CHAR_CONFIGS.has(id)

static func _ensure_shader() -> void:
	Shared._ensure_shared_resources()
	if _official_shader == null:
		_official_shader = load("res://shaders/official_toon.gdshader") as Shader

static func _surface_role(surf_name: String) -> Array:
	# [surface_kind, exposure, chroma, out_w, out_z, alpha_scissor]
	match surf_name:
		"Face0":         return [0,  0.71, 1.12, 0.46, 0.14, false]
		"Eyelash0":      return [1,  0.66, 1.14, 0.00, 0.00, true]
		"EyeSclera0":    return [2,  0.76, 1.04, 0.00, 0.00, false]
		"EyeIris0":      return [3,  0.84, 1.24, 0.00, 0.00, false]
		"EyeHighlight0": return [4,  0.96, 1.05, 0.00, 0.00, false]
		"Mouth0":        return [7,  0.72, 1.14, 0.00, 0.00, false]
		"Hair0", "Hair20": return [8, 0.74, 1.14, 0.84, 0.08, false]
		"Skin0":         return [9,  0.71, 1.12, 0.68, 0.08, false]
		_:               return [10, 0.74, 1.16, 0.88, 0.10, true]

static func apply_baked(model: MeshInstance3D, id: String, faces: Array[ShaderMaterial], obstacles) -> void:
	_ensure_shader()
	var cfg: Dictionary = CHAR_CONFIGS[id]
	var base_dir: String = cfg.dir
	var tex_map: Dictionary = cfg.tex
	var tex_cache := {}
	var sdf_tex := load(base_dir + "face_sdf.png") as Texture2D
	var baked := model.mesh as ArrayMesh
	if baked == null or _official_shader == null:
		return
	for s in baked.get_surface_count():
		var sname := baked.surface_get_name(s)
		var role := _surface_role(sname)
		var skind: int = int(role[0])
		var tex_file: String = tex_map.get(sname, "body.png")
		if not tex_cache.has(tex_file):
			tex_cache[tex_file] = load(base_dir + tex_file) as Texture2D
		var tex: Texture2D = tex_cache[tex_file]
		var scissor: bool = bool(role[5])
		var sm := ShaderMaterial.new()
		sm.shader = _official_shader
		sm.set_shader_parameter(&"surface_kind", skind)
		sm.set_shader_parameter(&"albedo_tex", tex)
		sm.set_shader_parameter(&"albedo_exposure", float(role[1]))
		sm.set_shader_parameter(&"chroma_boost", float(role[2]))
		sm.set_shader_parameter(&"use_alpha_scissor", scissor)
		sm.set_shader_parameter(&"alpha_cutoff", 0.42)
		sm.set_shader_parameter(&"face_u_center", float(cfg.face_u))
		sm.set_shader_parameter(&"eye_y_center", float(cfg.eye_y))
		sm.set_shader_parameter(&"hair_shadow_tint", cfg.hair_sh)
		sm.set_shader_parameter(&"outfit_shadow_tint", cfg.outfit_sh)
		if Shared._metal_map:
			sm.set_shader_parameter(&"metal_map", Shared._metal_map)
		if skind == 0 and sdf_tex:
			sm.set_shader_parameter(&"use_face_sdf", true)
			sm.set_shader_parameter(&"face_sdf_tex", sdf_tex)
			faces.append(sm)
		var out_w: float = float(role[3])
		if out_w > 0.0 and Shared._keqing_outline_shader:
			var om := ShaderMaterial.new()
			om.shader = Shared._keqing_outline_shader
			om.set_shader_parameter(&"player_skin", true)
			om.set_shader_parameter(&"part_type", 0 if skind == 0 else (4 if skind == 8 else 10))
			om.set_shader_parameter(&"outline_width", out_w)
			om.set_shader_parameter(&"outline_z_offset", float(role[4]))
			var out_col: Color = Color(0.30, 0.17, 0.21) if (skind == 0 or skind == 9) else (cfg.hair_out if skind == 8 else cfg.outfit_out)
			om.set_shader_parameter(&"outline_color", out_col)
			om.set_shader_parameter(&"use_alpha_scissor", scissor)
			om.set_shader_parameter(&"alpha_cutoff", 0.42)
			if tex:
				om.set_shader_parameter(&"albedo_tex", tex)
			if Shared._keqing_rim_shader:
				var rim_pt := 0 if skind == 0 else (12 if skind == 9 else 6)
				var rm := ShaderMaterial.new()
				rm.render_priority = 1
				rm.shader = Shared._keqing_rim_shader
				rm.set_shader_parameter(&"part_type", rim_pt)
				rm.set_shader_parameter(&"use_bot_pose", false)
				rm.set_shader_parameter(&"use_alpha_scissor", scissor)
				rm.set_shader_parameter(&"alpha_cutoff", 0.42)
				if tex:
					rm.set_shader_parameter(&"base_map", tex)
				if skind == 0:
					rm.set_shader_parameter(&"rim_offset", 1.5)
					rm.set_shader_parameter(&"rim_threshold", 0.32)
					rm.set_shader_parameter(&"rim_intensity", 0.05)
					rm.set_shader_parameter(&"rim_max_energy", 0.06)
					rm.set_shader_parameter(&"rim_tint", Color(1.0, 0.95, 0.94))
				elif skind == 9:
					rm.set_shader_parameter(&"rim_offset", 1.8)
					rm.set_shader_parameter(&"rim_threshold", 0.25)
					rm.set_shader_parameter(&"rim_intensity", 0.13)
					rm.set_shader_parameter(&"rim_max_energy", 0.15)
					rm.set_shader_parameter(&"rim_tint", Color(1.0, 0.94, 0.94))
				else:
					rm.set_shader_parameter(&"rim_offset", 2.0)
					rm.set_shader_parameter(&"rim_threshold", 0.22)
					rm.set_shader_parameter(&"rim_intensity", 0.22)
					rm.set_shader_parameter(&"rim_max_energy", 0.24)
					rm.set_shader_parameter(&"rim_tint", Color(0.96, 0.94, 1.0))
				om.next_pass = rm
			sm.next_pass = om
		elif skind == 1 and Shared._keqing_brow_shader:
			var bm := ShaderMaterial.new()
			bm.render_priority = 2
			bm.shader = Shared._keqing_brow_shader
			bm.set_shader_parameter(&"part_type", 3)
			bm.set_shader_parameter(&"alpha_cutoff", 0.42)
			bm.set_shader_parameter(&"albedo_exposure", 0.66)
			bm.set_shader_parameter(&"show_through_alpha", 0.28)
			bm.set_shader_parameter(&"show_through_max_depth", 0.14)
			bm.set_shader_parameter(&"albedo_tex", tex)
			sm.next_pass = bm
		model.set_surface_override_material(s, sm)
	obstacles.bind(model)
