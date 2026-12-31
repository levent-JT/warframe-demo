class_name WallParkourSolver
extends RefCounted

# 8-way wall proximity probe, Warframe rhythmic horizontal wall-hop,
# vertical wall climb, RMB wall-latch & latch energy, air-resource refresh,
# and wall-hop spark FX dispatch.

signal wall_hop_fx(point: Vector3, normal: Vector3)

const SIDES := ["front","right","left","right","left","right","left","back"]
var _rays: Array[PhysicsRayQueryParameters3D] = []
var _dirs := PackedVector3Array()
var _body: CharacterBody3D
var _config: ParkourConfig
var _audio: TacticalAudio
var _input: PlayerInputBuffer
var _cam_rig: PlayerCameraRig
var _cancel_cb: Callable

var wall_latch_energy: float = 1.0
var wall_hop_cooldown: float = 0.0
var wall_hold_hop_timer: float = 0.0
var last_wall_normal: Vector3 = Vector3.ZERO
var _last_hop_normal: Vector3 = Vector3.ZERO
var _last_latch_pos: Vector3 = Vector3(INF, INF, INF)
var _last_latch_normal: Vector3 = Vector3.ZERO
var _latched_same_spot_used: bool = false

# Unlike the proximity probe, this plane belongs to an active wall move.
# Keep the actual surface normal for IK and the horizontal one for movement.
var wall_action := "NONE"
var wall_hop_parity := 1.0
var wall_contact_normal := Vector3.ZERO
var wall_contact_point := Vector3.ZERO
var _surface_normal := Vector3.ZERO
var _dash_held := false
const CONTACT_DISTANCE := 0.43

var wall_probe_hit: bool = false
var wall_probe_dist: float = INF
var wall_probe_normal: Vector3 = Vector3.ZERO
var wall_probe_point: Vector3 = Vector3.ZERO
var wall_probe_side: String = "front"

func setup(
	body: CharacterBody3D,
	cfg: ParkourConfig,
	sfx: TacticalAudio,
	input_buf: PlayerInputBuffer,
	cam_rig: PlayerCameraRig,
	cancel_cb: Callable
) -> void:
	_body = body
	_dirs.resize(8)
	_rays.resize(8)
	var exclude: Array[RID] = [body.get_rid()]
	for i in 8:
		_rays[i] = PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.ZERO,1,exclude)
	_config = cfg
	_audio = sfx
	_input = input_buf
	_cam_rig = cam_rig
	_cancel_cb = cancel_cb

func reset() -> void:
	clear_contact()
	wall_hop_parity = 1.0
	_surface_normal = Vector3.ZERO
	wall_latch_energy = 1.0
	wall_hop_cooldown = 0.0
	wall_hold_hop_timer = 0.0
	last_wall_normal = Vector3.ZERO
	_last_hop_normal = Vector3.ZERO
	_last_latch_pos = Vector3(INF, INF, INF)
	_last_latch_normal = Vector3.ZERO
	_latched_same_spot_used = false
	wall_probe_hit = false
	wall_probe_dist = INF
	wall_probe_normal = Vector3.ZERO
	wall_probe_point = Vector3.ZERO
	wall_probe_side = "front"

func clear_latch_memory() -> void:
	_last_latch_pos = Vector3(INF, INF, INF)
	_last_latch_normal = Vector3.ZERO
	_latched_same_spot_used = false

func clear_contact() -> void:
	wall_action = "NONE"
	wall_contact_normal = Vector3.ZERO
	wall_contact_point = Vector3.ZERO
	_dash_held = false

func _contact(action: String) -> void:
	wall_action = action
	wall_contact_point = wall_probe_point
	wall_contact_normal = _surface_normal if not _surface_normal.is_zero_approx() else wall_probe_normal
	last_wall_normal = wall_probe_normal

func tick_cooldowns(dt: float) -> void:
	wall_hop_cooldown = maxf(0.0, wall_hop_cooldown - dt)
	wall_hold_hop_timer = maxf(0.0, wall_hold_hop_timer - dt)
	if wall_hold_hop_timer <= 0.0 and wall_action in ["DASH", "CLIMB"]:
		clear_contact()

func recharge_latch(dt: float) -> void:
	wall_latch_energy = minf(1.0, wall_latch_energy + dt * 3.5)
	clear_latch_memory()

func lockout_after_bullet_jump() -> void:
	clear_contact()
	wall_hop_cooldown = 0.09
	_last_hop_normal = Vector3.ZERO

func update_wall_probe(current_height: float, player_radius: float) -> void:
	var previous := _surface_normal if wall_probe_hit else Vector3.ZERO
	wall_probe_hit = false
	wall_probe_dist = INF
	var space: PhysicsDirectSpaceState3D = _body.get_world_3d().direct_space_state
	var origin: Vector3 = _body.global_position + Vector3(0.0, current_height * 0.56, 0.0)
	# Let the first small push move just past the acquisition radius.
	var reach: float = player_radius + (0.70 if _dash_held else 0.64)
	var fwd: Vector3 = _cam_rig.get_horizontal_forward()
	var right: Vector3 = _cam_rig.get_horizontal_right()

	_dirs[0] = fwd
	_dirs[1] = right
	_dirs[2] = -right
	_dirs[3] = (fwd+right).normalized()
	_dirs[4] = (fwd-right).normalized()
	_dirs[5] = -_dirs[4]
	_dirs[6] = -_dirs[3]
	_dirs[7] = -fwd
	var best_dist := INF
	for i in 8:
		var q := _rays[i]
		q.from = origin
		q.to = origin + _dirs[i]*reach
		var res: Dictionary = space.intersect_ray(q)
		if res.is_empty():
			continue
		var n: Vector3 = res["normal"]
		if absf(n.y) > 0.30:
			continue
		var hit_pt: Vector3 = res["position"]
		var dist: float = origin.distance_to(hit_pt)
		if n.dot(previous) > 0.98: dist -= 0.035
		if dist < best_dist:
			best_dist = dist
			wall_probe_hit = true
			wall_probe_dist = maxf(0.0, origin.distance_to(hit_pt) - player_radius)
			_surface_normal = n.normalized()
			wall_probe_normal = Vector3(n.x, 0.0, n.z).normalized()
			wall_probe_point = hit_pt
			wall_probe_side = SIDES[i]
	if wall_action != "NONE":
		if not wall_probe_hit or wall_probe_normal.dot(last_wall_normal) < 0.85:
			clear_contact()
		else:
			_contact(wall_action)

func pulling_away(wish_dir: Vector3) -> bool:
	return wall_probe_hit and wish_dir.dot(wall_probe_normal) > 0.58

# A tap normally starts on a physics frame where the key is still down.
# Complete the outgoing impulse on early release without restarting the hop.
func update_hold(wish_dir: Vector3, space_held: bool) -> void:
	if not _dash_held:
		return
	var leaving := pulling_away(wish_dir)
	if space_held and not leaving:
		return
	_dash_held = false
	if leaving or wall_hold_hop_timer > _config.wall_hop_interval - 0.14:
		var outward := _body.velocity.dot(wall_probe_normal)
		_body.velocity += wall_probe_normal * maxf(0.0, _config.wall_hop_push_out - outward)

# Only the normal component is damped. A fast approach along the wall
# keeps its full tangent, and a deliberate outward input disables the spring.
func guide_dash(dt: float, wish_dir: Vector3) -> Vector3:
	if not _dash_held:
		return wish_dir
	var wn := wall_probe_normal
	if wall_hold_hop_timer == _config.wall_hop_interval:
		return wish_dir.slide(wn)
	var gap := (_body.global_position - wall_probe_point).dot(wn) - CONTACT_DISTANCE
	var target := clampf(-5.0 * gap, -2.4, 0.0)
	var outward := _body.velocity.dot(wn)
	_body.velocity += wn * (target - outward) * (1.0 - exp(-20.0 * dt))
	return wish_dir.slide(wn)

func can_wall_hop(grounded: bool, space_held: bool, locomotion: String) -> bool:
	if grounded or not wall_probe_hit:
		return false
	# Switching to a different wall face (ping-pong wall hop) bypasses same-wall cooldown.
	var same_wall := not _last_hop_normal.is_zero_approx() and wall_probe_normal.dot(_last_hop_normal) > 0.85
	var blocked := wall_hop_cooldown > 0.0 and (same_wall or _last_hop_normal.is_zero_approx())
	if blocked:
		return false
	return _input.jump_buffer > 0.0 or (space_held and wall_hold_hop_timer <= 0.0 and locomotion != "BULLET_JUMP")

func perform_wall_hop(wish_dir: Vector3, space_held: bool, h_speed: float, refresh_air_cb: Callable) -> void:
	_cancel_cb.call("WALL HOP")
	_input.consume_wall_hop()
	wall_hop_cooldown = 0.11
	wall_hold_hop_timer = _config.wall_hop_interval

	# Warframe signature: wall hop refreshes Bullet Jump, Double Jump, Air Roll & hangtime!
	wall_latch_energy = 1.0
	clear_latch_memory()
	if refresh_air_cb.is_valid():
		refresh_air_cb.call()

	wall_hop_parity = -wall_hop_parity
	var wn: Vector3 = wall_probe_normal
	_last_hop_normal = wn
	var cam_h: Vector3 = _cam_rig.get_horizontal_forward()
	var into_wall: float = cam_h.dot(-wn)
	var tangent := Vector3(-wn.z, 0.0, wn.x)

	if into_wall > 0.58:
		_contact("CLIMB")
		_dash_held = false
		var lat: float = wish_dir.dot(tangent)
		var climb_spd := _config.wall_hop_climb_up_speed + clampf(_cam_rig.pitch, 0.0, 0.8) * 2.2 * sqrt(_config.mobility)
		_body.velocity = tangent * lat * 5.2 - wn * 1.4
		_body.velocity.y = climb_spd
	else:
		_contact("DASH")
		_dash_held = space_held and not pulling_away(wish_dir)
		var pref: Vector3 = wish_dir if absf(wish_dir.dot(tangent)) > 0.01 else cam_h
		if tangent.dot(pref) < 0.0:
			tangent = -tangent
		var hop_spd: float = maxf(_config.wall_hop_forward_speed, h_speed * 0.98)
		var push_out := _config.wall_hop_hold_push if _dash_held else _config.wall_hop_push_out
		# Warframe signature: looking upward while side wall-dashing smoothly gains elevation!
		var look_lift := clampf(_cam_rig.pitch, -0.15, 0.85) * 5.2 * sqrt(_config.mobility)
		_body.velocity = tangent * hop_spd + wn * push_out
		_body.velocity.y = maxf(_config.wall_hop_up_speed * 0.72, _config.wall_hop_up_speed + look_lift)

	_cam_rig.add_fov_kick(6.2)
	_cam_rig.add_dip_impulse(-1.5)
	_cam_rig.add_screen_shake(0.14)
	_audio.play_motion("wall_hop", _body.global_position, 1.0 + clampf(h_speed / 30.0, 0.0, 0.14))
	wall_hop_fx.emit(wall_probe_point, wn)

func can_wall_latch(grounded: bool, aim_held: bool, bullet_jump_timer: float, hangtime_energy: float, wish_dir: Vector3 = Vector3.ZERO) -> bool:
	if grounded or not aim_held or not wall_probe_hit or hangtime_energy <= 0.0 or wall_hop_cooldown > 0.0 or bullet_jump_timer > 0.16:
		return false
	# Keep generous probe reach for wall-hop, but require close surface proximity for wall-latch
	# so high-speed tangential Aim Glides past a wall never get involuntarily snatched to 0 m/s!
	if wall_action != "LATCH":
		if wall_probe_dist > 0.30:
			return false
		var flat_v := Vector3(_body.velocity.x, 0.0, _body.velocity.z)
		var tangent_spd := flat_v.slide(wall_probe_normal).length()
		var pressing_into_wall := wish_dir.dot(-wall_probe_normal) > 0.28
		if tangent_spd > 13.5 and not pressing_into_wall:
			return false
	# Prevent infinite re-latch spam on the exact same static spot without hopping or moving to a fresh wall.
	if _latched_same_spot_used and wall_action != "LATCH":
		var same_plane := not _last_latch_normal.is_zero_approx() and wall_probe_normal.dot(_last_latch_normal) > 0.90
		if same_plane and _body.global_position.distance_squared_to(_last_latch_pos) < 1.44:
			return false
	return true

func step_wall_latch(dt: float, was_latched: bool, refresh_air_cb: Callable) -> float:
	if not was_latched:
		_audio.play_motion("wall_latch", _body.global_position)
		_last_latch_pos = _body.global_position
		_last_latch_normal = wall_probe_normal
		_latched_same_spot_used = true
		if refresh_air_cb.is_valid():
			refresh_air_cb.call()
	_contact("LATCH")
	_dash_held = false
	# Approach the actual face, not the diagonal length of the winning ray.
	# Never teleport the capsule or push into a wall already within reach.
	var gap := (_body.global_position - wall_probe_point).dot(wall_probe_normal) - CONTACT_DISTANCE
	var approach := gap * (1.0 - exp(-18.0 * dt)) / maxf(dt, 0.00001)
	_body.velocity = -wall_probe_normal * clampf(approach, 0.0, 6.0)
	var drain := dt / _config.wall_latch_duration
	wall_latch_energy = maxf(0.0, wall_latch_energy - drain)
	return drain
