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

# Project the pair of wrists into reach together. Translating just the
# supporting hand here would make it slide off the handle during a hit.
static func shared_grip(right: Vector3, span: Vector3, front: Vector3, rear: Vector3, reach: float) -> Vector3:
	for pass_index in 3:
		right = front+(right+span-front).limit_length(reach)-span
		right = rear+(right-rear).limit_length(reach)
	return right

# Pitch around the dominant wrist on landing. The final height depends
# on the avatar's arm scale and slope, not the unscaled blade length.
static func plant(axis: Basis, wrist: Vector3, local_tip: Vector3, floor_plane: Plane, weight: float) -> Basis:
	var tip := axis*local_tip
	var length := tip.length()
	if length<.001: return axis
	var along := tip.slide(floor_plane.normal)
	if along.length_squared()<.0001: return axis
	var goal := clampf(-floor_plane.distance_to(wrist)/length,-.995,.995)
	var current := tip.dot(floor_plane.normal)/length
	var height := lerpf(current,goal,weight) if current>goal else goal
	var to := along.normalized()*sqrt(maxf(0.,1.-height*height))+floor_plane.normal*height
	return Basis(Quaternion(tip.normalized(),to))*axis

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
