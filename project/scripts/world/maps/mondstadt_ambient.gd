extends Node3D

# Lightweight ambient animator for High-Definition Mondstadt City:
# Smoothly rotates all 7 official Genshin Impact windmills (3 giant sails around exact
# horizontal axles + 4 perimeter wall turret wind-vanes around Y), subtly drifts Celestia,
# and publishes a rolling organic Mondstadt outdoor breeze for character hair & cloth!

static var ambient_wind := Vector3.ZERO

var hubs: Array[Node3D] = []
var axes: Array[Vector3] = []
var speeds: PackedFloat32Array = PackedFloat32Array()
var celestia: Node3D = null
var _celestia_base_y := 0.0
var _t := 0.0

func _exit_tree() -> void:
	ambient_wind = Vector3.ZERO

func register_hub(hub: Node3D, rad_per_sec: float, axis: Vector3 = Vector3.BACK) -> void:
	hubs.append(hub)
	axes.append(axis.normalized())
	speeds.append(rad_per_sec)

func register_celestia(node: Node3D) -> void:
	celestia = node
	_celestia_base_y = node.position.y

func _process(dt: float) -> void:
	_t += dt
	# Layered rolling Mondstadt breeze aligned with the windmills (~2.1 m/s steady + ~4.6 m/s golden-hour gusts)
	var gust := 0.5 + 0.5 * sin(_t * 0.78 + sin(_t * 0.31) * 1.4)
	var strength := 1.85 + 2.75 * pow(gust, 1.8) + 0.45 * sin(_t * 2.35)
	var dir_ang := 0.42 + 0.24 * sin(_t * 0.23)
	ambient_wind = Vector3(sin(dir_ang) * strength, 0.22 * sin(_t * 1.4) * gust, cos(dir_ang) * strength)
	for i: int in hubs.size():
		if is_instance_valid(hubs[i]):
			hubs[i].rotate_object_local(axes[i], speeds[i] * dt)
	if is_instance_valid(celestia):
		celestia.position.y = _celestia_base_y + sin(_t * 0.22) * 1.4
