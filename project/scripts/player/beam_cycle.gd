extends RefCounted

# One committed shot. Pulse times are indexed from zero over [0, duration).
# The endpoint is reserved for the final discharge, even on a long frame.
var active := false
var _elapsed := 0.0
var _duration := 0.0
var _hz := 0.0
var _damage := 0.0
var _next := 0

func start(stats: Dictionary) -> void:
	_elapsed = 0.0
	_next = 0
	_duration = stats.beam_duration
	_hz = stats.beam_hz
	_damage = stats.beam_damage
	active = true

func progress() -> float:
	return _elapsed / _duration if active else 0.0

func advance(dt: float, solver: BallisticsSolver, gun: String) -> void:
	_elapsed = minf(_duration, _elapsed + dt)
	var sampled := false
	while active and _next / _hz < _duration - 1e-8 and _next / _hz <= _elapsed + 1e-8:
		_next += 1
		solver.trace_beam(gun, _damage, progress())
		sampled = true
	if not active:
		return
	if _elapsed >= _duration - 1e-8:
		active = false
		solver.fire_discharge(gun)
	elif not sampled:
		# Track the live aim between damage ticks without extra hits or tracers.
		solver.trace_beam(gun, 0.0, progress())
