class_name WeaponCombat
extends RefCounted

# Weapon state, loadout primary/secondary slot management, reload & reload cancel,
# sub-tick fire cadence, bolt-action audio & Death Knell stacking, delegating
# charge-draw weapons to BowChargeController, auto-aim locking to SmartLockScanner,
# hitscan/recoil to BallisticsSolver, and melee combos to MeleeCombat.

signal prepare_shot()
signal hit_confirmed(killed: bool, is_headshot: bool)
signal shot_fired(start_pos: Vector3, end_pos: Vector3, hit_normal: Vector3, hit_world: bool, surface: String)
signal slam_shockwave_fx(pos: Vector3)
signal slam_preview_updated(visible: bool, world_pos: Vector3)
signal melee_slash_fx(pos: Vector3, basis: Basis, kind: String, color: Color)
signal wall_attack_fx(pos: Vector3, dir: Vector3)

const BowCharge = preload("res://scripts/player/bow_charge_controller.gd")
const SmartScanner = preload("res://scripts/player/smart_lock_scanner.gd")

var ammo := {}
var overdrive: float = 0.0
var knell_stacks: int = 0

var bow_ctrl := BowCharge.new()
var smart_scanner := SmartScanner.new()
var ballistics := BallisticsSolver.new()
var melee := MeleeCombat.new()

var _body: CharacterBody3D
var _cam_rig: PlayerCameraRig
var _audio: TacticalAudio
var _viewmodel: ViewmodelRig
var _cancel_cb: Callable
var _emit_cancel_cb: Callable

var active_weapon: String = "rifle"   # "rifle" (selected_gun) or "blade"
var selected_gun: String = WeaponSpecs.DEFAULT_GUN
var primary_gun: String = WeaponSpecs.DEFAULT_GUN
var secondary_gun: String = WeaponSpecs.DEFAULT_SECONDARY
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

# --- Forwarded Sub-Controller Properties (Stable Public Contract) ---
var bow_drawing: bool:
	get: return bow_ctrl.drawing
	set(v): bow_ctrl.drawing = v
var bow_charge: float:
	get: return bow_ctrl.charge
	set(v): bow_ctrl.charge = v
var bow_tier: int:
	get: return bow_ctrl.tier
	set(v): bow_ctrl.tier = v
var smart_lock_target: TargetBot:
	get: return smart_scanner.target
var smart_lock_point: Vector3:
	get: return smart_scanner.point
var smart_lock_dist: float:
	get: return smart_scanner.distance
var combat: String:
	get: return melee.combat
	set(v): melee.combat = v
var selected_melee: String:
	get: return melee.selected_melee
	set(v): melee.selected_melee = WeaponSpecs.resolve_melee_id(v)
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

	ballistics.setup(sfx, vm, cam_rig, shot_ray)
	melee.setup(body, sfx, cam_rig)
	melee.selected_melee = LoadoutManager.resolve_melee_for_secondary(secondary_gun)

	ballistics.hit_confirmed.connect(hit_confirmed.emit)
	ballistics.shot_fired.connect(shot_fired.emit)
	melee.hit_confirmed.connect(hit_confirmed.emit)
	melee.slam_shockwave_fx.connect(slam_shockwave_fx.emit)
	melee.slam_preview_updated.connect(slam_preview_updated.emit)
	melee.melee_slash_fx.connect(melee_slash_fx.emit)
	melee.wall_attack_fx.connect(wall_attack_fx.emit)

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
	return bow_ctrl.get_tier(selected_gun)

func get_bow_damage() -> float:
	return bow_ctrl.get_damage(selected_gun)

func cancel_bow_draw() -> void:
	bow_ctrl.cancel()

func clear_smart_lock() -> void:
	smart_scanner.clear()

func refresh_smart_lock() -> void:
	smart_scanner.scan(selected_gun, active_weapon, reload_timer > 0.0, _cam_rig, _body, _audio)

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
	if WeaponSpecs.STATS.has(sec) or WeaponSpecs.is_melee_weapon(sec):
		secondary_gun = sec
	selected_melee = LoadoutManager.resolve_melee_for_secondary(secondary_gun)
	restrict_loadout = restrict
	var sec_is_gun := WeaponSpecs.STATS.has(secondary_gun)
	var current_allowed := selected_gun == primary_gun or (sec_is_gun and selected_gun == secondary_gun)
	if equip_primary or (restrict_loadout and not current_allowed):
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

func equip_melee_slot() -> void:
	if not WeaponSpecs.is_melee_weapon(secondary_gun):
		return
	if melee.combat != "NONE":
		_cancel_cb.call("WEAPON SWAP")
	if reload_timer > 0.0:
		reload_timer = 0.0
		_emit_cancel_cb.call("RELOAD", "SWAP")
	clear_trigger_queue()
	clear_smart_lock()
	if active_weapon != "blade":
		active_weapon = "blade"
		_audio.play("weapon_swap", -7.0, 1.12)

func select_slot_index(slot_idx: int) -> void:
	if restrict_loadout:
		if slot_idx == 0:
			switch_gun(primary_gun)
		elif slot_idx == 1:
			if WeaponSpecs.is_melee_weapon(secondary_gun):
				equip_melee_slot()
			else:
				switch_gun(secondary_gun)
		return
	if slot_idx >= 0 and slot_idx < WeaponSpecs.GUN_ORDER.size():
		switch_gun(WeaponSpecs.GUN_ORDER[slot_idx])

func cycle_gun(delta_i: int) -> void:
	if restrict_loadout:
		if WeaponSpecs.is_melee_weapon(secondary_gun):
			if active_weapon == "blade":
				switch_gun(primary_gun)
			else:
				equip_melee_slot()
		else:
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
	var was_blade := active_weapon == "blade"
	active_weapon = "rifle"
	if selected_gun != target_gun or was_blade:
		var changed_gun := selected_gun != target_gun
		selected_gun = target_gun
		clear_trigger_queue()
		clear_smart_lock()
		if changed_gun:
			overdrive = 0.0
			knell_stacks = 0
			_bolt_audio_timer = -1.0
			ballistics.reset_spray()
		shoot_cooldown = 0.18 if changed_gun else 0.08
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
		_tick_charge_trigger(dt, held, melee_pending)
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

func _tick_charge_trigger(dt: float, held: bool, melee_pending: bool) -> void:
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

	var release_dmg := bow_ctrl.step(
		selected_gun, dt, held, _tap_life > 0.0, _fire_rearm_required,
		shoot_cooldown, get_current_ammo(), _audio, try_start_reload
	)
	if bow_ctrl.drawing:
		active_weapon = "rifle"
		_tap_life = 0.0
	if release_dmg > 0.0:
		_tap_life = 0.0
		_perform_shoot(release_dmg)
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
	var is_smart := WeaponSpecs.is_smart_aim(selected_gun)
	if is_smart:
		refresh_smart_lock()
	if overdrive <= 0.0:
		ammo[selected_gun] = int(ammo[selected_gun]) - 1

	var bonus_hs: float = 0.0
	if WeaponSpecs.has_death_knell(selected_gun) and overdrive > 0.0 and knell_stacks > 0:
		bonus_hs = float(knell_stacks) * float(stats.get("death_knell_crit_bonus", 0.5))

	var lock_bot: TargetBot = smart_scanner.target if is_smart else null
	var lock_pt: Vector3 = smart_scanner.point if lock_bot != null else Vector3.ZERO
	var cadence := ballistics.fire_discharge(selected_gun, override_damage, bonus_hs, lock_bot, lock_pt)

	if WeaponSpecs.has_death_knell(selected_gun) and ballistics.headshot:
		overdrive = float(stats.get("death_knell_duration", 2.0))
		knell_stacks = mini(int(stats.get("death_knell_max_stacks", 3)), knell_stacks + 1)
		ammo[selected_gun] = int(stats.mag)

	if WeaponSpecs.is_bolt_action(selected_gun) and get_current_ammo() > 0:
		_bolt_audio_timer = float(stats.get("bolt_audio_delay", 0.15))

	shoot_cooldown += cadence
	if get_current_ammo() <= 0:
		try_start_reload()

func try_start_melee(
	wish_dir: Vector3,
	grounded: bool,
	locomotion: String,
	crouching: bool,
	wall_action: String,
	wall_normal: Vector3,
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
	active_weapon = "rifle" if WeaponSpecs.is_gun_butt(selected_melee) else "blade"
	melee.start_melee(wish_dir, grounded, locomotion, crouching, wall_action, wall_normal, clear_move_state_cb)
	return true

func update_combat(dt: float) -> float:
	return melee.update_combat(dt)

func resolve_slam_landing() -> float:
	return melee.resolve_slam_landing()

func update_slam_preview() -> void:
	melee.update_slam_preview()

func melee_hit_check(kind: String, origin: Vector3, dir: Vector3, reach: float, damage: float) -> int:
	return melee.melee_hit_check(kind, origin, dir, reach, damage)
