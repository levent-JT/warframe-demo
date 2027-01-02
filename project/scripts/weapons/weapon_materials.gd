class_name WeaponMaterials
extends RefCounted

# Builds and caches all shared Gen-2 clean stylized PBR materials
# (THE FINALS / Fortnite clean modern industrial aesthetic, Forward+ ACES calibrated):
# - Brushed slate-charcoal titanium (#2D3542), machined gunmetal steel (#5E6978),
#   non-clipping architectural off-white (#CBD2DC), matte stippled charcoal polymer (#1E242D),
#   competition Crimson/Gold/Cyan accents, mirror-brushed chrome bolts, forged katana blade +
#   dynamic high-frequency energy edge, matte athletic tactical arms/gloves, backlit dark-sapphire
#   watch dial, and crystal-clear parallax holographic reticle shaders.

var weapon_mats: Dictionary = {}
var katana_edge_mat: StandardMaterial3D
var hands_mat: StandardMaterial3D
var watch_dial_mat: StandardMaterial3D
var hardware_mat: StandardMaterial3D
var tritium_mat: StandardMaterial3D

var _wpn_alb: Texture2D
var _wpn_norm: Texture2D
var _wpn_rough: Texture2D
var _wpn_ao: Texture2D
var _holo_shader: Shader


func setup() -> void:
	_wpn_alb = load(WeaponSpecs.WEAPON_PBR_ALBEDO) as Texture2D
	_wpn_norm = load(WeaponSpecs.WEAPON_PBR_NORMAL) as Texture2D
	_wpn_rough = load(WeaponSpecs.WEAPON_PBR_ROUGHNESS) as Texture2D
	_wpn_ao = load(WeaponSpecs.WEAPON_PBR_AO) as Texture2D
	_holo_shader = load(WeaponSpecs.HOLO_RETICLE_SHADER) as Shader

	_build_weapon_palette()
	_build_hands_and_hardware()


func create_holo_mat(spec: Dictionary) -> ShaderMaterial:
	var holo_mat := ShaderMaterial.new()
	holo_mat.shader = _holo_shader
	apply_optic_1x(holo_mat, WeaponSpecs.optic_1x)
	holo_mat.set_shader_parameter("reticle_intensity", 3.4)
	holo_mat.set_shader_parameter("glass_opacity", 0.008)
	holo_mat.set_shader_parameter("virtual_depth", float(spec["ads_depth"]))
	holo_mat.set_shader_parameter("parallax_strength", 0.92)
	return holo_mat

static func apply_optic_1x(holo_mat: ShaderMaterial, optic_id: String) -> void:
	var item := WeaponSpecs.Skins.Optics.get_optic("1x", optic_id)
	holo_mat.set_shader_parameter("reticle_style", WeaponSpecs.Skins.Optics.SHAPES.find(item.shape))
	holo_mat.set_shader_parameter("reticle_color", item.color)
	holo_mat.set_shader_parameter("mark_scale", item.size)
	holo_mat.set_shader_parameter("mark_texture", item.texture)
	holo_mat.set_shader_parameter("ring_thickness", 0.00024 * item.thickness)
	holo_mat.set_shader_parameter("dot_radius", 0.00042 * item.thickness)


func create_peq_led_mat(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.2
	return mat


func create_laser_beam_mat(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.14)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.0
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _build_weapon_palette() -> void:
	# Core clean stylized firearm finishes calibrated for Forward+ ACES (zero white highlight clip)
	weapon_mats["gun_titanium"] = _make_weapon_mat(Color("#2D3542"), 0.70, 0.66, 1.00)
	weapon_mats["gun_steel"] = _make_weapon_mat(Color("#5E6978"), 0.86, 0.50, 0.92, true)
	weapon_mats["gun_white"] = _make_weapon_mat(Color("#CBD2DC"), 0.08, 0.80, 0.68)
	weapon_mats["gun_polymer"] = _make_weapon_mat(Color("#1E242D"), 0.04, 0.94, 1.22)
	weapon_mats["gun_chrome"] = _make_weapon_mat(Color("#D8E0EC"), 0.96, 0.30, 0.55, true)
	weapon_mats["gun_dark_chamber"] = _make_weapon_mat(Color("#0C0F14"), 0.22, 0.96, 0.40)
	weapon_mats["gun_brass"] = _make_weapon_mat(Color("#E6BA4C"), 0.94, 0.38, 0.50, true)
	weapon_mats["gun_shell_red"] = _make_weapon_mat(Color("#D92438"), 0.06, 0.70, 0.45)

	# Restrained competition signature accents (Carbine Crimson, Shotgun Gold, SMG Cyan)
	weapon_mats["gun_accent_crimson"] = _make_weapon_mat(Color("#E61F3E"), 0.38, 0.52, 0.50)
	weapon_mats["gun_accent_gold"] = _make_weapon_mat(Color("#F5C018"), 0.88, 0.40, 0.50, true)
	weapon_mats["gun_accent_cyan"] = _make_weapon_mat(Color("#1EB6F0"), 0.40, 0.50, 0.48)

	# High-Frequency Competition Tactical Katana materials
	weapon_mats["katana_blade"] = _make_weapon_mat(Color("#E0E8F4"), 0.97, 0.28, 0.48, true)
	weapon_mats["katana_dark"] = _make_weapon_mat(Color("#242C38"), 0.74, 0.58, 0.88)
	weapon_mats["katana_gold"] = _make_weapon_mat(Color("#F0BC24"), 0.90, 0.38, 0.52, true)
	weapon_mats["katana_indigo"] = _make_weapon_mat(Color("#1E2D4C"), 0.04, 0.96, 1.15)

	# Dedicated high-frequency cutting edge material (only this micro-bevel glows on slash!)
	katana_edge_mat = _make_weapon_mat(Color("#F2F7FF"), 0.94, 0.20, 0.30, true)
	katana_edge_mat.emission_enabled = false
	weapon_mats["katana_edge"] = katana_edge_mat


func _make_weapon_mat(
	col: Color,
	met: float,
	rough_scale: float,
	norm_scale: float,
	aniso: bool = false
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.albedo_texture = _wpn_alb
	mat.normal_enabled = true
	mat.normal_texture = _wpn_norm
	mat.normal_scale = norm_scale
	mat.roughness = rough_scale
	mat.roughness_texture = _wpn_rough
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.metallic = met
	mat.metallic_specular = 0.34 if met < 0.12 else 0.52
	mat.ao_enabled = true
	mat.ao_texture = _wpn_ao
	mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.ao_light_affect = 0.48
	if aniso:
		mat.anisotropy_enabled = true
		mat.anisotropy = 0.45
		mat.clearcoat_enabled = true
		mat.clearcoat = 0.18
		mat.clearcoat_roughness = 0.14
	mat.emission_enabled = false
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


func _build_hands_and_hardware() -> void:
	var hands_alb := load(WeaponSpecs.HANDS_ALBEDO) as Texture2D
	hands_mat = StandardMaterial3D.new()
	hands_mat.albedo_texture = hands_alb
	hands_mat.albedo_color = Color(1.08, 1.09, 1.12)
	hands_mat.normal_enabled = true
	hands_mat.normal_texture = load(WeaponSpecs.HANDS_NORMAL) as Texture2D
	hands_mat.normal_scale = 0.96
	hands_mat.roughness = 1.0
	hands_mat.roughness_texture = load(WeaponSpecs.HANDS_ROUGHNESS) as Texture2D
	hands_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	hands_mat.metallic = 1.0
	hands_mat.metallic_specular = 0.38
	hands_mat.metallic_texture = load(WeaponSpecs.HANDS_METALLIC) as Texture2D
	hands_mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	hands_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	# Glossy dark-sapphire GPS tactical watch face with crisp backlit "14:26" readout
	watch_dial_mat = StandardMaterial3D.new()
	watch_dial_mat.albedo_texture = hands_alb
	watch_dial_mat.albedo_color = Color(0.80, 0.88, 0.94)
	watch_dial_mat.roughness = 0.34
	watch_dial_mat.metallic_specular = 0.22
	watch_dial_mat.metallic = 0.08
	watch_dial_mat.emission_enabled = true
	watch_dial_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	watch_dial_mat.emission_texture = hands_alb
	watch_dial_mat.emission = Color(0.42, 0.94, 1.0)
	watch_dial_mat.emission_energy_multiplier = 1.65
	watch_dial_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	# Clean anodized slate-charcoal hardware PBR (EOTech, Ghost Ring, Magpul Forend, PEQ-15)
	hardware_mat = StandardMaterial3D.new()
	hardware_mat.albedo_texture = load(WeaponSpecs.HARDWARE_ALBEDO) as Texture2D
	hardware_mat.albedo_color = Color(1.24, 1.26, 1.30)
	hardware_mat.normal_enabled = true
	hardware_mat.normal_texture = load(WeaponSpecs.HARDWARE_NORMAL) as Texture2D
	hardware_mat.normal_scale = 1.02
	hardware_mat.roughness = 1.0
	hardware_mat.roughness_texture = load(WeaponSpecs.HARDWARE_ROUGHNESS) as Texture2D
	hardware_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	hardware_mat.metallic = 1.0
	hardware_mat.metallic_specular = 0.50
	hardware_mat.metallic_texture = load(WeaponSpecs.HARDWARE_METALLIC) as Texture2D
	hardware_mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	hardware_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	# Shotgun ghost-ring Championship Gold tritium sight inserts
	tritium_mat = StandardMaterial3D.new()
	tritium_mat.albedo_color = Color(1.0, 0.74, 0.14)
	tritium_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tritium_mat.emission_enabled = true
	tritium_mat.emission = Color(1.0, 0.72, 0.12)
	tritium_mat.emission_energy_multiplier = 2.6
