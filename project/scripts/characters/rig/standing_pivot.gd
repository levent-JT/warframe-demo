extends RefCounted

var bias := 0.0
var twist := 0.0

var _heel_angle := Vector2.ZERO
var _heel_lift := Vector2.ZERO
var _pivot_foot := -1
var _pivot_time := 0.0
var _pivot_duration := 0.0
var _pivot_sweep := 0.0

# Keep the standing foot in its old world heading while the torso turns.
# Step the opposite foot forward into the turn, transferring weight laterally.
# Small changes of aim only turn the upper body and need no corrective shuffle.
func advance(dt: float, delta: float, standing: bool, crouch: float,
		ankles: Array[Vector3], soles: Array[Basis]) -> void:
	bias = 0.0
	twist = 0.0
	if not standing:
		_pivot_foot = -1
		_heel_angle *= exp(-24.0 * dt)
		_heel_lift *= exp(-30.0 * dt)
		if _heel_angle.length_squared() < 0.000001 and _heel_lift.length_squared() < 0.000001:
			return
	else:
		_heel_angle -= Vector2.ONE * delta
		if _pivot_foot < 0:
			var larger := 0 if absf(_heel_angle.x) > absf(_heel_angle.y) else 1
			if absf(_heel_angle[larger]) > 0.25:
				var rate := clampf(delta / maxf(0.001, dt), -4.0, 4.0)
				_pivot_foot = larger
				_pivot_time = 0.0
				_pivot_duration = lerpf(0.20, 0.14, smoothstep(0.5, 3.0, absf(rate)))
				_pivot_sweep = rate * (_pivot_duration + 0.042) - _heel_angle[larger]
		if _pivot_foot >= 0:
			var old := _pivot_time
			_pivot_time = minf(1.0, old + dt / _pivot_duration)
			var progress := smoothstep(0.12, 0.88, _pivot_time) - smoothstep(0.12, 0.88, old)
			_heel_angle[_pivot_foot] += _pivot_sweep * progress
			var lift := sin(PI * _pivot_time)
			_heel_lift[_pivot_foot] = lift * lift
			if _pivot_time >= 1.0:
				_pivot_foot = -1
		_heel_angle = _heel_angle.clamp(Vector2(-0.72, -0.72), Vector2(0.72, 0.72))
	bias = _heel_lift.x - _heel_lift.y
	twist = (_heel_angle.x + _heel_angle.y) * 0.24
	for i in 2:
		var turn := Basis(Vector3.UP, _heel_angle[i])
		var lift := _heel_lift[i]
		var toe := turn * ankles[i]
		var side := i * 2.0 - 1.0
		toe.x = side * maxf(0.082 + 0.028 * crouch, side * toe.x)
		toe.y += lift * (0.067 - 0.024 * crouch)
		ankles[i] = toe
		soles[i] = turn * soles[i] * Basis(Vector3.RIGHT, -0.15 * lift)
