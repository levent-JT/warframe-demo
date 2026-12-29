extends RefCounted

const COLORS := ["ea2345","ff5e24","f5b81e","00d4be","3e68ff","2cc4ff","ee223e","ff4e1a","c454ff","6b7cff","0ce8c4","34d8b8"]
const ZENITHS := ["2b7ae4","1b72e0","255eb8","0d7ac4","265ad6","227ee0","1a64d4","12102c","4b58ca","0c153b","071a2c","1d76e8"]
const SKIES := ["79c0ff","5eb8ff","6e9ae0","4ad0e8","72aaff","82d2ff","64aaff","2a1944","9a92ec","1c2f72","123f5c","70c6ff"]
const HORIZONS := ["eaf5ff","ebf7ff","ffd9ba","e6fcff","edf4ff","f4fbff","eaf4ff","7a2844","f6dcff","385ec2","247d94","eaf8ff"]

static func apply(index: int, parent: Node3D, mats: Dictionary) -> void:
	var accent := Color(COLORS[index])
	var zenith := Color(ZENITHS[index])
	var mid_sky := Color(SKIES[index])
	var horizon := Color(HORIZONS[index])
	var night := index in [7,9,10]
	var dusk := index == 2
	var pastel := index == 8
	var mondstadt := index == 11

	# Hide practice-range lane bounce lights on circuit maps so walls have no stray hot spots
	for lane_name: String in ["SlideTunnelBounce", "WallRunBounce"]:
		var lane_light := parent.get_node_or_null(lane_name) as OmniLight3D
		if lane_light:
			lane_light.visible = false

	# Vibrant clean brand accent materials (zero muddy grey desaturation)
	for key: String in ["accent_red","strip_red","paint_red"]:
		var mat: StandardMaterial3D = mats[key]
		mat.albedo_color = accent
		if key != "paint_red":
			mat.emission_enabled = true
			mat.emission = accent
			if key == "strip_red":
				mat.emission_energy_multiplier = 2.12 if night else 1.54
			else:
				mat.emission_energy_multiplier = 0.36 if night else 0.15
		else:
			mat.emission_enabled = false

	for guide: String in ["strip_gold","strip_cyan"]:
		(mats[guide] as StandardMaterial3D).emission_energy_multiplier = 1.82 if night else 1.60

	var env := (parent.get_node("WorldEnvironment") as WorldEnvironment).environment
	var shader := env.sky.sky_material as ShaderMaterial
	shader.set_shader_parameter("zenith_color", zenith)
	shader.set_shader_parameter("indirect_gain", 1.0 if night else 0.94)
	shader.set_shader_parameter("mid_sky_color", mid_sky)
	shader.set_shader_parameter("horizon_color", horizon)
	if night:
		shader.set_shader_parameter("ground_bounce_color", zenith.lerp(Color("1c2638"), 0.45))
		shader.set_shader_parameter("sun_color", accent.lerp(Color("dbe8ff"), 0.55))
		shader.set_shader_parameter("cloud_lit_color", horizon.lerp(accent, 0.28).lightened(0.18))
		shader.set_shader_parameter("cloud_shade_color", zenith.lerp(Color("141c30"), 0.50))
		shader.set_shader_parameter("sky_energy", 0.94)
		shader.set_shader_parameter("cloud_coverage", 0.30)
	elif dusk:
		shader.set_shader_parameter("ground_bounce_color", Color("b5bfd0"))
		shader.set_shader_parameter("sun_color", Color("ffe0b2"))
		shader.set_shader_parameter("cloud_lit_color", Color("fff1df"))
		shader.set_shader_parameter("cloud_shade_color", Color("95a6ca"))
		shader.set_shader_parameter("sky_energy", 1.06)
		shader.set_shader_parameter("cloud_coverage", 0.48)
	elif pastel:
		shader.set_shader_parameter("ground_bounce_color", Color("c8cde0"))
		shader.set_shader_parameter("sun_color", Color("fff4fa"))
		shader.set_shader_parameter("cloud_lit_color", Color("fff8fc"))
		shader.set_shader_parameter("cloud_shade_color", Color("a8a6de"))
		shader.set_shader_parameter("sky_energy", 1.06)
		shader.set_shader_parameter("cloud_coverage", 0.46)
	else:
		shader.set_shader_parameter("ground_bounce_color", Color("c4d4e6"))
		shader.set_shader_parameter("sun_color", Color("fff8ee"))
		shader.set_shader_parameter("cloud_lit_color", Color("ffffff"))
		shader.set_shader_parameter("cloud_shade_color", mid_sky.lerp(Color("c4dcf6"), 0.52))
		shader.set_shader_parameter("sky_energy", 1.08)
		shader.set_shader_parameter("cloud_coverage", 0.44 if index == 5 else 0.50)

	# Steel tints are relative to the fresh training materials, once per arena.
	env.tonemap_exposure = 0.94 if night else (0.93 if mondstadt else 0.88)
	env.ambient_light_sky_contribution = 0.86 if mondstadt else (0.84 if not night else 0.72)
	env.ambient_light_energy = 0.54 if night else (0.82 if mondstadt else 0.74)
	env.fog_light_color = horizon.lerp(mid_sky, 0.28 if night else (0.22 if mondstadt else 0.16))
	env.fog_density = 0.0016 if night else (0.00048 if mondstadt else 0.0012)
	env.fog_aerial_perspective = 0.48 if night else (0.58 if mondstadt else 0.52)
	env.fog_sky_affect = 0.14

	if mondstadt:
		# Warm medieval Mondstadt sandstone & limestone tint for the Main Stone Bridge
		(mats.white_panel as StandardMaterial3D).albedo_color = Color(0.95, 0.92, 0.86)
		(mats.concrete as StandardMaterial3D).albedo_color = Color(0.84, 0.81, 0.75)
		(mats.plaza_pad as StandardMaterial3D).albedo_color = Color(0.86, 0.83, 0.77)
		(mats.coping as StandardMaterial3D).albedo_color = Color(0.91, 0.87, 0.79)
		(mats.dark_steel as StandardMaterial3D).albedo_color *= Color(0.75, 0.72, 0.68)
		(mats.strip_gold as StandardMaterial3D).emission = Color("ffd47a")
		(mats.strip_gold as StandardMaterial3D).emission_energy_multiplier = 2.05
	elif night:
		(mats.white_panel as StandardMaterial3D).albedo_color = Color(0.93, 0.96, 1.00)
		(mats.concrete as StandardMaterial3D).albedo_color = Color(0.84, 0.89, 0.96)
		(mats.floor as StandardMaterial3D).albedo_color = Color(0.76, 0.83, 0.93)
		(mats.dark_steel as StandardMaterial3D).albedo_color *= Color(0.92, 0.95, 1.00)
		(mats.steel as StandardMaterial3D).albedo_color *= Color(0.88, 0.94, 1.00)
		(mats.skyline_tower as StandardMaterial3D).albedo_color = Color(0.50, 0.58, 0.72)
		(mats.skyline_dark as StandardMaterial3D).albedo_color = Color(0.54, 0.62, 0.76)
		(mats.soffit_light as StandardMaterial3D).emission_energy_multiplier = 1.54
	else:
		(mats.white_panel as StandardMaterial3D).albedo_color = Color(0.94, 0.95, 0.97)
		(mats.concrete as StandardMaterial3D).albedo_color = Color(0.94, 0.95, 0.97)
		(mats.floor as StandardMaterial3D).albedo_color = Color(0.98, 0.99, 1.00)
		(mats.dark_steel as StandardMaterial3D).albedo_color *= Color(1.00, 0.99, 0.98)
		(mats.steel as StandardMaterial3D).albedo_color *= Color(0.98, 0.99, 1.00)
		(mats.skyline_tower as StandardMaterial3D).albedo_color = Color(0.95, 0.97, 1.00)
		(mats.skyline_dark as StandardMaterial3D).albedo_color = Color(0.96, 0.98, 1.00)
		(mats.soffit_light as StandardMaterial3D).emission_energy_multiplier = 1.00

	var sun := parent.get_node("StadiumSun") as DirectionalLight3D
	if night:
		sun.rotation_degrees = Vector3(-46.0, 32.0, 0.0)
		sun.light_energy = 0.82
		sun.light_color = Color("ffd0b0") if index == 7 else (Color("c8deff") if index == 9 else Color("d2f6ff"))
	elif dusk:
		sun.rotation_degrees = Vector3(-31.0, 48.0, 0.0)
		sun.light_energy = 1.32
		sun.light_color = Color("ffe4c8")
	elif index == 5:
		sun.rotation_degrees = Vector3(-44.0, 34.0, 0.0)
		sun.light_energy = 1.36
		sun.light_color = Color("f6fbff")
	elif pastel:
		sun.rotation_degrees = Vector3(-38.0, 40.0, 0.0)
		sun.light_energy = 1.32
		sun.light_color = Color("fff3f9")
	elif mondstadt:
		sun.rotation_degrees = Vector3(-40.0, 28.0, 0.0)
		sun.light_energy = 1.44
		sun.light_color = Color("fff7e6")
	else:
		sun.rotation_degrees = Vector3(-42.0, 36.0, 0.0)
		sun.light_energy = 1.34
		sun.light_color = Color("fff9f0")

	RenderingServer.global_shader_parameter_set(&"main_light_direction", sun.basis.z.normalized())

static func add_night_lights(index: int, detail_root: Node3D) -> void:
	# Shadowless THE FINALS Las Vegas / Tokyo architectural neon & stadium flood accents (visual-only)
	var specs: Array = []
	if index == 7:
		# 07 KILN: molten orange-amber furnace core + crisp cool-blue perimeter counter-floods
		specs = [
			[Vector3(0.0, 10.5, 0.0), Color("ff6b35"), 5.2, 26.0],
			[Vector3(0.0, 3.8, 0.0), Color("ff8c42"), 3.8, 18.0],
			[Vector3(12.0, 8.6, 12.0), Color("ff9f68"), 2.4, 24.0],
			[Vector3(-12.0, 8.6, -12.0), Color("ff9f68"), 2.4, 24.0],
			[Vector3(12.0, 8.6, -12.0), Color("8cb8ff"), 2.2, 24.0],
			[Vector3(-12.0, 8.6, 12.0), Color("8cb8ff"), 2.2, 24.0],
		]
	elif index == 9:
		# 09 ORBIT: electric periwinkle spire core + luminous cyber-cyan spiral deck beacons
		specs = [
			[Vector3(0.0, 11.5, 0.0), Color("7b8cff"), 4.6, 28.0],
			[Vector3(0.0, 16.5, 0.0), Color("62dcff"), 3.6, 24.0],
			[Vector3(13.0, 7.5, 0.0), Color("8da6ff"), 2.4, 24.0],
			[Vector3(-13.0, 7.5, 0.0), Color("5ee0ff"), 2.4, 24.0],
			[Vector3(0.0, 7.5, 13.0), Color("8da6ff"), 2.4, 24.0],
			[Vector3(0.0, 7.5, -13.0), Color("5ee0ff"), 2.4, 24.0],
		]
	elif index == 10:
		# 10 NEXUS: aurora mint-cyan central halo + cool crisp stadium arch floods
		specs = [
			[Vector3(0.0, 9.5, 0.0), Color("24f2cf"), 4.6, 26.0],
			[Vector3(10.0, 10.2, 0.0), Color("8de8ff"), 2.8, 24.0],
			[Vector3(-10.0, 10.2, 0.0), Color("8de8ff"), 2.8, 24.0],
			[Vector3(0.0, 6.2, 16.0), Color("4ef5d8"), 2.3, 22.0],
			[Vector3(0.0, 6.2, -16.0), Color("4ef5d8"), 2.3, 22.0],
			[Vector3(0.0, 4.8, 0.0), Color("d6faff"), 2.0, 16.0],
		]
	for i: int in specs.size():
		var item: Array = specs[i]
		var pl := OmniLight3D.new()
		pl.name = "NightAccentLight_%d" % i
		pl.position = item[0] as Vector3
		pl.light_color = item[1] as Color
		pl.light_energy = float(item[2])
		pl.omni_range = float(item[3])
		pl.omni_attenuation = 1.15
		pl.shadow_enabled = false
		detail_root.add_child(pl)
