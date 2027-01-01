extends RefCounted

# Adapted from Open Motion Project, ACCAD / The Ohio State University.
# https://accad.osu.edu/research/motion-lab/mocap-system-and-data
# CC BY 3.0 https://creativecommons.org/licenses/by/3.0/
# Female1 C03, 30 Hz. Forward kinematics in the travel frame, averaged
# with the opposite leg half a cycle later. No root translation is played.
# Ankle travel (cm), lift above stance (cm), sagittal sole pitch (degrees).
const RUN := [
	Vector3(18.6, 0.0, 1.7),
	Vector3(5.3, 0.0, -0.7),
	Vector3(-7.4, 0.0, -0.8),
	Vector3(-21.2, 0.2, -5.2),
	Vector3(-34.5, 2.9, -18.5),
	Vector3(-44.2, 8.2, -43.5),
	Vector3(-53.4, 16.9, -50.7),
	Vector3(-60.7, 26.8, -60.3),
	Vector3(-64.3, 37.2, -72.6),
	Vector3(-63.0, 46.6, -86.9),
	Vector3(-56.4, 53.5, -100.2),
	Vector3(-46.0, 52.8, -110.4),
	Vector3(-32.3, 53.0, -112.8),
	Vector3(-19.2, 50.1, -99.2),
	Vector3(-10.6, 44.0, -72.4),
	Vector3(-2.0, 35.0, -43.1),
	Vector3(8.9, 26.6, -16.0),
	Vector3(20.2, 19.7, 3.7),
	Vector3(30.2, 14.4, 14.8),
	Vector3(36.2, 10.3, 24.8),
	Vector3(35.7, 7.0, 27.8),
	Vector3(28.8, 2.8, 21.2),
]
# Vertical displacement (cm) and pelvis yaw (degrees), one mirrored step.
const PELVIS := [
	Vector2(-1.0, 9.5),
	Vector2(-2.9, 14.1),
	Vector2(-2.8, 18.2),
	Vector2(-2.8, 18.6),
	Vector2(-0.8, 15.4),
	Vector2(1.5, 12.7),
	Vector2(3.0, 9.5),
	Vector2(2.8, 6.6),
	Vector2(2.1, 4.0),
	Vector2(1.5, 0.8),
	Vector2(0.3, -3.2),
]
# C03, same left touchdown as RUN. Shoulder line yaw and bank (deg),
# elbow fore-aft excursion from its shoulder (cm), spine pitch (deg).
# Average the opposing limbs and mirror only the asymmetric channels.
const UPPER := [
	Vector4(33.4, 12.4, -8.1, 4.4),
	Vector4(26.5, 12.2, -0.2, 4.9),
	Vector4(17.3, 11.7, 8.2, 7.6),
	Vector4(3.4, 9.4, 13.4, 9.3),
	Vector4(-11.9, 6, 15.7, 9.2),
	Vector4(-25, 2, 16.6, 8.4),
	Vector4(-32.8, -1.6, 17.3, 8.1),
	Vector4(-36.9, -3.7, 17.6, 7.4),
	Vector4(-39.3, -5.3, 17.2, 5.5),
	Vector4(-39.2, -6.5, 16.3, 3.7),
	Vector4(-36, -7.9, 14.3, 2.5),
]
# C11, C13 and C17. Vertical drop (cm) for 90, 135 and 180 degree cuts.
# Smoothed around the braking step, resampled on a common time axis.
const DROP := [
	Vector3(0.0, 0.0, 0.0),
	Vector3(0.6, 1.5, 3.4),
	Vector3(0.0, 0.0, 2.2),
	Vector3(0.0, 3.6, 5.9),
	Vector3(1.4, 10.1, 16.0),
	Vector3(6.4, 11.9, 24.3),
	Vector3(8.5, 9.5, 27.5),
	Vector3(3.7, 7.6, 21.5),
	Vector3(3.0, 7.7, 12.1),
	Vector3(5.2, 7.1, 6.9),
	Vector3(6.2, 7.6, 4.6),
	Vector3(3.7, 6.0, 4.2),
	Vector3(0.0, 0.0, 0.0),
]

var upper := Vector4.ZERO
var _weight := 0.0
var _swept := 0.0
var _last_load := Vector2.ZERO
var _load := Vector2.ZERO
var _progress := 1.0
var _angle := 0.0
var _direction := 0.0
var _depth := 0.0
var _armed := true

# Fade into the arc only after a stable heading. Preserve the swing
# briefly while the direction filters catch up during a cut.
func body_offset(dt: float, forward: float, phase: float, pulse: float, drive: float, running: float) -> Vector2:
	_weight = lerpf(_weight, forward, 1.0 - exp(-18.0 * dt))
	if _weight < 0.001:
		upper = Vector4.ZERO
		return Vector2.ZERO
	upper = _upper_body(phase)
	var body := _pelvis(phase)
	# Remove the existing pulse and twist in proportion to the blend.
	var lift := (body.x * 0.01 + 0.022 * pulse) * 0.45 + 0.009 * running
	return Vector2(lift, (deg_to_rad(body.y) - drive) * 0.33) * _weight

static func sole_lift(pitch: float) -> float:
	return maxf(0.0, 0.09 * (cos(pitch) - 1.0) + maxf(0.068 * sin(pitch), -0.191 * sin(pitch)))

# Return the fore-aft correction, unrolled height and pitch. Keep the
# analytic take-off and landing velocities at both ends of the swing.
func swing(u: float, running: float, z: float, rise: float, pitch: float) -> Vector3:
	if _weight < 0.001:
		return Vector3(0.0, rise, pitch)
	var arc := _ankle(u)
	var mix := smoothstep(0.0, 0.145, u) * (1.0 - smoothstep(0.76, 1.0, u))
	mix *= _weight * (0.50 + 0.33 * running)
	# Scale forward reach for the longer rig legs. Preserve heel clearance
	# without adding the captured foot roll twice on the way to ground IK.
	var dz := (-z - arc.x * 0.0109) * mix
	pitch = lerpf(pitch, deg_to_rad(clampf(arc.z, -88.0, 24.0)), mix * 0.70)
	rise = lerpf(rise, maxf(0.0, arc.y * 0.0096 - sole_lift(pitch)), mix)
	return Vector3(dz, rise, pitch)

# Sample a closed cycle with matching velocity through the loop seam.
static func _ankle(u: float) -> Vector3:
	# The first five source frames are stance. Leave them to ground IK.
	var frame := 5.0 + u * (RUN.size() - 5)
	var i := floori(frame)
	var n := RUN.size()
	return RUN[i % n].cubic_interpolate(RUN[(i + 1) % n], RUN[i - 1], RUN[(i + 2) % n], frame - i)

static func _upper_body(phase: float) -> Vector4:
	var frame := phase * RUN.size()
	var i := floori(frame)
	return _shoulders(i).cubic_interpolate(_shoulders(i+1), _shoulders(i-1), _shoulders(i+2), frame-i)

static func _shoulders(i: int) -> Vector4:
	var j := posmod(i, RUN.size())
	var v: Vector4 = UPPER[j % UPPER.size()]
	return Vector4(-v.x, -v.y, -v.z, v.w) if j >= UPPER.size() else v

static func _pelvis(phase: float) -> Vector2:
	var frame := phase * RUN.size()
	var i := floori(frame)
	return _step(i).cubic_interpolate(_step(i + 1), _step(i - 1), _step(i + 2), frame - i)

static func _step(i: int) -> Vector2:
	var j := posmod(i, RUN.size())
	var v: Vector2 = PELVIS[j % PELVIS.size()]
	return Vector2(v.x, -v.y if j >= PELVIS.size() else v.y)

func support_load(alpha: float) -> Vector2:
	return _last_load.lerp(_load, alpha)

# Trigger once per change of heading. The capsule and aim always follow
# player input. Only the pelvis compresses and leads the body's turn.
func turn(dt: float, local: Vector3, yaw_rate: float, weight: float,
		free_run: bool, phase: float, contact: float) -> Vector2:
	_last_load = _load
	_load = Vector2.ZERO
	# End foot contact with the action, even while the torso blends out.
	if not free_run:
		_last_load = Vector2.ZERO
		_progress = 1.0
		_armed = true
	var speed := Vector2(local.x, local.z).length()
	var error := absf(atan2(-local.x, -local.z)) if speed > 0.5 else 0.0
	if error < 0.34 or speed < 0.5:
		_armed = true
	if weight < 0.01:
		_armed = true
		_progress = 1.0
		_depth = 0.0
		return Vector2.ZERO
	if free_run and _armed and error > 0.65 and speed > 2.0 and absf(yaw_rate) > 1.0:
		_progress = 0.0
		_angle = error
		_swept = 0.0
		_direction = signf(yaw_rate)
		_armed = false
	var target := 0.0
	if _progress < 1.0:
		# Recover the full cut angle as the body catches up with lateral
		# acceleration. Brake early so the low point overlaps foot support.
		if _progress < 0.32:
			_swept += yaw_rate * dt * _direction
			_angle = clampf(_swept + error, _angle, PI)
		var duration := lerpf(0.19, 0.27, smoothstep(1.0, PI, _angle))
		_progress = minf(1.0, _progress + dt / duration)
		var t := _progress * (DROP.size() - 1)
		var i := mini(floori(t), DROP.size() - 2)
		var drop: Vector3 = DROP[i].lerp(DROP[i + 1], t - i)
		var cm := lerpf(drop.x, drop.y, smoothstep(1.35, 2.25, _angle))
		cm = lerpf(cm, drop.z, smoothstep(2.25, 3.05, _angle))
		target = cm * 0.0042 * smoothstep(0.5, 1.3, _angle)
	_depth = lerpf(_depth, target, 1.0 - exp(-41.0 * dt))
	# Release each shoe before toe-off, even when the pelvis stays low.
	if free_run and _depth > 0.0001:
		var load_weight := smoothstep(0.0, 0.045, _depth * weight)
		for side in 2:
			var p := fposmod(phase + 0.5 * side + 0.04, 1.0) - 0.04
			_load[side] = load_weight * smoothstep(-0.04, 0.015, p) * (1.0 - smoothstep(0.42, 1.0, p / contact))
	var lead := _direction * minf(0.18, _depth * 2.4) * smoothstep(0.1, 1.0, error)
	return Vector2(_depth, lead) * weight
