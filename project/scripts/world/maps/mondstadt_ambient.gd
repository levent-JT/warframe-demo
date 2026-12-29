extends Node3D

# Lightweight ambient animator for Mondstadt City windmills.
# Smoothly rotates each windmill sail hub around its local forward axis at staggered speeds.

var hubs: Array[Node3D] = []
var speeds: PackedFloat32Array = PackedFloat32Array()

func register_hub(hub: Node3D, rad_per_sec: float) -> void:
	hubs.append(hub)
	speeds.append(rad_per_sec)

func _process(dt: float) -> void:
	for i: int in hubs.size():
		if is_instance_valid(hubs[i]):
			hubs[i].rotate_z(speeds[i] * dt)
