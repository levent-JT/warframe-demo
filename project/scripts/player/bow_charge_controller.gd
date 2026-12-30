class_name BowChargeController
extends RefCounted

# Default bow has five 0.5 s charge steps, each adding 50 damage.
var drawing: bool = false
var charge: float = 0.0
var tier: int = 0
var _await_release := false

# A held trigger must not start a second draw on the same roll tick.
func interrupt() -> void:
	cancel()
	_await_release = true

func draw_fraction(gun_id: String) -> float:
	if not drawing:
		return 0.0
	var stats: Dictionary = WeaponSpecs.STATS.get(gun_id, {})
	return clampf(charge / maxf(0.01, float(stats.get("bow_max_charge", 2.5))), 0.0, 1.0)

func cancel() -> void:
	_await_release = false
	drawing = false
	charge = 0.0
	tier = 0

func get_tier(gun_id: String) -> int:
	var stats: Dictionary = WeaponSpecs.STATS.get(gun_id, {})
	var step_s := maxf(0.01, float(stats.get("bow_step_sec", 0.5)))
	var max_c := float(stats.get("bow_max_charge", 2.5))
	var max_tiers := int(roundf(max_c / step_s))
	return mini(max_tiers, int(floor((charge + 0.0001) / step_s)))

func get_damage(gun_id: String) -> float:
	var stats: Dictionary = WeaponSpecs.STATS.get(gun_id, {})
	return float(stats.get("damage", 50.0)) + float(get_tier(gun_id)) * float(stats.get("bow_step_damage", 50.0))

# Advances draw state and returns > 0.0 damage when an arrow should be released this tick, or -1.0 otherwise.
func step(
	gun_id: String,
	dt: float,
	held: bool,
	has_tap: bool,
	rearm_required: bool,
	cooldown: float,
	ammo_count: int,
	audio: TacticalAudio,
	on_empty: Callable
) -> float:
	var stats: Dictionary = WeaponSpecs.STATS.get(gun_id, {})
	if _await_release:
		if held and not has_tap:
			return -1.0
		_await_release = false
	var max_charge := float(stats.get("bow_max_charge", 2.5))

	if drawing:
		if held:
			charge = minf(max_charge, charge + dt)
			var new_tier := get_tier(gun_id)
			if new_tier > tier:
				tier = new_tier
				if audio != null:
					audio.play("bow_draw", -9.0, 0.96 + 0.11 * float(tier))
			return -1.0
		var dmg := get_damage(gun_id)
		cancel()
		return dmg

	if cooldown <= 0.0:
		if held and not rearm_required:
			if ammo_count <= 0:
				if on_empty.is_valid():
					on_empty.call()
			else:
				drawing = true
				charge = 0.0
				tier = 0
				if audio != null:
					audio.play("bow_draw", -10.5, 0.88)
		elif has_tap:
			return float(stats.get("damage", 50.0))
	return -1.0
