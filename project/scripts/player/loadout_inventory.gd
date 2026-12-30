class_name LoadoutInventory
extends RefCounted

# Owns per-combatant weapon slots (primary firearm, secondary pistol-or-melee, active hand state,
# and per-gun magazine counts), cleanly decoupled from trigger cadence & ballistics.

var ammo: Dictionary = {}
var active_weapon: String = "rifle"   # "rifle" (selected_gun) or "blade"
var selected_gun: String = WeaponSpecs.DEFAULT_GUN
var primary_gun: String = WeaponSpecs.DEFAULT_GUN
var secondary_gun: String = WeaponSpecs.DEFAULT_SECONDARY
var restrict_loadout: bool = false


func _init() -> void:
	fill_magazines()


func fill_magazines() -> void:
	for gun: String in WeaponSpecs.GUN_ORDER:
		ammo[gun] = int(WeaponSpecs.STATS[gun].mag)


func reset() -> void:
	active_weapon = "rifle"
	fill_magazines()


func current_ammo() -> int:
	return int(ammo[selected_gun])


func current_max_ammo() -> int:
	return int(WeaponSpecs.STATS[selected_gun].mag)


func set_loadout(pri: String, sec: String, restrict: bool, equip_primary: bool = true) -> Dictionary:
	var old_primary := primary_gun
	var old_secondary := secondary_gun
	if WeaponSpecs.STATS.has(pri):
		primary_gun = pri
	if WeaponSpecs.STATS.has(sec) or WeaponSpecs.is_melee_weapon(sec):
		secondary_gun = sec
	var resolved_melee := LoadoutManager.resolve_melee_for_secondary(secondary_gun)
	restrict_loadout = restrict
	var sec_is_gun := WeaponSpecs.STATS.has(secondary_gun)
	var current_allowed := selected_gun == primary_gun or (sec_is_gun and selected_gun == secondary_gun)
	var changed := old_primary != primary_gun or old_secondary != secondary_gun
	var reset_needed := equip_primary or changed or (restrict_loadout and not current_allowed)
	if reset_needed:
		active_weapon = "rifle"
		selected_gun = primary_gun
	return {
		"selected_melee": resolved_melee,
		"reset_needed": reset_needed,
	}


func resolve_slot_action(slot_idx: int) -> Dictionary:
	if restrict_loadout:
		if slot_idx == 0:
			return {"kind": "gun", "id": primary_gun}
		if slot_idx == 1:
			if WeaponSpecs.is_melee_weapon(secondary_gun):
				return {"kind": "melee", "id": secondary_gun}
			return {"kind": "gun", "id": secondary_gun}
		return {"kind": "none"}
	if slot_idx >= 0 and slot_idx < WeaponSpecs.GUN_ORDER.size():
		return {"kind": "gun", "id": WeaponSpecs.GUN_ORDER[slot_idx]}
	return {"kind": "none"}


func resolve_cycle_action(delta_i: int) -> Dictionary:
	if restrict_loadout:
		if WeaponSpecs.is_melee_weapon(secondary_gun):
			if active_weapon == "blade":
				return {"kind": "gun", "id": primary_gun}
			return {"kind": "melee", "id": secondary_gun}
		return {"kind": "gun", "id": secondary_gun if selected_gun == primary_gun else primary_gun}
	var order := WeaponSpecs.GUN_ORDER
	var idx: int = order.find(selected_gun)
	return {"kind": "gun", "id": order[(idx + delta_i + order.size()) % order.size()]}
