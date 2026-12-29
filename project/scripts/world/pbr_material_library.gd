class_name PbrMaterialLibrary
extends RefCounted

# High-Definition 2K PBR Architectural Material Library (THE FINALS x Titanfall 2).
# Uses pre-imported VRAM-compressed (BC7/BC5) 2K Albedo + OpenGL Normal + packed ORM (AO/Rough/Metal)
# StandardMaterial3D shares ARM data across slots. Fetch count depends on the renderer.
# Every map gets fresh mutable StandardMaterial3D instances sharing immutable VRAM textures,
# so CircuitTheme day/dusk/night/accent palettes tint cleanly with zero cross-map leakage.

const Textures = preload("res://scripts/world/arena_texture_library.gd")

func build_all() -> Dictionary:
	var mats: Dictionary = {}

	# 1. Alabaster Architectural Precast Concrete & Fine White Cladding (calibrated below ACES glare)
	mats["concrete"] = _make_pbr_mat(Textures.CONCRETE_PANEL, Color(0.95, 0.96, 0.98), 0.24, 0.0, 0.94, 0.88, 0.42)
	mats["white_panel"] = _make_pbr_mat(Textures.WHITE_PLASTER, Color(0.96, 0.97, 0.99), 0.28, 0.0, 0.90, 0.62, 0.32)
	mats["coping"] = _make_pbr_mat(Textures.WHITE_PLASTER, Color(0.84, 0.87, 0.91), 0.32, 0.06, 0.84, 0.55, 0.30)

	# 2. Cool-Slate Architectural Plaza Deck, Elevated Pads & Tactile Anti-Slip Ramps
	mats["floor"] = _make_pbr_mat(Textures.PLAZA_FLOOR, Color(0.98, 0.99, 1.00), 0.20, 0.02, 0.92, 0.82, 0.48)
	var pad_mat := _make_pbr_mat(Textures.PLAZA_PAD, Color(0.96, 0.97, 0.99), 0.25, 0.02, 0.88, 0.72, 0.42)
	mats["plaza_pad"] = pad_mat
	mats["concrete_pad"] = pad_mat
	mats["ramp"] = _make_pbr_mat(Textures.TACTILE_RAMP, Color(0.96, 0.98, 1.00), 0.34, 0.05, 0.86, 0.92, 0.45)

	# 3. Satin Charcoal Titanium Steel, Brushed Aluminum Trim, Ribbed Wall-Run & Tread Catwalks
	mats["dark_steel"] = _make_pbr_mat(Textures.DARK_STEEL, Color(0.92, 0.93, 0.95), 0.32, 0.48, 0.38, 0.75, 0.40, false, false)
	mats["steel"] = _make_pbr_mat(Textures.METAL_PANEL, Color(0.32, 0.37, 0.44), 0.36, 0.56, 0.35, 0.72, 0.38, false, false)
	mats["trim_metal"] = _make_pbr_mat(Textures.METAL_PANEL, Color(0.92, 0.95, 0.98), 0.42, 0.68, 0.32, 0.58, 0.30, false, false)
	mats["wall_grip"] = _make_pbr_mat(Textures.WALL_GRIP, Color(0.90, 0.94, 0.99), 0.38, 0.04, 0.76, 1.15, 0.55)
	mats["grate"] = _make_pbr_mat(Textures.GRATE_DECK, Color(0.94, 0.96, 0.99), 0.46, 0.42, 0.64, 0.95, 0.48)

	# 4. Disciplined Brand Accents (Powder-coated micro-textured metal so zero flat plastic!)
	mats["accent_red"] = _make_accent_mat(Color(0.902, 0.141, 0.251), 0.18, 0.52, 0.22)
	mats["accent_gold"] = _make_accent_mat(Color(0.969, 0.776, 0.086), 0.20, 0.48, 0.20)

	mats["strip_red"] = _make_emissive_mat(Color(0.96, 0.18, 0.28), Color(0.92, 0.14, 0.25), 1.75, 0.28)
	mats["strip_gold"] = _make_emissive_mat(Color(0.99, 0.82, 0.16), Color(0.97, 0.78, 0.09), 1.65, 0.28)
	mats["strip_cyan"] = _make_emissive_mat(Color(0.24, 0.78, 0.98), Color(0.18, 0.72, 0.96), 1.55, 0.28)
	mats["soffit_light"] = _make_emissive_mat(Color(0.98, 0.99, 1.0), Color(0.95, 0.98, 1.0), 1.35, 0.24)

	mats["chevron_red"] = _make_chevron_panel_mat(Color(0.96, 0.16, 0.28), 1.95)
	mats["chevron_gold"] = _make_chevron_panel_mat(Color(0.99, 0.80, 0.12), 1.85)

	# 5. Frosted Architectural Safety Glass & 2K Curtain-Wall Glass Skyscrapers (ORM glossy glass + matte concrete!)
	mats["glass_rail"] = _make_glass_mat(Color(0.78, 0.90, 0.98, 0.25), 0.12, 0.08, true)
	mats["glass_skylight"] = _make_glass_mat(Color(0.74, 0.88, 0.98, 0.36), 0.08, 0.22, false)

	mats["skyline_tower"] = _make_pbr_mat(Textures.SKYLINE_LIGHT, Color(0.96, 0.98, 1.00), 0.082, 0.85, 0.92, 0.82, 0.42, true)
	mats["skyline_dark"] = _make_pbr_mat(Textures.SKYLINE_DARK, Color(0.96, 0.98, 1.00), 0.082, 0.90, 0.90, 0.82, 0.42, true)

	# 6. Matte Athletic Court Paint & Supergraphic Signage (subtle plaster/metal micro-grain, never untextured plastic)
	mats["paint_white"] = _make_pbr_mat(Textures.WHITE_PLASTER, Color(0.98, 0.99, 1.00), 0.36, 0.0, 0.92, 0.26, 0.18)
	mats["paint_red"] = _make_pbr_mat(Textures.WHITE_PLASTER, Color(0.94, 0.16, 0.27), 0.36, 0.02, 0.86, 0.26, 0.18)
	mats["paint_gold"] = _make_pbr_mat(Textures.WHITE_PLASTER, Color(0.99, 0.80, 0.10), 0.36, 0.02, 0.86, 0.26, 0.18)
	mats["paint_slate"] = _make_pbr_mat(Textures.WHITE_PLASTER, Color(0.36, 0.42, 0.50), 0.36, 0.02, 0.90, 0.28, 0.20)
	mats["sign_white"] = _make_pbr_mat(Textures.WHITE_PLASTER, Color(0.97, 0.98, 0.99), 0.45, 0.06, 0.52, 0.20, 0.14)
	mats["sign_dark"] = _make_pbr_mat(Textures.DARK_STEEL, Color(0.62, 0.68, 0.76), 0.45, 0.28, 0.54, 0.28, 0.20)

	return mats

# Steel uses calibrated scalar roughness: multiplying G (~0.27) cannot reach 0.32–0.38.
func _make_pbr_mat(
	triplet: Array,
	tint: Color,
	uv_scale: float,
	metal: float,
	rough: float,
	normal_str: float,
	ao_affect: float,
	use_metal_channel: bool = false,
	use_roughness_channel: bool = true
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = triplet[0]
	mat.normal_enabled = true
	mat.normal_texture = triplet[1]
	mat.normal_scale = normal_str
	var arm: Texture2D = triplet[2]
	mat.ao_enabled = true
	mat.ao_texture = arm
	mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.ao_light_affect = ao_affect
	mat.roughness = rough
	if use_roughness_channel:
		mat.roughness_texture = arm
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.metallic = metal
	if use_metal_channel:
		mat.metallic_texture = arm
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	mat.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat

func _make_accent_mat(albedo: Color, metal: float, rough: float, self_glow: float) -> StandardMaterial3D:
	var mat := _make_pbr_mat(Textures.WHITE_PLASTER, albedo, 0.48, metal, rough, 0.30, 0.22)
	mat.emission_enabled = true
	mat.emission = albedo
	mat.emission_energy_multiplier = self_glow
	return mat

func _make_emissive_mat(albedo: Color, emission_col: Color, energy: float, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = rough
	mat.emission_enabled = true
	mat.emission = emission_col
	mat.emission_energy_multiplier = energy
	return mat

func _make_glass_mat(col: Color, rough: float, metal: float, double_sided: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = rough
	mat.metallic = metal
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _make_chevron_panel_mat(glow_col: Color, energy: float) -> StandardMaterial3D:
	var pair := Textures.chevron()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = pair[0]
	mat.roughness = 0.34
	mat.metallic = 0.25
	mat.emission_enabled = true
	mat.emission = glow_col
	mat.emission_texture = pair[1]
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission_energy_multiplier = energy
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat
