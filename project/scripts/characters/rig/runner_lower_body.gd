extends RefCounted

const Plan = preload("res://scripts/characters/body_plan.gd")
const Pose = preload("res://scripts/characters/parkour_pose.gd")
const IK = preload("res://scripts/characters/runner_ik.gd")
const Buffer = preload("res://scripts/characters/runner_pose_buffer.gd")
const Showcase = preload("res://scripts/characters/rig/runner_showcase.gd")
const STANCES = Showcase.STANCES
const Stride = preload("res://scripts/characters/ground_stride.gd")

static func _glide_ankle(rig, i: int, s: float, lead: float) -> Vector3:
	var _motion: Pose = rig._motion
	var v := _motion.glide_vel
	var drift := sin(rig.clock * 3.1 + float(i) * 1.15) * 0.036
	# Graceful weightless Warframe hero hover: both legs trail cleanly behind travel vector (never stiff barstool pose!)
	var float_leg := Vector3(.15*s, -.56 + .09*lead + drift, .18 - .14*lead)
	var back := Vector3(.18*s, -.36 + .09*lead + drift, -.38 - .10*lead)
	var forward := Vector3(.15*s, -.52 + drift, .10) if lead > 0 else Vector3(.12*s, -.68 - drift, .46)
	var along := float_leg.lerp(back if v.y > 0 else forward, clampf(absf(v.y), 0.0, 1.0))
	var crosswind := Vector3(.16*s - .36*v.x, -.56 + .12*s*v.x + drift, .26 - .14*s*v.x)
	return along.lerp(crosswind, smoothstep(.15, .94, absf(v.x)))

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
	var roll_p: float = rig.roll
	var pivot := _bones[0].origin
	var hips := _bones[0].basis
	var m := _motion
	var vault_w := m.mantle.x
	var slam_rec_w := m.slam_recover.x * (1.0 - air) * (1.0 - dodge_w)
	var slam_dive_w := m.slam_dive.x * (1.0 - dodge_w)
	var wall_atk_w := m.wall_attack.x * (1.0 - dodge_w)
	var hl_w := m.hard_land.x * (1.0 - air) * (1.0 - dive) * (1.0 - dodge_w) * (1.0 - slam_rec_w)
	var ready := maxf(m.anticipation,m.recovery)
	var slide_reach := dive*(1.22-0.22*dive)
	# The torso rolls first. Release the feet into the corkscrew over the
	# next fraction of a stride, yielding immediately to a new tuck.
	var trail_delay := _launch * (1.0 - smoothstep(0.036, 0.120, m.launch_time))
	trail_delay *= (1.0 - dodge_w) * (1.0 - m.flip_tuck)
	var side_sign := 1.0 if m.roll_kind == "SIDE_R" else -1.0
	for i in 2:
		var s := i*2.0-1.0
		var lead := s*m.lead
		var ankle := _stride.ankles[i]
		if preview and STANCES.has(hero):
			var toe_offset: Vector2 = STANCES[hero].toe
			ankle = Vector3(s*toe_offset.x,Plan.ANKLE,s*toe_offset.y)
		# Warframe Ninja Knee-Baseball Slide:
		# Lead leg (Left, i=0) shoots straight forward & low; Trailing leg (Right, i=1) tucks sharply UNDER hip!
		# Keep the trailing ankle under the hip. Farther back, the knee
		# sweeps below the floor while the planted foot hands off to a run.
		var slide_ankle := Vector3(-0.145, 0.105, -0.78) if i == 0 else Vector3(0.245, 0.118, 0.085)
		ankle = ankle.lerp(slide_ankle, slide_reach)
		# Warframe 3-point Superhero Hard Landing: wide planted Right lead leg + dropped Left kneeling leg!
		if hl_w > 0.001:
			var hl_ankle := Vector3(-0.22, 0.115, 0.28) if i == 0 else Vector3(0.24, 0.095, -0.35)
			ankle = ankle.lerp(hl_ankle, hl_w)
		# Warframe Ground Slam Impact Kneel: planted forward Right leg + dropped Left knee -> athletic rise!
		if slam_rec_w > 0.001:
			var rec_hold := 1.0 - smoothstep(0.54, 1.0, m.slam_recover_prog) * 0.72
			var sr_ankle := Vector3(-0.22, 0.115, 0.28) if i == 0 else Vector3(0.23, 0.095, -0.38)
			ankle = ankle.lerp(sr_ankle, slam_rec_w * rec_hold)
		# Warframe Ledge Mantle Vault: lead knee drives up over ledge lip -> steps smoothly onto rooftop!
		if vault_w > 0.001:
			var mp := m.mantle_progress
			var lift_leg := Vector3(-0.15, -0.18 + 0.12 * sin(PI * mp), -0.34 - 0.10 * mp) if i == 0 else Vector3(0.16, lerpf(-0.66, -0.22, smoothstep(0.30, 0.90, mp)), lerpf(0.22, -0.26, smoothstep(0.35, 0.95, mp)))
			ankle = ankle.lerp(pivot + lift_leg, vault_w)
		var rise := m.ascent*0.13
		var split := lead*(1.0-2.0*m.scissor)
		var trail := Vector3(s*0.144,-0.60+rise-0.12*m.descent,0.11)
		trail += Vector3(s*0.035,split*0.098,-split*(0.19+rise))
		trail.y += m.extend*0.154
		trail.z += 0.13*m.extend
		if lift>.01:
			trail = trail.lerp(_glide_ankle(rig, i, s, lead), lift)
		# Flying Kick (Air Slide / Glide-Slide): lead leg drives forward high, trailing leg tucks tight beneath hip!
		var kick_ankle := Vector3(-0.12, -0.14, -0.78) if i == 0 else Vector3(0.22, -0.34, 0.08)
		trail = trail.lerp(kick_ankle, m.kick.x)
		# Bullet Jump Helical Torpedo: 1 leg tucked tight to spin axis, 1 leg extended arrow-straight backward!
		var streamlined := Vector3(s*0.13, -0.34, -0.26) if lead > 0 else Vector3(s*0.10, -0.82, 0.14)
		trail = trail.lerp(streamlined, _launch)
		# Double Jump Compact Forward-Tuck Somersault: knees pulled tightly up to chest!
		if m.flip_tuck > 0.001:
			var dj_tuck := Vector3(s * 0.15, -0.24 + 0.05 * lead, -0.34 - 0.05 * lead)
			trail = trail.lerp(dj_tuck, m.flip_tuck * (1.0 - _launch) * (1.0 - dodge_w))
		# Wall Attack Torpedo Thrust: streamlined trailing legs behind forward spear lunge!
		if wall_atk_w > 0.001:
			var wa_leg := Vector3(-0.14, -0.36, -0.22) if i == 0 else Vector3(0.16, -0.68, 0.42)
			trail = trail.lerp(wa_leg, wall_atk_w)
		# Ground Slam Dive: coiled overhead windup tuck -> aggressive plunge legs!
		if slam_dive_w > 0.001:
			var sd_leg := Vector3(s * 0.18, -0.34 + 0.08 * lead, -0.26 + 0.14 * lead)
			trail = trail.lerp(sd_leg, slam_dive_w)
		var reach := Vector3(s*0.133,Plan.ANKLE+0.051*(1.0-lead),-lead*0.194)
		var flight_target := (pivot+trail).lerp(reach,ready*(1.0-_launch)*(1.-lift)*(1.-m.flip_tuck))
		ankle = ankle.lerp(flight_target,air)
		ankle.y -= 0.22*4.0*air*(1.0-air)*dive
		# Clean biomechanical Forward Roll tuck (~115 deg knees, zero hip-knee intersection!)
		ankle = ankle.lerp(pivot+Vector3(0.16*s,-0.28,-0.30+s*0.065),_tuck)
		# Sleek lateral Sidespring tuck (pure side roll, no forward crunch!)
		if _side_roll > 0.001:
			var sr_ankle := pivot + Vector3(0.14 * s, -0.36 + 0.06 * s * side_sign, -0.20)
			ankle = ankle.lerp(sr_ankle, _side_roll)
		# Iconic 3-phase Warframe Backspring: crouch push-off -> high arched scissor -> snap-down landing!
		if _backflip > 0.001:
			var bf_apex := sin(PI * clampf(roll_p, 0.0, 1.0))
			var bf_scissor := 0.22 * bf_apex * lead
			var bf_ankle := pivot + Vector3(0.14 * s, -0.64 + 0.14 * bf_apex + bf_scissor, 0.08 - 0.24 * bf_apex * lead)
			ankle = ankle.lerp(bf_ankle, _backflip)
		var foot := pivot+root*(ankle-pivot)
		if trail_delay > 0.0:
			var radius := (ankle - pivot).length()
			foot = foot.lerp(ankle, trail_delay * 0.82)
			foot = foot.lerp(slide_ankle, trail_delay * dive * 0.45)
			# Retain some arc length as the ankle crosses under the pelvis.
			# A straight chord alone would snap the knee into deep flexion.
			var offset := foot - pivot
			foot += offset.normalized() * clampf(radius - offset.length(), 0.0, 0.15) * 0.55
		var index := 3+i*6
		var hip := pivot+hips.x*s*Plan.HIP
		var n := m.wall_local_n
		var tangent := Vector3.UP.cross(n).normalized()
		var near := smoothstep(-.25,.25,-s*n.x)
		var plant := minf(1.,m.wall_latch+m.wall_climb+m.wall_dash*near)*(1.-dodge_w)
		# Dynamic rhythmic Wall-Dash stride cycle (coil -> kick -> float, alternating drive leg!)
		var hop_cycle := clampf(m.hop_time / 0.22, 0.0, 1.0)
		var kick_drive := sin(PI * hop_cycle)
		if m.wall_dash>.001:
			var bent := pivot+n*(.12 + .06 * kick_drive)+Vector3(.16*s,-.26+.14*kick_drive*m.wall_step,-.38 - .14*kick_drive)
			foot = foot.lerp(bent,m.wall_dash*(1.-near)*(1.-dodge_w))
		if plant>.001:
			var height := -.37+s*.19
			height = lerpf(height,-.36+s*m.wall_step*.23-.10*m.hop,m.wall_climb)
			height = lerpf(height,-.30-.24*m.hop+.12*m.wall_step*kick_drive,m.wall_dash)
			var step := tangent*s*(.18+.14*m.wall_step*m.wall_dash*(0.5 - hop_cycle))
			var contact: Vector3 = rig._wall_contact(hip,pivot+step+Vector3.UP*height,index)
			var release := smoothstep(.08,.20,m.hop_time)
			contact += n*(.14*m.wall_dash*release+.145*m.wall_climb*(.5+.5*s*m.wall_step))
			foot = foot.lerp(contact,plant)
		if not enemy and rig.is_inside_tree():
			_floor(rig, i,foot,dt)
			foot.y += _ground_offset[i]*(1.0-air)*(1.0-dodge_w)*(1.0-vault_w)
		var knee_splay := lerpf(0.12, 0.045, rig.gait)
		var pole := Vector3(s*(knee_splay+duck*0.22),0,-1)
		# Slide knee poles: lead leg (left) points forward-up; trailing leg (right) points forward-outward-down near floor!
		var slide_pole := Vector3(-0.18, 0.55, -0.82) if i == 0 else Vector3(0.55, -0.32, -0.76)
		pole = pole.lerp(slide_pole, dive)
		if hl_w > 0.001 or slam_rec_w > 0.001:
			var kneel_w := maxf(hl_w, slam_rec_w)
			var hl_pole := Vector3(-0.28, -0.36, -0.88) if i == 0 else Vector3(0.32, 0.12, -0.94)
			pole = pole.lerp(hl_pole, kneel_w)
		pole = pole.lerp(Vector3(s*0.18,0.14,-1),maxf(air, _backflip))
		var knee := (hips*pole).lerp(n*1.18+tangent*s*.62+Vector3.UP*.72,plant)
		_ik.solve(_bones,index,hip,foot,knee,Plan.THIGH,Plan.CALF,dt)
		var slide_sole := Basis.from_euler(Vector3(0.52, 0.24, 0.0)) if i == 0 else Basis.from_euler(Vector3(-0.78, -0.45, 0.0))
		var sole := _stride.soles[i].slerp(slide_sole, dive)
		if hl_w > 0.001 or slam_rec_w > 0.001:
			var kneel_w := maxf(hl_w, slam_rec_w)
			var hl_sole := Basis.from_euler(Vector3(-0.75, 0.15, 0.0)) if i == 0 else Basis.from_euler(Vector3(0.05, -0.22, 0.0))
			sole = sole.slerp(hl_sole, kneel_w)
		var toe := -0.79-0.17*lead+0.27*m.descent+0.74*m.anticipation+0.78*m.kick.x
		toe = lerpf(toe,-1.35 if lead<0 else -.42,maxf(_launch,lift))
		toe = lerpf(toe,-0.85,m.flip_tuck)
		sole = sole.slerp(Basis.from_euler(Vector3(toe,-s*0.19,0.15*split)),air)
		sole = sole.slerp(Basis.from_euler(Vector3(-0.82,-s*0.12,0)),_tuck)
		if _side_roll > 0.001:
			sole = sole.slerp(Basis.from_euler(Vector3(-0.68, -s * 0.12, 0.0)), _side_roll)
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
