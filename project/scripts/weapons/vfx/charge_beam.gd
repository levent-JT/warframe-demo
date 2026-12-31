extends Node3D

# One continuous world-space beam. All layers share the collision endpoint.
const FLASH_TIME := 0.14
var _core: MeshInstance3D
var _halo: MeshInstance3D
var _contact: MeshInstance3D
var _flash := 0.0

func _ready() -> void:
	top_level = true
	_core = _layer(Color(0.70, 1.0, 1.0), false)
	_halo = _layer(Color(0.05, 0.55, 1.0), false)
	_contact = _layer(Color(0.18, 0.90, 1.0), true)
	clear()

func _layer(tint: Color, sphere: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = tint
	if sphere:
		node.mesh = SphereMesh.new()
	else:
		var tube := CylinderMesh.new()
		tube.height = 1.0
		tube.top_radius = 0.5
		tube.bottom_radius = 0.5
		tube.radial_segments = 12
		node.mesh = tube
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func trace(start: Vector3, end: Vector3, phase: float) -> void:
	var length := start.distance_to(end)
	if length < 0.001:
		clear()
		return
	global_position = (start + end) * 0.5
	basis = Basis(Quaternion(Vector3.UP, start.direction_to(end)))
	visible = true
	_core.scale.y = length
	_halo.scale.y = length
	_contact.position.y = length * 0.5
	_flash = FLASH_TIME if phase >= 1.0 else 0.0
	set_process(_flash > 0.0)
	_shape(phase, 1.0)

func _shape(phase: float, fade: float) -> void:
	var diameter := (0.095 * fade if phase >= 1.0 else 0.009 + 0.013 * phase * phase)
	_core.scale = Vector3(diameter, _core.scale.y, diameter)
	_halo.scale = Vector3(diameter * 3.6, _core.scale.y, diameter * 3.6)
	_contact.scale = Vector3.ONE * (0.045 + diameter * 3.4)
	var tint := Color(0.32, 0.88, 1.0).lerp(Color(1.0, 0.90, 0.65), pow(phase, 4.0))
	_core.material_override.albedo_color = Color(tint, fade * 0.85)
	_halo.material_override.albedo_color = Color(0.06, 0.47, 0.95, fade * 0.18)
	_contact.material_override.albedo_color = Color(tint, fade * 0.65)

func _process(dt: float) -> void:
	_flash = maxf(0.0, _flash - dt)
	if _flash == 0.0:
		clear()
	else:
		_shape(1.0, _flash / FLASH_TIME)

func clear() -> void:
	_flash = 0.0
	visible = false
	set_process(false)
