extends RefCounted

const Plan = preload("res://scripts/characters/body_plan.gd")
const Pose = preload("res://scripts/characters/parkour_pose.gd")
const IK = preload("res://scripts/characters/runner_ik.gd")
const Buffer = preload("res://scripts/characters/runner_pose_buffer.gd")
const Showcase = preload("res://scripts/characters/rig/runner_showcase.gd")
const STANCES = Showcase.STANCES
const Stride = preload("res://scripts/characters/ground_stride.gd")

static func _glide_ankle(rig, s: float,lead: float) -> Vector3:
	var _motion: Pose = rig._motion
	var v := _motion.glide_vel
	var float_leg := Vector3(.17*s,-.51+.115*lead,.12-.18*lead)
	var back := Vector3(.20*s,-.23+.105*lead,-.46-.10*lead)
	var forward := Vector3(.155*s,-.32,-.29) if lead>0 else Vector3(.13*s,-.71,.46)
	var along := float_leg.lerp(back if v.y>0 else forward,absf(v.y))
	var crosswind := Vector3(.17*s-.39*v.x,-.54+.15*s*v.x,.27-.18*s*v.x)
	return along.lerp(crosswind,smoothstep(.15,.94,absf(v.x)))

static func _legs(rig, dt: float,root: Basis) -> void:
	var _motion: Pose = rig._motion
	var _stride: Stride = rig._stride
	var _ik: IK = rig._ik
	var _bones: Array[Transform3D] = rig._bones
	var _slope: Array = rig._slope
	var _ground_offset: Array = rig._ground_offset
	var preview: bool = rig.preview
	var hero: String = rig.hero
	var enemy: bool = rig.enemy
	var _launch: float = rig._launch
	var _tuck: float = rig._tuck
	var _backflip: float = rig._backflip
	var _side_roll: float = rig._side_roll
	var dodge_w: float = maxf(_tuck, maxf(_backflip, _side_roll))
	var duck: float = rig.duck
	var dive: float = rig.dive
	var air: float = rig.air
	var lift: float = rig.lift
	var pivot := _bones[0].origin
	var hips := _bones[0].basis
	var m := _motion
	var ready := maxf(m.anticipation,m.recovery)
	var slide_reach := dive*(1.34-0.34*dive)
	for i in 2:
		var s := i*2.0-1.0
		var lead := s*m.lead
		var ankle := _stride.ankles[i]
		if preview and STANCES.has(hero):
			var toe_offset: Vector2 = STANCES[hero].toe
			ankle = Vector3(s*toe_offset.x,Plan.ANKLE,s*toe_offset.y)
		ankle = ankle.lerp(Vector3(s*(0.177+0.035*s),0.112,-0.654+s*0.191),slide_reach)
		# The trailing leg leaves last, cycles underneath on the second impulse,
		# then reaches for the predicted contact while the other knee stays high.
		var rise := m.ascent*0.13
		var split := lead*(1.0-2.0*m.scissor)
		var trail := Vector3(s*0.144,-0.60+rise-0.12*m.descent,0.11)
		trail += Vector3(s*0.035,split*0.098,-split*(0.19+rise))
		trail.y += m.extend*0.154
		trail.z += 0.13*m.extend
		trail = trail.lerp(Vector3(s*0.148,-0.22+lead*0.085,-0.56-0.23*lead),m.kick.x)
		if lift>.01:
			trail = trail.lerp(_glide_ankle(rig, s,lead),lift)
		var streamlined := Vector3(s*.14,-.34,-.30) if lead>0 else Vector3(s*.11,-.78,.28)
		trail = trail.lerp(streamlined,_launch)
		var reach := Vector3(s*0.133,Plan.ANKLE+0.051*(1.0-lead),-lead*0.194)
		var flight_target := (pivot+trail).lerp(reach,ready*(1.0-_launch)*(1.-lift))
		ankle = ankle.lerp(flight_target,air)
		# As the pelvis rises out of a slide, sweep the foot down past the
		# knee instead of folding the ankle through its hip socket.
		ankle.y -= 0.27*4.0*air*(1.0-air)*dive
		ankle = ankle.lerp(pivot+Vector3(0.16*s,-0.211,-0.225+s*0.096),_tuck)
		if _backflip > 0.001:
			# Athletic Warframe Backspring: extended scissor kick-over arc (never curled into a ball!)
			var bf_ankle := pivot + Vector3(0.145 * s, -0.58 + 0.16 * lead, 0.12 - 0.24 * lead)
			ankle = ankle.lerp(bf_ankle, _backflip)
		var foot := pivot+root*(ankle-pivot)
		var index := 3+i*6
		var hip := pivot+hips.x*s*Plan.HIP
		var n := m.wall_local_n
		var tangent := Vector3.UP.cross(n).normalized()
		var near := smoothstep(-.25,.25,-s*n.x)
		var plant := minf(1.,m.wall_latch+m.wall_climb+m.wall_dash*near)*(1.-dodge_w)
		if m.wall_dash>.001:
			var bent := pivot+n*.14+Vector3(.17*s,-.24+.08*m.wall_step,-.37)
			foot = foot.lerp(bent,m.wall_dash*(1.-near)*(1.-dodge_w))
		if plant>.001:
			var height := -.37+s*.19
			height = lerpf(height,-.36+s*m.wall_step*.23-.10*m.hop,m.wall_climb)
			height = lerpf(height,-.29-.22*m.hop+.10*m.wall_step,m.wall_dash)
			var step := tangent*s*(.19+.105*m.wall_step*m.wall_dash)
			var contact: Vector3 = rig._wall_contact(hip,pivot+step+Vector3.UP*height,index)
			# Compress, drive off the wall, then let the sole leave the face.
			var release := smoothstep(.10,.21,m.hop_time)
			contact += n*(.105*m.wall_dash*release+.145*m.wall_climb*(.5+.5*s*m.wall_step))
			foot = foot.lerp(contact,plant)
		if not enemy and rig.is_inside_tree():
			_floor(rig, i,foot,dt)
			foot.y += _ground_offset[i]*(1.0-air)*(1.0-dodge_w)
		var knee_splay := lerpf(0.14, 0.048, rig.gait)
		var pole := Vector3(s*(knee_splay+duck*0.48),0,-1).lerp(Vector3(s*0.14,1,-0.26),dive)
		# Open the bent knee as the low rifle passes through on slide exit.
		pole.x += 0.48*s*dive
		pole = pole.lerp(Vector3(s*0.18,0.14,-1),maxf(air, _backflip))
		var knee := (hips*pole).lerp(n*1.18+tangent*s*.62+Vector3.UP*.72,plant)
		_ik.solve(_bones,index,hip,foot,knee,Plan.THIGH,Plan.CALF,dt)
		var sole := _stride.soles[i].slerp(Basis.from_euler(Vector3(1.03,-s*0.40,0)),dive)
		var toe := -0.79-0.17*lead+0.27*m.descent+0.74*m.anticipation+0.81*m.kick.x
		toe = lerpf(toe,-1.31 if lead<0 else -.42,maxf(_launch,lift))
		sole = sole.slerp(Basis.from_euler(Vector3(toe,-s*0.19,0.15*split)),air)
		sole = sole.slerp(Basis.from_euler(Vector3(-0.82,-s*0.12,0)),_tuck)
		if _backflip > 0.001:
			sole = sole.slerp(Basis.from_euler(Vector3(-0.96, -s * 0.10, 0.0)), _backflip)
		_bones[index+2].basis = _slope[i]*root*sole
		if plant>.001:
			var planted := Basis.looking_at(Vector3.UP.slide(n).normalized(),n)
			_bones[index+2].basis = _bones[index+2].basis.slerp(planted,plant)

static func _floor(rig, i: int,foot: Vector3,dt: float) -> void:
	var _slope: Array = rig._slope
	var _ground_offset: Array = rig._ground_offset
	var _ground_probe: PhysicsRayQueryParameters3D = rig._ground_probe
	var _cycle: bool = rig._cycle
	var air: float = rig.air
	var roll: float = rig.roll
	var node: Node3D = rig
	var basis := node.basis
	var level := 0.0
	var slope := Basis.IDENTITY
	if air<0.3 and roll<=0.0:
		var spot := node.get_parent_node_3d().global_position+basis*foot if _cycle else node.to_global(foot)
		_ground_probe.from = spot+Vector3.UP*0.32
		_ground_probe.to = spot-Vector3.UP*0.6
		var ground := node.get_world_3d().direct_space_state.intersect_ray(_ground_probe)
		if not ground.is_empty() and ground.normal.y>0.62:
			var base := node.get_parent_node_3d().global_position.y if _cycle else node.global_position.y
			level = clampf(ground.position.y-base,-0.18,0.23)
			slope = Basis(Quaternion(Vector3.UP,basis.inverse()*ground.normal))
	var follow := 1.0-exp(-32*dt)
	_ground_offset[i] = lerpf(_ground_offset[i],level,follow)
	_slope[i] = _slope[i].slerp(slope,follow)

# After damping, a rapidly descending pelvis can pull the boot through the
# floor. Re-solve the remaining heel / toe error without stretching the legs
# or feeding the correction back into the character's physical position.
static func _support_sole(rig, side: int) -> void:
	var _motion: Pose = rig._motion
	var _stride: Stride = rig._stride
	var _ik: IK = rig._ik
	var _poses: Buffer = rig._poses
	var _bones: Array[Transform3D] = rig._bones
	var _slope: Array = rig._slope
	var _ground_offset: Array = rig._ground_offset
	var gait: float = rig.gait
	var i := 3+6*side
	var thigh := _poses.current[0]*_poses.current[i]
	var calf := thigh*_poses.current[i+1]
	var shoe := calf*_poses.current[i+2]
	var normal: Vector3 = _slope[side].y
	var plane := Vector3(0,_ground_offset[side],0)
	var heel := normal.dot(shoe*Vector3(0,-0.088,0.056)-plane)
	var toe := normal.dot(shoe*Vector3(0,-0.079,-0.175)-plane)
	var gap := minf(heel,toe)-0.043*absf(normal.dot(shoe.basis.x))

	# Recover the horizontal plant lost to local joint damping. Blend in
	# just before contact and release before the heel starts rising.
	var phase := fposmod(_stride.phase+.5*side+.042,1.0)-.042
	var strike := smoothstep(-.042,.015*_stride._rapid,phase)
	var release := smoothstep(.43+.22*_stride._rapid,1.,phase/_stride.contact)
	var lock := strike*(1.-release)*smoothstep(.9,.99,gait)*(1.-_motion.recovery)*_stride.grip
	if gap>=0. and lock<=0.:
		return
	var travel := (_bones[i+2].origin-shoe.origin).slide(normal)*lock
	var to_foot := shoe.origin-thigh.origin-normal*minf(0.,gap)+travel.limit_length(lerpf(.013,.042,_stride._rapid))
	_ik.contact(_poses.current,i,_poses.current[0],thigh,shoe.basis,to_foot,Plan.THIGH,Plan.CALF,1.)
