class_name BallisticsSolver
extends RefCounted

# CS2/Valorant decoupled recoil & spray accumulation/recovery,
# hitscan single-ray + stratified 9-pellet shotgun raycasting,
# victim deduplication, 2.0x headshot & armor surface detection,
# and shot_fired / hit_confirmed dispatch.

const Feedback = preload("res://scripts/player/combat_feedback.gd")
var feedback := Feedback.new()
signal hit_confirmed(killed: bool, is_headshot: bool)
signal shot_fired(start_pos: Vector3, end_pos: Vector3, hit_normal: Vector3, hit_world: bool, surface: String)

var headshot := false
var _audio: TacticalAudio
var _viewmodel: ViewmodelRig
var _cam_rig: PlayerCameraRig
var _cover := PhysicsRayQueryParameters3D.new()
signal discharge_started()
var _shot_ray: RayCast3D

# One possible target per pellet. Resolve the entire pattern before
# disabling a defeated target, so pellets cannot punch through a dying bot.
var _victims: Array[TargetBot] = []
var _damage := PackedFloat32Array()
var _critical := PackedByteArray()
var _points := PackedVector3Array()

var _spray_count: int = 0
var _spray_decay_timer: float = 0.0
var recoil_kick: float = 0.0
var recoil_offset := Vector2.ZERO      # Smooth CS2/Valorant decoupled recoil (pitch, yaw)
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
		capacity = maxi(capacity,WeaponSpecs.pellet_count(gun))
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
	recoil_kick = lerpf(recoil_kick, 0.0, minf(1.0, 18.0 * dt))

func absorb_vertical_recoil(dpitch: float) -> float:
	if dpitch < 0.0:
		var absorb: float = minf(-dpitch, recoil_offset.x)
		recoil_offset.x -= absorb
		recoil_target.x = maxf(0.0, recoil_target.x - absorb)
		return dpitch + absorb
	return dpitch

func update_recoil_render(dt: float, held: bool, selected_gun: String) -> void:
	if not held:
		_spray_decay_timer = minf(_spray_decay_timer, 0.105)
	_spray_decay_timer = maxf(0.0, _spray_decay_timer - dt)
	if _spray_decay_timer <= 0.0:
		_spray_count = 0
	var recovery: float = 1.25 if held and _spray_count > 0 else 13.0
	var follow: float = 42.0 if selected_gun == "shotgun" else 59.0
	# Closed-form response to an exponentially decaying target.
	var f: float = exp(-follow * dt)
	var d: float = exp(-recovery * dt)
	recoil_offset = recoil_offset * f + recoil_target * (follow * (d - f) / (follow - recovery))
	recoil_target *= d
	recoil_roll *= exp(-22.0 * dt)

func fire_discharge(selected_gun: String) -> float:
	headshot = false
	var stats: Dictionary = WeaponSpecs.STATS[selected_gun]
	var is_sg: bool = WeaponSpecs.pellet_count(selected_gun)>1
	var is_smg: bool = selected_gun == "smg"
	_spray_count += 1
	_spray_decay_timer = 0.17 if not is_sg else 0.26

	var ads_blend: float = _cam_rig.ads_blend
	var ads_mult: float = lerpf(1.0, 0.65, ads_blend)
	var weave: float = sin(float(_spray_count) * 0.65)
	discharge_started.emit()
	_resolve_raycast_pattern(selected_gun, is_sg, is_smg, ads_blend, ads_mult)
	var cadence: float = 60.0 / 650.0

	# Silky CS2/COD Decoupled Recoil (ZERO muddy random camera shake, ZERO rifle FOV thrashing!)
	if stats.has("rpm"):
		var spin := smoothstep(1.0,10.0,float(_spray_count)) if stats.has("peak_rpm") else 0.0
		cadence = 60.0 / lerpf(stats.rpm,stats.get("peak_rpm",stats.rpm),spin)
		var impulse := float(stats.kick)
		recoil_kick = minf(1.0,recoil_kick+0.18+impulse*20.0)
		recoil_target.x = minf(0.15,recoil_target.x+impulse*ads_mult)
		recoil_target.y = clampf(recoil_target.y+weave*0.0014*ads_mult,-0.035,0.035)
		recoil_roll = -impulse*0.18
		_audio.play(stats.report,-3.8,stats.pitch+0.26*spin)
	elif is_sg:
		cadence = 0.68
		recoil_kick = minf(1.0, recoil_kick + 0.90)
		recoil_target.x = minf(0.18, recoil_target.x + 0.033 * ads_mult)
		recoil_target.y += 0.0025 * ads_mult
		recoil_roll = -0.005 * ads_mult
		_cam_rig.add_fov_kick(0.75 * ads_mult)
		_audio.play(stats.report, -2.2)
	elif is_smg:
		cadence = 60.0 / 920.0
		recoil_kick = minf(1.0, recoil_kick + 0.24)
		recoil_target.x = minf(0.14, recoil_target.x + 0.0036 * ads_mult)
		recoil_target.y = clampf(recoil_target.y + weave * 0.00095 * ads_mult, -0.05, 0.05)
		recoil_roll = weave * 0.001 * ads_mult
		_audio.play(stats.report, -4.2)
	else:
		cadence = 60.0 / 650.0
		recoil_kick = minf(1.0, recoil_kick + 0.36)
		var climb: float = lerpf(0.006, 0.012, smoothstep(1.0, 8.0, float(_spray_count)))
		recoil_target.x = minf(0.18, recoil_target.x + climb * ads_mult)
		if _spray_count > 3:
			recoil_target.y = clampf(recoil_target.y + weave * 0.0026 * ads_mult, -0.06, 0.06)
		recoil_roll = weave * 0.002 * ads_mult
		_audio.play(stats.report, -3.2)

	if not _cam_rig.third_person:
		_viewmodel.trigger_shot_fx(selected_gun, ads_blend)
	else:
		(_cam_rig.camera.get_parent() as PlayerController).avatar.fired(selected_gun)
	return cadence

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
	is_sg: bool,
	is_smg: bool,
	ads_blend: float,
	ads_mult: float
) -> void:
	var cam: Camera3D = _cam_rig.camera
	var origin: Vector3 = cam.global_position
	var aim_basis: Basis = cam.global_basis
	var fwd: Vector3 = -aim_basis.z
	var right: Vector3 = aim_basis.x
	var up: Vector3 = aim_basis.y
	var player := cam.get_parent() as PlayerController
	var muzzle: Vector3
	if _cam_rig.third_person:
		muzzle = player.avatar.weapon.to_global(WeaponSpecs.get_gun_spec(selected_gun).muzzle_offset)
	else:
		muzzle = _viewmodel.world_muzzle(selected_gun,cam)

	var pellets: int = WeaponSpecs.pellet_count(selected_gun)
	var bloom: float = smoothstep(0.0, 10.0, float(_spray_count))
	var pattern: String = WeaponSpecs.STATS[selected_gun].pattern
	var h_speed := player.get_horizontal_speed() if player else 0.0
	var airborne := (not player.is_on_floor()) if player else false
	var crouching := player.crouching if player else false
	var spread_angle := WeaponSpecs.dynamic_spread(selected_gun, ads_blend, h_speed, airborne, crouching, bloom)
	var hip_factor := 1.0 - clampf(ads_blend, 0.0, 1.0)
	var center_fwd := fwd
	if (pattern == "disk" or pattern == "fan") and hip_factor > 0.05:
		var extra_cone := maxf(0.0, spread_angle - WeaponSpecs.spread(selected_gun, ads_blend)) * 0.55
		if extra_cone > 0.0001:
			var ca := randf() * TAU
			var cr := sqrt(randf()) * extra_cone
			center_fwd = (fwd + right * (cos(ca) * cr) + up * (sin(ca) * cr)).normalized()

	var phase: float = randf() * TAU
	var victim_count: int = 0
	feedback.begin()
	var start := _cam_rig.eye_origin - Vector3.UP*0.14
	var space := cam.get_world_3d().direct_space_state
	var barrel_hit: Dictionary
	if _cam_rig.third_person:
		_cover.from = start
		_cover.to = muzzle
		barrel_hit = space.intersect_ray(_cover)
		if not barrel_hit.is_empty(): muzzle = start
	var any_headshot: bool = false

	for i: int in pellets:
		var dir: Vector3 = center_fwd
		# Hipfire ALWAYS suffers real cone dispersion (including shot #1); full ADS shot #1 stays crisp!
		var apply_spray_cone := pattern == "spray" and (hip_factor > 0.05 or _spray_count > 1)
		if pattern == "fan":
			# A flat fan collapses along the sight line while aiming.
			dir = (center_fwd + right * ((i - 0.5 * (pellets - 1)) * spread_angle)).normalized()
		elif (pattern == "disk" and i > 0) or apply_spray_cone or (pattern == "scope" and spread_angle > 0.0001):
			var a: float = phase + float(i) * 2.399963
			var r: float = sqrt((float(i) - 0.15) / float(pellets - 1) if pattern == "disk" else randf()) * spread_angle
			dir = (center_fwd + right * (cos(a) * r) + up * (sin(a) * r)).normalized()

		_shot_ray.global_transform = Transform3D(Basis.IDENTITY, origin)
		_shot_ray.target_position = dir * 260.0
		if _cam_rig.third_person:
			# Converge at the reticle, then trace again from the body to catch near cover.
			_shot_ray.force_raycast_update()
			var aim := _shot_ray.get_collision_point() if _shot_ray.is_colliding() else origin+dir*260.0
			_shot_ray.global_position = start
			_shot_ray.target_position = start.direction_to(aim)*260.0
		_shot_ray.force_raycast_update()
		if _cam_rig.third_person:
			# Preserve convergence. At point blank a victim can be closer than
			# the end of the barrel. Only solid world geometry can veto the hit.
			var target := _shot_ray.get_collision_point() if _shot_ray.is_colliding() else start+_shot_ray.target_position
			if not barrel_hit.is_empty():
				if start.distance_squared_to(barrel_hit.position)<start.distance_squared_to(target):
					_emit_cover_hit(start,barrel_hit)
					continue
			elif muzzle.distance_squared_to(target)>0.0001:
				_cover.from = muzzle
				_cover.to = target
				var obstruction := space.intersect_ray(_cover)
				if not obstruction.is_empty() and target.distance_squared_to(obstruction.position)>0.000001:
					_emit_cover_hit(muzzle,obstruction)
					continue
		if _shot_ray.is_colliding():
			var col_obj: Object = _shot_ray.get_collider()
			var pt: Vector3 = _shot_ray.get_collision_point()
			var nrm: Vector3 = _shot_ray.get_collision_normal()
			if col_obj.has_meta("bot"):
				var bot: TargetBot = col_obj.get_meta("bot") as TargetBot
				if not bot or not bot.alive:
					shot_fired.emit(muzzle,pt,nrm,false,"")
					continue
				var is_head: bool = bool(col_obj.get_meta("is_head"))
				var dist_m: float = origin.distance_to(pt) if not _cam_rig.third_person else start.distance_to(pt)
				var base_dmg: float = WeaponSpecs.damage_at(selected_gun, dist_m)
				var hs_mult: float = WeaponSpecs.headshot_mult(selected_gun)
				var final_dmg: float = base_dmg * (hs_mult if is_head else 1.0)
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
					any_headshot = true
				shot_fired.emit(muzzle, pt, nrm, false, "armor")
			else:
				var surf: String = str(col_obj.get_meta("surface", "concrete"))
				shot_fired.emit(muzzle, pt, nrm, true, surf)
		else:
			shot_fired.emit(muzzle, origin + dir * 80.0, Vector3.UP, false, "")

	for i: int in victim_count:
		var head := _critical[i] != 0
		var killed := _victims[i].take_damage(_damage[i],fwd,7.5 if is_sg else 4.8,head,_points[i])
		feedback.record(_victims[i],killed,head,false,_points[i])
	headshot = any_headshot
	feedback.finish(_audio)

func _emit_cover_hit(origin: Vector3,hit: Dictionary) -> void:
	shot_fired.emit(origin,hit.position,hit.normal,true,str(hit.collider.get_meta("surface","concrete")))
