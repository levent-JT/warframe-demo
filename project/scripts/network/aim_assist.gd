extends RefCounted

# One fixed online acquisition frustum. Client display resolution and personal
# FOV never increase the server's cone. Picks an index only, not a damage event.
const VFOV := 74.0
const ASPECT := 16.0 / 9.0
var _query := PhysicsRayQueryParameters3D.new()
var _space: PhysicsDirectSpaceState3D
var _camera: Vector3
var _forward: Vector3
var _right: Vector3
var _up: Vector3
var _slope: float
var index := -1
var distance := 0.0
var point := Vector3.ZERO

func _init() -> void:
	_query.collision_mask = 1
	_query.hit_from_inside = true

func begin(space: PhysicsDirectSpaceState3D, gun: String, ads: float, origin: Vector3,
		camera: Vector3, forward: Vector3, right: Vector3) -> void:
	index = -1
	distance = WeaponSpecs.smart_range(gun)
	point = Vector3.ZERO
	_space = space
	_query.from = origin
	_camera = camera
	_forward = forward
	_right = right
	_up = right.cross(forward)
	var fov := lerpf(VFOV, WeaponSpecs.ads_vfov(gun,VFOV), clampf(ads,0.0,1.0))
	_slope = tan(deg_to_rad(fov*0.5))

func consider(id: int, chest: Vector3) -> void:
	var range_m := _query.from.distance_to(chest)
	if range_m < 0.25 or range_m > distance: return
	var to := chest - _camera
	var depth := to.dot(_forward)
	if depth < 0.15 or absf(to.dot(_up)) > depth*_slope or absf(to.dot(_right)) > depth*_slope*ASPECT: return
	_query.to = chest
	if not _space.intersect_ray(_query).is_empty(): return
	distance = range_m
	point = chest
	index = id
