class_name EnvironmentSetup
extends RefCounted

# Configures the Forward+ Clean Stylized Modern Arena sky (THE FINALS x ZZZ daylight),
# crisp ACES lighting, Forward+ SSAO & SSIL defaults, 4-split blended soft shadows,
# aerial horizon perspective, and exact sun-to-character toon sync.

const CLEAN_SKY_SHADER := preload("res://shaders/clean_arena_sky.gdshader")


func setup(parent: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = CLEAN_SKY_SHADER
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.82
	env.ambient_light_energy = 0.74
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.88

	# Forward+ SSAO for realistic architectural corner, pillar, ramp & foot contact darkening
	env.ssao_enabled = true
	env.ssao_radius = 1.20
	env.ssao_intensity = 1.35
	env.ssao_power = 1.60
	env.ssao_detail = 0.65
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.95
	env.ssao_light_affect = 0.22

	# Forward+ SSIL defaults (enabled on Ultra / RTX 5080 showcase tier in main.gd)
	env.ssil_enabled = false
	env.ssil_radius = 3.50
	env.ssil_intensity = 0.42
	env.ssil_sharpness = 0.92
	env.ssil_normal_rejection = 1.0

	# Crisp screen-blend Bloom for emissive ribbons, visors & neon stadium accents
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_intensity = 0.24
	env.glow_strength = 0.88
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.40
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(1, 0.55)
	env.set_glow_level(2, 0.85)
	env.set_glow_level(3, 0.45)
	env.set_glow_level(4, 0.15)

	env.fog_enabled = true
	env.fog_light_color = Color(0.76, 0.88, 0.99)
	env.fog_density = 0.0010
	env.fog_aerial_perspective = 0.52
	env.fog_sky_affect = 0.14

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	parent.add_child(we)

	# Crisp bright sunlit stadium sun + 4-split blended soft cascaded shadows
	var sun := DirectionalLight3D.new()
	sun.name = "StadiumSun"
	sun.light_color = Color(1.0, 0.975, 0.93)
	sun.light_energy = 1.32
	sun.rotation_degrees = Vector3(-42.0, 36.0, 0.0)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 1.05
	sun.shadow_blur = 1.15
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.52
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 115.0
	parent.add_child(sun)

	# Sync global toon character shader light direction (+basis.z points TOWARD the sun)
	var sun_dir := sun.basis.z.normalized()
	RenderingServer.global_shader_parameter_set(&"main_light_direction", sun_dir)

	# Two ultra-subtle shadowless architectural sky-bounce fills for practice-range parkour lanes
	var fills: Array = [
		["SlideTunnelBounce", Vector3(-34.0, 2.8, -9.0), Color(0.92, 0.96, 1.0), 0.55, 18.0],
		["WallRunBounce", Vector3(0.0, 8.2, -33.0), Color(0.94, 0.97, 1.0), 0.60, 28.0],
	]
	for item: Array in fills:
		var pl := OmniLight3D.new()
		pl.name = String(item[0])
		pl.position = item[1] as Vector3
		pl.light_color = item[2] as Color
		pl.light_energy = float(item[3])
		pl.omni_range = float(item[4])
		pl.omni_attenuation = 1.25
		pl.shadow_enabled = false
		parent.add_child(pl)
