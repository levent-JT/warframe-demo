extends Node3D

# Instanced sheets share one event clock. No emitters to warm up or rewind
# when a spectator arrives partway through a storm.
const VORTEX := preload("res://shaders/wind_vortex.gdshader")
const BOUNDS := AABB(Vector3(-80, -12, -80), Vector3(160, 120, 160))
static var _gusts: Texture2D
var _materials: Array[ShaderMaterial] = []

func configure() -> void:
	if not _materials.is_empty():
		return
	if not _gusts:
		var noise := FastNoiseLite.new()
		noise.seed = 7435
		noise.frequency = 0.03
		noise.fractal_octaves = 5
		var image := noise.get_seamless_image(256, 256, false, false, 0.25)
		image.generate_mipmaps()
		_gusts = ImageTexture.create_from_image(image)
	_layer("Funnel", 1, 72, 80)
	_layer("Mist", 176, 1, 1)
	_layer("Slipstreams", 112, 40, 1)
	_layer("Leaves", 540, 1, 1)

func _layer(label: String, count: int, across: int, along: int) -> void:
	var grid := PlaneMesh.new()
	grid.subdivide_width = across - 1
	grid.subdivide_depth = along - 1
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = grid
	mesh.instance_count = count
	mesh.custom_aabb = BOUNDS
	for i in count:
		mesh.set_instance_transform(i, Transform3D.IDENTITY)
	var mat := ShaderMaterial.new()
	mat.shader = VORTEX
	mat.render_priority = _materials.size() - 3
	mat.set_shader_parameter(&"layer", _materials.size())
	mat.set_shader_parameter(&"gusts", _gusts)
	_materials.append(mat)
	var batch := MultiMeshInstance3D.new()
	batch.name = label
	batch.multimesh = mesh
	batch.material_override = mat
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(batch)

func present(center: Vector3, age: float, duration: float) -> void:
	global_position = center
	var envelope := smoothstep(0.0, 0.8, age) * smoothstep(0.0, 1.4, duration - age)
	var clock := Vector2(age, envelope)
	for mat in _materials:
		mat.set_shader_parameter(&"storm", clock)
