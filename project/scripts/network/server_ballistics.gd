extends RefCounted

const Pose = preload("res://scripts/network/server_hit_pose.gd")
const MAX_REWIND := 6 # 187.5 ms at 32 Hz. Never rewind the world or the shooter.
const RANGE := 260.0
var _assist := preload("res://scripts/network/aim_assist.gd").new()
var history: Array[Dictionary] = []
var _frame := -1
var _depth := 0
var _cover := PhysicsRayQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()
var _space: PhysicsDirectSpaceState3D
var _poses: Array[Pose] = []
var _targets: Array = []
var _victim := -1
var _head := false

func _init() -> void:
	_cover.collision_mask = 1
	_cover.hit_from_inside = true
	for i in MAX_REWIND+1:
		history.append({})

func store(tick: int, actors: Array) -> void:
	_depth = mini(_depth+1, history.size()) if tick == _frame+1 else 1
	_frame = tick
	var frame := history[tick % history.size()]
	for slot in frame:
		var pose: Pose = frame[slot]
		pose.owner_id = 0
	for actor in actors:
		if not actor.vitals.alive: continue
		var slot: int = actor.slot
		if not frame.has(slot): frame[slot] = Pose.new()
		var pose: Pose = frame[slot]
		pose.capture(actor)
	for slot in frame.keys():
		if frame[slot].owner_id == 0: frame.erase(slot)

func _prepare(shooter, actors: Array, rewind: int) -> void:
	_space = shooter.get_world_3d().direct_space_state
	_targets.clear()
	_poses.clear()
	if _depth == 0: store(0, actors)
	var at := _frame - clampi(rewind, 0, _depth-1)
	var frame := history[at % history.size()]
	for actor in actors:
		if actor == shooter or not actor.vitals.alive: continue
		var pose: Pose = frame.get(actor.slot)
		# Joining, respawning and reconnecting all invalidate old poses.
		if pose and pose.life == actor.life and pose.owner_id == actor.get_instance_id():
			_poses.append(pose)
			_targets.append(actor)

func _wall(a: Vector3, b: Vector3) -> Dictionary:
	if a.distance_squared_to(b) < 1e-8: return {}
	_cover.from = a
	_cover.to = b
	return _space.intersect_ray(_cover)

func _trace(origin: Vector3, direction: Vector3, extent: float) -> Vector3:
	var end := origin + direction*extent
	var obstruction := _wall(origin, end)
	if not obstruction.is_empty():
		end = obstruction.position
		extent = origin.distance_to(end)
	_victim = -1
	_head = false
	for i in _poses.size():
		var t := _poses[i].intersect(origin, direction, extent)
		if t < extent:
			extent = t
			_victim = i
			_head = _poses[i].headshot
	if _victim >= 0: end = origin + direction * extent
	return end

static func _eye(actor) -> Vector3:
	var motor: ParkourMovement = actor.motor
	var low := motor.crouching or motor.current_height < ParkourMovement.STAND_HEIGHT
	var height := PlayerCameraRig.CROUCH_EYE_HEIGHT if low else PlayerCameraRig.STAND_EYE_HEIGHT
	return actor.position + Vector3.UP * height

# Retain recoil and shoulder-camera parallax. Only a plausible viewpoint with
# a clear segment to the server eye may select a focus point, never a hit.
func _camera(actor, eye: Vector3, direction: Vector3) -> Vector3:
	var camera: Vector3 = actor.aim_origin
	if not camera.is_finite(): return eye
	var boom := camera - eye
	var back := -boom.dot(direction)
	if back < -0.55 or back > 3.90 or boom.length_squared() > 17.64: return eye
	if (boom + direction*back).length_squared() > 2.25: return eye
	if not _wall(eye, camera).is_empty(): return eye
	return camera

func _lock(eye: Vector3, cam: Vector3, forward: Vector3, right: Vector3, ads: float, gun: String) -> int:
	_assist.begin(_space, gun, ads, eye, cam, forward, right)
	for i in _poses.size():
		_assist.consider(i, _poses[i].chest)
	return _assist.index

func shoot(actor, actors: Array, gun: String, base_damage: float, phase: float, rewind: int) -> Dictionary:
	_prepare(actor, actors, rewind)
	var eye := _eye(actor)
	var forward: Vector3 = actor.view.get_camera_forward()
	var sent: Vector3 = actor.aim_direction
	var camera := eye
	if sent.is_finite() and absf(sent.length_squared()-1.0) < 0.04 and sent.normalized().dot(forward) > 0.92:
		forward = sent.normalized()
		camera = _camera(actor, eye, forward)
	var offset := camera.distance_squared_to(eye) > 0.000001
	var origin := eye
	if offset and (eye-camera).dot(forward) > 0.45:
		origin.y -= 0.14
	var right := forward.cross(Vector3.UP).normalized()
	if right.is_zero_approx(): right = actor.view.get_horizontal_right()
	var up := right.cross(forward)
	var ads := clampf(actor.arsenal.ads, 0.0, 1.0)
	var speed := Vector2(actor.velocity.x, actor.velocity.z).length()
	var spread := WeaponSpecs.dynamic_spread(gun, ads, speed, not actor.is_on_floor(), actor.motor.crouching, actor.arsenal.bloom)
	var lock := _lock(origin, camera, forward, right, ads, gun) if WeaponSpecs.is_smart_aim(gun) else -1
	var count := WeaponSpecs.pellet_count(gun)
	var start_angle := _rng.randf()*TAU if spread > 0.00005 else 0.0
	var impact := origin + forward * RANGE
	var hits: Array[Dictionary] = []
	var first := {}
	for i in count:
		var dir := forward
		if lock >= 0:
			dir = origin.direction_to(_poses[lock].chest)
		elif spread > 0.00005:
			var angle := start_angle + float(i) * 2.399963
			var radius := _rng.randf() if count == 1 else float(i)/float(count-1)
			dir = (dir + (right*cos(angle) + up*sin(angle)) * (sqrt(radius)*spread)).normalized()
		if lock < 0 and offset:
			var focus := _trace(camera, dir, RANGE)
			if (focus-origin).dot(dir) > 0.0: dir = origin.direction_to(focus)
		# A final authoritative world ray prevents third-person corner shots.
		var point := _trace(origin, dir, WeaponSpecs.smart_range(gun) if lock >= 0 else RANGE)
		if i == 0: impact = point
		if _victim < 0: continue
		var damage := WeaponSpecs.damage_at(gun, origin.distance_to(point), base_damage, _head)
		if damage <= 0.0: continue
		if not first.has(_victim):
			first[_victim] = hits.size()
			hits.append({"target": _targets[_victim], "damage": 0.0, "head": false, "point": point})
		var hit := hits[first[_victim]]
		hit.damage += damage
		if _head:
			hit.head = true
			hit.point = point
	_targets.clear()
	return {"origin":origin,"end":impact,"hits":hits,"phase":phase}

func strike(actor, actors: Array, kind: String, damage: float, reach: float, hit_dot: float) -> Dictionary:
	_prepare(actor, actors, 0)
	var origin := _eye(actor)
	if kind.begins_with("MELEE_SLAM"): origin = actor.position + Vector3.UP*0.8
	if kind == "BLAST":
		origin = actor.blast_origin
		hit_dot = -1.0
	var direction: Vector3 = actor.view.get_camera_forward()
	if kind == "KICK":
		origin = actor.kick_origin
		direction = actor.kick_direction.normalized()
	if kind == "MELEE_WALL":
		var wall: Vector3 = actor.arsenal.melee.wall_attack_dir
		if not wall.is_zero_approx(): direction = wall.normalized()
	var hits: Array[Dictionary] = []
	for i in _poses.size():
		var point := _poses[i].chest
		var delta := point - origin
		var distance := delta.length()
		if distance > reach: continue
		if hit_dot > -1.0:
			var threshold := hit_dot * smoothstep(0.55,1.45,distance)
			if kind == "KICK" and distance < 1.45 and not WeaponSpecs.get_melee_stats(actor.arsenal.melee.selected_melee).has("hit_dot"):
				threshold = -2.0
			if direction.dot(delta.normalized()) <= threshold: continue
		if not _wall(origin,point).is_empty(): continue
		hits.append({"target":_targets[i],"damage":damage,"head":false,"point":point})
	_targets.clear()
	return {"origin":origin,"end":origin+direction*reach,"hits":hits}
