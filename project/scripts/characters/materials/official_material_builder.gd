extends RefCounted

# Art-directed Gen-3 Forward+ HoYoverse cel-shader, smooth-normal outline, silhouette rim &
# bangs eyebrow show-through material builder for official HSR & Genshin Impact characters.

const Shared = preload("res://scripts/characters/materials/keqing_material_builder.gd")
static var _official_shader: Shader

# Per-character art direction (exact measured 3D Face0 bounds & landmarks from *_detail.res):
# - face_bounds: Vector3(half_w, min_y, max_y) for symmetric 3D-space Face SDF lookup
# - landmarks:   Vector4(eye_y, nose_y, mouth_y, blush_strength)
const CHAR_CONFIGS := {
	"firefly": {
		"iris": Vector4(0.03737, 1.49264, 0.01193, 0.0142),
		"dir": "res://assets/hsr/firefly/",
		"face_bounds": Vector3(0.0795, 1.4137, 1.5849),
		"landmarks": Vector4(1.4926, 1.4684, 1.4423, 0.15),
		"skin_tint": Color(1.00, 0.962, 0.942), "lip_tint": Color(0.92, 0.42, 0.46),
		"eye_glow": Color(0.42, 0.94, 0.88), "eye_glow_str": 0.56,
		"hair_sh": Color(0.58, 0.62, 0.78), "hair_tip": Color(0.86, 1.02, 0.98),
		"hair_grad": Vector2(1.13, 1.56), "hair_ring": Color(0.94, 1.00, 0.98),
		"outfit_sh": Color(0.50, 0.60, 0.72), "sheen": Color(0.72, 1.00, 0.92), "sheen_str": 0.18,
		"accent": Color(0.32, 0.96, 0.84), "accent_str": 0.58, "boot_y": 0.21,
		"hair_out": Color(0.22, 0.24, 0.34), "outfit_out": Color(0.11, 0.23, 0.26),
		"rim_tint": Color(0.90, 1.00, 0.97),
		"tex": {
			"Face0": "face.png", "Eyelash0": "face.png", "EyeSclera0": "face.png",
			"EyeIris0": "face.png", "Mouth0": "face.png",
			"Hair0": "hair.png", "Skin0": "body.png", "Outfit0": "body.png",
		},
	},
	"kafka": {
		"iris": Vector4(0.03692, 1.55046, 0.01053, 0.00892),
		"dir": "res://assets/hsr/kafka/",
		"face_bounds": Vector3(0.0800, 1.4684, 1.6315),
		"landmarks": Vector4(1.5506, 1.5233, 1.4963, 0.10),
		"skin_tint": Color(1.00, 0.955, 0.942), "lip_tint": Color(0.84, 0.28, 0.42),
		"eye_glow": Color(0.88, 0.30, 0.68), "eye_glow_str": 0.50,
		"hair_sh": Color(0.52, 0.26, 0.46), "hair_tip": Color(1.04, 0.86, 0.98),
		"hair_grad": Vector2(1.33, 1.65), "hair_ring": Color(1.00, 0.88, 0.96),
		"outfit_sh": Color(0.45, 0.30, 0.48), "sheen": Color(0.96, 0.46, 0.72), "sheen_str": 0.20,
		"accent": Color(0.92, 0.32, 0.64), "accent_str": 0.32, "boot_y": 0.21,
		"hair_out": Color(0.24, 0.08, 0.18), "outfit_out": Color(0.16, 0.07, 0.16),
		"rim_tint": Color(1.00, 0.88, 0.96),
		"tex": {
			"Face0": "face.png", "Eyelash0": "face.png", "EyeSclera0": "face.png",
			"EyeIris0": "face.png", "Mouth0": "face.png",
			"Hair0": "hair.png", "Skin0": "body.png", "Outfit0": "body.png",
			"Coat0": "coat.png", "CoatIn0": "coat_in.png",
		},
	},
	"acheron": {
		"iris": Vector4(0.03735, 1.58914, 0.00888, 0.00988),
		"dir": "res://assets/hsr/acheron/",
		"face_bounds": Vector3(0.0812, 1.5042, 1.6725),
		"landmarks": Vector4(1.5891, 1.5607, 1.5333, 0.09),
		"skin_tint": Color(0.995, 0.955, 0.948), "lip_tint": Color(0.82, 0.30, 0.42),
		"eye_glow": Color(0.80, 0.28, 0.68), "eye_glow_str": 0.54,
		"hair_sh": Color(0.48, 0.42, 0.74), "hair_tip": Color(0.90, 0.82, 1.06),
		"hair_grad": Vector2(0.94, 1.62), "hair_ring": Color(0.94, 0.88, 1.00),
		"outfit_sh": Color(0.44, 0.35, 0.62), "sheen": Color(0.84, 0.56, 0.96), "sheen_str": 0.18,
		"accent": Color(0.92, 0.22, 0.38), "accent_str": 0.42, "boot_y": 0.24,
		"hair_out": Color(0.17, 0.13, 0.31), "outfit_out": Color(0.13, 0.09, 0.22),
		"rim_tint": Color(0.94, 0.88, 1.00),
		"tex": {
			"Face0": "face.png", "Eyelash0": "face.png", "EyeSclera0": "face.png",
			"EyeIris0": "face.png", "EyeHighlight0": "face.png", "Mouth0": "face.png",
			"Hair0": "hair.png", "Skin0": "body.png",
			"Outfit0": "body.png", "OutfitIn0": "body_in.png",
		},
	},
	"furina": {
		"iris": Vector4(0.04129, 1.3966, 0.01342, 0.0151),
		"dir": "res://assets/genshin/furina/",
		"face_bounds": Vector3(0.0869, 1.3121, 1.5147),
		"landmarks": Vector4(1.3932, 1.3708, 1.3429, 0.15),
		"skin_tint": Color(1.00, 0.962, 0.945), "lip_tint": Color(0.92, 0.40, 0.46),
		"eye_glow": Color(0.28, 0.74, 1.00), "eye_glow_str": 0.58,
		"hair_sh": Color(0.56, 0.66, 0.88), "hair_tip": Color(0.76, 0.90, 1.06),
		"hair_grad": Vector2(0.84, 1.46), "hair_ring": Color(0.92, 0.97, 1.00),
		"outfit_sh": Color(0.42, 0.54, 0.84), "sheen": Color(0.58, 0.82, 1.00), "sheen_str": 0.19,
		"accent": Color(0.22, 0.72, 1.00), "accent_str": 0.48, "boot_y": 0.17,
		"hair_out": Color(0.17, 0.25, 0.44), "outfit_out": Color(0.09, 0.15, 0.32),
		"rim_tint": Color(0.88, 0.95, 1.00),
		"tex": {
			"Face0": "face.png", "Eyelash0": "face.png", "EyeSclera0": "face.png",
			"EyeIris0": "hair.png", "EyeHighlight0": "face.png", "Mouth0": "face.png",
			"Hair0": "hair.png", "Hair20": "hair2.png", "Skin0": "hair.png",
			"Outfit0": "body.png", "Outfit20": "hair.png",
		},
	},
	"raiden": {
		"iris": Vector4(0.03934, 1.55676, 0.012, 0.01435),
		"dir": "res://assets/genshin/raiden/",
		"face_bounds": Vector3(0.0858, 1.4684, 1.6864),
		"landmarks": Vector4(1.5577, 1.5304, 1.5010, 0.10),
		"skin_tint": Color(1.00, 0.958, 0.942), "lip_tint": Color(0.86, 0.34, 0.44),
		"eye_glow": Color(0.64, 0.38, 1.00), "eye_glow_str": 0.54,
		"hair_sh": Color(0.46, 0.38, 0.76), "hair_tip": Color(0.92, 0.84, 1.08),
		"hair_grad": Vector2(0.56, 1.58), "hair_ring": Color(0.94, 0.90, 1.00),
		"outfit_sh": Color(0.44, 0.38, 0.74), "sheen": Color(0.80, 0.62, 1.00), "sheen_str": 0.20,
		"accent": Color(0.68, 0.36, 1.00), "accent_str": 0.46, "boot_y": 0.16,
		"hair_out": Color(0.15, 0.10, 0.30), "outfit_out": Color(0.13, 0.09, 0.26),
		"rim_tint": Color(0.94, 0.90, 1.00),
		"tex": {
			"Face0": "face.png", "Eyelash0": "face.png", "EyeSclera0": "face.png",
			"EyeIris0": "hair.png", "EyeHighlight0": "face.png", "Mouth0": "face.png",
			"Hair0": "hair.png", "Skin0": "skin.png",
			"Outfit0": "body.png", "Outfit20": "hair.png",
		},
	},
	"hutao": {
		"iris": Vector4(0.0414, 1.35674, 0.01462, 0.01715),
		"dir": "res://assets/genshin/hutao/",
		"face_bounds": Vector3(0.0845, 1.2745, 1.4741),
		"landmarks": Vector4(1.3568, 1.3325, 1.3050, 0.16),
		"skin_tint": Color(1.00, 0.960, 0.935), "lip_tint": Color(0.94, 0.40, 0.38),
		"eye_glow": Color(1.00, 0.44, 0.26), "eye_glow_str": 0.62,
		"hair_sh": Color(0.50, 0.30, 0.34), "hair_tip": Color(1.08, 0.80, 0.76),
		"hair_grad": Vector2(0.60, 1.42), "hair_ring": Color(1.00, 0.92, 0.88),
		"outfit_sh": Color(0.46, 0.28, 0.34), "sheen": Color(1.00, 0.46, 0.42), "sheen_str": 0.18,
		"accent": Color(1.00, 0.36, 0.22), "accent_str": 0.44, "boot_y": 0.16,
		"hair_out": Color(0.22, 0.10, 0.12), "outfit_out": Color(0.18, 0.08, 0.10),
		"rim_tint": Color(1.00, 0.92, 0.88),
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
	# Inner coat linings (CoatIn0 / OutfitIn0) omit inverted-hull outline so hems stay razor-clean!
	match surf_name:
		"Face0":              return [0,  0.71, 1.12, 0.46, 0.14, false]
		"Eyelash0":           return [1,  0.66, 1.14, 0.00, 0.00, true]
		"EyeSclera0":         return [2,  0.76, 1.04, 0.00, 0.00, false]
		"EyeIris0":           return [3,  0.84, 1.26, 0.00, 0.00, false]
		"EyeHighlight0":      return [4,  0.96, 1.05, 0.00, 0.00, false]
		"Mouth0":             return [7,  0.72, 1.15, 0.00, 0.00, false]
		"Hair0", "Hair20":    return [8,  0.74, 1.15, 0.84, 0.08, false]
		"Skin0":              return [9,  0.71, 1.12, 0.68, 0.08, false]
		"CoatIn0", "OutfitIn0": return [10, 0.72, 1.18, 0.00, 0.00, true]
		_:                    return [10, 0.74, 1.17, 0.88, 0.10, true]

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
		if skind == 3:
			sm.set_shader_parameter(&"iris_bounds", cfg.iris)
			sm.set_shader_parameter(&"rose_iris", id == "kafka")
		if sname == "Coat0":
			sm.set_shader_parameter(&"tailored_coat", true)
		elif sname == "CoatIn0" or sname == "OutfitIn0":
			# Kafka's whole lining is co-oriented with the outer shell.
			# Acheron's separate and reversed islands carry red/green tags.
			sm.set_shader_parameter(&"lining_mode", 1 if sname == "CoatIn0" else 2)
		sm.set_shader_parameter(&"albedo_tex", tex)
		sm.set_shader_parameter(&"albedo_exposure", float(role[1]))
		sm.set_shader_parameter(&"chroma_boost", float(role[2]))
		sm.set_shader_parameter(&"use_alpha_scissor", scissor)
		sm.set_shader_parameter(&"alpha_cutoff", 0.42)
		sm.set_shader_parameter(&"face_bounds", cfg.face_bounds)
		sm.set_shader_parameter(&"face_landmarks", cfg.landmarks)
		sm.set_shader_parameter(&"skin_tint", cfg.skin_tint)
		sm.set_shader_parameter(&"lip_tint", cfg.lip_tint)
		sm.set_shader_parameter(&"eye_glow_tint", cfg.eye_glow)
		sm.set_shader_parameter(&"eye_glow_strength", float(cfg.eye_glow_str))
		sm.set_shader_parameter(&"hair_shadow_tint", cfg.hair_sh)
		sm.set_shader_parameter(&"hair_tip_tint", cfg.hair_tip)
		sm.set_shader_parameter(&"hair_grad_range", cfg.hair_grad)
		sm.set_shader_parameter(&"hair_ring_tint", cfg.hair_ring)
		sm.set_shader_parameter(&"outfit_shadow_tint", cfg.outfit_sh)
		sm.set_shader_parameter(&"fabric_sheen_tint", cfg.sheen)
		sm.set_shader_parameter(&"fabric_sheen_strength", float(cfg.sheen_str))
		sm.set_shader_parameter(&"accent_emissive_tint", cfg.accent)
		sm.set_shader_parameter(&"accent_emissive_strength", float(cfg.accent_str))
		sm.set_shader_parameter(&"boot_gloss_y", float(cfg.boot_y))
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
					rm.set_shader_parameter(&"rim_intensity", 0.24)
					rm.set_shader_parameter(&"rim_max_energy", 0.25)
					rm.set_shader_parameter(&"rim_tint", cfg.rim_tint)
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
