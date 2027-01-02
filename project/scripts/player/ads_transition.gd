extends RefCounted

# Presentation runs on the same clock as weapon accuracy, except when an
# action cancels ADS instantly. Only the camera finishes that short pullback.
const CANCEL_DURATION := 0.10
const SWAP_DURATION := 0.09
const FOCUS_LIMIT := 260.0

var visual := 0.0
var rendered := 0.0
var handoff := 0.0
var _position := 0.0
var _previous := 0.0
var _zoom_fov := 0.0
var _swap_from := 0.0
var _swap_t := 1.0
var _focus_ray := PhysicsRayQueryParameters3D.new()
var _shoulder_offset := Vector3.ZERO
var _depth := 0.0
var player_depth: Callable

func _init() -> void:
	_focus_ray.collision_mask = 3 # World and targets. Exclude the player capsule.

func snap(blend: float, third: bool) -> void:
	visual = blend
	_position = blend
	_previous = blend
	_zoom_fov = 0.0
	_swap_t = 1.0
	reset_focus()
	sample(1.0, third)

func reset_focus() -> void:
	_depth = 0.0
	_shoulder_offset = Vector3.ZERO

func save_sample() -> void:
	_previous = visual

func tick(dt: float, progress: float, hip_fov: float, target_fov: float) -> float:
	_position = move_toward(_position, progress, dt / CANCEL_DURATION)
	visual = smoothstep(0.0, 1.0, _position)
	# A weapon change while holding ADS may replace a 3x scope with a 1x.
	if _zoom_fov != target_fov:
		_swap_from = lerpf(_swap_from, _zoom_fov, smoothstep(0.0, 1.0, _swap_t))
		_swap_t = 0.0 if _zoom_fov > 0.0 and _previous > 0.0 else 1.0
		_zoom_fov = target_fov
	_swap_t = minf(1.0, _swap_t + dt / SWAP_DURATION)
	var zoom := lerpf(_swap_from, _zoom_fov, smoothstep(0.0, 1.0, _swap_t))
	# Let the dolly lead and the narrowing lens catch up as the sights settle.
	# No spring tail on the optic: the specified magnification is exact at ADS.
	return lerpf(hip_fov, zoom, visual * (0.55 + 0.45 * visual))

func sample(alpha: float, third: bool) -> void:
	rendered = lerpf(_previous, visual, alpha)
	handoff = smoothstep(0.44, 0.84, rendered) if third else 1.0

func travel() -> float:
	return rendered * (1.0 + 0.42 * (1.0 - rendered))

# Record depth once at the start of a push. Never store the target or a world
# point: strafing and raw mouse input must remain free throughout the zoom.
func converge(camera: Camera3D, offset: Vector3) -> void:
	var basis := camera.global_basis
	if rendered <= 0.0:
		_shoulder_offset = basis.inverse() * offset
		_depth = 0.0
		return
	if _shoulder_offset.is_zero_approx():
		return
	if _depth == 0.0:
		_focus_ray.from = camera.global_position - offset + basis * _shoulder_offset
		_focus_ray.to = _focus_ray.from - basis.z * FOCUS_LIMIT
		var hit := camera.get_world_3d().direct_space_state.intersect_ray(_focus_ray)
		_depth = _focus_ray.from.distance_to(hit.position) if not hit.is_empty() else FOCUS_LIMIT
		if player_depth.is_valid():
			_depth = player_depth.call(_focus_ray.from, -basis.z, _depth)
	# Relative parallax follows the lens, even when ADS is reversed halfway.
	# Limit the correction for geometry too close to aim at from the eye.
	var ray := _shoulder_offset * travel()
	ray.z = minf(ray.z - _depth, -2.0)
	camera.global_basis = basis * Basis.looking_at(ray, Vector3.UP)
