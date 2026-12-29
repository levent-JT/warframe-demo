extends Node3D

# Lightweight ambient animator for High-Definition Mondstadt City:
# Smoothly rotates all 7 official Genshin Impact windmills (3 giant sails around exact
# horizontal axles + 4 perimeter wall turret wind-vanes around Y) and subtly drifts Celestia.

var hubs: Array[Node3D] = []
var axes: Array[Vector3] = []
var speeds: PackedFloat32Array = PackedFloat32Array()
var celestia: Node3D = null
var _celestia_base_y := 0.0
var _t := 0.0

func register_hub(hub: Node3D, rad_per_sec: float, axis: Vector3 = Vector3.BACK) -> void:
	hubs.append(hub)
	axes.append(axis.normalized())
	speeds.append(rad_per_sec)

func register_celestia(node: Node3D) -> void:
	celestia = node
	_celestia_base_y = node.position.y

func _process(dt: float) -> void:
	_t += dt
	for i: int in hubs.size():
		if is_instance_valid(hubs[i]):
			hubs[i].rotate_object_local(axes[i], speeds[i] * dt)
	if is_instance_valid(celestia):
		celestia.position.y = _celestia_base_y + sin(_t * 0.22) * 1.4
