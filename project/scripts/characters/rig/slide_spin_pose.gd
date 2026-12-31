extends RefCounted

# One runner's visual rotation. The attack clock belongs to MeleeCombat.
# A second spin can begin before the first finishes, with no "NONE" tick.
var yaw := 0.
var rate := 0.
var load_weight := 0.
var reach := 0.
var follow := 0.
var tuck := 0.
var strength: float:
	get: return minf(1.,load_weight+reach+follow)
var _phase := -1.
var _start := 0.
var _distance := 0.
var _speed := 0.
var _release := 0.
var _duration := 0.
var _entry := Vector4.ZERO

func _begin(end: float) -> void:
	_start = yaw
	_distance = end - yaw
	_speed = rate
	_entry = Vector4(load_weight,reach,follow,tuck)

func _turn(t: float, period: float) -> void:
	# Cubic Hermite with zero speed at the catch. Avoid overshooting
	# the catch if the outgoing attack was very close to its last frame.
	var speed := _speed
	if _distance*speed > 0.:
		speed = signf(speed)*minf(absf(speed),2.9*absf(_distance)/period)
	var rest := 1.-t
	yaw = _start + _distance*smoothstep(0.,1.,t) + speed*period*t*rest*rest
	rate = 6.*_distance*t*rest/period + speed*rest*(1.-3.*t)

func _blend(target: Vector4, weight: float) -> void:
	var pose := _entry.lerp(target,weight)
	load_weight = pose.x
	reach = pose.y
	follow = pose.z
	tuck = pose.w

func advance(active: bool, elapsed: float, period: float, contact: float, dt: float) -> void:
	if active:
		var t := clampf(elapsed/period,0.,1.)
		if _phase < 0. or t < _phase:
			# Continue past the next forward heading on a late re-tap.
			# On an early re-tap, share the outgoing turn instead of
			# accelerating through nearly two full revolutions.
			yaw = wrapf(yaw,-PI,PI)
			_begin(TAU)
			_release = 0.
		_phase = t
		_turn(t,period)
		var load_end := contact*.48
		var wind := smoothstep(0.,load_end,t)*(1.-smoothstep(load_end,contact,t))
		var extend := smoothstep(load_end,contact,t)*(1.-smoothstep(.58,.94,t))
		var finish := smoothstep(contact,.65,t)*(1.-smoothstep(.69,.98,t))
		var legs := smoothstep(.02,.43,t)*(1.-smoothstep(.55,.97,t))
		_blend(Vector4(wind,extend,finish,legs),smoothstep(0.,minf(.085,period*contact),elapsed))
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
	_blend(Vector4.ZERO,smoothstep(0.,.085,_duration-_release) if _release>0. else 1.)
	if _release == 0.:
		yaw = 0.
		rate = 0.
