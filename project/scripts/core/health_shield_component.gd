class_name HealthShieldComponent
extends RefCounted

# Single-source-of-truth Warframe-style dual vitals component (Shield + Mobility-scaled Health).
# Shared across local players, AI rivals, practice target bots, and future 32-tick remote combatants.

var max_hp: float = ParkourConfig.BASE_HEALTH
var hp: float = ParkourConfig.BASE_HEALTH
var max_shield: float = ParkourConfig.BASE_SHIELD
var shield: float = ParkourConfig.BASE_SHIELD
var shield_delay: float = 0.0
var alive: bool = true


func reset(new_max_hp: float = -1.0, new_max_shield: float = -1.0) -> void:
	if new_max_hp > 0.0:
		max_hp = new_max_hp
	if new_max_shield >= 0.0:
		max_shield = new_max_shield
	hp = max_hp
	shield = max_shield
	shield_delay = 0.0
	alive = true


func sync_max_hp(target_max_hp: float, can_scale_live: bool = true) -> void:
	var clamped := maxf(1.0, target_max_hp)
	if absf(clamped - max_hp) <= 0.1:
		return
	var ratio := hp / maxf(1.0, max_hp)
	max_hp = clamped
	if can_scale_live and alive and hp > 0.0:
		hp = clampf(roundf(ratio * max_hp), 1.0, max_hp)


func apply_damage(amount: float, damage_mult: float = 1.0) -> Dictionary:
	if not alive:
		return {"dealt": 0.0, "shield_broken": false, "killed": false}
	var dmg := maxf(0.0, amount * damage_mult)
	var dealt := dmg
	var shield_broken := false
	shield_delay = ParkourConfig.SHIELD_REGEN_DELAY
	if shield > 0.0:
		var absorbed := minf(shield, dmg)
		shield -= absorbed
		dmg -= absorbed
		if shield <= 0.0 and absorbed > 0.0:
			shield = 0.0
			shield_broken = true
	if dmg > 0.0:
		hp = maxf(0.0, hp - dmg)
	var killed := hp <= 0.0
	if killed:
		alive = false
	return {"dealt": dealt, "shield_broken": shield_broken, "killed": killed}


# Continuous environmental damage bypasses both roll protection and shields.
# Preserve regen timing, and signal the lethal step exactly once.
func drain_health(amount: float) -> bool:
	if not alive or amount <= 0.0:
		return false
	hp -= amount
	if hp > 0.000001:
		return false
	hp = 0.0
	alive = false
	return true


func tick_regen(dt: float) -> bool:
	if not alive or hp <= 0.0:
		return false
	if shield_delay > 0.0:
		shield_delay = maxf(0.0, shield_delay - dt)
		return false
	if shield < max_shield:
		shield = minf(max_shield, shield + ParkourConfig.SHIELD_REGEN_RATE * dt)
		return true
	return false


func heal_full_hp() -> void:
	if alive and hp > 0.0:
		hp = max_hp


func total_ratio() -> float:
	return (hp + shield) / maxf(1.0, max_hp + max_shield)


func is_full() -> bool:
	return shield >= max_shield - 0.1 and hp >= max_hp - 0.1
