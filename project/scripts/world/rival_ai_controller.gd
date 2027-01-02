class_name RivalAiController
extends RefCounted

# Self-contained offline bot navigation, target selection, elevation stepping,
# visual LOD posing, and firing logic (extracted from OfflineRound so future
# online/networked match sessions share the exact same round/HUD contract).

const Wind = preload("res://scripts/world/wind_chant.gd")
const Zone = preload("res://scripts/world/safe_zone.gd")
const Rival = preload("res://scripts/characters/arena_rival.gd")

signal fired(slot: int, position: Vector3)

var _grid: AStarGrid2D
var _zone: Zone
var _nav_origin := Vector2.ZERO
var _nav_cell_size := 1.0
var _nav_bounds := Rect2(-32.0, -32.0, 64.0, 64.0)
var _has_elevation := false
var _engage_range := 31.0
var _shot_range := 68.0
var _spread_scale := 1.0

var _los := PhysicsRayQueryParameters3D.new()
var _ground_q := PhysicsRayQueryParameters3D.new()
var _hop_q := PhysicsShapeQueryParameters3D.new()

func setup(nav: AStarGrid2D, arena, zone: Zone = null) -> void:
	_grid = nav
	_zone = zone
	_los.collision_mask = 1
	_ground_q.collision_mask = 1
	var body := CapsuleShape3D.new()
	body.radius = 0.23
	body.height = 1.72
	_hop_q.collision_mask = 1
	_hop_q.shape = body
	if arena != null:
		_nav_origin = arena.nav_origin
		_nav_cell_size = arena.nav_cell_size
		_nav_bounds = arena.nav_bounds
		_has_elevation = arena.has_elevation
		_engage_range = arena.engage_range
		_shot_range = arena.shot_range

func _chest(fighters: Array[Node3D], player: PlayerController, i: int) -> Vector3:
	if i == 0:
		return player.get_aim_point()
	var bot := fighters[i] as TargetBot
	return bot.get_aim_point() if bot != null else (fighters[i].position + Vector3.UP * 1.16)

func _clear(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	_los.from = a
	_los.to = b
	return space.intersect_ray(_los).is_empty()

func _cell(pos: Vector3) -> Vector2i:
	var reg := _grid.region
	var ix := roundi((pos.x - _nav_origin.x) / _nav_cell_size)
	var iz := roundi((pos.z - _nav_origin.y) / _nav_cell_size)
	return Vector2i(clampi(ix, reg.position.x, reg.end.x - 1), clampi(iz, reg.position.y, reg.end.y - 1))

func _cell_world(tile: Vector2i) -> Vector3:
	return Vector3(_nav_origin.x + float(tile.x) * _nav_cell_size, 0.0, _nav_origin.y + float(tile.y) * _nav_cell_size)

func _choose_target(bot: Rival, fighters: Array[Node3D], player: PlayerController, space: PhysicsDirectSpaceState3D, is_alive_cb: Callable) -> void:
	var best := INF
	var id := -1
	var my_chest := _chest(fighters, player, bot.slot)
	for i: int in fighters.size():
		if i == bot.slot or not bool(is_alive_cb.call(i)):
			continue
		var d := bot.position.distance_to(fighters[i].position)
		if i == 0:
			d *= 0.76
		if not _clear(space, my_chest, _chest(fighters, player, i)):
			d += 27.0
		if i == bot.target:
			d *= 0.76
		if d < best:
			best = d
			id = i
	if id != bot.target:
		bot.path_time = 0.0
		bot.cooldown = maxf(bot.cooldown, 0.30)
	bot.target = id
	bot.decision = 0.26 + 0.017 * bot.slot

func step_bot(
	bot: Rival,
	dt: float,
	seconds: float,
	fighters: Array[Node3D],
	player: PlayerController,
	world: WorldBuilder,
	audio_bus: TacticalAudio,
	space: PhysicsDirectSpaceState3D,
	is_alive_cb: Callable,
	damage_player_cb: Callable,
	wind: Wind = null
) -> void:
	bot.decision -= dt
	bot.path_time -= dt
	bot.hop_retry -= dt
	bot.cooldown -= dt
	bot.recoil = maxf(0.0, bot.recoil - dt * 4.6)
	if _zone:
		# Turn early, then commit to crossing a second margin before resuming
		# pursuit. The upper terraces use the same planar limits as the streets.
		var margin := 14.0 if bot.returning else 6.0
		var offset := bot.position - _zone.center
		var returning := Vector2(offset.x, offset.z).length() > Zone.RADIUS - margin
		if returning != bot.returning:
			bot.returning = returning
			bot.path_time = 0.0
	if bot.decision <= 0.0 or (bot.target >= 0 and not bool(is_alive_cb.call(bot.target))):
		_choose_target(bot, fighters, player, space, is_alive_cb)
	if bot.target < 0:
		var stride := _navigate(bot, _zone.center) if bot.returning else Vector3.ZERO
		bot.motion = _move(bot, stride, dt, space, wind)
		return

	var my_chest := _chest(fighters, player, bot.slot)
	var tgt_chest := _chest(fighters, player, bot.target)
	var to := tgt_chest - my_chest
	var range_m := to.length()
	var aim := to.normalized()
	bot.facing = lerp_angle(bot.facing, atan2(-aim.x, -aim.z), 1.0 - exp(-10.0 * dt))
	bot.pitch = asin(clampf(aim.y, -0.99, 0.99))

	var engage := range_m < _engage_range and _clear(space, my_chest, tgt_chest)
	var velocity := Vector3.ZERO
	if bot.returning:
		# Keep tracking and firing, but use the street grid to leave the gas.
		velocity = _navigate(bot, _zone.center)
	elif engage and range_m < 15.0:
		var drift := sin(2.4 * seconds + bot.slot)
		velocity = Vector3(-aim.z, 0.0, aim.x) * drift * 4.3 + Vector3(aim.x, 0.0, aim.z) * clampf(range_m - 8.0, -3.0, 3.0)
		bot.path_time = 0.0
	else:
		var goal := fighters[bot.target].position
		if _zone:
			var delta := goal - _zone.center
			delta.y = 0.0
			goal = _zone.center + delta.limit_length(Zone.RADIUS - 10.0)
		velocity = _navigate(bot, goal)

	bot.motion = _move(bot, velocity, dt, space, wind)
	if engage and bot.cooldown <= 0.0 and absf(angle_difference(bot.facing, atan2(-aim.x, -aim.z))) < 0.12:
		_fire(bot, aim, range_m, my_chest, player, world, audio_bus, space, is_alive_cb, damage_player_cb)

func _navigate(bot: Rival, goal: Vector3, speed := 5.8) -> Vector3:
	if bot.hop: return Vector3.ZERO
	if bot.path_time <= 0.0:
		bot.route = _grid.get_id_path(_cell(bot.position), _cell(goal), true)
		if bot.route.size() > 1:
			bot.route.pop_front()
		bot.path_time = 0.45
	var wp_tol := maxf(0.24, _nav_cell_size * 0.35)
	while not bot.route.is_empty():
		var wp := _cell_world(bot.route[0])
		var to_cell := Vector3(wp.x - bot.position.x, 0.0, wp.z - bot.position.z)
		if to_cell.length() > wp_tol:
			return to_cell.normalized() * speed
		bot.route.pop_front()
	return Vector3.ZERO

func _move(bot: Rival, stride: Vector3, dt: float, space: PhysicsDirectSpaceState3D, wind: Wind) -> Vector3:
	if bot.hop:
		var before := bot.position
		bot.hop.clock = minf(bot.hop.clock + dt, bot.hop.landing)
		bot.position = bot.hop.point(bot.hop.clock)
		if bot.hop.clock >= bot.hop.landing:
			bot.hop = null
			bot.path_time = 0.0
		return (bot.position-before)/dt
	# The wind moves the bot, but only its own stride drives legs and footsteps.
	var velocity := stride
	var pulled := wind != null and wind.pulling
	if pulled:
		velocity += wind.velocity(bot.position, dt, stride)
	if velocity.length_squared() <= 1e-4: return Vector3.ZERO
	var next := bot.position + velocity * dt
	# The old tile clamp could trap a bot behind a corner for the entire
	# event. Slide along the open axis but never enter a non-walkable cell.
	var walked := _try_step(bot, next, space)
	if bot.returning and _has_elevation and not pulled and bot.hop_retry <= 0.0:
		bot.hop_retry = 0.2
		if _try_hop(bot, space, walked): return Vector3.ZERO
	if walked: return stride
	if pulled or bot.returning or not _has_elevation:
		var first := Vector3(velocity.x,0,0) if absf(velocity.x) > absf(velocity.z) else Vector3(0,0,velocity.z)
		for axis: Vector3 in [first, velocity-first]:
			if axis.length_squared() <= 1e-4: continue
			next = bot.position + axis * dt
			if _try_step(bot, next, space):
				return stride.project(axis)
	return Vector3.ZERO

# A reachable tile can be on the other side of a stair rail or a high
# terrace. Check a short section of the existing A* route, then sweep the
# rival's body over the same arc used during the animation.
func _try_hop(bot: Rival, space: PhysicsDirectSpaceState3D, anticipate: bool) -> bool:
	var start := bot.position
	var options := bot.route.slice(0, 3)
	# Some routes run below a stone arch. Try either side of the blocked
	# landing before waiting against the same wall again.
	if not anticipate and not options.is_empty():
		var forward: Vector2i = options[0] - _cell(start)
		var side := Vector2i(forward.y, -forward.x).sign()
		for n in [1,-1,2,-2]:
			var candidate: Vector2i = options[0] + side*n
			if _grid.is_in_boundsv(candidate) and not _grid.is_point_solid(candidate):
				options.append(candidate)
	for target: Vector2i in options:
		var tile := _cell_world(target)
		var span := Vector2(tile.x-start.x, tile.z-start.z).length()
		if span < 1.2 or span > 6.5: continue
		# The retaining wall below the statue plaza rises nearly nine metres.
		_ground_q.from = Vector3(tile.x, start.y + 10.5, tile.z)
		_ground_q.to = Vector3(tile.x, start.y - 11.5, tile.z)
		var hit := space.intersect_ray(_ground_q)
		if hit.is_empty() or hit.normal.y < 0.75: continue
		if anticipate and absf(hit.position.y-start.y) <= 1.65: continue
		# A lateral hop under a low arch needs a flatter apex.
		var hop := Rival.TerraceHop.new(start, hit.position, span if target in bot.route else 2.0)
		var clear := true
		var at := start
		for j in range(1, 9):
			var next := hop.point(lerpf(hop.clock, hop.landing, j/8.0))
			_hop_q.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.96)
			_hop_q.motion = next - at
			if space.cast_motion(_hop_q)[0] < 1.0:
				clear = false
				break
			at = next
		if clear:
			bot.hop = hop
			return true
	# A low ceiling can block the entire arc. Walk to a neighbouring cell
	# and recalculate from there rather than repeatedly jumping into it.
	if not anticipate and not bot.route.is_empty():
		var cell := _cell(start)
		var step := bot.route[0] - cell
		var side := Vector2i(step.y, -step.x).sign()
		for signum in [1, -1]:
			var detour: Vector2i = cell + side * signum
			if detour != cell and _grid.is_in_boundsv(detour) and not _grid.is_point_solid(detour):
				bot.route.assign([detour])
				bot.path_time = 0.35
				break
	return false

func _try_step(bot: Rival, next: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	if not _nav_bounds.has_point(Vector2(next.x, next.z)) or _grid.is_point_solid(_cell(next)):
		return false
	if not _has_elevation:
		bot.position = next
		return true
	var origin := bot.position
	_ground_q.from = Vector3(next.x, origin.y + 1.75, next.z)
	_ground_q.to = Vector3(next.x, origin.y - 2.35, next.z)
	var hit := space.intersect_ray(_ground_q)
	if hit.is_empty() or hit.normal.y <= 0.52 or absf(hit.position.y-origin.y) > 1.65:
		return false
	next.y = hit.position.y
	bot.position = next
	return true

func update_visuals(fighters: Array[Node3D], player: PlayerController) -> void:
	for i: int in range(1, fighters.size()):
		var bot := fighters[i] as Rival
		if bot.alive:
			var distance := player.camera.global_position.distance_to(bot.global_position)
			bot.badge.pixel_size = clampf(distance * 0.00091, 0.001, 0.009)
			bot.rig.set_distance(distance)

func _fire(
	bot: Rival,
	aim: Vector3,
	range_m: float,
	from: Vector3,
	player: PlayerController,
	world: WorldBuilder,
	audio_bus: TacticalAudio,
	space: PhysicsDirectSpaceState3D,
	is_alive_cb: Callable,
	damage_player_cb: Callable
) -> void:
	var radius := (0.38 + range_m * 0.018) * _spread_scale
	var error := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * radius
	var to := from + aim * range_m + error
	var q := bot.shot_query
	q.from = from
	q.to = from.direction_to(to) * _shot_range + from
	var hit := space.intersect_ray(q)
	var end: Vector3 = hit.get("position", to)
	var heavy := WeaponSpecs.is_ai_heavy(bot.weapon_id)
	bot.cooldown = randf_range(0.75, 1.12) if heavy else randf_range(0.20, 0.36)
	bot.recoil = 0.65
	fired.emit(bot.slot, bot.global_position)
	bot.rig.fired(bot.weapon_id)
	var tip := bot.rig.weapon.to_global(WeaponSpecs.get_gun_spec(bot.weapon_id).muzzle_offset)
	var muzzle := tip if _clear(space, from, tip) else from
	world.spawn_tracer(muzzle, end)
	if audio_bus:
		var stats := WeaponSpecs.get_gun_stats(bot.weapon_id)
		audio_bus.play_report_at(String(stats.report), muzzle, float(stats.get("pitch", 1.0)))
	if hit.is_empty():
		return
	var obj: Object = hit.collider
	var hit_player: bool = obj.has_meta("player_hit") and obj.get_meta("player_hit") == player
	if not obj.has_meta("bot") and not hit_player:
		var metal := str(obj.get_meta("surface", "")) == "metal"
		if audio_bus:
			audio_bus.play_at("impact_metal" if metal else "impact_concrete", end, -14.0)
		return
	# Another combatant can intercept a shot aimed at a more distant target.
	var is_head := bool(obj.get_meta("is_head", false))
	var amount := WeaponSpecs.damage_at(bot.weapon_id, from.distance_to(end), -1.0, is_head) * (0.68 if heavy else 0.78)
	if amount <= 0.0:
		return
	if hit_player and bool(is_alive_cb.call(0)):
		damage_player_cb.call(amount, bot.slot)
	elif obj.has_meta("bot"):
		var victim := obj.get_meta("bot") as Rival
		if victim:
			victim.take_damage(amount, aim, 4.0, is_head, end, bot.slot)
