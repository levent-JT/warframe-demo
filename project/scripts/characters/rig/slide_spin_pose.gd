extends RefCounted

# One runner's visual rotation. The attack clock belongs to MeleeCombat.
# A second spin can begin before the first finishes, with no "NONE" tick.
var yaw := 0.
var rate := 0.
var load_weight := 0.
var reach := 0.
var follow := 0.
var tuck := 0.
var push := 0.
var catch := 0.
var gaze := 0.
var strength: float:
	get: return minf(1.,load_weight+reach+follow)
var _phase := -1.
var _start := 0.
var _distance := 0.
var _speed := 0.
var _release := 0.
var _duration := 0.
var _entry := Vector4.ZERO
var _body_entry := Vector3.ZERO

func _begin(end: float) -> void:
	_start = yaw
	_distance = end - yaw
	_speed = rate
	_entry = Vector4(load_weight,reach,follow,tuck)
	_body_entry = Vector3(push,catch,gaze)

func _turn(t: float, period: float) -> void:
	# Cubic Hermite with zero speed at the catch. Avoid overshooting
	# the catch if the outgoing attack was very close to its last frame.
	var speed := _speed
	if _distance*speed > 0.:
		speed = signf(speed)*minf(absf(speed),2.9*absf(_distance)/period)
	var rest := 1.-t
	yaw = _start + _distance*smoothstep(0.,1.,t) + speed*period*t*rest*rest
	rate = 6.*_distance*t*rest/period + speed*rest*(1.-3.*t)

func _blend(target: Vector4, body: Vector3, weight: float) -> void:
	var pose := _entry.lerp(target,weight)
	load_weight = pose.x
	reach = pose.y
	follow = pose.z
	tuck = pose.w
	var transfer := _body_entry.lerp(body,weight)
	push = transfer.x
	catch = transfer.y
	gaze = transfer.z

# Shift onto the rear foot before opening the arms. On a re-tap the
# foot is already supporting a turn, so keep the knee folded through it.
func _strike(t: float, elapsed: float, contact: float, period: float) -> void:
	var load_end := maxf(.13,contact*.46)
	var wind := smoothstep(0.,load_end,t)*(1.-smoothstep(load_end,contact+.04,t))
	var drive := smoothstep(.01,contact*.86,t)*(1.-smoothstep(contact+.04,.73,t))
	var extend := smoothstep(load_end,contact,t)*(1.-smoothstep(.53,.91,t))
	var finish := smoothstep(contact,.66,t)*(1.-smoothstep(.66,.97,t))
	var land := smoothstep(.48,.79,t)*(1.-smoothstep(.79,1.,t))
	var spot := smoothstep(.10,.40,t)*(1.-smoothstep(.50,.85,t))
	var legs := smoothstep(.01,.365,t)*(1.-smoothstep(.57,.985,t))
	var moving := clampf(_speed*period/TAU,0.,1.)
	var carry := moving*(1.-smoothstep(.04,.36,t))
	legs += (1.-legs)*_entry.w*carry
	extend += (1.-extend)*_entry.y*carry
	finish += (1.-finish)*_entry.z*carry
	wind *= 1.-.75*carry
	var restarting := not (_entry.is_zero_approx() and _body_entry.is_zero_approx())
	var blend := smoothstep(0.,minf(.098,period*contact),elapsed) if restarting else 1.
	_blend(Vector4(wind,extend,finish,legs),Vector3(drive,land,spot),blend)

func advance(active: bool, elapsed: float, period: float, contact: float, dt: float) -> void:
	if active:
		var t := clampf(elapsed/period,0.,1.)
		if _phase < 0. or t < _phase:
			# Include the turn already in flight. At the earliest combo
			# gate the pelvis is just short of half a turn. Braking to
			# the first heading there makes the shoulders reverse.
			var coast := clampf(rate*period*.125,0.,PI*.5)
			yaw = wrapf(yaw+coast,-PI,PI)-coast
			_begin(TAU)
			_release = 0.
		_phase = t
		_turn(t,period)
		_strike(t,elapsed,contact,period)
		return
	if _phase >= 0.:
		_phase = -1.
		# On a cancel, brake back to the start or carry the remaining
		# momentum forward. Keep the pelvis and shoulders on the same arc.
		_begin(roundf((yaw+rate*.029)/TAU)*TAU)
		_duration = clampf(absf(_distance)*.048,.081,.169)
		_release = _duration
	if _release <= 0.: return
	_release = maxf(0.,_release-dt)
	var t := 1.-_release/_duration
	_turn(t,_duration)
	_blend(Vector4.ZERO,Vector3.ZERO,smoothstep(0.,minf(.103,_duration),_duration-_release))
	if _release == 0.:
		yaw = 0.
		rate = 0.
