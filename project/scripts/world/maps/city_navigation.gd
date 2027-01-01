extends RefCounted

# Read the baked grid without loading any of the presentation resources.
const DATA := preload("res://assets/world/mondstadt/mondstadt_nav.res")
var origin := Vector2(DATA.get_meta("nav_origin_x"), DATA.get_meta("nav_origin_z"))
var cell := float(DATA.get_meta("nav_cell"))
var size := Vector2i(DATA.get_meta("nav_nx"), DATA.get_meta("nav_nz"))
var mask := String(DATA.get_meta("nav_mask"))

func fill(grid: AStarGrid2D) -> void:
	grid.clear()
	grid.region = Rect2i(Vector2i.ZERO, size)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	if mask.length() != size.x * size.y:
		push_error("Invalid Mondstadt navigation grid")
		return
	for z in size.y:
		for x in size.x:
			if mask.unicode_at(z * size.x + x) != 49:
				grid.set_point_solid(Vector2i(x, z), true)

func sample_open(rng: RandomNumberGenerator, space: PhysicsDirectSpaceState3D) -> Vector3:
	# Sample connected streets, plazas and the bridge. Reject steep roofs,
	# narrow ledges, voids and the emergency collider under the lake.
	var ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1)
	for attempt in 64:
		var x := rng.randi_range(1, size.x - 2)
		var z := rng.randi_range(1, size.y - 2)
		var index := z * size.x + x
		if index + size.x >= mask.length() or mask.unicode_at(index) != 49:
			continue
		if mask.unicode_at(index-1) != 49 or mask.unicode_at(index+1) != 49:
			continue
		if mask.unicode_at(index-size.x) != 49 or mask.unicode_at(index+size.x) != 49:
			continue
		var location := origin + Vector2(x,z) * cell
		ray.from = Vector3(location.x, 80.0, location.y)
		ray.to = Vector3(location.x, -0.5, location.y)
		var hit := space.intersect_ray(ray)
		if not hit.is_empty() and hit.normal.y > 0.90:
			return hit.position
	var spawns: Array = DATA.get_meta("spawns")
	return spawns[rng.randi_range(0, spawns.size()-1)]
