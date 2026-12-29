extends RefCounted

# Distances in metres in the character's yaw frame. Each cycle is two steps.
const Plan = preload("res://scripts/characters/body_plan.gd")
const REST_HIPS := Vector3(0,0.928,0)
const MAX_SPEED := 14.6

var landed := -1 # Left / right touchdown this frame, or -1 when silent.
var phase := 0.0
var contact := 0.55
var gait := 0.0
var grip := 0.0 # Final ankle correction fades as travel exceeds a natural stride.
var running := 0.0
var step := 0.0
var pressure := 0.0
var pulse := 0.0
var arm_pump := 0.0
var stride_pitch := 0.0
var hips := REST_HIPS
var twist := -0.21
var drive := 0.0
var bank := 0.0
var ankles: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var soles: Array[Basis] = [Basis.IDENTITY,Basis.IDENTITY]

var _rapid := 0.0
var _heel_angle := Vector2.ZERO
var _heel_lift := Vector2.ZERO
var _pivot_foot := -1
var _pivot_time := 0.0
var _pivot_duration := 0.0
var _pivot_sweep := 0.0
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

func advance(dt: float, local_velocity: Vector3, weight: float, crouch: float) -> void:
	landed = -1
	var old_phase := phase
	var horizontal := Vector3(local_velocity.x,0,local_velocity.z)
	var actual := horizontal.length()
	horizontal = horizontal.limit_length(MAX_SPEED)
	# Two matched low-pass stages integrate starts and changes in direction
	# without a velocity discontinuity. Use the exact constant-input solution.
	var speed := minf(actual,MAX_SPEED)
	grip = 1.-smoothstep(MAX_SPEED,MAX_SPEED+.45,actual)
	var activity := smoothstep(0.02,0.78,speed)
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
	for j in count:
		var old_speed := _speed
		_speed = lerpf(_speed,speed,1.0-residual)+(_speed_target-speed)*(slice*30.0*residual)
		_speed_target = lerpf(_speed_target,speed,1.0-residual)
		phase = fposmod(phase+0.5*slice*(_rate(old_speed)+_rate(_speed)),1.0)
	var direction := _motion/maxf(0.05,_speed)
	gait = _activity*weight
	_rapid = smoothstep(11.,MAX_SPEED,_speed)*smoothstep(.70,1.,gait)
	running = smoothstep(2.0,8.6,_speed)
	var flight := smoothstep(1.3,3.9,_speed)
	var lateral := absf(direction.x)
	var cadence := _rate(_speed)
	_turn = -direction.x*direction.z*1.45
	var cycle := _speed/maxf(0.001,cadence)
	var stride_distance := (0.625+0.065*running)*(1.0-0.42*lateral-0.19*crouch-0.16*maxf(0.0,direction.z))
	var target_contact := minf(0.57,stride_distance/maxf(cycle,0.001))
	# During braking the planted section grows. It must not overtake the
	# advancing foot and rewind the swing as the runner settles.
	contact = minf(target_contact,contact+0.74*cadence*dt) if gait>0.01 else target_contact
	var stance := cycle*target_contact
	# Loading follows the duty cycle with a short delay so sudden speed
	# changes do not shift the entire hip wave in a single frame.
	var settle := 1.0-exp(-25.0*dt)
	_load = lerpf(_load,flight,settle)
	_support = lerpf(_support,contact,settle)
	var beat := TAU*(phase-_support*0.5)
	pressure = cos(beat)*gait
	pulse = cos(beat*2.0)*gait
	step = cos(TAU*(phase+0.133))*gait
	# Contralateral arm-drive wave (+1 when right leg & left shoulder drive forward, -1 on left leg forward)
	arm_pump = direction.z*cos(TAU*(phase+0.05))*gait
	drive = direction.z*step*(0.145+0.088*running)
	twist = -0.21*(1.0-gait)+drive-0.50*_turn*gait
	bank = (0.044+0.020*running)*pressure
	stride_pitch = (-0.028-0.022*running)*pulse*(1.0-0.55*crouch)
	# Buoyant athletic pelvis height during run/sprint with exact walk-speed clearance (zero overextension).
	var height := REST_HIPS.y-0.368*crouch-gait*(0.016*lateral+0.008*maxf(0.0,direction.z))
	height += (1.0-0.65*crouch)*(lerpf(-0.028,-0.042,_load)*gait+lerpf(0.019,-0.028,_load)*pulse)
	var surge_z := 0.014*_load*sin(beat*2.0)*gait*(1.0-crouch)*(-direction.z)
	hips = Vector3(-pressure*lerpf(0.036,0.024,flight),height,0.046*crouch+surge_z)
	var axis := Basis.from_euler(Vector3(-crouch*0.13+stride_pitch,twist,bank)).x
	for i in 2:
		var p := fposmod(phase+i*0.5,1.0)
		var touch := p<fposmod(old_phase+i*0.5,1.0)
		if touch and gait>0.55:
			landed = i
		var previous := ankles[i]
		_foot(i,direction,p,stance,cycle-stance,crouch,flight)
		var hip := hips+axis*(2*i-1)*Plan.HIP
		_anchor(i,p,touch,previous-horizontal*dt,hip)
	# A hard direction change can bring the swing foot through the planted
	# foot. Give the recovery leg the larger share of the separation.
	axis = Vector3(axis.x,0,axis.z).normalized()
	var separation := (ankles[1]-ankles[0]).dot(axis)
	if separation<0.135:
		var left := smoothstep(-0.12,0.12,ankles[0].y-ankles[1].y)
		ankles[0] -= axis*(0.135-separation)*left
		ankles[1] += axis*(0.135-separation)*(1.0-left)

func _rate(speed: float) -> float:
	var walk := minf(speed*1.65,0.62+speed*0.42)
	return minf(walk,minf(1.0+speed*0.15,2.78))

func _foot(i: int, dir: Vector3, p: float, stance: float, travel: float, crouch: float, flight: float) -> void:
	var side := i*2.0-1.0
	var forward := -dir.z
	var lateral := absf(dir.x)
	# Balanced athletic front/back stride scissor with crisp forward knee-drive reach.
	var front := stance*(0.50-0.065*forward*flight+0.253*dir.x*side)
	var back := stance-front
	var loading := minf(1.0,p/contact)
	var reach := front-stance*loading
	var strike := lerpf(0.14,0.045,flight)*forward
	var push := -(0.18+0.15*flight)*forward
	var heel := 1.0-smoothstep(0.0,0.35,loading)
	var toe := smoothstep(0.48,1.0,loading)
	var pitch := strike*heel+push*toe
	var roll := 0.08*heel-0.13*toe
	var rise := 0.0
	if p>contact and travel>0.0001:
		var u := (p-contact)/(1.0-contact)
		# Match the -velocity tangent on both sides of ground contact. Compact toe-off
		# avoids donkey-kicking behind the glutes and drives the knee cleanly forward.
		var kick := minf(travel*0.085,(0.118+0.016*forward)*(1.0-0.68*lateral))
		# Start drawing the fast foot back before it meets the ground.
		var lead := minf(travel*0.082,(0.090+0.016*flight+0.006*forward*flight+.072*_rapid)*(1.0-0.66*lateral))
		var leave := 2.0*kick/travel
		var land := 1.0-2.0*lead/travel
		if u<leave:
			reach = -back-travel*u*(1.0-0.5*u/leave)
		elif u>land:
			reach = front+travel*(1.0-u)*(1.0-0.5*(1.0-u)/(1.0-land))
		else:
			reach = lerpf(-back-kick,front+lead,smoothstep(leave,land,u))
		var peak := 0.45-0.10*forward
		var arch := smoothstep(0.0,peak,u)*(1.0-smoothstep(peak,1.0,u))
		var lift := 0.070+flight*0.112+running*0.105
		rise = arch*lift*(1.0-0.52*crouch)*(1.0-0.48*lateral-0.30*maxf(0.0,-forward))
		# Keep the heel clear during terminal swing until the ankle is
		# moving backwards at travel speed. Then transfer weight to the sole.
		rise += flight*(.044+.024*_rapid)*smoothstep(0.69,0.91,u)*(1.0-smoothstep(0.92,1.0,u))
		var recovery := smoothstep(0.32,0.84,u)
		roll = lerpf(-0.11,0.07,recovery)
		pitch = lerpf(push,strike,recovery)-(0.15+0.34*running)*arch*(1.0-0.70*lateral)
	pitch *= gait*(1.0-0.55*crouch)
	roll *= dir.x*gait
	var ankle := Vector3(side*(0.148+0.074*crouch),Plan.ANKLE,side*0.136)
	var spread := 0.089+(0.105-0.008*flight)*lateral+0.075*crouch
	var target := Vector3(side*spread,Plan.ANKLE+rise,side*0.116*_turn)+dir*reach
	ankle = ankle.lerp(target,gait)
	# Lift the ankle around the heel or the toe to keep the sole above ground.
	ankle.y += maxf(0.0,0.09*(cos(pitch)-1.0)+maxf(0.068*sin(pitch),-0.191*sin(pitch)))
	ankle.y += 0.061*absf(sin(roll))
	ankles[i] = ankle
	# Keep toes tracking cleanly forward when running instead of duck-footed outward splay.
	var yaw := -side*(0.15+0.31*crouch-0.135*gait)-0.44*_turn*gait
	soles[i] = Basis.from_euler(Vector3(pitch,yaw,roll))

# A planted ankle follows actual displacement during acceleration. Keep the
# adjustment through toe-off, then release it during the recovery swing.
func _anchor(i: int, p: float, touch: bool, target: Vector3, hip: Vector3) -> void:
	if touch or gait<0.01:
		_offset[i] = Vector3.ZERO
	elif _planted[i] and p<=contact:
		var delta := target-ankles[i]
		delta.y = 0.0
		_offset[i] = delta.limit_length(0.132*smoothstep(0.30,0.80,gait))
	_planted[i] = p<=contact and gait>0.30
	var release := smoothstep(0.0,0.5,(p-contact)/(1.0-contact))
	var amount := (1.0-release)*smoothstep(0.0,0.5,gait)
	if amount>0.0 and _offset[i].length_squared()>0.00000001:
		# Reserve some knee bend. A long stride must not pull the foot off
		# the floor when both joints hit the IK reach limit.
		var to_ankle := ankles[i]+_offset[i]*amount-hip
		var radius := Plan.THIGH+Plan.CALF-0.006
		var flat := Vector3(to_ankle.x,0,to_ankle.z)
		var limit := sqrt(maxf(0.0,radius*radius-to_ankle.y*to_ankle.y))
		ankles[i] = hip+flat.limit_length(limit)+Vector3.UP*to_ankle.y

# Keep the standing foot in its old world heading while the torso turns.
# Step the opposite foot forward into the turn, transferring weight laterally.
# Small changes of aim only turn the upper body and need no corrective shuffle.
func _pivot(dt: float,delta: float,weight: float,crouch: float) -> void:
	var standing := _speed<.12 and weight>.94 and gait<.04
	if not standing:
		_pivot_foot = -1
		_heel_angle *= exp(-24.*dt)
		_heel_lift *= exp(-30.*dt)
		if _heel_angle.length_squared()<.000001 and _heel_lift.length_squared()<.000001:
			return
	else:
		_heel_angle -= Vector2.ONE*delta
		if _pivot_foot<0:
			var larger := 0 if absf(_heel_angle.x)>absf(_heel_angle.y) else 1
			var rate := clampf(delta/maxf(.001,dt),-4.,4.)
			if absf(_heel_angle[larger])>.25:
				_pivot_foot = larger
				_pivot_time = 0.
				_pivot_duration = lerpf(.20,.14,smoothstep(.5,3.,absf(rate)))
				_pivot_sweep = rate*(_pivot_duration+.042)-_heel_angle[larger]
		if _pivot_foot>=0:
			var old := _pivot_time
			_pivot_time = minf(1.,old+dt/_pivot_duration)
			var progress := smoothstep(.12,.88,_pivot_time)-smoothstep(.12,.88,old)
			_heel_angle[_pivot_foot] += _pivot_sweep*progress
			var lift := sin(PI*_pivot_time)
			_heel_lift[_pivot_foot] = lift*lift
			if _pivot_time>=1.: _pivot_foot = -1
		_heel_angle = _heel_angle.clamp(Vector2(-.72,-.72),Vector2(.72,.72))
	var bias := _heel_lift.x-_heel_lift.y
	hips.x += bias*.022
	hips.y -= .014*absf(bias)
	bank += bias*.03
	twist += (_heel_angle.x+_heel_angle.y)*.24
	for i in 2:
		var turn := Basis(Vector3.UP,_heel_angle[i])
		var lift := _heel_lift[i]
		var toe := turn*ankles[i]
		var s := i*2.-1.
		toe.x = s*maxf(.082+.028*crouch,s*toe.x)
		toe.y += lift*(.067-.024*crouch)
		ankles[i] = toe
		soles[i] = turn*soles[i]*Basis(Vector3.RIGHT,-.15*lift)
