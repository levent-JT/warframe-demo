extends RefCounted

# Distances in metres in the character's yaw frame. Each cycle is two steps.
const Plan = preload("res://scripts/characters/body_plan.gd")
const Profiles = preload("res://scripts/characters/body_profiles.gd")
const StandingPivot = preload("res://scripts/characters/rig/standing_pivot.gd")
const Capture = preload("res://scripts/characters/rig/locomotion_capture.gd")
const START_BLEND := 0.042
const REST_HIPS := Vector3(0,0.928,0)
const MAX_SPEED := 14.6

# Multipliers on the shared run cycle. Lean is an additional forward
# pitch in radians. Body types only select a style, never a collider size.
const SPRINT := {
	Profiles.CHILD: {
		"rate": 1.12, "stance": .88, "swing": .94, "heel": .92,
		"hips": .90, "shoulders": 1.06, "arm": 1.10, "lean": .035, "landing": .88,
	},
	Profiles.YOUTH: {
		"rate": 1., "stance": 1., "swing": 1., "heel": 1.,
		"hips": 1., "shoulders": 1., "arm": 1., "lean": 0., "landing": 1.,
	},
	Profiles.ADULT: {
		"rate": .94, "stance": 1.055, "swing": 1.045, "heel": 1.035,
		"hips": .92, "shoulders": .92, "arm": .94, "lean": -.022, "landing": 1.06,
	},
}

var sprint: Dictionary
var sprint_weight := 0.
var arm_swing := 1.

var capture := Capture.new()
var landed := -1 # Left / right touchdown this frame, or -1 when silent.
var phase := 0.0
var contact := 0.55
var gait := 0.0
var grip := 0.0 # Final ankle correction fades as travel exceeds a natural stride.
var running := 0.0
var forward_run := 0.0
var step := 0.0
var pressure := 0.0
var pulse := 0.0
var arm_pump := 0.0
var arm_lead := 0.0
var stride_pitch := 0.0
var hips := REST_HIPS
var twist := -0.21
var drive := 0.0
var bank := 0.0
var ankles: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var soles: Array[Basis] = [Basis.IDENTITY,Basis.IDENTITY]

var _rapid := 0.0
var _pivot := StandingPivot.new()
var _motion := Vector3.ZERO
var _speed := 0.0
var _activity := 0.0
var _motion_target := Vector3.ZERO
var _speed_target := 0.0
var _activity_target := 0.0
var _turn := 0.0
var _load := 0.0
var _support := 0.55
var _offset: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var _planted: Array[bool] = [false,false]
var _first_support := -1
var _forward_load := 0.0
var _cut := 0.0
var _opening_age := START_BLEND
var _settling := 0.0
var _bracing_foot := -1
var _rest_sign := 1.0

func _init(hero := "runner") -> void:
	select_body(hero)

func select_body(hero: String) -> void:
	sprint = SPRINT[Profiles.BY_HERO.get(hero, Profiles.YOUTH)]

static func _sprint_blend(speed: float) -> float:
	return smoothstep(6.2, ParkourConfig.DEFAULT_SPRINT_SPEED, speed)

func landing_scale() -> float:
	return lerpf(1., sprint.landing, _sprint_blend(_speed))

# The leading foot is already extended. Begin the first support phase
# as the airborne pose yields, without replaying a footstep on impact.
func resume_from_air(side: int) -> void:
	phase = fposmod(.5*side - .028*_rate(_speed), 1.)
	_first_support = -1
	_planted.fill(false)
	_offset.fill(Vector3.ZERO)

func carry_ankles_for_yaw(yaw_delta: float) -> void:
	var yaw_step := Basis(Vector3.UP, -yaw_delta)
	for i in 2:
		ankles[i] = yaw_step * ankles[i]

func step_pivot(dt: float, delta: float, weight: float, crouch: float) -> void:
	var standing := _speed < 0.12 and weight > 0.94 and gait < 0.04
	_pivot.advance(dt, delta, standing, crouch, ankles, soles)
	hips.x += _pivot.bias * 0.022
	hips.y -= absf(_pivot.bias) * 0.014
	bank += _pivot.bias * 0.03
	twist += _pivot.twist

func advance(dt: float, local_velocity: Vector3, weight: float, crouch: float) -> void:
	landed = -1
	var horizontal := Vector3(local_velocity.x,0,local_velocity.z)
	var actual := horizontal.length()
	horizontal = horizontal.limit_length(MAX_SPEED)
	var speed := minf(actual,MAX_SPEED)
	# Push off the boot already ahead along the new travel direction.
	_opening_age = minf(START_BLEND, _opening_age + dt)
	var settled := _speed < 0.9 and _activity < 0.28 and _first_support < 0
	var starting := settled and speed > maxf(1.0, _speed_target + 0.5)
	if starting and weight > 0.94 and crouch < 0.1 and ankles[0].y > 0.0:
		_first_support = 0 if horizontal.dot(ankles[0] - ankles[1]) >= 0.0 else 1
		phase = 0.098 + 0.5 * _first_support
		_planted[_first_support] = true
		_planted[1 - _first_support] = false
		_opening_age = 0.0 if _activity > 0.04 else START_BLEND
	var old_phase := phase
	grip = 1.-smoothstep(MAX_SPEED,MAX_SPEED+.45,actual)
	var activity := smoothstep(0.02,0.78,speed)
	# Shorten the last step while braking. Preserve the normal stride for
	# sustained slow movement and let the same two filters settle both feet.
	var slowing := smoothstep(0.0, 0.48, _speed - speed)
	activity *= lerpf(1.0, smoothstep(0.0, 2.6, speed), slowing)
	var delta := dt*30.0
	var decay := exp(-delta)
	_motion = _motion.lerp(horizontal,1.0-decay)+(_motion_target-horizontal)*(delta*decay)
	_motion_target = _motion_target.lerp(horizontal,1.0-decay)
	_activity = lerpf(_activity,activity,1.0-decay)+(_activity_target-activity)*(delta*decay)
	_activity_target = lerpf(_activity_target,activity,1.0-decay)
	# Only cadence needs sub-frame integration. The analytic foot curves
	# are evaluated once per pose sample.
	var count := clampi(ceili(dt*120.0),1,8)
	var slice := dt/count
	var residual := exp(-slice*30.0)
	var crouch_rate := 1.0+0.25*crouch
	for j in count:
		var old_speed := _speed
		_speed = lerpf(_speed,speed,1.0-residual)+(_speed_target-speed)*(slice*30.0*residual)
		_speed_target = lerpf(_speed_target,speed,1.0-residual)
		phase = fposmod(phase+0.5*slice*(_rate(old_speed)+_rate(_speed))*crouch_rate,1.0)
	var direction := _motion/maxf(0.05,_speed)
	gait = _activity*weight
	_rapid = smoothstep(6.0,11.5,_speed)*smoothstep(.65,1.,gait)
	running = smoothstep(2.4,9.0,_speed)
	# Crouch-walk stays grounded (flight = 0) instead of hopping airborne.
	var flight := smoothstep(1.8,4.4,_speed)*(1.0-crouch)
	forward_run = smoothstep(0.60, 0.96, -direction.z) * flight * gait
	var pace := _sprint_blend(_speed) * flight
	var lateral := absf(direction.x)
	var cadence := _rate(_speed)*crouch_rate
	_turn = -direction.x*direction.z*1.45
	var cycle := _speed/maxf(0.001,cadence)
	# Keep the planted stride within the two-bone reach at speed.
	var stride_distance := (0.622+0.085*running)*(1.0-0.42*lateral-0.24*crouch-0.16*maxf(0.0,direction.z))
	# Keep stance distance and contact time coupled so the boot moves
	# backwards at ground speed even as the stride period changes.
	stride_distance *= lerpf(1., sprint.stance, pace)
	var target_contact := minf(0.57,stride_distance/maxf(cycle,0.001))
	# During braking the planted section grows. It must not overtake the
	# advancing foot and rewind the swing as the runner settles.
	contact = minf(target_contact,contact+0.74*cadence*dt) if gait>0.01 else target_contact
	var mismatch := (horizontal - direction * speed).length()
	var cut := smoothstep(1.5, 5.5, mismatch) * flight * smoothstep(0.69, 0.94, gait)
	_cut = lerpf(_cut, cut, 1.0 - exp(-42.0 * dt))
	if _cut < 0.00001:
		_cut = 0.0
	sprint_weight = pace * forward_run * (1. - _cut)
	arm_swing = lerpf(1., sprint.arm, sprint_weight)
	var stance := cycle * target_contact * (1.0 - 0.28 * _cut)
	# Steer ankles from the faster of the two velocity filters. The hips
	# retain their inertia while the next boot can catch a changed heading.
	var lead_dir := _motion_target / maxf(0.05, _speed_target)
	var travel_dir := direction.lerp(lead_dir, 0.34 * gait * flight)
	if _first_support >= 0 and (fposmod(phase, 0.5) > 0.42 or phase < old_phase or weight < 0.95 or speed < 0.5):
		_first_support = -1
	# Loading follows the duty cycle with a short delay so sudden speed
	# changes do not shift the entire hip wave in a single frame.
	var settle := 1.0-exp(-25.0*dt)
	_forward_load = lerpf(_forward_load, forward_run, settle)
	_load = lerpf(_load,flight,settle)
	_support = lerpf(_support,contact,settle)
	var beat := TAU*(phase-_support*0.5)
	pressure = cos(beat)*gait
	pulse = cos(beat*2.0)*gait
	step = cos(TAU*(phase+0.133))*gait
	# The free arm and the weapon have different filtering delays. Lead
	# the footfall so the visible hand passes the hip as the knees cross.
	# Quadrature lets shoulders, elbows and loaded hands share a step
	# without reversing at once. Both signals fade with forward travel.
	var arm_phase := TAU * (phase + 0.05 + 0.16 * _forward_load)
	arm_pump = direction.z * cos(arm_phase) * gait
	arm_lead = -direction.z * sin(arm_phase) * gait
	# Preserve the foot and arm timing without swinging the whole pelvis
	# through a second large arc while the runner is changing direction.
	drive = direction.z*step*(0.140+0.078*running)
	twist = -0.18*(1.0-gait)+drive-0.30*_turn*gait
	# Biomechanical Trendelenburg pelvis tilt: stance hip rises, swing hip drops (-Z roll at left mid-stance).
	bank = -(0.044+0.022*running)*pressure*(1.0-0.35*crouch)
	stride_pitch = (-0.028-0.022*running)*pulse*(1.0-0.55*crouch)
	# Walk uses inverted-pendulum high mid-stance (+pulse); Run/Sprint uses elastic spring-mass bounce (-pulse).
	var height := REST_HIPS.y-0.365*crouch-gait*(0.016*lateral+0.010*maxf(0.0,direction.z))
	height += (1.0-0.68*crouch)*(lerpf(-0.026,-0.049,_load)*gait+lerpf(0.018,-0.026,_load)*pulse)
	height += _forward_load * weight * (0.014 + 0.004 * pulse)
	var surge_z := 0.014*_load*sin(beat*2.0)*gait*(1.0-crouch)*(-direction.z)
	# Preserve the planted stride, mixing only the vertical beat and twist.
	var offset := capture.body_offset(dt, forward_run * (1.0 - _cut), phase, pulse, drive, running)
	height += offset.x
	twist += offset.y
	# Preserve the measured lead of the elbow over the shoulder. Blend
	# the wrist more lightly so a loaded hand still trails the upper arm.
	var elbow := capture.upper.z / 17.6
	arm_pump = lerpf(arm_pump, elbow, forward_run * (1.0 - _cut) * 0.38)
	var sway := lerpf(1., sprint.hips, sprint_weight)
	bank *= sway
	hips = Vector3(-pressure*lerpf(0.034,0.020,flight)*sway,height,0.044*crouch+surge_z)
	var hip_axis := Basis.from_euler(Vector3(-crouch*0.13+stride_pitch,twist,bank)).x
	for i in 2:
		var p := fposmod(phase+i*0.5,1.0)
		var touch := p<fposmod(old_phase+i*0.5,1.0)
		if touch and gait>0.55:
			landed = i
		var previous := ankles[i]
		_foot(i,travel_dir,p,stance,cycle-stance,crouch,flight)
		if _first_support >= 0 and i != _first_support:
			ankles[i].y += 0.048 * smoothstep(0.0,0.32,gait) * (1.0-smoothstep(0.32,0.76,gait))
		if _first_support >= 0 and _opening_age < START_BLEND:
			var start := smoothstep(0.0, START_BLEND, _opening_age + dt)
			ankles[i] = previous.lerp(ankles[i], start)
		var hip := hips+hip_axis*(2*i-1)*Plan.HIP
		_anchor(i,p,touch,previous-horizontal*dt,hip)
	_finish_step(dt, weight, crouch, direction)
	# A hard direction change can bring the swing foot through the planted
	# foot. Give a planted foot priority when opening up the stance.
	var flat_axis := Vector3(hip_axis.x,0,hip_axis.z).normalized()
	var separation := (ankles[1]-ankles[0]).dot(hip_axis)
	if separation<0.138:
		var flat_denom := maxf(0.25, flat_axis.dot(hip_axis))
		var push_dist := (0.138-separation)/flat_denom
		var left := smoothstep(-0.12,0.12,ankles[0].y-ankles[1].y)
		# Ease the clearance back to both feet through toe-off.
		var lock_l := _support_weight(phase)
		var lock_r := _support_weight(fposmod(phase + 0.5, 1.0))
		left = lerpf(left, 1.0 if lock_r > lock_l else 0.0, absf(lock_l - lock_r))
		ankles[0] -= flat_axis*push_dist*left
		ankles[1] += flat_axis*push_dist*(1.0-left)

func _support_weight(p: float) -> float:
	var swing := (p - contact) / (1.0 - contact)
	return 1.0 - smoothstep(0.0, 0.14, swing) + smoothstep(0.88, 1.0, swing)

# During the last half-step let the raised foot take the weight before
# the old support boot returns to the rest stance. Run on the decaying
# activity envelope, never delay an input or advance a separate clock.
func _finish_step(dt: float, weight: float, crouch: float, direction: Vector3) -> void:
	# Fade the last corrective step over a few frames when the player
	# re-accelerates halfway through planting the other foot.
	var braking := smoothstep(0.0, 0.12, _activity - _activity_target)
	braking *= smoothstep(0.60, 0.95, -direction.z)
	_settling = maxf(braking, _settling - dt * 21.0)
	var settling := _settling * weight * (1.0 - crouch)
	if _activity >= 0.96 or _activity < 0.01 or settling <= 0.0 or _first_support >= 0:
		_bracing_foot = -1
		_settling = 0.0
		return
	if _bracing_foot < 0:
		if _activity > 0.86 and weight > 0.95:
			_rest_sign = -1.0 if ankles[0].z > ankles[1].z else 1.0
		_bracing_foot = 0 if ankles[0].y <= ankles[1].y else 1
	var swing := 1 - _bracing_foot
	var set_down := settling * smoothstep(0.0, 0.6, 0.96 - _activity)
	var side := swing * 2.0 - 1.0
	var landing := _rest_ankle(side, 0.0) + (_motion_target * 0.048).limit_length(0.09)
	ankles[swing] = ankles[swing].lerp(landing, set_down)
	soles[swing] = soles[swing].slerp(Basis(Vector3.UP,-0.14*side),set_down)
	var step_up := (1.0 - smoothstep(0.405, 0.715, _activity)) * smoothstep(0.02, 0.405, _activity)
	ankles[_bracing_foot].y += 0.055 * step_up * settling

# Start matching ground velocity before heel strike. Ramp the correction
# limit with gait weight so the last few frames of a roll cannot snap a
# foot into a full running stride.
func support_shift(side: int, drift: Vector3, recovery: float) -> Vector3:
	var p := fposmod(phase + 0.5 * side + 0.085, 1.0) - 0.085
	var strike := smoothstep(-0.085, 0.023 * _rapid, p)
	# Short strides spend fewer ticks on the ground. Keep the boot
	# tracking through the ball of the foot before the heel swings away.
	var toe_delay := maxf(0., 1. - sprint.stance) * sprint_weight
	var release := smoothstep(0.43 + 0.22 * _rapid + toe_delay, 1.0 + toe_delay, p / contact)
	if side == _first_support:
		return (drift * (1.0 - release) * (1.0 - recovery) * grip).limit_length(0.042)
	var weight := smoothstep(0.76, 1.0, gait)
	var lock := strike * (1.0 - release) * weight * (1.0 - recovery) * grip
	return (drift * lock).limit_length(lerpf(0.013, 0.042, _rapid) * weight)

func _rate(speed: float) -> float:
	# Cycles per second. The same clock drives both legs, arms and footsteps.
	var walk := minf(speed*1.45,0.52+speed*0.27)
	var base := minf(walk,minf(1.10+speed*0.086,2.38))
	return base * lerpf(1., sprint.rate, _sprint_blend(speed))

# Cubic lift near either end of swing. Unit slope at the contact end,
# zero height and slope where it merges into the main ankle arc.
static func _edge_lift(progress: float, span: float) -> float:
	var fade := maxf(0.0, 1.0 - progress / span)
	return progress * fade * fade

func _rest_ankle(side: float, crouch: float) -> Vector3:
	return Vector3(side * (0.148 + 0.074 * crouch), Plan.ANKLE, side * 0.136 * _rest_sign)

func _foot(i: int, dir: Vector3, p: float, stance: float, travel: float, crouch: float, flight: float) -> void:
	var side := i*2.0-1.0
	var forward := -dir.z
	var lateral := absf(dir.x)
	# Athletic Warframe stride split: compact front strike under COM (~44%), powerful rear triple-extension push-off (~56%).
	var front := stance*(0.49-0.065*forward*flight+0.253*dir.x*side)
	var back := stance-front
	var loading := minf(1.0,p/contact)
	var reach := front-stance*loading
	var strike := lerpf(0.16,0.060,flight)*forward
	var push := -(0.22+0.22*flight+0.08*running)*forward
	var heel := 1.0-smoothstep(0.0,0.34,loading)
	var toe := smoothstep(0.46,1.0,loading)
	# Roll through the ball of the foot before the rear leg reaches full extension.
	toe = lerpf(toe, smoothstep(0.39,1.31,loading) / smoothstep(0.39,1.31,1.0), forward_run)
	var pitch := strike*heel+push*toe
	var roll := 0.08*heel-0.13*toe
	var rise := 0.0
	var sweep_z := 0.0
	if p>contact and travel>0.0001:
		var u := (p-contact)/(1.0-contact)
		# Match ground velocity at both ends of the swing. Limit the extra
		# reach beyond contact so the knee can stay soft during reversal.
		var kick := minf(travel*0.082,(0.114+0.016*forward+0.016*running)*(1.0-0.3*lateral))
		var lead := minf(travel*0.084,(0.088+0.020*flight+0.014*forward*running+.036*_rapid)*(1.0-0.17*lateral))
		kick *= 1.0 - 0.19 * forward_run
		lead *= 1.0 - 0.30 * forward_run
		var leave := 2.0*kick/travel
		var land := 1.0-2.0*lead/travel
		if u<leave:
			reach = -back-travel*u*(1.0-0.5*u/leave)
		elif u>land:
			reach = front+travel*(1.0-u)*(1.0-0.5*(1.0-u)/(1.0-land))
		else:
			reach = lerpf(-back-kick,front+lead,smoothstep(leave,land,u))
		# Two-phase athletic swing arc: high heel-to-glute fold (u~0.34) flowing into high front knee drive (u~0.72)
		var peak := 0.42-0.08*forward
		var arch := smoothstep(0.0,peak,u)*(1.0-smoothstep(peak,1.0,u))
		var lift := 0.072+flight*0.126+running*0.155
		rise = arch*lift*(1.0-0.56*crouch)*(1.0-0.46*lateral-0.28*maxf(0.0,-forward))
		# Shift some of the front knee lift into the two transitions. The
		# heel keeps rising through toe-off and descends into the next step.
		var knee_drive := smoothstep(0.46,0.74,u)*(1.0-smoothstep(0.76,0.98,u))
		var drive_height := (0.064 + 0.052 * running + 0.020 * _rapid) * (1.0 - 0.55 * crouch) * (1.0 - 0.50 * lateral)
		rise += maxf(0.0, flight * drive_height - 0.078 * forward_run) * knee_drive
		var heel_roll := _edge_lift(u, 0.17)
		var sweep := _edge_lift(1.0 - u, 0.21)
		rise += forward_run * (1.54 * heel_roll + 1.48 * sweep)
		var recovery := smoothstep(0.28,0.82,u)
		roll = lerpf(-0.11,0.07,recovery)
		# Crisp plantarflexion through heel-fold -> dorsiflexion cocking foot ready to paw ground
		pitch = lerpf(push,strike,recovery) - 4.8 * forward_run * heel_roll
		pitch -= (0.18 + 0.38 * running) * arch * (1.0 - 0.70 * lateral)
		pitch += 0.16 * flight * knee_drive * forward
		var arc := capture.swing(u, running, dir.z * reach, rise, pitch)
		sweep_z = arc.x
		rise = arc.y
		pitch = arc.z
		# Fade extra reach before touchdown to preserve heel-strike velocity.
		var arc_weight := sprint_weight * smoothstep(0.,.19,u) * (1.-smoothstep(.74,1.,u))
		sweep_z += (dir.z*reach+sweep_z) * (sprint.swing-1.) * arc_weight
		rise *= lerpf(1., sprint.heel, arc_weight)
	if i == _first_support:
		# Accelerating sideways or backwards reaches full extension before
		# normal toe-off. Pick the boot up early to clear the turn.
		var pivot := (1.0 - smoothstep(0.2, 0.9, forward)) * smoothstep(0.18, 0.8, gait)
		rise += 0.072 * pivot * (1.0 - smoothstep(0.2, 0.42, p))
	pitch *= gait*(1.0-0.55*crouch)
	roll *= dir.x*gait
	var ankle := _rest_ankle(side, crouch)
	var spread := 0.090+(0.105-0.010*flight-0.036*_cut)*lateral+0.075*crouch
	var target := Vector3(side*spread,Plan.ANKLE+rise,side*0.116*_turn)+dir*reach
	target.z += sweep_z
	ankle = ankle.lerp(target,gait)
	# Lift the ankle around the heel or the toe to keep the sole above ground.
	ankle.y += Capture.sole_lift(pitch)
	ankle.y += 0.061*absf(sin(roll))
	ankles[i] = ankle
	# Keep toes tracking cleanly forward when running instead of duck-footed outward splay.
	var yaw := -side*(0.14+0.30*crouch-0.125*gait)-0.44*_turn*gait
	soles[i] = Basis.from_euler(Vector3(pitch,yaw,roll))

# A planted ankle follows actual displacement during acceleration. Keep the
# adjustment through toe-off, then release it during the recovery swing.
func _anchor(i: int, p: float, touch: bool, target: Vector3, hip: Vector3) -> void:
	var starting := i == _first_support and p <= contact
	var approach := smoothstep(0.946, 1.0, p) * _cut
	if approach > 0.0 or (touch and _cut > 0.0):
		var correction := target - ankles[i]
		correction.y = 0.0
		_offset[i] = correction.limit_length(0.31) * (_cut if touch else approach)
	elif touch or (gait < 0.01 and not starting):
		_offset[i] = Vector3.ZERO
	elif _planted[i] and p<=contact:
		var delta := target-ankles[i]
		delta.y = 0.0
		_offset[i] = delta.limit_length(0.30 if starting else lerpf(0.132, 0.31, _cut)*smoothstep(0.30,0.80,gait))
	_planted[i] = starting or (p<=contact and gait>0.30)
	var span := 0.245 if _first_support >= 0 else lerpf(0.5, 0.27, _cut)
	var release := smoothstep(0.0, span, (p - contact) / (1.0 - contact)) if approach <= 0.0 else 0.0
	if release >= 1.0:
		_offset[i] = Vector3.ZERO
	var amount := 1.0 if starting else (1.0-release)*smoothstep(0.0,0.5,gait)
	if p > contact or (amount > 0.0 and _offset[i].length_squared() > 0.00000001):
		# Reserve some knee bend. A long stride must not pull the foot off
		# the floor when both joints hit the IK reach limit.
		var to_ankle := ankles[i]+_offset[i]*amount-hip
		var radius := Plan.THIGH+Plan.CALF-0.006
		if to_ankle.length_squared() <= radius * radius:
			ankles[i] += _offset[i] * amount
			return
		var flat := Vector3(to_ankle.x,0,to_ankle.z)
		var limit := sqrt(maxf(0.0,radius*radius-to_ankle.y*to_ankle.y))
		ankles[i] = hip+flat.limit_length(limit)+Vector3.UP*to_ankle.y
