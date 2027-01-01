extends RefCounted

const GroundContact = preload("res://scripts/characters/rig/ground_contact.gd")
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
	var ground: GroundContact = rig.ground_contact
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
	# Leave knee travel for the downhill foot. Both hips and the upper
	# body descend together, without moving the physical capsule.
	var grounded := (1.0 - air) * (1.0 - dodge_w) * (1.0 - dive) * (1.0 - _motion.mantle.x)
	var lower := ground.hip_drop() * grounded * (1.0 - duck)
	for joint in 3:
		_bones[joint].origin.y -= lower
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
	var draw_in := m.sweep.tuck * (1.-dodge_w) * (1.-_launch)
	# The torso rolls first. Release the feet into the corkscrew over the
	# next fraction of a stride, yielding immediately to a new tuck.
	var trail_delay := smoothstep(0.0, 0.075, _launch) * (1.0 - smoothstep(0.020, 0.136, m.launch_time))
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
		# Let the outside heel clear the floor; pivot on the ball of the
		# inside foot rather than sweeping both legs around the same axis.
		var folded := Vector3(-.275,.177,-.513) if i == 0 else Vector3(.087,.122,.055)
		slide_ankle = slide_ankle.lerp(folded,draw_in)
		if i==0:
			slide_ankle += Vector3(-.054,.015,.035)*m.sweep.push*(1.-draw_in)
			slide_ankle += Vector3(-.045,0.,-.067)*m.sweep.catch
		else:
			slide_ankle.z -= .034*m.sweep.load_weight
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
		var cut := m.air_cut.x*(1.-lift*.72)*(1.-m.anticipation)
		if absf(cut)>.001:
			var knee := Vector3(s*.17,-.32,-.24) if s*cut<0. else Vector3(s*.16,-.57,.40)
			trail = trail.lerp(knee,absf(cut))
		# Flying Kick (Air Slide / Glide-Slide): lead leg drives forward high, trailing leg tucks tight beneath hip!
		var kick_ankle := Vector3(-0.12, -0.14, -0.78) if i == 0 else Vector3(0.22, -0.34, 0.08)
		kick_ankle = kick_ankle.lerp(Vector3(-.21,-.34,-.42) if i==0 else Vector3(.18,-.43,.18),draw_in)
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
			foot = foot.lerp(ankle, trail_delay * 0.85)
			foot = foot.lerp(slide_ankle, trail_delay * dive * 0.45)
			# Retain some arc length as the ankle crosses under the pelvis.
			# A straight chord alone would snap the knee into deep flexion.
			var offset := foot - pivot
			foot += offset.normalized() * clampf(radius - offset.length(), 0.0, 0.15) * 0.55
		var index := 3+i*6
		var hip := pivot+hips.x*s*Plan.HIP
		var n := m.wall_local_n
		var tangent := Vector3.UP.cross(n).normalized()
		var stride := m.wall_stride
		var step_t := stride.climb_phase(s)
		var near := smoothstep(-.25,.25,-s*n.x)
		var active := (1.-dodge_w)*(1.-_launch)*(1.-vault_w)
		var dash := active*m.wall_dash
		var climb := active*m.wall_climb
		var latch := active*m.wall_latch
		var total := latch+climb+dash*near
		var plant := minf(1.,total)
		if dash>.001:
			foot = foot.lerp(pivot+stride.free_ankle(n),dash*(1.-near))
		if plant>.001:
			var step := tangent*s*.18 + Vector3.UP*(-.37+s*.19)
			if climb>.001:
				step = step.lerp(stride.climb_ankle(step_t,s,tangent),climb/(climb+latch))
			if dash*near>.001:
				step = step.lerp(stride.dash_ankle(n),dash*near/total)
			var contact: Vector3 = rig._wall_contact(hip,pivot+step,index)
			# Leave room for the toe box as the heel comes up.
			var gap := (.076+.202*stride.lift(step_t))*climb+(.036+.124*stride.flight)*dash*near
			foot = foot.lerp(contact,plant)+n*gap
		if not enemy and not preview and rig.is_inside_tree():
			var offset := ground.sample_foot(rig, i, foot, dt, air < 0.3 and roll_p <= 0.0)
			foot += offset * (1.0 - air) * (1.0 - dodge_w) * (1.0 - vault_w)
		var knee_splay := lerpf(0.12, 0.045, rig.gait)
		var pole := Vector3(s*(knee_splay+duck*0.22),0,-1)
		# Slide knee poles: lead leg (left) points forward-up; trailing leg (right) points forward-outward-down near floor!
		var slide_pole := Vector3(-0.18, 0.55, -0.82) if i == 0 else Vector3(0.55, -0.32, -0.76)
		slide_pole = slide_pole.lerp(Vector3(-.58,.23,-.86) if i==0 else Vector3(.48,-.33,-.91),draw_in)
		pole = pole.lerp(slide_pole, dive)
		if hl_w > 0.001 or slam_rec_w > 0.001:
			var kneel_w := maxf(hl_w, slam_rec_w)
			var hl_pole := Vector3(-0.28, -0.36, -0.88) if i == 0 else Vector3(0.32, 0.12, -0.94)
			pole = pole.lerp(hl_pole, kneel_w)
		pole = pole.lerp(Vector3(s*0.18,0.14,-1),maxf(air, _backflip))
		# In a forward stride the thigh tracks travel, not the yaw of the pelvis.
		var track := _stride.forward_run * grounded * (1.0 - m.melee_weight.x)
		var knee := (hips*pole).lerp(root*Vector3(s*0.018,0,-1),track)
		knee = knee.lerp(n*1.18+tangent*s*.62+Vector3.UP*.72,latch)
		knee = knee.lerp(-n+tangent*s*.29+Vector3.UP*.38,climb)
		if dash>.001:
			knee = knee.lerp(stride.along_wall(n)+n*.24+Vector3.UP*.46,dash)
		_ik.solve(_bones,index,hip,foot,knee,Plan.THIGH,Plan.CALF,dt)
		var slide_sole := Basis.from_euler(Vector3(0.52, 0.24, 0.0)) if i == 0 else Basis.from_euler(Vector3(-0.78, -0.45, 0.0))
		if draw_in > 0.:
			slide_sole = slide_sole.slerp(Basis.from_euler(Vector3(-.12,.38,.16) if i==0 else Vector3(-1.03,.26,0)),draw_in)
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
		_bones[index+2].basis = ground.slope[i]*root*sole
		if plant>.001:
			var planted := Basis.looking_at(Vector3.UP.slide(n).normalized(),n)
			if climb>.001:
				planted = planted.slerp(stride.climb_sole(n,step_t,s),climb/(climb+latch))
			if dash*near>.001:
				planted = planted.slerp(stride.dash_sole(n),dash*near/total)
			_bones[index+2].basis = _bones[index+2].basis.slerp(planted,plant)

# After damping, a rapidly descending pelvis can pull the boot through the
# floor. Re-solve the remaining heel / toe error without stretching the legs
# or feeding the correction back into the character's physical position.
static func _support_sole(rig, side: int) -> void:
	var _motion: Pose = rig._motion
	var _stride: Stride = rig._stride
	var _ik: IK = rig._ik
	var _poses: Buffer = rig._poses
	var _bones: Array[Transform3D] = rig._bones
	var ground: GroundContact = rig.ground_contact
	var i := 3+6*side
	var thigh := _poses.current[0]*_poses.current[i]
	var calf := thigh*_poses.current[i+1]
	var shoe := calf*_poses.current[i+2]
	var normal := ground.slope[side].y
	var plane := ground.support_point(side)
	var heel := normal.dot(shoe*Vector3(0,-0.088,0.056)-plane)
	var toe := normal.dot(shoe*Vector3(0,-0.079,-0.175)-plane)
	var gap := minf(heel,toe)-0.043*absf(normal.dot(shoe.basis.x))

	var drift := (_bones[i+2].origin - shoe.origin).slide(normal)
	var travel := _stride.support_shift(side, drift, _motion.recovery)
	if gap >= 0.0 and travel.is_zero_approx():
		return
	var to_foot := shoe.origin - thigh.origin - normal * minf(0.0, gap) + travel
	_ik.contact(_poses.current,i,_poses.current[0],thigh,shoe.basis,to_foot,Plan.THIGH,Plan.CALF,1.)
