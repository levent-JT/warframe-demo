class_name WeaponCombat
extends RefCounted

# Weapon state, loadout primary/secondary slot management, reload & reload cancel,
# sub-tick fire cadence, bolt and lever timing, delegating
# charge-draw weapons to BowChargeController, auto-aim locking to SmartLockScanner,
# hitscan/recoil to BallisticsSolver, and melee combos to MeleeCombat.

signal prepare_shot()
signal shot_committed()
signal hit_confirmed(killed: bool, is_headshot: bool)
signal shot_fired(start_pos: Vector3, end_pos: Vector3, hit_normal: Vector3, hit_world: bool, surface: String)
signal slam_shockwave_fx(pos: Vector3)
signal slam_preview_updated(visible: bool, world_pos: Vector3)
signal melee_slash_fx(pos: Vector3, basis: Basis, kind: String, color: Color, slash_scale: float, slash_alpha: float)
signal wall_attack_fx(pos: Vector3, dir: Vector3)

const BeamCycle = preload("res://scripts/player/beam_cycle.gd")
const BowCharge = preload("res://scripts/player/bow_charge_controller.gd")
const SmartScanner = preload("res://scripts/player/smart_lock_scanner.gd")
const Trigger = preload("res://scripts/player/weapon_trigger.gd")
const Reload = preload("res://scripts/player/weapon_reload.gd")
const Inventory = preload("res://scripts/player/loadout_inventory.gd")

var inventory := Inventory.new()
var ammo: Dictionary:
	get: return inventory.ammo
var _lever_remaining := 0.0

var beam := BeamCycle.new()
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

var active_weapon: String:
	get: return inventory.active_weapon
	set(v): inventory.active_weapon = v
var selected_gun: String:
	get: return inventory.selected_gun
	set(v):
		if inventory.selected_gun != v:
			_lever_remaining = 0.0
		inventory.selected_gun = v
var primary_gun: String:
	get: return inventory.primary_gun
	set(v): inventory.primary_gun = v
var secondary_gun: String:
	get: return inventory.secondary_gun
	set(v): inventory.secondary_gun = v
var restrict_loadout: bool:
	get: return inventory.restrict_loadout
	set(v): inventory.restrict_loadout = v

var _trigger := Trigger.new()
var _reload := Reload.new()
var reload_timer: float:
	get: return _reload.timer
	set(v): _reload.timer = v
var reload_duration: float:
	get: return _reload.duration
	set(v): _reload.duration = v
var shoot_cooldown: float:
	get: return _trigger.cooldown(selected_gun)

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
	inventory.fill_magazines()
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

func reset() -> void:
	_reload.reset()
	_trigger.reset()
	_lever_remaining = 0.0
	_cancel_beam()
	cancel_bow_draw()
	clear_smart_lock()
	inventory.reset()
	ballistics.reset()
	melee.reset()

func lever_stroke() -> float:
	if _lever_remaining <= 0.0:
		return 0.0
	var progress := 1.0 - _lever_remaining / float(WeaponSpecs.STATS[selected_gun].lever_cycle)
	return smoothstep(0.10, 0.48, progress) - smoothstep(0.55, 1.0, progress)

func get_current_ammo() -> int:
	return inventory.current_ammo()

func sync_network_magazine(gun: String, rounds: int, left: float, total: float) -> void:
	if gun != selected_gun: return
	ammo[gun] = clampi(rounds, 0, get_current_max_ammo())
	if (left > 0.0) != (reload_timer > 0.0) or absf(left-reload_timer) > 0.12:
		_reload.sync_phase(inventory,left,total)

func get_current_max_ammo() -> int:
	return inventory.current_max_ammo()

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

func _cancel_beam() -> void:
	if beam.active:
		beam.active = false
		_audio.stop_beam()
		ballistics.beam_cancelled.emit()

func clear_trigger_queue() -> void:
	_cancel_beam()
	_trigger.clear_queue()
	cancel_bow_draw()

func shell_insert_weight() -> float:
	return _reload.insert_weight()

func queue_fire_tap() -> void:
	if _reload.can_interrupt_with_fire() and get_current_ammo() > 0:
		cancel_reload("SHOOT")
	if melee.combat != "NONE":
		_cancel_cb.call("SHOOT")
		active_weapon = "rifle"
	_trigger.queue_tap(reload_timer > 0.0)

func clear_melee_started() -> void:
	melee.clear_started()

func set_loadout_weapons(pri: String, sec: String, restrict: bool, equip_primary: bool = true) -> void:
	var res := inventory.set_loadout(pri, sec, restrict, equip_primary)
	selected_melee = String(res["selected_melee"])
	if bool(res["reset_needed"]):
		if melee.combat != "NONE":
			melee.cancel_combat_state()
		_reload.reset()
		_lever_remaining = 0.0
		clear_trigger_queue()
		clear_smart_lock()
		ballistics.reset_spray()

func cancel_reload(reason: String) -> bool:
	if reload_timer <= 0.0:
		return false
	_reload.reset()
	_emit_cancel_cb.call("RELOAD", reason)
	return true

func equip_melee_slot() -> void:
	if not WeaponSpecs.is_melee_weapon(secondary_gun):
		return
	if melee.combat != "NONE":
		_cancel_cb.call("WEAPON SWAP")
	cancel_reload("SWAP")
	clear_trigger_queue()
	clear_smart_lock()
	if active_weapon != "blade":
		active_weapon = "blade"
		_audio.play("weapon_swap", -7.0, 1.12)

func _apply_slot_action(act: Dictionary) -> void:
	var kind := String(act.get("kind", "none"))
	if kind == "gun":
		switch_gun(String(act["id"]))
	elif kind == "melee":
		equip_melee_slot()

func select_slot_index(slot_idx: int) -> void:
	_apply_slot_action(inventory.resolve_slot_action(slot_idx))

func cycle_gun(delta_i: int) -> void:
	_apply_slot_action(inventory.resolve_cycle_action(delta_i))

func switch_gun(target_gun: String) -> void:
	if not WeaponSpecs.STATS.has(target_gun):
		return
	var changed_gun := selected_gun != target_gun
	if melee.combat != "NONE":
		_cancel_cb.call("WEAPON SWAP")
	var was_blade := active_weapon == "blade"
	if not changed_gun and not was_blade:
		return
	active_weapon = "rifle"
	cancel_reload("SWAP")
	selected_gun = target_gun
	clear_trigger_queue()
	clear_smart_lock()
	if changed_gun:
		_reload.bolt_audio_timer = -1.0
		ballistics.reset_spray()
	_trigger.equip(changed_gun)
	_viewmodel.trigger_gun_swap()
	_audio.play("weapon_swap", -7.0)

func try_start_reload() -> void:
	if beam.active or reload_timer > 0.0 or get_current_ammo() >= get_current_max_ammo():
		return
	if melee.combat != "NONE":
		_cancel_cb.call("RELOAD")
	active_weapon = "rifle"
	clear_trigger_queue()
	clear_smart_lock()
	_reload.begin(inventory, _audio)

func tick_timers(dt: float) -> void:
	if _lever_remaining > 0.0:
		var stats := WeaponSpecs.get_gun_stats(selected_gun)
		var release := 0.9 * float(stats.lever_cycle)
		if _lever_remaining > release and _lever_remaining - dt <= release:
			_audio.play(String(stats.lever_sound), -18.0, 1.12, 0.015)
		_lever_remaining = maxf(0.0, _lever_remaining - dt)
	melee.tick_combo_timer(dt)
	_reload.tick(dt, inventory, _audio)

func decay_recoil_kick(dt: float) -> void:
	ballistics.decay_recoil_kick(dt)

func absorb_vertical_recoil(dpitch: float) -> float:
	return ballistics.absorb_vertical_recoil(dpitch)

func update_recoil_render(dt: float, held: bool) -> void:
	ballistics.update_recoil_render(dt, held, selected_gun)

func has_queued_tap() -> bool:
	return _trigger.tap_life > 0.0

func tick_trigger(dt: float, held: bool, can_fire: bool, melee_pending: bool) -> void:
	if not can_fire:
		clear_trigger_queue()
		return
	var in_melee := melee.combat != "NONE"
	_trigger.advance(dt, in_melee, held)
	if beam.active:
		prepare_shot.emit()
		_trigger.tap_life = 0.0
		beam.advance(dt, ballistics, selected_gun)
		if not beam.active:
			_audio.stop_beam()
			if get_current_ammo() <= 0:
				try_start_reload()
		return
	if WeaponSpecs.is_bow(selected_gun):
		_tick_charge_trigger(dt, held, melee_pending)
		return
	if has_queued_tap() and in_melee:
		_cancel_cb.call("SHOOT")
		active_weapon = "rifle"
	_trigger.tick_gun(dt, inventory, held, in_melee or melee.started_this_tick or melee_pending,
			reload_timer > 0.0, _perform_shoot)

func _tick_charge_trigger(dt: float, held: bool, melee_pending: bool) -> void:
	if melee.started_this_tick or melee_pending or reload_timer > 0.0:
		cancel_bow_draw()
		_trigger.tap_life = maxf(0.0, _trigger.tap_life - dt)
		return
	if _trigger.tap_life > 0.0 and melee.combat != "NONE":
		_cancel_cb.call("SHOOT")
		active_weapon = "rifle"
	if melee.combat != "NONE":
		cancel_bow_draw()
		_trigger.tap_life = maxf(0.0, _trigger.tap_life - dt)
		return

	var release_dmg := bow_ctrl.step(
		selected_gun, dt, held, _trigger.tap_life > 0.0, _trigger.rearm_required,
		shoot_cooldown, get_current_ammo(), _audio, try_start_reload
	)
	if bow_ctrl.drawing:
		active_weapon = "rifle"
		_trigger.tap_life = 0.0
	if release_dmg > 0.0:
		_trigger.release_arrow(selected_gun, _perform_shoot(release_dmg))
	_trigger.tap_life = maxf(0.0, _trigger.tap_life - dt)

func _perform_shoot(override_damage: float = -1.0) -> float:
	if melee.combat != "NONE":
		_cancel_cb.call("SHOOT")
	active_weapon = "rifle"

	var stats := WeaponSpecs.get_gun_stats(selected_gun)
	var cost := int(stats.get("ammo_cost", 1))
	if get_current_ammo() < cost:
		try_start_reload()
		return 0.0

	prepare_shot.emit()
	var is_smart := WeaponSpecs.is_smart_aim(selected_gun)
	# prepare_shot presents the current pose and scans once. Reacquire
	# only if an earlier discharge in the same frame killed the lock.
	if is_smart and smart_scanner.target != null and not smart_scanner.target.alive:
		refresh_smart_lock()
	ammo[selected_gun] = int(ammo[selected_gun]) - cost
	# One paid discharge, independent of pellet count or beam render samples.
	shot_committed.emit()

	if stats.has("beam_duration"):
		beam.start(stats)
		_audio.start_beam()
		beam.advance(0.0, ballistics, selected_gun)
		return 60.0 / float(stats.rpm)

	var lock_bot: TargetBot = smart_scanner.target if is_smart else null
	var lock_pt: Vector3 = smart_scanner.point if lock_bot != null else Vector3.ZERO
	if stats.has("lever_cycle") and _trigger.ends_burst():
		_lever_remaining = float(stats.lever_cycle)
	var cadence := ballistics.fire_discharge(selected_gun, override_damage, lock_bot, lock_pt)

	if WeaponSpecs.is_bolt_action(selected_gun) and get_current_ammo() > 0:
		_reload.bolt_audio_timer = float(stats.get("bolt_audio_delay", 0.15))

	if get_current_ammo() <= 0:
		try_start_reload()
	return cadence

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
	cancel_reload("MELEE")
	clear_trigger_queue()
	clear_smart_lock()
	_trigger.rearm_required = true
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
