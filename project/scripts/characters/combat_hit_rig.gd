extends RefCounted

const Profiles = preload("res://scripts/characters/body_profiles.gd")
const Plan = preload("res://scripts/characters/body_plan.gd")
const Stride = preload("res://scripts/characters/ground_stride.gd")
const PLAYER_LAYER := 8
const TARGET_LAYER := 2
const AI_SHOT_MASK := 1 | TARGET_LAYER | PLAYER_LAYER
const SPINE := 0.16
const NECK_TO_HEAD := 0.11

var _layer: int
var _shape: Dictionary
var _torso: StaticBody3D
var _head: StaticBody3D
var _chest: CollisionShape3D
var _skull := SphereShape3D.new()
var _legs: Array[CollisionShape3D] = []
var _upper: float
var _lower: float
var _hip_scale: float

func setup(host: Node3D, player: bool) -> void:
	_torso = StaticBody3D.new()
	_head = StaticBody3D.new()
	_chest = CollisionShape3D.new()
	_layer = PLAYER_LAYER if player else TARGET_LAYER
	for part: StaticBody3D in [_torso, _head]:
		part.collision_layer = _layer
		part.collision_mask = 0
		part.set_meta("player_hit" if player else "bot", host)
		part.set_meta("is_head", part == _head)
		host.add_child(part)
	var sphere := CollisionShape3D.new()
	sphere.shape = _skull
	_head.add_child(sphere)
	_chest.shape = CapsuleShape3D.new()
	_torso.add_child(_chest)
	for i in 4:
		var segment := CollisionShape3D.new()
		segment.shape = CapsuleShape3D.new()
		_torso.add_child(segment)
		_legs.append(segment)

func set_enabled(enabled: bool) -> void:
	_torso.collision_layer = _layer if enabled else 0
	_head.collision_layer = _torso.collision_layer

func aim_point() -> Vector3:
	return _chest.global_position

func reset(id: String) -> void:
	_shape = Profiles.for_hero(id)
	_skull.radius = _shape.head_radius
	_head.position = Vector3.UP * float(_shape.head_y)
	_chest.shape.radius = _shape.body_radius
	_chest.shape.height = _shape.body_height
	_chest.transform = Transform3D(Basis.IDENTITY, Vector3.UP * float(_shape.body_y))
	var radius := float(_shape.leg_radius)
	var span := float(_shape.hip_y) - radius
	_hip_scale = span / (Stride.REST_HIPS.y - Plan.ANKLE)
	_upper = span * Plan.THIGH / (Plan.THIGH + Plan.CALF)
	_lower = span - _upper
	for i in 4:
		_legs[i].shape.radius = radius
		_legs[i].shape.height = 2.0 * radius + (_upper if i % 2 == 0 else _lower)
	for side in 2:
		var hip := Vector3((2 * side - 1) * float(_shape.stance_spread), _shape.hip_y, 0)
		_leg(side, hip, Vector3.DOWN, Vector3.DOWN)

# Only the simulation pose and the fixed template participate. The interpolated
# mesh, camera offset, hair and weapon never move these shapes between ticks.
func sync(yaw: Basis, bones: Array[Transform3D], local: bool) -> void:
	var hip := bones[0]
	var chest := hip * bones[1] if local else bones[1]
	var head := chest * bones[2] if local else bones[2]
	var pivot := yaw * ((hip.origin - Vector3.UP * Plan.ANKLE) * _hip_scale)
	pivot.y += float(_shape.leg_radius)
	# Reconstruct the neck from the combat skeleton. The driver's helmet
	# pivot includes an ADS cheek offset and is too far forward in a tuck.
	var span := float(_shape.head_y) - float(_shape.hip_y)
	var spine := hip.origin.direction_to(chest.origin) * SPINE
	var neck := chest.basis * Vector3(0.0, span - SPINE - NECK_TO_HEAD, 0.04)
	var face := head.basis * Vector3(0.0, NECK_TO_HEAD, -0.055)
	_head.position = pivot + yaw * (spine + neck + face)
	var up := pivot.direction_to(_head.position)
	var center := _head.position - up * (float(_shape.head_y) - float(_shape.body_y))
	_chest.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), center)
	for side in 2:
		var i := 3 + side * 6
		var thigh := hip * bones[i] if local else bones[i]
		var knee := thigh * bones[i + 1] if local else bones[i + 1]
		var foot := knee * bones[i + 2] if local else bones[i + 2]
		var socket := pivot + yaw * hip.basis.x * ((2 * side - 1) * float(_shape.stance_spread))
		_leg(side, socket, yaw * thigh.origin.direction_to(knee.origin), yaw * knee.origin.direction_to(foot.origin))

func _leg(side: int, hip: Vector3, upper: Vector3, lower: Vector3) -> void:
	var knee := hip + upper * _upper
	_legs[2 * side].transform = Transform3D(Basis(Quaternion(Vector3.DOWN, upper)), (hip + knee) * 0.5)
	_legs[2 * side + 1].transform = Transform3D(Basis(Quaternion(Vector3.DOWN, lower)), knee + lower * (_lower * 0.5))
