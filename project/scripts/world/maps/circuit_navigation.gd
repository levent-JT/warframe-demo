extends RefCounted

# Planar AI cannot climb ramps. Match the convex wedge's full horizontal footprint.
static func build(grid: AStarGrid2D,obstacles: Array[AABB]) -> void:
	grid.clear()
	grid.region = Rect2i(-32,-32,65,65)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for box in obstacles:
		if box.end.y<0.2 or box.position.y>1.88:
			continue
		var lo := Vector2i(ceilf(box.position.x-0.49),ceilf(box.position.z-0.49))
		var hi := Vector2i(floorf(box.end.x+0.49),floorf(box.end.z+0.49))
		grid.fill_solid_region(Rect2i(lo,hi-lo+Vector2i.ONE).intersection(grid.region))
