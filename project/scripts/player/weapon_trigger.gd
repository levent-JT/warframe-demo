extends RefCounted

const Inventory = preload("res://scripts/player/loadout_inventory.gd")
const CLOCK_EPSILON := 1e-8

# Only advance this clock on playable, non-hitstop frames. Holstered weapons
# recover in the same time domain without ticking every entry each frame.
var _clock := 0.0
var _ready_at := {}
var _equip_until := 0.0
var _burst_left := 0
var _was_firing := false
var rearm_required := false
var tap_life := 0.0

func clear_queue() -> void:
	_burst_left = 0
	_was_firing = false
	rearm_required = false
	tap_life = 0.0

func reset() -> void:
	clear_queue()
	_clock = 0.0
	_equip_until = 0.0
	_ready_at.clear()

func equip(changed_gun: bool) -> void:
	_equip_until = _clock + (0.18 if changed_gun else 0.08)

func _remaining(gun: String) -> float:
	return maxf(_equip_until, _ready_at.get(gun, 0.0)) - _clock

func cooldown(gun: String) -> float:
	var wait := _remaining(gun)
	return wait if wait > CLOCK_EPSILON else 0.0

func queue_tap(reloading: bool) -> void:
	rearm_required = false
	tap_life = 0.0 if reloading else maxf(tap_life, 0.105)

func advance(dt: float, in_melee: bool, held: bool) -> void:
	_clock += dt
	if not in_melee:
		rearm_required = false
	elif held and tap_life <= 0.0:
		rearm_required = true

func release_arrow(gun: String, cadence: float) -> void:
	tap_life = 0.0
	_ready_at[gun] = _clock + cadence

# Read inside the discharge callback, before decrementing or starting a reload.
func ends_burst() -> bool:
	return _burst_left == 1

func tick_gun(dt: float, inventory: Inventory, held: bool, blocked: bool,
		reloading: bool, fire: Callable) -> void:
	var gun := inventory.selected_gun
	var stats := WeaponSpecs.get_gun_stats(gun)
	if blocked:
		_burst_left = 0
	var continuous: bool = held and not rearm_required and stats.fire_mode == "auto"
	var wait := _remaining(gun)
	var tap := tap_life > 0.0 and wait + dt <= tap_life + CLOCK_EPSILON
	var requested := (tap or continuous or _burst_left > 0) and not reloading and (not blocked or tap_life > 0.0)
	tap_life = maxf(0.0, tap_life - dt)
	if not requested:
		_was_firing = false
		return

	# Carry fractional frame time only across sustained fire, never idle time.
	var remaining := maxf(-0.10, wait) if _was_firing else maxf(0.0, wait)
	_was_firing = true
	while remaining <= CLOCK_EPSILON:
		tap_life = 0.0
		if stats.has("burst") and _burst_left == 0:
			_burst_left = mini(int(stats.burst), inventory.current_ammo())
		var cadence: float = fire.call()
		# A zero-cooldown automatic fires once per input update, never spins inside this loop.
		if cadence <= 0.0:
			break
		remaining += cadence
		if _burst_left > 0:
			_burst_left -= 1
			if _burst_left == 0:
				remaining += float(stats.pause)
		_ready_at[gun] = _clock + remaining
		# The final round starts a reload and clears the queue inside fire().
		if not _was_firing or (not continuous and _burst_left == 0):
			break
