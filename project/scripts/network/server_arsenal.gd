extends RefCounted

# The simulation consumes input edges only. No weapon IDs, damage, shot times,
# hit points or ammunition are taken from a player's command.
const Trigger = preload("res://scripts/player/weapon_trigger.gd")
const Reload = preload("res://scripts/player/weapon_reload.gd")
const Inventory = preload("res://scripts/player/loadout_inventory.gd")
const Bow = preload("res://scripts/player/bow_charge_controller.gd")
const Beam = preload("res://scripts/player/beam_cycle.gd")
const Cancel = preload("res://scripts/player/action_cancel_policy.gd")

const FIRE := 1
const SECONDARY := 2
const AIM := 4
const TAP := 1
const RELOAD := 2
const MELEE := 4

signal discharge(gun_id: String, base_damage: float, phase: float, report: bool)
signal strike(kind: String, damage: float, reach: float, hit_dot: float)

# Reuse the offline hit phases and impulses without scanning scene targets or
# resolving any skin, muzzle, trail or viewmodel in the dedicated process.
class Swing extends MeleeCombat:
	signal impact(kind: String, damage: float, reach: float, hit_dot: float)

	func _magnet_lunge_dir(base_dir: Vector3, _reach: float, _flat: bool) -> Vector3:
		return base_dir

	func _emit_world_slash(_kind: String, _stats: Dictionary) -> void:
		pass

	func melee_hit_check(kind: String, _origin: Vector3, _dir: Vector3, reach: float, damage: float) -> int:
		var hit_dot := float(WeaponSpecs.get_melee_stats(selected_melee).get("hit_dot", 0.22))
		if kind in ["slam", "spin"]: hit_dot = -1.0
		elif kind == "wall": hit_dot = 0.14
		impact.emit("MELEE_SLAM_DIVE" if kind == "slam" else combat, damage, reach, hit_dot)
		return 0

# BeamCycle also emits visual-only samples between damage ticks. Exclude them
# from authoritative raycasts, and announce the start of the sweep just once.
class PulseSink extends BallisticsSolver:
	signal sample(gun_id: String, damage: float, phase: float, report: bool)

	func trace_beam(id: String, damage: float, phase: float) -> void:
		if damage > 0.0: sample.emit(id, damage, phase, phase == 0.0)

	func fire_discharge(id: String, _base := -1.0, _target: TargetBot = null, _point := Vector3.ZERO) -> float:
		sample.emit(id, float(WeaponSpecs.get_gun_stats(id).damage), 1.0, false)
		return 0.0

var melee := Swing.new()
var _inventory := Inventory.new()
var _trigger := Trigger.new()
var _reload := Reload.new()
var _bow := Bow.new()
var _beam := Beam.new()
var _sink := PulseSink.new()
var _audio: TacticalAudio
var _bound := false
var _last_slot := false
var _melee_buffer := 0.0
var _progress := 0.0
var _repress := false
var _spray := 0
var _spray_decay := 0.0
var ads := 0.0

var gun: String:
	get: return _inventory.selected_gun
var secondary_active: bool:
	get: return _inventory.active_weapon == "blade" or gun == _inventory.secondary_gun
var ammo: int:
	get: return _inventory.current_ammo()
var reload_left: float:
	get: return _reload.timer
var reload_duration: float:
	get: return _reload.duration if _reload.timer > 0.0 else 0.0
var combat: String:
	get: return melee.combat
var combat_timer: float:
	get: return melee.combat_timer
var combat_duration: float:
	get: return melee.combat_duration
var bow_charge: float:
	get: return _bow.charge
var bow_drawing: bool:
	get: return _bow.drawing
var bloom: float:
	get: return smoothstep(0.0, 10.0, float(_spray))

func _init() -> void:
	_sink.sample.connect(discharge.emit)
	melee.impact.connect(strike.emit)

func setup(primary: String, secondary: String, silent: TacticalAudio) -> void:
	_audio = silent
	_inventory.set_loadout(primary, secondary, true)
	if _bound:
		# MeleeCombat.setup owns its feedback connection and body reference.
		melee = Swing.new()
		melee.impact.connect(strike.emit)
	melee.selected_melee = LoadoutManager.resolve_melee_for_secondary(secondary)
	_bound = false
	reset()

func reset() -> void:
	_inventory.reset()
	_inventory.selected_gun = _inventory.primary_gun
	_trigger.reset()
	_reload.reset()
	_bow.cancel()
	_beam.active = false
	melee.reset()
	_last_slot = false
	_melee_buffer = 0.0
	_spray = 0
	_spray_decay = 0.0
	_progress = 0.0
	_repress = false
	ads = 0.0

func cancel_for(label: String) -> void:
	if combat != "NONE": melee.cancel_combat_state()
	var roll := label in Cancel.ROLL_CANCEL_LABELS
	if roll or label == "WALL HOP": _reload.reset()
	if roll and _bow.drawing: _bow.interrupt()
	if roll or label == "BULLET JUMP":
		_progress = 0.0
		ads = 0.0
		_repress = true

func land() -> void:
	if combat == "MELEE_SLAM_DIVE": melee.resolve_slam_landing()

func suspend_input() -> void:
	# A transport timeout is not an intentional arrow release. Bursts and
	# beam pulses were already paid for and keep their normal timing.
	_bow.cancel()
	_trigger.tap_life = 0.0
	_melee_buffer = 0.0

func _clear_fire() -> void:
	_trigger.clear_queue()
	_bow.cancel()
	_beam.active = false

func _switch(second: bool) -> void:
	if secondary_active == second: return
	var id := _inventory.secondary_gun if second else _inventory.primary_gun
	if combat != "NONE": melee.cancel_combat_state()
	_melee_buffer = 0.0
	_reload.reset()
	_clear_fire()
	if WeaponSpecs.is_melee_weapon(id):
		_inventory.active_weapon = "blade"
	else:
		var changed := id != gun
		_inventory.selected_gun = id
		_inventory.active_weapon = "rifle"
		if changed: _spray = 0
		_trigger.equip(changed)

func _start_reload() -> void:
	if reload_left > 0.0 or _beam.active or ammo >= _inventory.current_max_ammo(): return
	if combat != "NONE": melee.cancel_combat_state()
	_inventory.active_weapon = "rifle"
	_clear_fire()
	_reload.begin(_inventory, _audio)

func _shoot(override_damage := -1.0) -> float:
	var stats := WeaponSpecs.get_gun_stats(gun)
	var cost := int(stats.get("ammo_cost", 1))
	if ammo < cost:
		_start_reload()
		return 0.0
	_inventory.active_weapon = "rifle"
	_inventory.ammo[gun] = ammo - cost
	_spray += 1
	_spray_decay = 0.30 if stats.get("has_recoil", false) else 0.17
	if stats.has("beam_duration"):
		_beam.start(stats)
		_beam.advance(0.0, _sink, gun)
	else:
		discharge.emit(gun, override_damage if override_damage > 0.0 else float(stats.damage), -1.0, true)
		if ammo <= 0: _start_reload()
	if stats.get("uncapped", false): return 0.0
	return float(stats.get("bow_nock_cd", 60.0 / float(stats.rpm)))

func _advance_fire(dt: float, held: bool) -> void:
	var busy := combat != "NONE"
	_trigger.advance(dt, busy, held)
	if _beam.active:
		_trigger.tap_life = 0.0
		_beam.advance(dt, _sink, gun)
		if not _beam.active and ammo <= 0: _start_reload()
		return
	if WeaponSpecs.is_bow(gun):
		if busy or _melee_buffer > 0.0 or reload_left > 0.0:
			_bow.cancel()
		else:
			var damage := _bow.step(gun, dt, held, _trigger.tap_life > 0.0, _trigger.rearm_required,
				_trigger.cooldown(gun), ammo, _audio, _start_reload)
			if _bow.drawing: _trigger.tap_life = 0.0
			if damage > 0.0: _trigger.release_arrow(gun, _shoot(damage))
		_trigger.tap_life = maxf(0.0, _trigger.tap_life - dt)
	else:
		_trigger.tick_gun(dt, _inventory, held, busy or _melee_buffer > 0.0, reload_left > 0.0, _shoot)

func _begin_melee(actor, grounded: bool) -> void:
	if not _bound:
		melee.setup(actor, _audio, actor.view)
		_bound = true
	_melee_buffer = 0.0
	_reload.reset()
	_clear_fire()
	_inventory.active_weapon = "rifle" if WeaponSpecs.is_gun_butt(melee.selected_melee) else "blade"
	var wish: Vector3 = actor.controls.get_wish_dir(actor.view.get_horizontal_forward(), actor.view.get_horizontal_right())
	var motor: ParkourMovement = actor.motor
	var locomotion := motor.locomotion
	Cancel.clear_move_for_melee(motor, _ignore)
	melee.start_melee(wish, grounded, locomotion, motor.crouching, motor.wall_action, motor.wall_contact_normal, Callable())

func _ignore(_from: String, _to: String) -> void:
	pass

func advance(actor, dt: float, buttons: int, edges: int, grounded_now: Variant = null) -> void:
	var held := bool(buttons & FIRE)
	var aim := bool(buttons & AIM)
	var grounded: bool = actor.is_on_floor() if grounded_now == null else grounded_now
	if not held: _spray_decay = minf(_spray_decay, 0.14)
	_spray_decay = maxf(0.0, _spray_decay - dt)
	if _spray_decay <= 0.0: _spray = 0
	_reload.tick(dt, _inventory, _audio)
	melee.clear_started()
	melee.tick_combo_timer(dt)
	if grounded or actor.motor.locomotion == "WALL_LATCH": melee.reset_air_melee()
	_melee_buffer = maxf(0.0, _melee_buffer - dt)
	if not aim: _repress = false
	# Quick melee itself changes the visible weapon. Only a change in the
	# slot requested by the client should interrupt an ongoing strike.
	var second := bool(buttons & SECONDARY)
	if second != _last_slot:
		_last_slot = second
		if _inventory.active_weapon == "blade" and not second and (edges & TAP or (grounded and aim and combat == "NONE")):
			_inventory.active_weapon = "rifle"
		_switch(second)
	if edges & RELOAD: _start_reload()
	if edges & TAP:
		_melee_buffer = 0.0
		if combat != "NONE": melee.cancel_combat_state()
		if _reload.can_interrupt_with_fire() and ammo > 0: _reload.reset()
		_inventory.active_weapon = "rifle"
		_trigger.queue_tap(reload_left > 0.0)
	elif edges & MELEE:
		_clear_fire()
		_melee_buffer = 0.18
	if _melee_buffer > 0.0 and melee.can_start_melee():
		_begin_melee(actor, grounded)
	melee.update_combat(dt)
	var blocked: bool = actor.motor.locomotion in ["ROLL", "BULLET_JUMP"]
	var sights := aim and not _repress and not blocked and combat == "NONE" and reload_left <= 0.0
	if grounded and sights: _inventory.active_weapon = "rifle"
	_progress = move_toward(_progress, 1.0 if sights and _inventory.active_weapon == "rifle" else 0.0,
		dt / WeaponSpecs.ads_duration(gun))
	ads = smoothstep(0.0, 1.0, _progress)
	_advance_fire(dt, held)
