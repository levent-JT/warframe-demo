extends RefCounted

const Inventory = preload("res://scripts/player/loadout_inventory.gd")

# Magazine reloads commit at completion. A shell commits at each insertion boundary.
const EPSILON := 1e-8
var _shell_time := 0.0
var _until_insert := 0.0
var timer := 0.0
var duration := 2.0
var bolt_audio_timer := -1.0
var _insert_played := false

func reset() -> void:
	timer = 0.0
	bolt_audio_timer = -1.0
	_insert_played = false
	_shell_time = 0.0
	_until_insert = 0.0

func can_interrupt_with_fire() -> bool:
	return timer > 0.0 and _shell_time > 0.0

# Restore the authoritative phase without replaying a reload start or a
# shell insertion. The normal client clock takes over between snapshots.
func sync_phase(inventory: Inventory, left: float, total: float) -> void:
	if left <= 0.0:
		if timer > 0.0: reset()
		return
	var stats := WeaponSpecs.get_gun_stats(inventory.selected_gun)
	timer = left
	duration = total
	_insert_played = left <= total * 0.48
	_shell_time = float(stats.get("shell_time",0.0))
	if _shell_time > 0.0:
		var count := inventory.current_max_ammo() - inventory.current_ammo()
		_until_insert = maxf(EPSILON, left - maxi(0,count-1)*_shell_time)

func insert_weight() -> float:
	if not can_interrupt_with_fire() or _until_insert >= _shell_time:
		return 0.0
	var phase := 1.0 - _until_insert / _shell_time
	return smoothstep(0.0, 0.75, phase) - smoothstep(0.75, 1.0, phase)

func begin(inventory: Inventory, audio: TacticalAudio) -> void:
	reset()
	var stats := WeaponSpecs.get_gun_stats(inventory.selected_gun)
	_shell_time = float(stats.get("shell_time", 0.0))
	if _shell_time > 0.0:
		var missing := inventory.current_max_ammo() - inventory.current_ammo()
		_until_insert = float(stats.reload_start) + _shell_time
		duration = float(stats.reload_start) + missing * _shell_time
	elif inventory.current_ammo() > 0 and stats.has("tactical_reload"):
		duration = float(stats.tactical_reload)
	else:
		duration = float(stats.reload)
	timer = duration
	audio.play("reload_out", -6.0)

func tick(dt: float, inventory: Inventory, audio: TacticalAudio) -> void:
	if bolt_audio_timer > 0.0:
		bolt_audio_timer -= dt
		if bolt_audio_timer <= 0.0:
			bolt_audio_timer = -1.0
			audio.play("reload_bolt", -6.5, 0.94)
	if timer <= 0.0:
		return
	timer = maxf(0.0, timer - dt)
	if timer <= EPSILON:
		timer = 0.0
	if _shell_time > 0.0:
		_until_insert -= dt
		while _until_insert <= EPSILON and inventory.current_ammo() < inventory.current_max_ammo():
			inventory.ammo[inventory.selected_gun] = inventory.current_ammo() + 1
			audio.play("reload_in", -10.0, 1.16)
			_until_insert += _shell_time
		return
	if not _insert_played and timer <= duration * 0.48:
		_insert_played = true
		audio.play("reload_in", -6.0)
	if timer == 0.0:
		inventory.ammo[inventory.selected_gun] = inventory.current_max_ammo()
		audio.play("reload_bolt", -6.0)
