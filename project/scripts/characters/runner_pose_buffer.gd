extends RefCounted

const Plan = preload("res://scripts/characters/body_plan.gd")
var current: Array[Transform3D] = []
var _joint_velocity := PackedVector3Array()
var _joint_spin := PackedVector3Array()
var _previous: Array[Transform3D] = []

func setup() -> void:
	for _p in Plan.REST:
		_previous.append(Transform3D.IDENTITY)
		current.append(Transform3D.IDENTITY)
		_joint_velocity.append(Vector3.ZERO)
		_joint_spin.append(Vector3.ZERO)

func reset() -> void:
	_joint_velocity.fill(Vector3.ZERO)
	_joint_spin.fill(Vector3.ZERO)

func interpolate(skeleton: Skeleton3D, alpha: float) -> void:
	for i in current.size():
		skeleton.set_bone_pose(i,_previous[i].interpolate_with(current[i],alpha))

func publish(_bones: Array[Transform3D], skeleton: Skeleton3D, cycle: bool,
		sampled: bool, ground: float, dt: float) -> void:
	for i in _bones.size():
		var parent: int = Plan.PARENT[i]
		var local := _bones[i] if parent<0 else _bones[parent].inverse()*_bones[i]
		if cycle:
			_previous[i] = current[i] if sampled else local
			if sampled:
				local = _settle_joint(i,local,dt,ground)
			current[i] = local
		else:
			skeleton.set_bone_pose(i,local)

# Resolve the shortest rotation in the parent's frame. Preserve angular
# velocity on retargets instead of restarting a blend from a held pose.
func _settle_joint(i: int,target: Transform3D,dt: float,ground: float) -> Transform3D:
	var last := current[i]
	if i<=2:
		var response := 88.0 if i==0 else (74.0 if i==1 else 102.0)
		return last.interpolate_with(target,1.0-exp(-response*dt))
	var rate := 122.0
	if (i-3)%6<3:
		rate = lerpf(104.0,285.0,ground)
	var q := (target.basis*last.basis.transposed()).get_rotation_quaternion()
	if q.w<0:
		q = -q
	var vector := Vector3(q.x,q.y,q.z)
	var size := vector.length()
	var error := vector*(2.0*atan2(size,q.w)/maxf(size,0.000001))
	var v := _joint_velocity[i]
	var u := rate*dt
	var decay := exp(-u)
	var shift := error*(1.0-(1.0+u)*decay)+v*dt*decay
	_joint_velocity[i] = ((1.0-u)*v+error*(rate*u))*decay
	var angle := shift.length()
	if angle>0.000001:
		var soft := 14.0*dt
		if angle>soft:
			var tail := 13.0*dt
			angle = soft+tail*(1.0-exp((soft-angle)/tail))
		shift = shift.normalized()*angle
	# Bound acceleration as well as speed. Allow the legs a little more
	# lead when an abrupt change of support would otherwise drag a toe.
	var spin_rate := shift/maxf(dt,0.000001)
	var change := spin_rate-_joint_spin[i]
	var leg := (i-3)%6<3
	var limited := _joint_spin[i]+change.limit_length((1140.0 if leg else 1050.0)*dt)
	spin_rate = limited.lerp(spin_rate,0.26 if leg else 0.0)
	_joint_spin[i] = spin_rate
	if spin_rate.length_squared()>0.000001:
		target.basis = (Basis(spin_rate.normalized(),spin_rate.length()*dt)*last.basis).orthonormalized()
	else:
		target.basis = last.basis
	return target
