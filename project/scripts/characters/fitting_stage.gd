extends MeshInstance3D

const Roster = preload("res://scripts/characters/roster.gd")
const Quality = preload("res://scripts/core/graphics_quality.gd")

const STUDIO_KEY_ROT_DEG := Vector3(-30.0, 34.0, 0.0)
const STUDIO_RIM_ROT_DEG := Vector3(-26.0, -142.0, 0.0)
const STUDIO_FILL_ROT_DEG := Vector3(-14.0, -52.0, 0.0)

var panel := ShaderMaterial.new()
var _last_hero := ""
var _rig: Node3D
var _scene_env: Environment
var _studio_env := Environment.new()
var _mask := 1

var _studio_key: DirectionalLight3D
var _studio_rim: DirectionalLight3D
var _studio_fill: DirectionalLight3D
var _saved_light_dir := Vector3(0.45, 0.72, 0.52)
var _has_saved_light := false
var _quality_level := Quality.MAXED


func _init() -> void:
	_setup_studio_environment()
	_setup_studio_lights()

	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	mesh = quad
	layers = 4
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.shader = preload("res://shaders/fitting_stage.gdshader")
	material_override = panel
	ignore_occlusion_culling = true
	extra_cull_margin = 100.0
	visible = false


func _setup_studio_environment() -> void:
	_studio_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_studio_env.tonemap_exposure = 0.94

	_studio_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_studio_env.ambient_light_color = Color(0.84, 0.89, 0.96)
	_studio_env.ambient_light_energy = 0.52

	# Forward+ Studio SSAO for crisp chin/collar/fold/weapon contact occlusion
	_studio_env.ssao_enabled = true
	_studio_env.ssao_radius = 0.55
	_studio_env.ssao_intensity = 1.25
	_studio_env.ssao_power = 1.50
	_studio_env.ssao_detail = 0.65
	_studio_env.ssao_horizon = 0.06
	_studio_env.ssao_sharpness = 0.96
	_studio_env.ssao_light_affect = 0.18

	# Subtle crisp HSR/ZZZ highlight bloom without washing out porcelain skin
	_studio_env.glow_enabled = true
	_studio_env.glow_normalized = true
	_studio_env.glow_intensity = 0.28
	_studio_env.glow_strength = 0.86
	_studio_env.glow_bloom = 0.07
	_studio_env.glow_hdr_threshold = 1.18
	_studio_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_studio_env.set_glow_level(1, 0.55)
	_studio_env.set_glow_level(2, 0.88)
	_studio_env.set_glow_level(3, 0.42)
	_studio_env.set_glow_level(4, 0.12)


func _setup_studio_lights() -> void:
	# 1. Classic 3/4 Anime Hero Portrait Key Light (Layer 4 only, tight 4096 soft shadows!)
	_studio_key = DirectionalLight3D.new()
	_studio_key.name = "StudioKeyLight"
	_studio_key.layers = 4
	_studio_key.light_cull_mask = 4
	_studio_key.light_color = Color(1.0, 0.97, 0.93)
	_studio_key.light_energy = 1.45
	_studio_key.rotation_degrees = STUDIO_KEY_ROT_DEG
	_studio_key.shadow_enabled = true
	_studio_key.shadow_bias = 0.006
	_studio_key.shadow_normal_bias = 0.22
	_studio_key.shadow_blur = 1.15
	_studio_key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_studio_key.directional_shadow_split_1 = 0.10
	_studio_key.directional_shadow_split_2 = 0.28
	_studio_key.directional_shadow_split_3 = 0.58
	_studio_key.directional_shadow_blend_splits = true
	_studio_key.directional_shadow_max_distance = 6.5
	_studio_key.visible = false
	add_child(_studio_key)

	# 2. Cool Sky-Lavender / Hero-Accent Rim Backlight (carves dramatic anime silhouettes)
	_studio_rim = DirectionalLight3D.new()
	_studio_rim.name = "StudioRimLight"
	_studio_rim.layers = 4
	_studio_rim.light_cull_mask = 4
	_studio_rim.light_color = Color(0.76, 0.85, 1.0)
	_studio_rim.light_energy = 0.55
	_studio_rim.rotation_degrees = STUDIO_RIM_ROT_DEG
	_studio_rim.shadow_enabled = false
	_studio_rim.visible = false
	add_child(_studio_rim)

	# 3. Soft Cool Studio Fill Bounce (keeps shadow side luminous and airy)
	_studio_fill = DirectionalLight3D.new()
	_studio_fill.name = "StudioFillLight"
	_studio_fill.layers = 4
	_studio_fill.light_cull_mask = 4
	_studio_fill.light_color = Color(0.84, 0.91, 1.0)
	_studio_fill.light_energy = 0.24
	_studio_fill.rotation_degrees = STUDIO_FILL_ROT_DEG
	_studio_fill.shadow_enabled = false
	_studio_fill.visible = false
	add_child(_studio_fill)


func set_arena_sun_direction(dir: Vector3) -> void:
	if not dir.is_zero_approx():
		_saved_light_dir = dir.normalized()
		_has_saved_light = true


func apply_quality(level: int) -> void:
	_quality_level = Quality.clamp_level(level)
	var maxed := _quality_level == Quality.MAXED
	_studio_env.ssao_enabled = maxed
	_studio_env.ssao_intensity = 1.25
	_studio_env.glow_enabled = maxed
	_studio_key.directional_shadow_mode = (
		DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if maxed
		else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	)
	_studio_key.directional_shadow_blend_splits = true


func present(cam: Camera3D, rig: Node3D, active: bool) -> void:
	if active != visible:
		if active:
			_mask = cam.cull_mask
			_scene_env = cam.environment
		cam.environment = _studio_env if active else _scene_env
		cam.cull_mask = 4 if active else _mask
		visible = active
		_studio_key.visible = active
		_studio_rim.visible = active
		_studio_fill.visible = active
		if not active and _has_saved_light:
			RenderingServer.global_shader_parameter_set(&"main_light_direction", _saved_light_dir)
	if not active:
		return

	# Keep global toon light synced to exact 3/4 portrait studio key direction
	if _studio_key.is_inside_tree():
		var key_dir := _studio_key.global_basis.z.normalized()
		if not key_dir.is_zero_approx():
			RenderingServer.global_shader_parameter_set(&"main_light_direction", key_dir)

	_rig = rig
	if _last_hero != rig.hero:
		_last_hero = rig.hero
		var accent: Color = Roster.ACCENT[_last_hero]
		panel.set_shader_parameter("accent", accent)
		_studio_rim.light_color = Color(0.76, 0.85, 1.0).lerp(accent, 0.34)

	var height := cam.get_viewport().get_visible_rect().size.y
	var base: Vector3 = rig.global_position
	var center := cam.unproject_position(base) / height
	var left := cam.unproject_position(_heel(5)) / height
	var right := cam.unproject_position(_heel(11)) / height
	var framing := center.distance_to(cam.unproject_position(base + Vector3.RIGHT) / height)
	panel.set_shader_parameter("center", center)
	panel.set_shader_parameter("soles", Vector4(left.x, left.y, right.x, right.y))
	panel.set_shader_parameter("framing", framing * 2.0)


func _heel(i: int) -> Vector3:
	var point: Vector3 = _rig.costume.body[i].origin if _rig.costume else _rig.skeleton.get_bone_global_pose(i).origin
	point.y = 0.0
	point.z -= 0.046
	return _rig.to_global(point)
