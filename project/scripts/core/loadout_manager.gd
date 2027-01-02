class_name LoadoutManager
extends RefCounted

# Persistent 10-slot Custom Loadout Manager.
# Each slot stores:
#   name (String), hero (String), mobility (float 0.6..1.2 -> HP 175..25 + 100 Shield),
#   character_id, primary, primary_skin, secondary, secondary_skin, optic_1x, optic_scope (stable IDs).

const MAX_SLOTS := 10
const Roster = preload("res://scripts/characters/roster.gd")
const Skins = preload("res://scripts/weapons/definitions/weapon_skins.gd")
const Characters = preload("res://scripts/characters/character_skins.gd")
const Optics = preload("res://scripts/weapons/optic_registry.gd")

const DEFAULT_PRESETS := [
	{"name": "配装 01 · 均衡突击", "hero": "keqing",  "mobility": ParkourConfig.DEFAULT_MOBILITY, "primary": "m4",           "primary_skin": "default",      "secondary": "deagle",      "secondary_skin": "default", "optic_1x": "panoramic"},
	{"name": "配装 02 · 栓动狙击", "hero": "acheron", "mobility": 0.8, "primary": "awp",          "primary_skin": "m200_phantom", "secondary": "long_dagger", "secondary_skin": "default", "optic_1x": "panoramic"},
	{"name": "配装 03 · 反器材狙", "hero": "raiden",  "mobility": 0.7, "primary": "barrett",      "primary_skin": "default",      "secondary": "furis",       "secondary_skin": "default", "optic_1x": "panoramic"},
	{"name": "配装 04 · 高速微冲", "hero": "firefly", "mobility": 1.1, "primary": "wsp",          "primary_skin": "default",      "secondary": "long_dagger", "secondary_skin": "default", "optic_1x": "osight"},
	{"name": "配装 05 · 圣装远古丧钟", "hero": "furina",  "mobility": 1.0, "primary": "knell",        "primary_skin": "default",      "secondary": "glock",       "secondary_skin": "default", "optic_1x": "panoramic"},
	{"name": "配装 06 · 拉特龙",   "hero": "kafka",   "mobility": ParkourConfig.DEFAULT_MOBILITY, "primary": "latron",       "primary_skin": "default",      "secondary": "furis",       "secondary_skin": "default", "optic_1x": "holo2"},
	{"name": "配装 07 · 重火AK",   "hero": "hutao",   "mobility": 0.8, "primary": "ak",           "primary_skin": "default",      "secondary": "deagle",      "secondary_skin": "default", "optic_1x": "cobra"},
	{"name": "配装 08 · 蓄力战弓", "hero": "nahida",  "mobility": 1.0, "primary": "bow",          "primary_skin": "default",      "secondary": "long_dagger", "secondary_skin": "default", "optic_1x": "panoramic"},
	{"name": "配装 09 · 智慧自瞄", "hero": "aha",     "mobility": 1.2, "primary": "smart_pistol", "primary_skin": "default",      "secondary": "glock",       "secondary_skin": "default", "optic_1x": "panoramic"},
	{"name": "配装 10 · 疾刃特化", "hero": "keqing",  "mobility": 1.0, "primary": "m4",           "primary_skin": "default",      "secondary": "long_dagger", "secondary_skin": "default", "optic_1x": "panoramic"},
]

var slots: Array[Dictionary] = []
var active_index: int = 0
# A saved slot can differ from what is currently equipped until deployment.
var _live_mobility := ParkourConfig.DEFAULT_MOBILITY
var _live_optic := Skins.DEFAULT_OPTIC_1X

func _init() -> void:
	reset_defaults()

static func primary_weapons() -> Array[String]:
	var out: Array[String] = []
	for gid: String in WeaponSpecs.GUN_ORDER:
		if not WeaponSpecs.is_secondary(gid):
			out.append(gid)
	return out

static func secondary_weapons() -> Array[String]:
	var out: Array[String] = []
	for gid: String in WeaponSpecs.GUN_ORDER:
		if WeaponSpecs.is_secondary(gid):
			out.append(gid)
	for mid: String in WeaponSpecs.MELEE_ORDER:
		out.append(mid)
	return out

static func melee_weapons() -> Array[String]:
	return WeaponSpecs.MELEE_ORDER.duplicate()

static func resolve_melee_for_secondary(secondary_id: String) -> String:
	if WeaponSpecs.is_melee_weapon(secondary_id):
		return secondary_id
	return WeaponSpecs.GUN_BUTT_ID

static func secondary_short_name(id: String) -> String:
	if WeaponSpecs.is_melee_weapon(id):
		return WeaponSpecs.get_melee_short_name(id)
	return String(WeaponSpecs.STATS.get(id, WeaponSpecs.Special.DEAGLE).title).get_slice(" ", 0)

static func health_for_mobility(mob: float) -> int:
	return int(ParkourConfig.health_for_mobility(mob))

static func character_name(slot: Dictionary) -> String:
	var character: Dictionary = Characters.get_skin(slot.hero, slot.get("character_id","default"))
	if character.id != "default": return character.name
	return Roster.NAMES.get(slot.hero, slot.hero)

static func sanitize_slot(raw: Variant, slot_idx: int) -> Dictionary:
	var base: Dictionary = DEFAULT_PRESETS[clampi(slot_idx, 0, MAX_SLOTS - 1)]
	var d: Dictionary = raw if raw is Dictionary else {}
	var name_val := String(d.get("name", base.name)).strip_edges()
	if name_val.is_empty():
		name_val = "配装 %02d" % (slot_idx + 1)
	if name_val.length() > 18:
		name_val = name_val.substr(0, 18)

	var hero_val := String(d.get("hero", base.hero))
	if not Roster.NAMES.has(hero_val):
		hero_val = String(base.hero)

	var mob_raw: Variant = d.get("mobility")
	var mob_val := float(base.mobility)
	if (mob_raw is float or mob_raw is int) and is_finite(float(mob_raw)):
		mob_val = ParkourConfig.snap_mobility(float(mob_raw))

	var primaries := primary_weapons()
	var pri_val := String(d.get("primary", base.primary))
	if not (pri_val in primaries):
		pri_val = String(base.primary)
	var pri_skin := Skins.validate_weapon_skin(pri_val, d.get("primary_skin", base.primary_skin))

	var secondaries := secondary_weapons()
	var sec_val := String(d.get("secondary", base.secondary))
	if not (sec_val in secondaries):
		sec_val = String(base.secondary)
	var fallback := String(base.secondary_skin) if sec_val == base.secondary else Skins.initial_skin_for_weapon(sec_val)
	var sec_skin := Skins.validate_weapon_skin(sec_val, d.get("secondary_skin", fallback))

	var optic_val := Skins.validate_optic_1x(d.get("optic_1x", base.optic_1x))
	return {
		"name": name_val,
		"hero": hero_val,
		"character_id": Characters.validate(hero_val, d.get("character_id", "default")),
		"mobility": mob_val,
		"primary": pri_val,
		"primary_skin": pri_skin,
		"secondary": sec_val,
		"secondary_skin": sec_skin,
		"optic_1x": optic_val,
		"optic_scope": Optics.validate("scope", d.get("optic_scope", "auto")),
	}

func reset_defaults() -> void:
	slots.clear()
	for i: int in MAX_SLOTS:
		slots.append(sanitize_slot(DEFAULT_PRESETS[i], i))
	active_index = 0

func get_slot(idx: int) -> Dictionary:
	return slots[clampi(idx, 0, MAX_SLOTS - 1)].duplicate(true)

func get_active() -> Dictionary:
	return get_slot(active_index)

func set_active(idx: int) -> Dictionary:
	active_index = clampi(idx, 0, MAX_SLOTS - 1)
	return get_active()

func save_slot(idx: int, data: Dictionary) -> Dictionary:
	var ci := clampi(idx, 0, MAX_SLOTS - 1)
	slots[ci] = sanitize_slot(data, ci)
	return slots[ci].duplicate(true)

func apply_to_config(idx: int, config: ParkourConfig) -> Dictionary:
	var slot := set_active(idx)
	config.hero = String(slot.hero)
	config.character_id = slot.character_id
	config.mobility = float(slot.mobility)
	var pri := String(slot.primary)
	var sec := String(slot.secondary)
	WeaponSpecs.set_weapon_skin(pri, String(slot.primary_skin))
	WeaponSpecs.set_weapon_skin(sec, String(slot.secondary_skin))
	config.lance_skin = WeaponSpecs.lance_skin
	WeaponSpecs.optic_scope = slot.optic_scope
	if Skins.uses_optic_1x(pri):
		config.optic_1x = Skins.validate_optic_1x(slot.optic_1x)
		WeaponSpecs.optic_1x = config.optic_1x
	_live_mobility = config.mobility
	_live_optic = config.optic_1x
	return slot

func sync_live_tuning(config: ParkourConfig) -> void:
	if slots.is_empty():
		return
	var cur: Dictionary = slots[clampi(active_index, 0, MAX_SLOTS - 1)]
	if not is_equal_approx(_live_mobility, config.mobility):
		_live_mobility = ParkourConfig.snap_mobility(config.mobility)
		cur["mobility"] = _live_mobility
	if _live_optic != config.optic_1x:
		_live_optic = Skins.validate_optic_1x(config.optic_1x)
		cur["optic_1x"] = _live_optic

func to_dict() -> Dictionary:
	var out_slots: Array = []
	for s: Dictionary in slots:
		out_slots.append(s.duplicate(true))
	return {
		"active": active_index,
		"slots": out_slots,
	}

func from_dict(data: Dictionary) -> void:
	reset_defaults()
	var saved_slots: Variant = data.get("slots")
	if saved_slots is Array:
		var arr := saved_slots as Array
		for i: int in mini(MAX_SLOTS, arr.size()):
			slots[i] = sanitize_slot(arr[i], i)
	var act: Variant = data.get("active", 0)
	if (act is int or act is float) and is_finite(float(act)):
		active_index = clampi(int(act), 0, MAX_SLOTS - 1)
