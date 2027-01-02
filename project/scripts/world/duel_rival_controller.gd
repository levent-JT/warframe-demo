extends "res://scripts/world/rival_ai_controller.gd"

# The duel has one opponent. Search a fixed route between the two starts,
# breaking off only for a visible player or the position of a real shot.
var _patrol: Array[Vector3]
var _waypoint := 0
var _contact := Vector3.INF
var _stalled := 0.0
var _side := 1.0
var _strafe_time := 0.0

func _init(south: Vector3, north: Vector3) -> void:
	_patrol = [south, Vector3(21, 0, 0), north, Vector3(-21, 0, 0)]
	_spread_scale = 0.54

func begin_patrol(start: Vector3) -> void:
	# Sweep toward the opposite end without querying the other spawn.
	_waypoint = 0 if start.z < 0.0 else 2
	_strafe_time = 0.0
	forget_contact()

func investigate(point: Vector3) -> void:
	_contact = point

func forget_contact() -> void:
	_contact = Vector3.INF
	_stalled = 0.0

func step_bot(
	bot: Rival, dt: float, _seconds: float, _fighters: Array[Node3D],
	player: PlayerController, world: WorldBuilder, audio_bus: TacticalAudio,
	space: PhysicsDirectSpaceState3D, is_alive_cb: Callable,
	damage_player_cb: Callable, wind: Wind = null
) -> void:
	bot.path_time -= dt
	bot.cooldown -= dt
	bot.recoil = maxf(0.0, bot.recoil - dt * 4.6)
	var origin := bot.get_aim_point()
	var target := player.get_aim_point()
	var seen := bool(is_alive_cb.call(0)) and _clear(space, origin, target)
	var stride := Vector3.ZERO
	var look := Vector3.ZERO
	var range_m := origin.distance_to(target)
	if seen:
		if bot.target < 0:
			bot.cooldown = maxf(bot.cooldown, 0.24)
			bot.path_time = 0.0
		bot.target = 0
		_contact = player.position
		look = origin.direction_to(target)
		if range_m < 21.0:
			stride = _strafe(bot, look, dt)
			bot.path_time = 0.0
	else:
		if bot.target == 0:
			bot.path_time = 0.0
		bot.target = -1
	if stride.is_zero_approx():
		var goal := _contact if _contact.is_finite() else _patrol[_waypoint]
		stride = _navigate(bot, goal, ParkourConfig.DEFAULT_SPRINT_SPEED * 0.94)
		if not seen:
			look = stride.normalized()

	bot.motion = _move(bot, stride, dt, space, wind)
	if bot.motion.is_zero_approx():
		_stalled += dt
		if _stalled > 0.22:
			# The last sighting can be on a roof, or just beyond a corner.
			# Leave the nearest walkable tile and sweep the next lane.
			if not _contact.is_finite():
				_waypoint = (_waypoint + 1) % _patrol.size()
			forget_contact()
			bot.path_time = 0.0
			_strafe_time = 0.0
	else:
		_stalled = 0.0
	if look.is_zero_approx():
		return
	var yaw := atan2(-look.x, -look.z)
	bot.facing = lerp_angle(bot.facing, yaw, 1.0 - exp(-10.0 * dt))
	bot.pitch = asin(clampf(look.y, -0.99, 0.99))
	if seen and range_m < _engage_range and bot.cooldown <= 0.0 and absf(angle_difference(bot.facing, yaw)) < 0.12:
		_fire(bot, look, range_m, origin, player, world, audio_bus, space, is_alive_cb, damage_player_cb)

func _strafe(bot: Rival, aim: Vector3, dt: float) -> Vector3:
	_strafe_time -= dt
	if _strafe_time <= 0.0:
		_side *= -1.0
		_strafe_time = randf_range(0.9, 1.6)
	var flat := Vector3(aim.x, 0.0, aim.z).normalized()
	var side := Vector3(-flat.z, 0.0, flat.x) * _side
	var distance := Vector2(_contact.x - bot.position.x, _contact.z - bot.position.z).length()
	return side * 4.5 + flat * clampf(distance - 12.0, -3.5, 3.5)
