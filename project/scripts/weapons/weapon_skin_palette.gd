extends RefCounted

# Cosmetic palette, shader-parameter, vertex-color, and 1P GLB material applicator
# for WeaponSkinRegistry. Purely stateless helpers with zero scene dependencies.

const PALETTE_SLOT_TO_GLB_MATS := {
	"primary": ["gun_titanium"],
	"secondary": ["gun_white"],
	"metal": ["gun_steel"],
	"grip": ["gun_polymer"],
	"chrome": ["gun_chrome"],
	"brass": ["gun_brass"],
	"accent": ["gun_accent_crimson", "gun_accent_gold", "gun_accent_cyan", "gun_shell_red"],
	"edge": ["katana_edge"],
}

static func parse_color(raw: Variant, fallback: Color = Color.WHITE) -> Color:
	if raw is Color:
		return raw as Color
	if raw is String:
		var s := (raw as String).strip_edges()
		if s != "" and Color.html_is_valid(s):
			return Color.html(s)
	elif raw is Array:
		var a := raw as Array
		if a.size() >= 3:
			var alpha := float(a[3]) if a.size() >= 4 else 1.0
			return Color(float(a[0]), float(a[1]), float(a[2]), alpha)
	return fallback

static func parse_vec3(raw: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if raw is Vector3:
		return raw as Vector3
	if raw is Array and (raw as Array).size() >= 3:
		var a := raw as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback

static func resolve_asset_path(base_dir: String, rel_or_res: String) -> String:
	var s := rel_or_res.strip_edges().replace("\\", "/")
	if s == "":
		return ""
	if s.begins_with("res://"):
		return s
	if s.contains("..") or s.begins_with("/"):
		return ""
	return base_dir + "/" + s

static func apply_shader_params(mat: ShaderMaterial, desc: Dictionary) -> void:
	var params: Variant = desc.get("shader_params", {})
	if not (params is Dictionary):
		return
	var base_dir := String(desc.get("base_dir", ""))
	for key: String in (params as Dictionary).keys():
		var val: Variant = (params as Dictionary)[key]
		if val is String:
			var s := (val as String).strip_edges()
			if s.begins_with("#") and Color.html_is_valid(s):
				mat.set_shader_parameter(key, Color.html(s))
			elif _is_texture_path(s):
				var resolved := resolve_asset_path(base_dir, s)
				if resolved != "" and ResourceLoader.exists(resolved):
					var tex := load(resolved)
					if tex != null:
						mat.set_shader_parameter(key, tex)
		elif val is Array:
			var arr := val as Array
			if arr.size() == 2:
				mat.set_shader_parameter(key, Vector2(float(arr[0]), float(arr[1])))
			elif arr.size() == 3:
				mat.set_shader_parameter(key, Vector3(float(arr[0]), float(arr[1]), float(arr[2])))
			elif arr.size() == 4:
				mat.set_shader_parameter(key, Vector4(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3])))
		elif val is bool or val is int or val is float:
			mat.set_shader_parameter(key, val)

# Remaps procedural / flattened-GLB ArrayMesh vertex colors according to skin.json palette
# while strictly preserving runner_alloy.gdshader's finish channel (COLOR.a).
static func remap_vertex_colors(src_mesh: ArrayMesh, palette: Dictionary) -> ArrayMesh:
	if src_mesh == null or palette.is_empty():
		return src_mesh
	var out := ArrayMesh.new()
	for s_idx: int in src_mesh.get_surface_count():
		var arr := src_mesh.surface_get_arrays(s_idx)
		var cols_v: Variant = arr[Mesh.ARRAY_COLOR]
		if cols_v is PackedColorArray:
			arr[Mesh.ARRAY_COLOR] = remap_colors(cols_v, palette)
		out.add_surface_from_arrays(src_mesh.surface_get_primitive_type(s_idx), arr)
		var sname := src_mesh.surface_get_name(s_idx)
		if sname != "":
			out.surface_set_name(s_idx, sname)
	return out

# Also usable before a mesh with blend shapes is uploaded to the renderer.
static func remap_colors(src: PackedColorArray, palette: Dictionary) -> PackedColorArray:
	if palette.is_empty():
		return src
	var result := PackedColorArray()
	result.resize(src.size())
	for i in src.size():
		result[i] = _remap_vertex_color(src[i], palette)
	return result

# Builds per-surface StandardMaterial3D overrides for 1P articulated GLB firearms (m4 / wsp).
static func build_glb_material_overrides(base_mats: Dictionary, desc: Dictionary) -> Dictionary:
	var palette: Variant = desc.get("palette", {})
	if not (palette is Dictionary) or (palette as Dictionary).is_empty():
		return {}
	var pal := palette as Dictionary
	var overrides: Dictionary = {}
	for slot_key: String in PALETTE_SLOT_TO_GLB_MATS.keys():
		if not pal.has(slot_key):
			continue
		for mat_name: String in PALETTE_SLOT_TO_GLB_MATS[slot_key]:
			if base_mats.has(mat_name) and base_mats[mat_name] is StandardMaterial3D:
				overrides[mat_name] = _tint_standard_mat(base_mats[mat_name] as StandardMaterial3D, pal[slot_key])
	for raw_key: String in pal.keys():
		if base_mats.has(raw_key) and base_mats[raw_key] is StandardMaterial3D:
			overrides[raw_key] = _tint_standard_mat(base_mats[raw_key] as StandardMaterial3D, pal[raw_key])
	return overrides

static func _tint_standard_mat(src: StandardMaterial3D, entry: Variant) -> StandardMaterial3D:
	var mat := src.duplicate() as StandardMaterial3D
	if entry is String:
		mat.albedo_color = parse_color(entry, src.albedo_color)
	elif entry is Dictionary:
		var d := entry as Dictionary
		if d.has("color"):
			mat.albedo_color = parse_color(d["color"], src.albedo_color)
		if d.has("metallic"):
			mat.metallic = clampf(float(d["metallic"]), 0.0, 1.0)
		if d.has("roughness"):
			mat.roughness = clampf(float(d["roughness"]), 0.05, 1.0)
		if d.has("emission"):
			mat.emission_enabled = true
			mat.emission = parse_color(d["emission"], Color.WHITE)
			mat.emission_energy_multiplier = clampf(float(d.get("emission_energy", 1.8)), 0.0, 6.0)
	return mat

static func _palette_color(palette: Dictionary, key: String) -> Variant:
	if not palette.has(key):
		return null
	var v: Variant = palette[key]
	if v is Dictionary:
		return parse_color((v as Dictionary).get("color", ""), Color.WHITE) if (v as Dictionary).has("color") else null
	return parse_color(v, Color.WHITE)

static func _remap_vertex_color(c: Color, palette: Dictionary) -> Color:
	var a := c.a
	var slot := ""
	var scale := 0.68
	if a < 0.12:
		slot = "glow"
		scale = 0.95
	elif a < 0.32:
		slot = "secondary"
		scale = 0.68
	elif a < 0.50:
		slot = "grip"
		scale = 0.55
	elif a < 0.75:
		slot = "primary"
		scale = 0.62
	elif a < 0.93:
		var hi := maxf(c.r, maxf(c.g, c.b))
		var lo := minf(c.r, minf(c.g, c.b))
		var chroma := hi - lo
		if chroma > 0.10:
			if c.r > c.b * 1.6 and c.g > c.b * 1.35 and c.g >= c.r * 0.36:
				slot = "brass" if palette.has("brass") else "accent"
			else:
				slot = "accent"
			scale = 0.58
		elif hi >= 0.18:
			slot = "edge" if palette.has("edge") else ("chrome" if palette.has("chrome") else "metal")
			scale = 0.72
		else:
			slot = "metal" if palette.has("metal") else "primary"
			scale = 0.62
	else:
		slot = "lens"
		scale = 0.65

	var mapped: Variant = _palette_color(palette, slot)
	if mapped == null:
		return c
	var lin := (mapped as Color).srgb_to_linear()
	return Color(clampf(lin.r * scale, 0.004, 1.0), clampf(lin.g * scale, 0.004, 1.0), clampf(lin.b * scale, 0.004, 1.0), a)

static func _is_texture_path(s: String) -> bool:
	var low := s.to_lower()
	return low.ends_with(".png") or low.ends_with(".webp") or low.ends_with(".jpg") or low.ends_with(".jpeg") or low.ends_with(".tres") or low.ends_with(".res")
