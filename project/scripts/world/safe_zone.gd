extends RefCounted

# The server and OfflineRound each own one route. Network clients only
# consume the center, never generating a second path or applying damage.
const Navigation = preload("res://scripts/world/maps/city_navigation.gd")
const HealthShield = preload("res://scripts/core/health_shield_component.gd")
const RADIUS := 34.0
const SPEED := 1.5
const DPS := 10.0
const SPAWN_RADIUS := RADIUS - 9.0
const START := 1 # Fountain approach
var center: Vector3
var _sites: Array = Navigation.DATA.get_meta("spawns")
var _nav := Navigation.new()
var _grid: AStarGrid2D
var _rng := RandomNumberGenerator.new()
var _route := PackedVector3Array()
var _next := 0
var _last_stop := START
var _previous := -1

func _init(grid: AStarGrid2D = null) -> void:
	_grid = grid
	center = _sites[START]
	center.y = 0.0

func facing_from(pos: Vector3) -> float:
	var offset := pos - center
	if offset.x*offset.x + offset.z*offset.z < 16.0: return 0.0
	return atan2(offset.x, offset.z)

func sync(point: Vector3) -> void:
	center = point

func outside(pos: Vector3) -> bool:
	var x := pos.x - center.x
	var z := pos.z - center.z
	return x*x + z*z > RADIUS*RADIUS

func damage(vitals: HealthShield, pos: Vector3, dt: float) -> bool:
	if dt <= 0.0 or not vitals.alive or not outside(pos): return false
	return vitals.drain_health(DPS * dt)

func _cell(p: Vector3) -> Vector2i:
	return Vector2i(((Vector2(p.x, p.z) - _nav.origin) / _nav.cell).round())

func _point(tile: Vector2i) -> Vector3:
	var xz := _nav.origin + Vector2(tile) * _nav.cell
	return Vector3(xz.x, 0, xz.y)

func _extend_route() -> void:
	if not _grid:
		_grid = AStarGrid2D.new()
		_nav.fill(_grid)
	var options: Array[int] = []
	for i in _sites.size():
		if i != _last_stop and i != _previous:
			options.append(i)
	var destination := options[_rng.randi_range(0, options.size()-1)]
	var path := _grid.get_id_path(_cell(_sites[_last_stop]), _cell(_sites[destination]))
	_previous = _last_stop
	_last_stop = destination
	_route = _route.slice(_next)
	_next = 0
	for i in range(1, path.size()):
		_route.append(_point(path[i]))

func advance(dt: float) -> void:
	var distance := dt * SPEED
	while distance > 0.0:
		if _next >= _route.size():
			_extend_route()
			if _route.is_empty(): return
		var target := _route[_next]
		var gap := center.distance_to(target)
		if gap > distance:
			center = center.move_toward(target, distance)
			return
		center = target
		distance -= gap
		_next += 1

# A 20 s vortex can otherwise pin the whole room outside for longer
# than a full life. Sample near the midpoint of the upcoming path, with
# room to spare at both ends, without changing either effect's clock.
func storm_focus(seconds: float) -> Vector3:
	var focus := center
	var distance := seconds * SPEED
	var i := _next
	while distance > 0.0:
		if i >= _route.size():
			i -= _next
			_extend_route()
			if i >= _route.size(): break
		var gap := focus.distance_to(_route[i])
		focus = focus.move_toward(_route[i], distance)
		distance -= gap
		i += 1
	return focus

# Sample the connected street grid only on joins, deaths and storm starts.
# Rank horizontal separation first, then verify the floor and capsule on
# just the best candidates. Never spawn on water or an occupied ledge.
func spawn(space: PhysicsDirectSpaceState3D, occupied: Array[Vector3]) -> Vector3:
	return _pick(space, center, SPAWN_RADIUS, occupied, false)

func storm_site(space: PhysicsDirectSpaceState3D, seconds: float) -> Vector3:
	var radius := minf(12.0, RADIUS - seconds*SPEED - 2.0)
	return _pick(space, storm_focus(seconds), radius, [], true)

func _nearest_site(point: Vector3) -> Vector3:
	var nearest := Vector3.ZERO
	var best := INF
	for site: Vector3 in _sites:
		var delta := site - point
		var distance := delta.x*delta.x + delta.z*delta.z
		if distance < best:
			nearest = site
			best = distance
	return nearest

# Keep the approach open. An overhead ray alone can select a chimney,
# a market stall or the roof directly above a valid street cell.
func _open_floor(space: PhysicsDirectSpaceState3D, point: Vector3, ray: PhysicsRayQueryParameters3D) -> bool:
	if absf(point.y - _nearest_site(point).y) > 7.0: return false
	var clear := 0
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		ray.from = point + side + Vector3.UP * 0.65
		ray.to = ray.from + Vector3.DOWN * 1.3
		var hit := space.intersect_ray(ray)
		if not hit.is_empty() and hit.normal.y > 0.68:
			clear += 1
	return clear >= 3

func _pick(space: PhysicsDirectSpaceState3D, origin: Vector3, radius: float, occupied: Array[Vector3], storm: bool) -> Vector3:
	var middle := _cell(origin)
	var reach := ceili(radius / _nav.cell)
	var step := 1 if storm else 2
	var scores: Array[float] = []
	var points := PackedVector3Array()
	for z in range(middle.y-reach, middle.y+reach+1, step):
		if z <= 0 or z >= _nav.size.y-1: continue
		for x in range(middle.x-reach, middle.x+reach+1, step):
			if x <= 0 or x >= _nav.size.x-1: continue
			var index := z*_nav.size.x+x
			if _nav.mask.unicode_at(index) != 49: continue
			var point := _point(Vector2i(x,z))
			var offset := point-origin
			var dist := offset.x*offset.x + offset.z*offset.z
			if dist > radius*radius: continue
			var score := _rng.randf() if storm else 1.0 / (1.0 + dist)
			if not occupied.is_empty():
				score = INF
				for actor in occupied:
					var d := actor-point
					score = minf(score, d.x*d.x+d.z*d.z)
			points.append(point)
			scores.append(score)
	var check := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.46
	body.height = 1.88
	check.shape = body
	check.collision_mask = 1
	var ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1)
	while space and not scores.is_empty():
		var best := scores.find(scores.max())
		var point := points[best]
		points.remove_at(best)
		scores.remove_at(best)
		ray.from = point + Vector3.UP*80.0
		ray.to = point + Vector3.DOWN*0.5
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y < 0.93: continue
		point = hit.position
		if not _open_floor(space, point, ray): continue
		check.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP*1.02)
		if not space.intersect_shape(check, 1).is_empty(): continue
		return point if storm else point + Vector3.UP*0.08
	return _fallback(origin, occupied)

# The first deployment can run before a newly loaded world has a physics
# frame. These positions have been checked on the fountain approach.
const OPENING := [
	Vector3(-2,3.87,70), Vector3(14,1.43,90), Vector3(10,6.52,50), Vector3(22,3.50,70),
	Vector3(-22,0.13,78), Vector3(-10,6.52,50), Vector3(-6,2.71,86), Vector3(-18,3.97,66),
	Vector3(10,3.97,66), Vector3(-2,4.61,58), Vector3(6,3.97,78), Vector3(2,1.34,94)
]

func _fallback(origin: Vector3, occupied: Array[Vector3]) -> Vector3:
	if _cell(origin) == _cell(_sites[START]):
		return OPENING[occupied.size() % OPENING.size()]
	return _nearest_site(origin)
