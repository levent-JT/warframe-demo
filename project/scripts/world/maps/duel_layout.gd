extends RefCounted

# Metres on the tidal deck. Render meshes, authoritative collision, AI and
# the radar projection all read the same footprints. North is -Z.
const HALF := Vector2(28.0, 42.0)
const MIN_SAFE_DISTANCE := 24.0
const SPAWNS: Array[Vector3] = [
	Vector3(0, 0.04, 36), Vector3(0, 0.04, -36),
	Vector3(-16, 0.04, 35), Vector3(16, 0.04, -35),
	Vector3(16, 0.04, 35), Vector3(-16, 0.04, -35),
]

static func _block(kind: String, mat: String, x: float, z: float, w: float, d: float, h: float) -> Dictionary:
	return {"kind": kind, "mat": mat, "center": Vector3(x, h * 0.5, z), "size": Vector3(w, h, d)}

static func blocks() -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		{"kind": "floor", "mat": "floor", "center": Vector3(0, -0.5, 0),
			"size": Vector3(HALF.x * 2 + 1, 1, HALF.y * 2 + 1)},
	]
	# Rotate the two ends through 180 degrees. The offset baffles in the
	# middle create two short corners without closing the cross passage.
	for end: float in [-1.0, 1.0]:
		result.append(_block("rim", "concrete", 0, end * (HALF.y + 0.25), HALF.x * 2 + 1, 0.5, 1.2))
		result.append(_block("rim", "concrete", end * (HALF.x + 0.25), 0, 0.5, HALF.y * 2, 1.2))
		result.append(_block("base", "white_panel", 0, end * 29.5, 10, 2.6, 4))
		result.append(_block("core", "white_panel", end * 2.2, end * 3.6, 9.6, 2.4, 4.8))
		result.append(_block("island", "concrete", end * 17, 0, 4, 6, 1.18))
		for side: float in [-1.0, 1.0]:
			result.append(_block("wing", "concrete", side * 16, end * 30, 6, 2.2, 2.8))
			result.append(_block("low", "concrete", side * 7.5, end * 20, 5, 2, 1.12))
			result.append(_block("fin", "white_panel", side * 13, end * 12, 2.6, 8, 3.4))
			result.append(_block("box", "steel", side * 25.75, end * 16, 4.5, 3.6, 2.25))
	return result

static func footprint(block: Dictionary) -> Rect2:
	var center: Vector3 = block.center
	var size: Vector3 = block.size
	var span := Vector2(size.x, size.z)
	return Rect2(Vector2(center.x, center.z) - span * 0.5, span)

static func add_collision(parent: Node3D, batcher: MeshBatcher, geometry: Array[Dictionary]) -> void:
	for block in geometry:
		batcher.add_box_collider(block.center, block.size, block.mat)
	# A movement-only barrier keeps a high launch inside without giving the
	# player an invisible wall to climb, shoot or latch onto over the rail.
	for normal: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var edge := StaticBody3D.new()
		edge.collision_layer = ParkourMovement.MOVEMENT_BOUNDARY
		edge.collision_mask = 0
		var side := normal.x != 0.0
		edge.position = -normal * ((HALF.x if side else HALF.y) + 1.0)
		var wall := BoxShape3D.new()
		wall.size = Vector3(2, 200, HALF.y * 2 + 4) if side else Vector3(HALF.x * 2 + 4, 200, 2)
		var collider := CollisionShape3D.new()
		collider.shape = wall
		edge.add_child(collider)
		parent.add_child(edge)

static func build_server(parent: Node3D) -> bool:
	var batcher := MeshBatcher.new()
	batcher.col_root = parent
	add_collision(parent, batcher, blocks())
	return true

static func spawn(space: PhysicsDirectSpaceState3D, occupied: Array[Vector3]) -> Vector3:
	if occupied.is_empty():
		return SPAWNS[0]
	var rival := occupied[0]
	var farthest := -1.0
	var has_cover := false
	var point := SPAWNS[0]
	var sight := PhysicsRayQueryParameters3D.create(rival + Vector3.UP * 1.6, point, 1)
	for candidate in SPAWNS:
		var distance := Vector2(candidate.x - rival.x, candidate.z - rival.z).length()
		sight.to = candidate + Vector3.UP * 1.65
		var covered := space != null and distance >= MIN_SAFE_DISTANCE and not space.intersect_ray(sight).is_empty()
		if (covered and not has_cover) or (covered == has_cover and distance > farthest):
			has_cover = covered
			farthest = distance
			point = candidate
	return point

static func spawn_yaw(pos: Vector3) -> float:
	# Clear the corner with the whole capsule on a forward sprint. Wing
	# spawns face infield so they don't send the player into the rail.
	var forward := signf(pos.z)
	var right := -signf(pos.x) if absf(pos.x) > 1.0 else 1.12 * forward
	return atan2(-right, forward)
