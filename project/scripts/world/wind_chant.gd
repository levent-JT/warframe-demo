extends RefCounted

# A round owns one clock. Only an authority schedules or chooses a position.
const Navigation = preload("res://scripts/world/maps/city_navigation.gd")
const Zone = preload("res://scripts/world/safe_zone.gd")
const MIN_INTERVAL := 300.0
const MAX_INTERVAL := 600.0
const WARNING := 2.0
const DURATION := 20.0
const TOTAL := WARNING + DURATION
const SPEED := 15.0
const CALL := "听，风在呼唤！"
var center := Vector3.ZERO
var age := TOTAL
var serial := 0
var until_next := 0.0
var active: bool:
	get: return age < TOTAL
var pulling: bool:
	get: return age >= WARNING and age < TOTAL
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()
	_schedule()

func _schedule() -> void:
	until_next = _rng.randf_range(MIN_INTERVAL, MAX_INTERVAL)

func advance(dt: float, space: PhysicsDirectSpaceState3D, zone: Zone = null) -> void:
	if active: advance_effect(dt)
	until_next -= dt
	if until_next > 0.0: return
	var point := zone.storm_site(space, TOTAL * 0.5) if zone else Navigation.new().sample_open(_rng, space)
	serial = serial % 65535 + 1
	age = 0.0
	center = point
	_schedule()

func advance_effect(dt: float) -> void:
	age = minf(age + dt, TOTAL)
	if absf(age - WARNING) < 0.000001: age = WARNING
	if age > TOTAL - 0.000001: age = TOTAL

func sync(id: int, elapsed: float, point: Vector3) -> void:
	if id == 0:
		age = TOTAL
		return
	# Snapshots may be batched or delayed. Never rewind a cue already played.
	age = elapsed if id != serial else maxf(age, elapsed)
	serial = id
	center = point

func velocity(pos: Vector3, dt: float, own := Vector3.ZERO) -> Vector3:
	if not pulling or dt <= 0.0: return Vector3.ZERO
	var delta := center - pos
	delta.y = 0.0
	# Clamp the last step so a stationary actor cannot oscillate across the eye.
	if delta.length_squared() <= SPEED*SPEED*dt*dt:
		var predicted := delta/dt - Vector3(own.x, 0.0, own.z)
		return predicted.limit_length(SPEED)
	return delta.normalized() * SPEED

func move(body: CharacterBody3D, dt: float) -> void:
	var own := body.velocity
	var push := velocity(body.global_position, dt, own)
	body.velocity = own + push
	body.move_and_slide()
	# Keep the actual floor, wall and landing contacts. Only the character's
	# own horizontal momentum survives this step, never accumulated wind.
	var horizontal := Vector3(own.x, 0.0, own.z)
	if body.is_on_wall():
		var normal := body.get_wall_normal()
		normal.y = 0.0
		if horizontal.dot(normal) < 0.0:
			horizontal = horizontal.slide(normal.normalized())
	body.velocity.x = horizontal.x
	body.velocity.z = horizontal.z
