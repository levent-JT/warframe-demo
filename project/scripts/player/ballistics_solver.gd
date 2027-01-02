class_name BallisticsSolver
extends RefCounted

# Ultra-low default recoil with explicit recoil for burst weapons,
# hipfire dynamic cone spread + 100% pinpoint ADS (0.0 rad spread),
# Smart Pistol FOV auto-aim steering, Bow variable charge damage, headshot detection,
# victim deduplication, and shot_fired / hit_confirmed dispatch.

const Feedback = preload("res://scripts/player/combat_feedback.gd")
var feedback := Feedback.new()
signal hit_confirmed(killed: bool, is_headshot: bool)
signal shot_fired(start_pos: Vector3, end_pos: Vector3, hit_normal: Vector3, hit_world: bool, surface: String)

var _audio: TacticalAudio
var _viewmodel: ViewmodelRig
var _cam_rig: PlayerCameraRig
var _cover := PhysicsRayQueryParameters3D.new()
signal discharge_started()
signal beam_traced(start: Vector3, end: Vector3, phase: float)
signal beam_cancelled()
var _shot_ray: RayCast3D

var _victims: Array[TargetBot] = []
var _damage := PackedFloat32Array()
var _critical := PackedByteArray()
var _points := PackedVector3Array()

var _spray_count: int = 0
var _spray_decay_timer: float = 0.0
var recoil_kick: float = 0.0
var recoil_offset := Vector2.ZERO      # Decoupled camera recoil (pitch, yaw)
var recoil_target := Vector2.ZERO
var recoil_roll: float = 0.0

func setup(sfx: TacticalAudio, vm: ViewmodelRig, cam_rig: PlayerCameraRig, shot_ray: RayCast3D) -> void:
	_audio = sfx
	feedback.confirmed.connect(hit_confirmed.emit)
	_viewmodel = vm
	_cam_rig = cam_rig
	_shot_ray = shot_ray
	_cover.collision_mask = 1

	var capacity := 1
	for gun: String in WeaponSpecs.GUN_ORDER:
		capacity = maxi(capacity, WeaponSpecs.pellet_count(gun))
	_victims.resize(capacity)
	_damage.resize(capacity)
	_critical.resize(capacity)
	_points.resize(capacity)
	_shot_ray.enabled = false
	_shot_ray.collision_mask = 3

func reset() -> void:
	_spray_count = 0
	_spray_decay_timer = 0.0
	recoil_kick = 0.0
	recoil_offset = Vector2.ZERO
	recoil_target = Vector2.ZERO
	recoil_roll = 0.0

func reset_spray() -> void:
	_spray_count = 0

func decay_recoil_kick(dt: float) -> void:
	recoil_kick = lerpf(recoil_kick, 0.0, minf(1.0, 20.0 * dt))

func absorb_vertical_recoil(dpitch: float) -> float:
	if dpitch < 0.0:
		var absorb: float = minf(-dpitch, recoil_offset.x)
		recoil_offset.x -= absorb
		recoil_target.x = maxf(0.0, recoil_target.x - absorb)
		return dpitch + absorb
	return dpitch

func update_recoil_render(dt: float, held: bool, selected_gun: String) -> void:
	if not held:
		_spray_decay_timer = minf(_spray_decay_timer, 0.14)
	_spray_decay_timer = maxf(0.0, _spray_decay_timer - dt)
	if _spray_decay_timer <= 0.0:
		_spray_count = 0
	var stats: Dictionary = WeaponSpecs.STATS.get(selected_gun, WeaponSpecs.Standard.M4)
	var has_rec := bool(stats.get("has_recoil", false))
	var recovery: float
	var follow: float
	if has_rec:
		# Controlled burst climb that lingers while firing bursts & rewards control.
		recovery = float(stats.get("recoil_recovery_hold", 3.2)) if (_spray_decay_timer > 0.02 and _spray_count > 0) else float(stats.get("recoil_recovery_idle", 11.0))
		follow = 52.0
	else:
		# Overwatch reference: crisp micro-pulse with rapid automatic re-centering.
		recovery = 22.0 if (held and _spray_count > 0) else 28.0
		follow = 65.0
	var f: float = exp(-follow * dt)
	var d: float = exp(-recovery * dt)
	recoil_offset = recoil_offset * f + recoil_target * (follow * (d - f) / (follow - recovery))
	recoil_target *= d
	recoil_roll *= exp(-24.0 * dt)

func trace_beam(gun: String, damage: float, phase: float) -> void:
	_resolve_raycast_pattern(gun, _cam_rig.ads_blend, damage, null, Vector3.ZERO, phase)

func fire_discharge(
	selected_gun: String,
	override_damage: float = -1.0,
	smart_target: TargetBot = null,
	smart_point: Vector3 = Vector3.ZERO
) -> float:
	var stats: Dictionary = WeaponSpecs.STATS[selected_gun]
	var has_rec := bool(stats.get("has_recoil", false))
	_spray_count += 1
	_spray_decay_timer = 0.30 if has_rec else 0.17

	var ads_blend: float = _cam_rig.ads_blend
	var weave: float = sin(float(_spray_count) * 0.95)
	discharge_started.emit()
	_resolve_raycast_pattern(selected_gun, ads_blend, override_damage, smart_target, smart_point,
			1.0 if stats.has("beam_duration") else -1.0)

	var cadence: float = float(stats.get("bow_nock_cd", 60.0 / maxf(1.0, float(stats.get("rpm", 600.0)))))
	var impulse := float(stats.get("kick", 0.0018))

	if has_rec:
		# Burst weapons tune vertical and lateral recoil independently.
		var rec_ads := lerpf(1.0, 0.78, ads_blend)
		var yaw_step := float(stats.get("recoil_yaw", 0.0032))
		recoil_kick = minf(1.0, recoil_kick + 0.32 + impulse * 18.0)
		recoil_target.x = minf(0.18, recoil_target.x + impulse * rec_ads)
		recoil_target.y = clampf(recoil_target.y + weave * yaw_step * rec_ads, -0.055, 0.055)
		recoil_roll = weave * 0.0045 * rec_ads
	else:
		# Overwatch ultra-low default recoil: micro tactile pulse, zero horizontal drift!
		var ow_ads := lerpf(1.0, 0.55, ads_blend)
		recoil_kick = minf(1.0, recoil_kick + 0.14 + impulse * 14.0)
		recoil_target.x = minf(0.022, recoil_target.x + impulse * ow_ads)
		recoil_target.y = 0.0
		recoil_roll = -impulse * 0.12

	var pitch_val := float(stats.get("pitch", 1.0))
	if WeaponSpecs.is_bow(selected_gun) and override_damage > float(stats.get("damage", 50.0)):
		var base_d := float(stats.get("damage", 50.0))
		pitch_val = lerpf(0.94, 1.22, clampf((override_damage - base_d) / 250.0, 0.0, 1.0))
	_audio.play_report(String(stats.report), pitch_val)

	if _cam_rig.first_person_view:
		_viewmodel.trigger_shot_fx(selected_gun, ads_blend)
	else:
		(_cam_rig.camera.get_parent() as PlayerController).avatar.fired(selected_gun)
	return 0.0 if stats.get("uncapped", false) else cadence

func get_live_spread(selected_gun: String) -> float:
	if _cam_rig == null or _cam_rig.camera == null:
		return WeaponSpecs.spread(selected_gun, 0.0)
	var player := _cam_rig.camera.get_parent() as PlayerController
	var h_speed := player.get_horizontal_speed() if player else 0.0
	var airborne := (not player.is_on_floor()) if player else false
	var crouching := player.crouching if player else false
	var bloom := smoothstep(0.0, 10.0, float(_spray_count))
	return WeaponSpecs.dynamic_spread(selected_gun, _cam_rig.ads_blend, h_speed, airborne, crouching, bloom)

func _resolve_raycast_pattern(
	selected_gun: String,
	ads_blend: float,
	override_damage: float,
	smart_target: TargetBot,
	smart_point: Vector3,
	beam_phase := -1.0
) -> void:
	var cam: Camera3D = _cam_rig.camera
	var origin: Vector3 = cam.global_position
	var aim_basis: Basis = cam.global_basis
	var fwd: Vector3 = -aim_basis.z
	var right: Vector3 = aim_basis.x
	var up: Vector3 = aim_basis.y
	var player := cam.get_parent() as PlayerController
	var muzzle: Vector3
	if _cam_rig.first_person_view:
		muzzle = _viewmodel.world_muzzle(selected_gun, cam)
	else:
		muzzle = player.avatar.weapon.to_global(WeaponSpecs.get_gun_spec(selected_gun).muzzle_offset)

	var pellets: int = WeaponSpecs.pellet_count(selected_gun)
	var bloom: float = smoothstep(0.0, 10.0, float(_spray_count))
	var h_speed := player.get_horizontal_speed() if player else 0.0
	var airborne := (not player.is_on_floor()) if player else false
	var crouching := player.crouching if player else false
	var spread_angle := WeaponSpecs.dynamic_spread(selected_gun, ads_blend, h_speed, airborne, crouching, bloom)
	var has_smart_lock := smart_target != null and is_instance_valid(smart_target) and smart_target.alive
	var scanner := player.combat_sys.smart_scanner
	if player.online_match and WeaponSpecs.is_smart_aim(selected_gun) and scanner.has_lock():
		has_smart_lock = true
		smart_point = scanner.point

	var phase: float = randf() * TAU if spread_angle > 0.00005 else 0.0
	var victim_count: int = 0
	feedback.begin()
	var start := _cam_rig.shot_origin()
	# During the push the viewmodel can already be visible while the camera
	# is still behind the eye. Never fire a shot from the shoulder boom.
	var offset_view := origin.distance_squared_to(start) > 0.000001
	var space := cam.get_world_3d().direct_space_state
	var barrel_hit: Dictionary
	if offset_view:
		_cover.from = start
		_cover.to = muzzle
		barrel_hit = space.intersect_ray(_cover)
		if not barrel_hit.is_empty():
			muzzle = start
	var is_heavy := WeaponSpecs.is_heavy_caliber(selected_gun)

	for i: int in pellets:
		var dir: Vector3 = fwd
		if has_smart_lock:
			dir = start.direction_to(smart_point)
		elif spread_angle > 0.00005:
			# One central pellet plus stratified rings. Single-projectile spread stays random.
			var a: float = phase + float(i) * 2.399963
			var radius := randf() if pellets == 1 else (float(i) / float(pellets - 1))
			var r: float = sqrt(radius) * spread_angle
			dir = (fwd + right * (cos(a) * r) + up * (sin(a) * r)).normalized()

		if has_smart_lock:
			_shot_ray.global_transform = Transform3D(Basis.IDENTITY, start)
			_shot_ray.target_position = dir * WeaponSpecs.smart_range(selected_gun)
		else:
			_shot_ray.global_transform = Transform3D(Basis.IDENTITY, origin)
			_shot_ray.target_position = dir * 260.0
			if offset_view:
				_shot_ray.force_raycast_update()
				var aim := _shot_ray.get_collision_point() if _shot_ray.is_colliding() else origin + dir * 260.0
				if player.online_match:
					aim = origin + dir * scanner.remote_depth(origin,dir,origin.distance_to(aim))
				_shot_ray.global_position = start
				_shot_ray.target_position = start.direction_to(aim) * 260.0
		# A lock changes the aim ray only. Both paths obey the same muzzle cover.
		_shot_ray.force_raycast_update()
		var target := _shot_ray.get_collision_point() if _shot_ray.is_colliding() else start + _shot_ray.target_position
		var visual_hit := false
		if player.online_match:
			var ray := _shot_ray.target_position.normalized()
			var limit := start.distance_to(target)
			var depth := scanner.remote_depth(start,ray,limit)
			if depth < limit:
				target = start + ray * depth
				visual_hit = true
		if offset_view:
			if not barrel_hit.is_empty():
				if start.distance_squared_to(barrel_hit.position) < start.distance_squared_to(target):
					_emit_cover_hit(start, barrel_hit, beam_phase)
					continue
			elif muzzle.distance_squared_to(target) > 0.0001:
				_cover.from = muzzle
				_cover.to = target
				var obstruction := space.intersect_ray(_cover)
				if not obstruction.is_empty() and target.distance_squared_to(obstruction.position) > 0.000001:
					_emit_cover_hit(muzzle, obstruction, beam_phase)
					continue

		if visual_hit:
			# Predicted tracers stop on remote bodies. Only the authoritative
			# hit message can flash the reticle or award damage and points.
			if beam_phase >= 0.0: beam_traced.emit(muzzle, target, beam_phase)
			else: shot_fired.emit(muzzle, target, Vector3.UP, false, "")
			continue
		if beam_phase >= 0.0:
			var end := _shot_ray.get_collision_point() if _shot_ray.is_colliding() else start + _shot_ray.target_position
			beam_traced.emit(muzzle, end, beam_phase)
			if override_damage == 0.0 or not _shot_ray.is_colliding() or not _shot_ray.get_collider().has_meta("bot"):
				continue

		if _shot_ray.is_colliding():
			var col_obj: Object = _shot_ray.get_collider()
			var pt: Vector3 = _shot_ray.get_collision_point()
			var nrm: Vector3 = _shot_ray.get_collision_normal()
			if col_obj.has_meta("bot"):
				var bot: TargetBot = col_obj.get_meta("bot") as TargetBot
				if not bot or not bot.alive:
					if beam_phase < 0.0: shot_fired.emit(muzzle, pt, nrm, false, "")
					continue
				var is_head: bool = bool(col_obj.get_meta("is_head"))
				# Use the final hit ray, excluding the third-person camera boom.
				var dist_m := _shot_ray.global_position.distance_to(pt)
				var final_dmg := WeaponSpecs.damage_at(selected_gun, dist_m, override_damage, is_head)
				if final_dmg <= 0.0:
					if beam_phase < 0.0: shot_fired.emit(muzzle, pt, nrm, false, "")
					continue
				var idx: int = 0
				while idx < victim_count and _victims[idx] != bot:
					idx += 1
				if idx == victim_count:
					victim_count += 1
					_victims[idx] = bot
					_damage[idx] = 0.0
					_critical[idx] = 0
					_points[idx] = pt
				_damage[idx] += final_dmg
				if is_head:
					_critical[idx] = 1
					_points[idx] = pt
				if beam_phase < 0.0: shot_fired.emit(muzzle, pt, nrm, false, "armor")
			else:
				var surf: String = str(col_obj.get_meta("surface", "concrete"))
				shot_fired.emit(muzzle, pt, nrm, true, surf)
		else:
			shot_fired.emit(muzzle, origin + dir * 80.0, Vector3.UP, false, "")

	for i: int in victim_count:
		var head := _critical[i] != 0
		var killed := _victims[i].take_damage(_damage[i], fwd, 6.8 if is_heavy else 4.6, head, _points[i])
		feedback.record(_victims[i], killed, head, false, _points[i])
	feedback.finish(_audio)

func _emit_cover_hit(origin: Vector3, hit: Dictionary, beam_phase: float) -> void:
	if beam_phase >= 0.0:
		beam_traced.emit(origin, hit.position, beam_phase)
		return
	shot_fired.emit(origin, hit.position, hit.normal, true, str(hit.collider.get_meta("surface", "concrete")))
