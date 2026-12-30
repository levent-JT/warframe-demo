extends RefCounted

# Continue an interrupted somersault in cycle space. The same phase drives
# rotation, tuck and centre of mass. Gameplay never waits here.
var _from := 0.0
var _to := 0.0
var _rate := 0.0
var _age := 0.0
var _duration := 0.0

func reset() -> void:
	_duration = 0.0

func active() -> bool:
	return _age < _duration

func start(phase: float, period: float) -> void:
	_from = clampf(phase, 0.0, 1.0)
	_rate = 1.0 / maxf(period, 0.01)
	# Finish the turn if momentum would carry us past the apex.
	_to = 1.0 if _from + 0.042 * _rate >= 0.5 else 0.0
	_duration = clampf(absf(_to - _from) * period * 0.88, 0.055, 0.205)
	if _to == 0.0:
		_duration = maxf(0.10, _from * period * 1.30)
		_rate = minf(_rate, 1.6 * _from / _duration)
	_age = 0.0

func advance(dt: float) -> float:
	_age += dt
	if not active(): return 0.0
	var t := _age / _duration
	if _to > _from:
		# The rotation curve already eases out at phase 1.
		var first := minf(_rate * _duration, 1.5 * (_to - _from))
		return _from + t * lerpf(first, _to - _from, t)
	# Hermite recovery retains the incoming angular velocity, then brakes.
	return _from * (1.0 - smoothstep(0.0, 1.0, t)) + _rate * _duration * t * (1.0 - t) * (1.0 - t)
