class_name SmartLockScanner
extends RefCounted

# Zero-allocation camera-frustum nearest-visible-enemy auto-aim target acquisition scanner.
# Uses TargetBot.get_aim_point() public API and unobstructed world LOS checks.

var target: TargetBot = null
var point: Vector3 = Vector3.ZERO
var distance: float = 0.0
var _los := PhysicsRayQueryParameters3D.new()
var _remote_slot := -1
var _assist := preload("res://scripts/network/aim_assist.gd").new()
var _pose := preload("res://scripts/network/server_hit_pose.gd").new()
var _centers := {}
var _remotes := {}

func _init() -> void:
	_los.collision_mask = 1

func clear() -> void:
	target = null
	_remote_slot = -1
	point = Vector3.ZERO
	distance = 0.0

func has_lock() -> bool:
	return _remote_slot > 0 or (is_instance_valid(target) and target.alive)

func remote_depth(origin: Vector3, dir: Vector3, limit: float) -> float:
	for id: int in _remotes:
		var other := _remotes[id] as PlayerController
		if not is_instance_valid(other) or other.is_queued_for_deletion(): continue
		_pose.sample_display(other)
		limit = minf(limit, _pose.intersect(origin,dir,limit))
	return limit

# Display only. A remote player's body must never become a local TargetBot
# or be passed to the offline damage path. The server makes its own choice.
func sync_opponents(others: Dictionary, remotes: Dictionary = {}) -> void:
	_remotes = remotes
	_centers.clear()
	for id: int in others:
		var state: Dictionary = others[id]
		var offset := _pose.chest_offset(state)
		_centers[id] = offset if remotes.has(id) else state.pos + offset
	if not _centers.has(_remote_slot): _remote_slot = -1

func _scan_online(gun: String, rig: PlayerCameraRig, audio: TacticalAudio, space: PhysicsDirectSpaceState3D) -> void:
	var cam := rig.camera
	var forward := -cam.global_basis.z
	_assist.begin(space, gun, rig.ads_blend, rig.shot_origin(), cam.global_position, forward, forward.cross(Vector3.UP).normalized())
	for id: int in _centers:
		var p: Vector3 = _centers[id]
		if _remotes.has(id):
			var remote := _remotes[id] as Node3D
			if not is_instance_valid(remote) or remote.is_queued_for_deletion(): continue
			p += remote.global_position
		_assist.consider(id,p)
	if _assist.index > 0 and _assist.index != _remote_slot and audio:
		audio.play("smart_lock", -10.5, 1.0, 0.03)
	target = null
	_remote_slot = _assist.index
	point = _assist.point
	distance = _assist.distance if _remote_slot > 0 else 0.0

func scan(
	gun_id: String,
	active_weapon: String,
	reloading: bool,
	cam_rig: PlayerCameraRig,
	body: Node3D,
	audio: TacticalAudio
) -> void:
	if not WeaponSpecs.is_smart_aim(gun_id) or active_weapon != "rifle" or reloading:
		clear()
		return
	if cam_rig == null or cam_rig.camera == null or body == null or not body.is_inside_tree():
		clear()
		return
	var cam: Camera3D = cam_rig.camera
	var tree: SceneTree = body.get_tree()
	var space: PhysicsDirectSpaceState3D = body.get_world_3d().direct_space_state
	if tree == null or space == null:
		clear()
		return
	if not _centers.is_empty():
		_scan_online(gun_id,cam_rig,audio,space)
		return

	var max_range := WeaponSpecs.smart_range(gun_id)
	var cam_inv: Transform3D = cam.global_transform.affine_inverse()
	var tan_v: float = tan(deg_to_rad(cam.fov * 0.5))
	var vp := cam.get_viewport()
	var vp_size := vp.get_visible_rect().size if vp != null else Vector2(1920.0, 1080.0)
	var aspect: float = (vp_size.x / vp_size.y) if vp_size.y > 1.0 else (16.0 / 9.0)
	var tan_h: float = tan_v * aspect
	var los_origin := cam_rig.shot_origin()

	var best: TargetBot = null
	var best_pt := Vector3.ZERO
	var best_dist := INF
	for node: Node in tree.get_nodes_in_group("target_bots"):
		if not (node is TargetBot):
			continue
		var bot := node as TargetBot
		if not bot.alive or not bot.is_inside_tree():
			continue
		var pt: Vector3 = bot.get_aim_point()
		# Camera framing controls visibility, but its boom must not consume lock range.
		var dist := los_origin.distance_to(pt)
		if dist > max_range or dist < 0.25 or dist >= best_dist:
			continue
		var local: Vector3 = cam_inv * pt
		if local.z >= -0.15:
			continue
		var depth: float = -local.z
		if absf(local.y) > depth * tan_v or absf(local.x) > depth * tan_h:
			continue
		_los.from = los_origin
		_los.to = pt
		if not space.intersect_ray(_los).is_empty():
			continue
		best = bot
		best_pt = pt
		best_dist = dist

	if best != null and best != target and audio != null:
		audio.play("smart_lock", -10.5, 1.0, 0.03)
	target = best
	point = best_pt
	distance = best_dist if best != null else 0.0
