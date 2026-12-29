extends RefCounted

const Shared = preload("res://scripts/characters/materials/keqing_material_builder.gd")
static var _hsr_aha_shader: Shader
static var _hsr_aha_overlay_shader: Shader

static func apply(rig,root_node: Node) -> void:
	Shared._ensure_shared_resources()
	if not _hsr_aha_shader:
		if ResourceLoader.exists("res://shaders/hsr_aha_toon.gdshader"):
			_hsr_aha_shader = load("res://shaders/hsr_aha_toon.gdshader") as Shader
		if ResourceLoader.exists("res://shaders/hsr_aha_eye_overlay.gdshader"):
			_hsr_aha_overlay_shader = load("res://shaders/hsr_aha_eye_overlay.gdshader") as Shader
	if _hsr_aha_shader == null:
		return
	var tex_face := load("res://assets/hsr/aha/aha_face.png") as Texture2D
	var tex_hair := load("res://assets/hsr/aha/aha_hair.png") as Texture2D
	var tex_body := load("res://assets/hsr/aha/aha_body.png") as Texture2D
	var tex_overlay := load("res://assets/hsr/aha/aha_body_overlay.png") as Texture2D
	var tex_sparkle := load("res://assets/hsr/aha/aha_eye_sparkle.png") as Texture2D
	var tex_sdf := load("res://assets/hsr/aha/aha_face_sdf.png") as Texture2D
	# Per-mesh config: [surface_kind, tex, exp, chroma, out_w, out_z, out_col, alpha_scissor]
	var cfgs := {
		"Face":         [0,  tex_face, 0.68, 1.12, 0.48, 0.14, Color(0.32, 0.17, 0.21), false],
		"Eyelash":      [1,  tex_face, 0.64, 1.16, 0.00, 0.00, Color.BLACK,             true],
		"EyeSclera":    [2,  tex_face, 0.75, 1.05, 0.00, 0.00, Color.BLACK,             false],
		"EyeIris":      [3,  tex_face, 0.84, 1.28, 0.00, 0.00, Color.BLACK,             false],
		"EyeHighlight": [4,  tex_face, 0.96, 1.05, 0.00, 0.00, Color.BLACK,             false],
		"Mouth":        [7,  tex_face, 0.72, 1.16, 0.00, 0.00, Color.BLACK,             false],
		"Hair":         [8,  tex_hair, 0.72, 1.14, 0.86, 0.08, Color(0.18, 0.14, 0.29), false],
		"Skin":         [9,  tex_body, 0.69, 1.12, 0.70, 0.08, Color(0.30, 0.17, 0.22), false],
		"Outfit":       [10, tex_body, 0.72, 1.18, 0.90, 0.10, Color(0.18, 0.06, 0.13), true],
	}
	for node: Node in root_node.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if not mi.mesh:
			continue
		var mname := String(mi.name)
		for s: int in mi.mesh.get_surface_count():
			if mname == "EyeSparkle" or mname == "EyeShadow":
				if _hsr_aha_overlay_shader:
					var ov := ShaderMaterial.new()
					ov.render_priority = 1
					ov.shader = _hsr_aha_overlay_shader
					if mname == "EyeSparkle":
						ov.set_shader_parameter(&"use_tex", true)
						ov.set_shader_parameter(&"overlay_tex", tex_sparkle)
						ov.set_shader_parameter(&"tint_color", Color(1.0, 0.96, 1.0, 0.86))
					else:
						ov.set_shader_parameter(&"use_tex", false)
						ov.set_shader_parameter(&"tint_color", Color(0.20, 0.08, 0.32, 0.30))
					mi.set_surface_override_material(s, ov)
				continue
			var cfg: Array = cfgs.get(mname, cfgs["Outfit"])
			var skind: int = int(cfg[0])
			var tex: Texture2D = cfg[1] as Texture2D
			var scissor: bool = bool(cfg[7])
			var sm := ShaderMaterial.new()
			sm.shader = _hsr_aha_shader
			sm.set_shader_parameter(&"surface_kind", skind)
			sm.set_shader_parameter(&"albedo_tex", tex)
			sm.set_shader_parameter(&"albedo_exposure", float(cfg[2]))
			sm.set_shader_parameter(&"chroma_boost", float(cfg[3]))
			sm.set_shader_parameter(&"use_alpha_scissor", scissor)
			sm.set_shader_parameter(&"alpha_cutoff", 0.42)
			if Shared._metal_map:
				sm.set_shader_parameter(&"metal_map", Shared._metal_map)
			if skind == 9 and tex_overlay:
				sm.set_shader_parameter(&"use_overlay_mask", true)
				sm.set_shader_parameter(&"overlay_mask_tex", tex_overlay)
			if skind == 0 and tex_sdf:
				sm.set_shader_parameter(&"use_face_sdf", true)
				sm.set_shader_parameter(&"face_sdf_tex", tex_sdf)
				rig._face_mats.append(sm)
			var out_w: float = float(cfg[4])
			if out_w > 0.0 and Shared._keqing_outline_shader:
				var om := ShaderMaterial.new()
				om.shader = Shared._keqing_outline_shader
				om.set_shader_parameter(&"player_skin", true)
				om.set_shader_parameter(&"part_type", 0 if skind == 0 else (4 if skind == 8 else 10))
				om.set_shader_parameter(&"outline_width", out_w)
				om.set_shader_parameter(&"outline_z_offset", float(cfg[5]))
				om.set_shader_parameter(&"outline_color", cfg[6])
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
						rm.set_shader_parameter(&"rim_tint", Color(1.0, 0.95, 0.96))
					elif skind == 9:
						rm.set_shader_parameter(&"rim_offset", 1.8)
						rm.set_shader_parameter(&"rim_threshold", 0.25)
						rm.set_shader_parameter(&"rim_intensity", 0.13)
						rm.set_shader_parameter(&"rim_max_energy", 0.15)
						rm.set_shader_parameter(&"rim_tint", Color(1.0, 0.94, 0.96))
					else:
						rm.set_shader_parameter(&"rim_offset", 2.0)
						rm.set_shader_parameter(&"rim_threshold", 0.22)
						rm.set_shader_parameter(&"rim_intensity", 0.24)
						rm.set_shader_parameter(&"rim_max_energy", 0.25)
						rm.set_shader_parameter(&"rim_tint", Color(0.98, 0.90, 1.0))
					om.next_pass = rm
					rig._keqing_rim_mats.append(rm)
				sm.next_pass = om
				rig._keqing_outline_mats.append(om)
			elif skind == 1 and Shared._keqing_brow_shader:
				# Expressive HSR lashes & brows softly visible through straight silver hime-cut bangs
				var bm := ShaderMaterial.new()
				bm.render_priority = 2
				bm.shader = Shared._keqing_brow_shader
				bm.set_shader_parameter(&"part_type", 3)
				bm.set_shader_parameter(&"alpha_cutoff", 0.42)
				bm.set_shader_parameter(&"albedo_exposure", 0.64)
				bm.set_shader_parameter(&"show_through_alpha", 0.30)
				bm.set_shader_parameter(&"show_through_max_depth", 0.14)
				bm.set_shader_parameter(&"albedo_tex", tex_face)
				sm.next_pass = bm
				rig._keqing_brow_mats.append(bm)
			mi.set_surface_override_material(s, sm)
			rig._flash_mats.append(sm)
