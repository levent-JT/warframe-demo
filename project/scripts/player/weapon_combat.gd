class_name WeaponCombat
extends RefCounted

# Weapon state, ammo tracking, weapon switching, reload & reload cancel,
# sub-tick fire cadence, AWP bolt-action cycle audio, Warframe Knell Prime Death Knell stacking,
# Bow 2.5s stepped charge (50 + 50 per 0.5s), Smart Pistol 50m FOV nearest-enemy auto-aim,
# and clean coordination of BallisticsSolver & MeleeCombat.

signal prepare_shot()
signal hit_confirmed(killed: bool, is_headshot: bool)
signal shot_fired(start_pos: Vector3, end_pos: Vector3, hit_normal: Vector3, hit_world: bool, surface: String)
signal slam_shockwave_fx(pos: Vector3)
signal slam_preview_updated(visible: bool, world_pos: Vector3)

var ammo := {}
var overdrive: float = 0.0
var knell_stacks: int = 0

# Bow 2.5s draw-charge state
var bow_drawing: bool = false
var bow_charge: float = 0.0
var bow_tier: int = 0

# Smart Pistol 50m FOV nearest-enemy live lock state
var smart_lock_target: TargetBot = null
var smart_lock_point: Vector3 = Vector3.ZERO
var smart_lock_dist: float = 0.0

var ballistics := BallisticsSolver.new()
var melee := MeleeCombat.new()

var _body: CharacterBody3D
var _cam_rig: PlayerCameraRig
var _audio: TacticalAudio
var _viewmodel: ViewmodelRig
var _cancel_cb: Callable
var _emit_cancel_cb: Callable
var _smart_los := PhysicsRayQueryParameters3D.new()

var active_weapon: String = "rifle"   # "rifle" (selected_gun) or "blade"
var selected_gun: String = WeaponSpecs.DEFAULT_GUN
var primary_gun: String = WeaponSpecs.DEFAULT_GUN
var secondary_gun: String = "deagle"
var restrict_loadout: bool = false

var reload_timer: float = 0.0
var reload_duration: float = 2.0
var _reload_mid_sfx_played: bool = false
var _bolt_audio_timer: float = -1.0

var _burst_left := 0
var _fire_rearm_required := false
var _was_firing: bool = false
var _tap_life: float = 0.0
var shoot_cooldown: float = 0.0

# Forwarded Ballistics & Melee state for PlayerController
var combat: String:
	get: return melee.combat
	set(v): melee.combat = v
var combat_timer: float:
	get: return melee.combat_timer
	set(v): melee.combat_timer = v
var combat_duration: float:
	get: return melee.combat_duration
	set(v): melee.combat_duration = v
var melee_combo_count: int:
	get: return melee.melee_combo_count
	set(v): melee.melee_combo_count = v
var slam_dive_dir: Vector3:
	get: return melee.slam_dive_dir
	set(v): melee.slam_dive_dir = v
var recoil_kick: float:
	get: return ballistics.recoil_kick
	set(v): ballistics.recoil_kick = v
var recoil_offset: Vector2:
	get: return ballistics.recoil_offset
	set(v): ballistics.recoil_offset = v
var recoil_roll: float:
	get: return ballistics.recoil_roll
	set(v): ballistics.recoil_roll = v

func setup(
	body: CharacterBody3D,
	sfx: TacticalAudio,
	vm: ViewmodelRig,
	cam_rig: PlayerCameraRig,
	shot_ray: RayCast3D,
	cancel_cb: Callable,
	emit_cancel_cb: Callable
) -> void:
	_fill_magazines()
	_body = body
	_cam_rig = cam_rig
	_audio = sfx
	_viewmodel = vm
	_cancel_cb = cancel_cb
	_emit_cancel_cb = emit_cancel_cb
	_smart_los.collision_mask = 1

	ballistics.setup(sfx, vm, cam_rig, shot_ray)
	melee.setup(body, sfx, cam_rig)

	ballistics.hit_confirmed.connect(hit_confirmed.emit)
	ballistics.shot_fired.connect(shot_fired.emit)
	melee.hit_confirmed.connect(hit_confirmed.emit)
	melee.slam_shockwave_fx.connect(slam_shockwave_fx.emit)
	melee.slam_preview_updated.connect(slam_preview_updated.emit)

func _fill_magazines() -> void:
	for gun in WeaponSpecs.GUN_ORDER:
		ammo[gun] = int(WeaponSpecs.STATS[gun].mag)

func reset() -> void:
	reload_timer = 0.0
	overdrive = 0.0
	knell_stacks = 0
	_bolt_audio_timer = -1.0
	cancel_bow_draw()
	clear_smart_lock()
	active_weapon = "rifle"
	_fill_magazines()
	clear_trigger_queue()
	shoot_cooldown = 0.0
	ballistics.reset()
	melee.reset()

func get_current_ammo() -> int:
	return int(ammo[selected_gun])

func get_current_max_ammo() -> int:
	return int(WeaponSpecs.STATS[selected_gun].mag)

func get_bow_tier() -> int:
	var stats: Dictionary = WeaponSpecs.STATS["bow"]
	var step_s := float(stats.get("bow_step_sec", 0.5))
	var max_c := float(stats.get("bow_max_charge", 2.5))
	var max_tiers := int(roundf(max_c / maxf(0.01, step_s)))
	return mini(max_tiers, int(floor((bow_charge + 0.0001) / maxf(0.01, step_s))))

func get_bow_damage() -> float:
	var stats: Dictionary = WeaponSpecs.STATS["bow"]
	return float(stats.damage) + float(get_bow_tier()) * float(stats.get("bow_step_damage", 50.0))

func cancel_bow_draw() -> void:
	bow_drawing = false
	bow_charge = 0.0
	bow_tier = 0

func clear_smart_lock() -> void:
	smart_lock_target = null
	smart_lock_point = Vector3.ZERO
	smart_lock_dist = 0.0

func refresh_smart_lock() -> void:
	if selected_gun != "smart_pistol" or active_weapon != "rifle" or reload_timer > 0.0:
		clear_smart_lock()
		return
	if _cam_rig == null or _cam_rig.camera == null or _body == null or not _body.is_inside_tree():
		clear_smart_lock()
		return
	var cam: Camera3D = _cam_rig.camera
	var tree: SceneTree = _body.get_tree()
	var space: PhysicsDirectSpaceState3D = _body.get_world_3d().direct_space_state
	if tree == null or space == null:
		clear_smart_lock()
		return

	var max_range: float = float(WeaponSpecs.STATS["smart_pistol"].get("smart_range", 50.0))
	var cam_pos: Vector3 = cam.global_position
	var cam_inv: Transform3D = cam.global_transform.affine_inverse()
	var tan_v: float = tan(deg_to_rad(cam.fov * 0.5))
	var vp := cam.get_viewport()
	var vp_size := vp.get_visible_rect().size if vp != null else Vector2(1920.0, 1080.0)
	var aspect: float = (vp_size.x / vp_size.y) if vp_size.y > 1.0 else (16.0 / 9.0)
	var tan_h: float = tan_v * aspect
	var los_origin: Vector3 = (_cam_rig.eye_origin - Vector3.UP * 0.14) if _cam_rig.third_person else cam_pos

	var best: TargetBot = null
	var best_pt := Vector3.ZERO
	var best_dist := INF
	for node: Node in tree.get_nodes_in_group("target_bots"):
		if not (node is TargetBot):
			continue
		var bot := node as TargetBot
		if not bot.alive or not bot.is_inside_tree():
			continue
		var chest_y: float = bot._body_col.position.y if bot._body_col != null else 1.05
		var pt: Vector3 = bot.global_position + Vector3(0.0, chest_y, 0.0)
		var dist: float = cam_pos.distance_to(pt)
		if dist > max_range or dist < 0.25 or dist >= best_dist:
			continue
		var local: Vector3 = cam_inv * pt
		if local.z >= -0.15:
			continue
		var depth: float = -local.z
		if absf(local.y) > depth * tan_v or absf(local.x) > depth * tan_h:
			continue
		_smart_los.from = los_origin
		_smart_los.to = pt
		if not space.intersect_ray(_smart_los).is_empty():
			continue
		best = bot
		best_pt = pt
		best_dist = dist

	if best != null and best != smart_lock_target and _audio != null:
		_audio.play("smart_lock", -10.5, 1.0, 0.03)
	smart_lock_target = best
	smart_lock_point = best_pt
	smart_lock_dist = best_dist if best != null else 0.0

func cancel_combat_state() -> String:
	return melee.cancel_combat_state()

func clear_trigger_queue() -> void:
	_burst_left = 0
	_tap_life = 0.0
	_was_firing = false
	_fire_rearm_required = false
	cancel_bow_draw()

func queue_fire_tap() -> void:
	_fire_rearm_required = false
	if melee.combat != "NONE":
		_cancel_cb.call("SHOOT")
		active_weapon = "rifle"
	_tap_life = maxf(_tap_life, 0.105) if reload_timer <= 0.0 else 0.0

func clear_melee_started() -> void:
	melee.clear_started()

func set_loadout_weapons(pri: String, sec: String, restrict: bool, equip_primary: bool = true) -> void:
	if WeaponSpecs.STATS.has(pri):
		primary_gun = pri
	if WeaponSpecs.STATS.has(sec):
		secondary_gun = sec
	restrict_loadout = restrict
	if equip_primary or (restrict_loadout and selected_gun != primary_gun and selected_gun != secondary_gun):
		reload_timer = 0.0
		overdrive = 0.0
		knell_stacks = 0
		_bolt_audio_timer = -1.0
		clear_trigger_queue()
		clear_smart_lock()
		active_weapon = "rifle"
		selected_gun = primary_gun
		_fill_magazines()
		ballistics.reset_spray()

func select_slot_index(slot_idx: int) -> void:
	if restrict_loadout:
		if slot_idx == 0:
			switch_gun(primary_gun)
		elif slot_idx == 1:
			switch_gun(secondary_gun)
		return
	if slot_idx >= 0 and slot_idx < WeaponSpecs.GUN_ORDER.size():
		switch_gun(WeaponSpecs.GUN_ORDER[slot_idx])

func cycle_gun(delta_i: int) -> void:
	if restrict_loadout:
		switch_gun(secondary_gun if selected_gun == primary_gun else primary_gun)
		return
	var order := WeaponSpecs.GUN_ORDER
	var idx: int = order.find(selected_gun)
	switch_gun(order[(idx + delta_i + order.size()) % order.size()])

func switch_gun(target_gun: String) -> void:
	if not WeaponSpecs.STATS.has(target_gun):
		return
	if melee.combat != "NONE":
		_cancel_cb.call("WEAPON SWAP")
	if reload_timer > 0.0:
		reload_timer = 0.0
		_emit_cancel_cb.call("RELOAD", "SWAP")
	active_weapon = "rifle"
	if selected_gun != target_gun:
		selected_gun = target_gun
		clear_trigger_queue()
		clear_smart_lock()
		overdrive = 0.0
		knell_stacks = 0
		_bolt_audio_timer = -1.0
		ballistics.reset_spray()
		shoot_cooldown = 0.18
		_viewmodel.trigger_gun_swap()
		_audio.play("weapon_swap", -7.0)

func try_start_reload() -> void:
	if reload_timer > 0.0 or get_current_ammo() >= get_current_max_ammo():
		return
	if melee.combat != "NONE":
		_cancel_cb.call("RELOAD")
	active_weapon = "rifle"
	reload_duration = float(WeaponSpecs.STATS[selected_gun].reload)
	reload_timer = reload_duration
	_bolt_audio_timer = -1.0
	clear_trigger_queue()
	clear_smart_lock()
	_reload_mid_sfx_played = false
	_audio.play("reload_out", -6.0)

func tick_timers(dt: float) -> void:
	if overdrive > 0.0:
		overdrive = maxf(0.0, overdrive - dt)
		if overdrive <= 0.0:
			knell_stacks = 0
	if _bolt_audio_timer > 0.0:
		_bolt_audio_timer -= dt
		if _bolt_audio_timer <= 0.0:
			_bolt_audio_timer = -1.0
			_audio.play("reload_bolt", -6.5, 0.94)
	melee.tick_combo_timer(dt)
	if reload_timer > 0.0:
		reload_timer -= dt
		if not _reload_mid_sfx_played and reload_timer <= reload_duration * 0.48:
			_reload_mid_sfx_played = true
			_audio.play("reload_in", -6.0)
		if reload_timer <= 0.0:
			reload_timer = 0.0
			ammo[selected_gun] = get_current_max_ammo()
			_audio.play("reload_bolt", -6.0)

func decay_recoil_kick(dt: float) -> void:
	ballistics.decay_recoil_kick(dt)

func absorb_vertical_recoil(dpitch: float) -> float:
	return ballistics.absorb_vertical_recoil(dpitch)

func update_recoil_render(dt: float, held: bool) -> void:
	ballistics.update_recoil_render(dt, held, selected_gun)

func has_queued_tap() -> bool:
	return _tap_life > 0.0

func hold_trigger() -> void:
	pass

func tick_trigger(dt: float, held: bool, can_fire: bool, melee_pending: bool) -> void:
	if not can_fire:
		clear_trigger_queue()
		return
	if melee.combat == "NONE":
		_fire_rearm_required = false
	elif held and _tap_life <= 0.0:
		_fire_rearm_required = true

	if WeaponSpecs.is_bow(selected_gun):
		_tick_bow_trigger(dt, held, melee_pending)
		return

	if melee.started_this_tick or melee_pending or melee.combat != "NONE":
		_burst_left = 0
	if _tap_life > 0.0 and melee.combat != "NONE":
		_cancel_cb.call("SHOOT")
		active_weapon = "rifle"
	var continuous: bool = held and not _fire_rearm_required and (overdrive > 0.0 or String(WeaponSpecs.STATS[selected_gun].fire_mode) == "auto")
	var requested: bool = (continuous or _burst_left > 0 or _tap_life > 0.0) and reload_timer <= 0.0 and (_tap_life > 0.0 or (not melee.started_this_tick and not melee_pending))
	if _tap_life > 0.0 and shoot_cooldown > _tap_life and not continuous and _burst_left == 0:
		requested = false
	var remaining: float = shoot_cooldown - dt
	if not requested:
		shoot_cooldown = maxf(0.0, remaining)
		_was_firing = false
		_tap_life = maxf(0.0, _tap_life - dt)
		return

	shoot_cooldown = maxf(-0.10, remaining) if _was_firing else maxf(0.0, remaining)
	_was_firing = true
	while shoot_cooldown <= 0.0:
		_tap_life = 0.0
		var stats: Dictionary = WeaponSpecs.STATS[selected_gun]
		if stats.has("burst") and _burst_left == 0:
			_burst_left = mini(int(stats.burst), get_current_ammo())
		_perform_shoot()
		if _burst_left > 0:
			_burst_left -= 1
			if _burst_left == 0:
				shoot_cooldown += float(stats.pause)
		if reload_timer > 0.0 or (not continuous and _burst_left == 0):
			shoot_cooldown = maxf(0.0, shoot_cooldown)
			break
	_tap_life = maxf(0.0, _tap_life - dt)

func _tick_bow_trigger(dt: float, held: bool, melee_pending: bool) -> void:
	shoot_cooldown = maxf(0.0, shoot_cooldown - dt)
	if melee.started_this_tick or melee_pending or reload_timer > 0.0:
		cancel_bow_draw()
		_tap_life = maxf(0.0, _tap_life - dt)
		return
	if _tap_life > 0.0 and melee.combat != "NONE":
		_cancel_cb.call("SHOOT")
		active_weapon = "rifle"
	if melee.combat != "NONE":
		cancel_bow_draw()
		_tap_life = maxf(0.0, _tap_life - dt)
		return

	var max_charge := float(WeaponSpecs.STATS["bow"].get("bow_max_charge", 2.5))
	if bow_drawing:
		if held:
			bow_charge = minf(max_charge, bow_charge + dt)
			var new_tier := get_bow_tier()
			if new_tier > bow_tier:
				bow_tier = new_tier
				_audio.play("bow_draw", -9.0, 0.96 + 0.11 * float(bow_tier))
		else:
			var dmg := get_bow_damage()
			cancel_bow_draw()
			_tap_life = 0.0
			_perform_shoot(dmg)
	else:
		if shoot_cooldown <= 0.0:
			if held and not _fire_rearm_required:
				if get_current_ammo() <= 0:
					try_start_reload()
				else:
					active_weapon = "rifle"
					bow_drawing = true
					bow_charge = 0.0
					bow_tier = 0
					_tap_life = 0.0
					_audio.play("bow_draw", -10.5, 0.88)
			elif _tap_life > 0.0:
				_tap_life = 0.0
				_perform_shoot(float(WeaponSpecs.STATS["bow"].damage))
	_tap_life = maxf(0.0, _tap_life - dt)

func _perform_shoot(override_damage: float = -1.0) -> void:
	if melee.combat != "NONE":
		_cancel_cb.call("SHOOT")
	active_weapon = "rifle"

	if get_current_ammo() <= 0:
		try_start_reload()
		return

	prepare_shot.emit()
	var stats: Dictionary = WeaponSpecs.STATS[selected_gun]
	if selected_gun == "smart_pistol":
		refresh_smart_lock()
	if overdrive <= 0.0:
		ammo[selected_gun] = int(ammo[selected_gun]) - 1

	var bonus_hs: float = 0.0
	if selected_gun == "knell" and overdrive > 0.0 and knell_stacks > 0:
		bonus_hs = float(knell_stacks) * float(stats.get("death_knell_crit_bonus", 0.5))

	var lock_bot: TargetBot = smart_lock_target if selected_gun == "smart_pistol" else null
	var lock_pt: Vector3 = smart_lock_point if lock_bot != null else Vector3.ZERO
	var cadence := ballistics.fire_discharge(selected_gun, override_damage, bonus_hs, lock_bot, lock_pt)

	# Warframe Knell Prime Death Knell: headshot grants/refreshes 2.0s infinite-ammo full-auto + stacks +0.5x crit (max 3).
	if bool(stats.get("death_knell", false)) and ballistics.headshot:
		overdrive = float(stats.get("death_knell_duration", 2.0))
		var max_st := int(stats.get("death_knell_max_stacks", 3))
		knell_stacks = mini(max_st, knell_stacks + 1)
		ammo[selected_gun] = int(stats.mag)

	# AWP bolt-action cycle sound after shot if magazine still has rounds.
	if bool(stats.get("bolt_action", false)) and get_current_ammo() > 0:
		_bolt_audio_timer = float(stats.get("bolt_audio_delay", 0.15))

	shoot_cooldown += cadence
	if get_current_ammo() <= 0:
		try_start_reload()

func try_start_melee(
	wish_dir: Vector3,
	grounded: bool,
	locomotion: String,
	crouching: bool,
	clear_move_state_cb: Callable
) -> bool:
	if not melee.can_start_melee():
		return false
	if reload_timer > 0.0:
		reload_timer = 0.0
		_emit_cancel_cb.call("RELOAD", "MELEE")
	clear_trigger_queue()
	clear_smart_lock()
	_fire_rearm_required = true
	active_weapon = "blade"
	melee.start_melee(wish_dir, grounded, locomotion, crouching, clear_move_state_cb)
	return true

func update_combat(dt: float) -> float:
	return melee.update_combat(dt)

func resolve_slam_landing() -> float:
	return melee.resolve_slam_landing()

func update_slam_preview() -> void:
	melee.update_slam_preview()

func melee_hit_check(kind: String, origin: Vector3, dir: Vector3, reach: float, damage: float) -> int:
	return melee.melee_hit_check(kind, origin, dir, reach, damage)
