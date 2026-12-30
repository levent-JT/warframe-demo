extends RefCounted

# Pose history belongs to one runner. Store the grip in the shoulder frame
# so a roll, turn or vault carries both hands through an interrupted strike.
var _action := "NONE"
var _blade := false
var _butt := false
var _weight := 1.0
var _duration := 0.0
var _last_grip := Transform3D.IDENTITY
var _last_left := Transform3D.IDENTITY
var _start_grip := Transform3D.IDENTITY
var _start_left := Transform3D.IDENTITY

func reset() -> void:
	_action = "NONE"
	_blade = false
	_butt = false
	_weight = 1.0
	_duration = 0.0

func sample(action: String, blade: bool, dt: float) -> void:
	# Entry from rest already has its own windup. Catch the outgoing pose
	# only when a live strike changes or the player switches back to a gun.
	var chained := _action != "NONE" and action != "NONE" and action != _action
	if chained or (_blade and not blade):
		_start_grip = _last_grip
		_start_left = _last_left
		_duration = 0.085 if action in ["MELEE_SLAM_RECOVERY", "MELEE_3"] else 0.065
		_weight = 0.0
	_action = action
	_blade = blade
	if action != "NONE": _butt = not blade
	if _weight < 1.0:
		_weight = minf(1.0, _weight + dt / _duration)

func allows_butt() -> bool:
	# A fading blade strike must never be replayed with the rifle.
	return _butt

func grip(frame: Transform3D, weapon: Transform3D, rear: Vector3) -> Transform3D:
	if _action == "NONE" and not _blade and _weight >= 1.0: return weapon
	var local := frame.inverse() * Transform3D(weapon.basis, weapon * rear)
	_last_grip = local if _weight >= 1.0 else _start_grip.interpolate_with(local, smoothstep(0.0, 1.0, _weight))
	if _weight >= 1.0: return weapon
	var pose := frame * _last_grip
	pose.origin -= pose.basis * rear
	return pose

func support(frame: Transform3D, target: Transform3D) -> Transform3D:
	if _action == "NONE" and not _blade and _weight >= 1.0: return target
	var local := frame.inverse() * target
	_last_left = local if _weight >= 1.0 else _start_left.interpolate_with(local, smoothstep(0.0, 1.0, _weight))
	return target if _weight >= 1.0 else frame * _last_left
