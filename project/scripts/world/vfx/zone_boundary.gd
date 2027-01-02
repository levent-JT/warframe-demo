extends Node3D

# The depth of the visible scene gives us the exact boundary on streets,
# sloped roofs and stairs. No physics queries or per-frame mesh updates.
const SHADER := preload("res://shaders/zone_boundary.gdshader")
static var _mist: Texture2D
var _material: ShaderMaterial
var _field: MeshInstance3D
var _time := 0.0

func configure(radius: float) -> void:
	if _material:
		return
	if not _mist:
		var noise := FastNoiseLite.new()
		noise.seed = 817
		noise.frequency = 0.047
		noise.fractal_octaves = 4
		var image := noise.get_seamless_image(128, 128, false, false, 0.25)
		image.generate_mipmaps()
		_mist = ImageTexture.create_from_image(image)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.render_priority = -5
	_material.set_shader_parameter(&"radius", radius)
	_material.set_shader_parameter(&"mist", _mist)
	_field = MeshInstance3D.new()
	_field.name = "WindWall"
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_field.mesh = quad
	_field.material_override = _material
	_field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_field.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_field.ignore_occlusion_culling = true
	_field.extra_cull_margin = 512.0
	_field.visible = false
	add_child(_field)

func present(center: Vector3, player_position: Vector3, dt: float) -> void:
	_time = fposmod(_time + dt, 160.0)
	_field.global_position = Vector3(center.x, 0.0, center.z)
	_material.set_shader_parameter(&"player_clock", Vector4(player_position.x, player_position.y, player_position.z, _time))
	_field.visible = true
