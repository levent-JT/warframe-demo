extends RefCounted

# Pose history belongs to one runner. Store the grip in the shoulder frame
# so a roll, turn or vault carries both hands through an interrupted strike.
var _action := "NONE"
var _weapon := ""
var _release := 0.0
var _butt := false
var _weight := 1.0
var _duration := 0.0
var _last_grip := Transform3D.IDENTITY
var _last_left := Transform3D.IDENTITY
var _start_grip := Transform3D.IDENTITY
var _start_left := Transform3D.IDENTITY
var _turn := Vector4.ZERO
var _turn_rate := Vector4.ZERO
var _start_turn := Vector4.ZERO
var _start_rate := Vector4.ZERO
var _turn_time := 0.0
var _turn_duration := 0.0

func reset() -> void:
	_action = "NONE"
	_weapon = ""
	_release = 0.0
	_butt = false
	_weight = 1.0
	_duration = 0.0
	_turn = Vector4.ZERO
	_turn_rate = Vector4.ZERO
	_turn_time = 0.0

func _handoff(duration: float) -> void:
	_start_grip = _last_grip
	_start_left = _last_left
	_duration = duration
	_weight = 0.0

func sample(action: String, blade: bool, dt: float) -> void:
	# A short input gap ends the logical strike before the animation releases.
	# Keep the outgoing hand targets through that gap for delayed combo taps.
	if action != "NONE":
		if _release > 0.0 and action != _action:
			var handoff := 0.085 if action in ["MELEE_SLAM_RECOVERY", "MELEE_3"] else 0.065
			_handoff(handoff if blade else 0.095)
			_start_turn = _turn
			_start_rate = _turn_rate
			_turn_duration = 0.055 if blade else 0.095
			_turn_time = _turn_duration
		_butt = not blade
		_release = 0.10
	else:
		_release = maxf(0.0, _release - dt)
	_action = action
	if _weight < 1.0:
		_weight = minf(1.0, _weight + dt / _duration)

# Carry outgoing momentum into the next windup without extending the strike.
# Components are pelvis yaw, chest yaw, chest pitch and lunge depth.
func turn(target: Vector4, dt: float) -> Vector4:
	var next := target
	if _turn_time > 0.0:
		_turn_time = maxf(0.0, _turn_time - dt)
		var t := 1.0 - _turn_time / _turn_duration
		next = _start_turn.lerp(target, smoothstep(0.0, 1.0, t))
		next += _start_rate * (_turn_duration * t * (1.0 - t) * (1.0 - t))
	_turn_rate = (next - _turn) / maxf(0.00001, dt)
	_turn = next
	return next

func allows_butt() -> bool:
	# A fading blade strike must never be replayed with the rifle.
	return _butt

func grip(frame: Transform3D, weapon: Transform3D, rear: Vector3, id: String) -> Transform3D:
	# Mesh swaps can occur between two physics ticks. Blend the grip itself,
	# not the weapon origins, whose offsets vary between models.
	if id != _weapon:
		if not _weapon.is_empty():
			_handoff(0.055 if _action != "NONE" else 0.085)
		_weapon = id
	var local := frame.inverse() * Transform3D(weapon.basis, weapon * rear)
	_last_grip = local if _weight >= 1.0 else _start_grip.interpolate_with(local, smoothstep(0.0, 1.0, _weight))
	if _weight >= 1.0: return weapon
	var pose := frame * _last_grip
	pose.origin -= pose.basis * rear
	return pose

func support(frame: Transform3D, target: Transform3D) -> Transform3D:
	var local := frame.inverse() * target
	_last_left = local if _weight >= 1.0 else _start_left.interpolate_with(local, smoothstep(0.0, 1.0, _weight))
	return target if _weight >= 1.0 else frame * _last_left
