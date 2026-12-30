extends RefCounted

const Pose = preload("res://scripts/characters/parkour_pose.gd")
const BOW_PALM := Vector3(0.028, 0.0, 0.064)

var _offset := Vector3.ZERO
var _valid := false
var _elbow := Vector2.ZERO
var _support := Vector3.ZERO

func reset() -> void:
	_valid = false
	_elbow = Vector2.ZERO
	_support = Vector3.ZERO

# Preserve the palm arc between different grip shapes. Only the correction
# is filtered. The weapon stays on the current hand throughout the swap.
func wrist_offset(delta: Vector3, basis: Basis, dt: float) -> Vector3:
	_offset = _offset.lerp(delta,1.0-exp(-34.0*dt)) if _valid else delta
	_valid = true
	return basis * _offset

# The string and riser share a weapon frame. Close the small remaining
# gap at the left palm after retargeting both arms to the smaller skeleton.
func support_offset(id: String, basis: Basis, wrist: Vector3, palm: Basis,
		origin: Vector3, scale: float, weight: float, dt: float) -> Vector3:
	var goal := Vector3.ZERO
	if WeaponSpecs.is_bow(id):
		var spec := WeaponSpecs.get_gun_spec(id)
		var grip: Vector3 = origin + basis * (spec.front_grip * scale)
		var gap := grip + palm * (BOW_PALM * Vector3(-1,1,1)) - wrist
		goal = gap * weight * (1.0 - smoothstep(0.045,0.095,gap.length()))
	_support = _support.lerp(goal,1.0-exp(-52.0*dt))
	return _support

# Ease the elbow's extra swivel away from the magazine without delaying
# the wrist. A reload cancel can drop the clearance target in one tick.
func elbow_plane(axis: Vector3, dir: Vector3, basis: Basis, weight: float, dt: float) -> Vector3:
	var clear := (-basis.x*0.80-basis.y*0.60-basis.z*0.10).slide(dir)
	var unit := clear.normalized()
	var blend := smoothstep(0.15,0.45,clear.length()) * smoothstep(-0.84,-0.48,axis.dot(unit))
	var angle := axis.signed_angle_to(axis.lerp(unit,0.44*weight*blend),dir)
	_elbow = Pose.follow(_elbow,angle,43.0,dt)
	return axis.rotated(dir,_elbow.x)

func release_elbow() -> void:
	_elbow = Vector2.ZERO
