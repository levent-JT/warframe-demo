extends RefCounted

const Plan = preload("res://scripts/characters/body_plan.gd")
const PROBE_DEPTH := 0.84
const MIN_UP := 0.62

var supported := false
var floor_plane := Plane(Vector3.UP, 0.0)
var slope: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]

var _probe := PhysicsRayQueryParameters3D.new()
var _origin := Vector3.ZERO
var _step := Vector3.ZERO
var _clearance := 0.0
var _level := Vector2.ZERO
var _normals: Array[Vector3] = [Vector3.UP, Vector3.UP]

func _init() -> void:
	_probe.collision_mask = 1

func reset() -> void:
	supported = false
	_clearance = 0.0
	_level = Vector2.ZERO
	_normals.fill(Vector3.UP)
	slope.fill(Basis.IDENTITY)

# Cache the world plane at physics rate. Clothing samples it again at
# the interpolated render position, while the feet use the simulation root.
func sample_root(body: CharacterBody3D, radius: float) -> void:
	_origin = body.global_position
	supported = body.is_on_floor()
	if supported:
		_step = body.get_position_delta()
		_clearance = 0.0
		# The rounded capsule lifts the root above the tangent plane.
		var up := body.get_floor_normal()
		floor_plane = Plane(up, _origin - up * (radius * (1.0 - up.y)))
		return
	_step = Vector3.ZERO
	_clearance = PROBE_DEPTH
	var hit := _floor_hit(body, _origin, 0.18, PROBE_DEPTH)
	if not hit.is_empty():
		_clearance = maxf(0.0, _origin.y - hit.position.y)
		floor_plane = Plane(hit.normal, hit.position)
		supported = true

func _floor_hit(node: Node3D, spot: Vector3, above: float, below: float) -> Dictionary:
	_probe.from = spot + Vector3.UP * above
	_probe.to = spot - Vector3.UP * below
	var hit := node.get_world_3d().direct_space_state.intersect_ray(_probe)
	return hit if not hit.is_empty() and hit.normal.y > MIN_UP else {}

func hip_drop() -> float:
	var incline := 1.0 - 0.5 * (_normals[0].y + _normals[1].y)
	return clampf(incline * 1.04, 0.0, 0.155)

func sample_foot(node: Node3D, i: int, foot: Vector3, dt: float, tracking: bool) -> Vector3:
	var normal := Vector3.UP
	var level := 0.0
	var flat := Vector3(foot.x, 0.0, foot.z)
	if tracking:
		# Cast from root height to keep the plane while a heel swings high.
		var hit := _floor_hit(node, _origin + node.basis * flat, 0.48, 0.62)
		if not hit.is_empty():
			normal = hit.normal
			level = clampf(normal.dot(hit.position - _origin) / normal.y, -0.18, 0.23)
			# At a crest the rear foot may still rest on the previous floor
			# while the capsule descends. Transport that plane to the new root.
			var change := -_normals[i].dot(_step) / _normals[i].y
			if change * (level - _level[i]) > 0.0:
				_level[i] = move_toward(_level[i], level, absf(change))

	# Filter in world space so a fast turn cannot rotate the floor. Rotate
	# the footprint to preserve stride distance measured along the slope.
	var follow := 1.0 - exp(-32.0 * dt)
	_level[i] = lerpf(_level[i], level, follow)
	# After many frames on level ground the cross product can be subnormal.
	# Avoid dividing by its underflowing length in Vector3.slerp.
	if _normals[i].distance_squared_to(normal) < 0.000001:
		_normals[i] = _normals[i].lerp(normal, follow).normalized()
	else:
		_normals[i] = _normals[i].slerp(normal, follow).normalized()
	slope[i] = Basis(Quaternion(Vector3.UP, node.basis.inverse() * _normals[i]))
	var offset := slope[i] * flat - flat
	offset.y += _level[i] + minf(Plan.ANKLE, foot.y) * (1.0 / slope[i].y.y - 1.0)
	offset.y = clampf(offset.y, -0.35, 0.4)
	return offset

func support_point(side: int) -> Vector3:
	# On takeoff the moving capsule is no longer the contact plane.
	return Vector3.UP * (-_clearance if _clearance > 0.0 else _level[side])
