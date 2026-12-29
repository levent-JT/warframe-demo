class_name WeaponCombat
extends RefCounted

# Weapon state, ammo tracking, weapon switching, reload & reload cancel,
# sub-tick fire cadence, and clean coordination of BallisticsSolver & MeleeCombat.

signal prepare_shot()
signal hit_confirmed(killed: bool, is_headshot: bool)
signal shot_fired(start_pos: Vector3, end_pos: Vector3, hit_normal: Vector3, hit_world: bool, surface: String)
signal slam_shockwave_fx(pos: Vector3)
signal slam_preview_updated(visible: bool, world_pos: Vector3)

var ammo := {}
var overdrive := 0.0

var ballistics := BallisticsSolver.new()
var melee := MeleeCombat.new()

var _audio: TacticalAudio
var _viewmodel: ViewmodelRig
var _cancel_cb: Callable
var _emit_cancel_cb: Callable

var active_weapon: String = "rifle"   # "rifle" (selected_gun) or "blade"
var selected_gun: String = "carbine"

var reload_timer: float = 0.0
var reload_duration: float = 1.35
var _reload_mid_sfx_played: bool = false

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
	_audio = sfx
	_viewmodel = vm
	_cancel_cb = cancel_cb
	_emit_cancel_cb = emit_cancel_cb

	ballistics.setup(sfx, vm, cam_rig, shot_ray)
	melee.setup(body, sfx, cam_rig)

	ballistics.hit_confirmed.connect(hit_confirmed.emit)
	ballistics.shot_fired.connect(shot_fired.emit)
	melee.hit_confirmed.connect(hit_confirmed.emit)
	melee.slam_shockwave_fx.connect(slam_shockwave_fx.emit)
	melee.slam_preview_updated.connect(slam_preview_updated.emit)

func _fill_magazines() -> void:
	for gun in WeaponSpecs.GUN_ORDER:
		ammo[gun] = WeaponSpecs.STATS[gun].mag

func reset() -> void:
	reload_timer = 0.0
	overdrive = 0.0
	active_weapon = "rifle"
	_fill_magazines()
	clear_trigger_queue()
	shoot_cooldown = 0.0
	ballistics.reset()
	melee.reset()

func get_current_ammo() -> int:
	return ammo[selected_gun]

func get_current_max_ammo() -> int:
	return WeaponSpecs.STATS[selected_gun].mag

func cancel_combat_state() -> String:
	return melee.cancel_combat_state()

func clear_trigger_queue() -> void:
	_burst_left = 0
	_tap_life = 0.0
	_was_firing = false
	_fire_rearm_required = false

func queue_fire_tap() -> void:
	_fire_rearm_required = false
	if melee.combat!="NONE":
		_cancel_cb.call("SHOOT")
		active_weapon = "rifle"
	_tap_life = maxf(_tap_life,0.105) if reload_timer <= 0.0 else 0.0

func clear_melee_started() -> void:
	melee.clear_started()

func cycle_gun(delta_i: int) -> void:
	var order := WeaponSpecs.GUN_ORDER
	var idx: int = order.find(selected_gun)
	switch_gun(order[(idx + delta_i + order.size()) % order.size()])

func switch_gun(target_gun: String) -> void:
	if melee.combat != "NONE":
		_cancel_cb.call("WEAPON SWAP")
	if reload_timer > 0.0:
		reload_timer = 0.0
		_emit_cancel_cb.call("RELOAD", "SWAP")
	active_weapon = "rifle"
	if selected_gun != target_gun:
		selected_gun = target_gun
		clear_trigger_queue()
		overdrive = 0.0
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
	reload_duration = WeaponSpecs.STATS[selected_gun].reload
	reload_timer = reload_duration
	clear_trigger_queue()
	_reload_mid_sfx_played = false
	_audio.play("reload_out", -6.0)

func tick_timers(dt: float) -> void:
	overdrive = maxf(0.0, overdrive - dt)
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
	# Neither cadence debt nor the 105 ms tap window advances during hitstop.
	pass

func tick_trigger(dt: float, held: bool, can_fire: bool, melee_pending: bool) -> void:
	if not can_fire:
		clear_trigger_queue()
		return
	# Resume automatic fire at the end of melee. A new press unlocks it immediately.
	if melee.combat=="NONE":
		_fire_rearm_required = false
	elif held and _tap_life<=0.0:
		# Also covers resuming a paused melee with the mouse button held.
		_fire_rearm_required = true

	if melee.started_this_tick or melee_pending or melee.combat != "NONE": # abort burst, not a fresh tap
		_burst_left = 0
	if _tap_life > 0.0 and melee.combat != "NONE":
		_cancel_cb.call("SHOOT")
		active_weapon = "rifle"
	var continuous: bool = held and not _fire_rearm_required and (overdrive > 0.0 or WeaponSpecs.STATS[selected_gun].fire_mode=="auto")
	var requested: bool = (continuous or _burst_left > 0 or _tap_life > 0.0) and reload_timer <= 0.0 and (_tap_life > 0.0 or (not melee.started_this_tick and not melee_pending))
	# A long render frame may cross both expiry and cooldown. Respect their order.
	if _tap_life>0.0 and shoot_cooldown>_tap_life and not continuous and _burst_left==0:
		requested = false
	var remaining: float = shoot_cooldown - dt
	if not requested:
		shoot_cooldown = maxf(0.0, remaining)
		_was_firing = false
		_tap_life = maxf(0.0, _tap_life - dt)
		return

	# Carry fractional overshoot across a burst, never bank time while idle or in menus.
	shoot_cooldown = maxf(-0.10, remaining) if _was_firing else maxf(0.0, remaining)
	_was_firing = true
	while shoot_cooldown <= 0.0:
		_tap_life = 0.0
		var stats: Dictionary = WeaponSpecs.STATS[selected_gun]
		if stats.has("burst") and _burst_left==0:
			_burst_left = mini(stats.burst,get_current_ammo())
		_perform_shoot()
		if _burst_left>0:
			_burst_left -= 1
			if _burst_left==0: shoot_cooldown += stats.pause
		if reload_timer > 0.0 or (not continuous and _burst_left==0):
			shoot_cooldown = maxf(0.0, shoot_cooldown)
			break
	_tap_life = maxf(0.0, _tap_life - dt)

func _perform_shoot() -> void:
	if melee.combat != "NONE":
		_cancel_cb.call("SHOOT")
	active_weapon = "rifle"

	if get_current_ammo() <= 0:
		try_start_reload()
		return

	prepare_shot.emit()
	if overdrive <= 0.0:
		ammo[selected_gun] -= 1
	var cadence := ballistics.fire_discharge(selected_gun)
	if selected_gun == "chime" and ballistics.headshot:
		overdrive = 2.4
		ammo[selected_gun] = 1
	shoot_cooldown += 0.15 if overdrive > 0.0 else cadence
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
