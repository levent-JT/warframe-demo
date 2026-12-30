extends RefCounted

# Sky, lighting & material themes for the 2 active maps: 0 = Training Range, 1 = Mondstadt City.
const COLORS := ["ea2345", "34d8b8"]
const ZENITHS := ["2b7ae4", "1a74ea"]
const SKIES := ["79c0ff", "6cc6ff"]
const HORIZONS := ["eaf5ff", "eaf9ff"]

static func apply(index: int, parent: Node3D, mats: Dictionary, theme_key: String = "") -> void:
	var idx := clampi(index, 0, COLORS.size() - 1)
	var accent := Color(COLORS[idx])
	var zenith := Color(ZENITHS[idx])
	var mid_sky := Color(SKIES[idx])
	var horizon := Color(HORIZONS[idx])
	var resolved_theme := theme_key if theme_key != "" else ("mondstadt" if idx == 1 else "range")
	var mondstadt := resolved_theme == "mondstadt"

	# Hide practice-range lane bounce lights on Mondstadt so walls have no stray hot spots
	for lane_name: String in ["SlideTunnelBounce", "WallRunBounce"]:
		var lane_light := parent.get_node_or_null(lane_name) as OmniLight3D
		if lane_light:
			lane_light.visible = not mondstadt

	for key: String in ["accent_red", "strip_red", "paint_red"]:
		var mat: StandardMaterial3D = mats[key]
		mat.albedo_color = accent
		if key != "paint_red":
			mat.emission_enabled = true
			mat.emission = accent
			mat.emission_energy_multiplier = 1.54 if key == "strip_red" else 0.15
		else:
			mat.emission_enabled = false

	for guide: String in ["strip_gold", "strip_cyan"]:
		(mats[guide] as StandardMaterial3D).emission_energy_multiplier = 1.60

	var env := (parent.get_node("WorldEnvironment") as WorldEnvironment).environment
	var shader := env.sky.sky_material as ShaderMaterial
	shader.set_shader_parameter("zenith_color", zenith)
	shader.set_shader_parameter("indirect_gain", 0.96 if mondstadt else 0.94)
	shader.set_shader_parameter("mid_sky_color", mid_sky)
	shader.set_shader_parameter("horizon_color", horizon)
	shader.set_shader_parameter("ground_bounce_color", Color("cfe0d8") if mondstadt else Color("c4d4e6"))
	shader.set_shader_parameter("sun_color", Color("fff9ec") if mondstadt else Color("fff8ee"))
	shader.set_shader_parameter("cloud_lit_color", Color("ffffff"))
	shader.set_shader_parameter("cloud_shade_color", mid_sky.lerp(Color("c4dcf6"), 0.52))
	shader.set_shader_parameter("sky_energy", 1.12 if mondstadt else 1.08)
	shader.set_shader_parameter("cloud_coverage", 0.44 if mondstadt else 0.50)

	env.tonemap_exposure = 0.94 if mondstadt else 0.88
	env.ambient_light_sky_contribution = 0.88 if mondstadt else 0.84
	env.ambient_light_energy = 0.84 if mondstadt else 0.74
	env.fog_light_color = horizon.lerp(mid_sky, 0.22 if mondstadt else 0.16)
	env.fog_density = 0.00038 if mondstadt else 0.0012
	env.fog_aerial_perspective = 0.56 if mondstadt else 0.52
	env.fog_sky_affect = 0.12

	if mondstadt:
		# Warm medieval Mondstadt sandstone & limestone tint for auxiliary bridge/stone props
		(mats.white_panel as StandardMaterial3D).albedo_color = Color(0.95, 0.92, 0.86)
		(mats.concrete as StandardMaterial3D).albedo_color = Color(0.84, 0.81, 0.75)
		(mats.plaza_pad as StandardMaterial3D).albedo_color = Color(0.86, 0.83, 0.77)
		(mats.coping as StandardMaterial3D).albedo_color = Color(0.91, 0.87, 0.79)
		(mats.dark_steel as StandardMaterial3D).albedo_color *= Color(0.75, 0.72, 0.68)
		(mats.strip_gold as StandardMaterial3D).emission = Color("ffd47a")
		(mats.strip_gold as StandardMaterial3D).emission_energy_multiplier = 2.05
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
	if mondstadt:
		sun.rotation_degrees = Vector3(-40.0, 28.0, 0.0)
		sun.light_energy = 1.48
		sun.light_color = Color("fff7e6")
	else:
		sun.rotation_degrees = Vector3(-42.0, 36.0, 0.0)
		sun.light_energy = 1.34
		sun.light_color = Color("fff9f0")

	RenderingServer.global_shader_parameter_set(&"main_light_direction", sun.basis.z.normalized())
