extends RefCounted

const DEFAULT_LANCE := "classic"
const LANCE_SKINS: Array[String] = ["classic", "m200_phantom"]
const LANCE_SKIN_NAMES := {
	"classic": "AWP · 原厂经典",
	"m200_phantom": "CF M200-幻影",
}

# Extensible declarative per-weapon skin catalog (primary & secondary).
# To add a new skin for ANY weapon in the future, register an entry here with optional
# mesh_variant / shader / scope_style / title_override — zero edits required in combat, rig, or HUD!
const DEFAULT_WEAPON_SKIN := "default"
const DEFAULT_SKIN_DESCRIPTOR := {
	"id": DEFAULT_WEAPON_SKIN,
	"name": "默认涂装 (暂无更多皮肤)",
	"mesh_variant": "",
	"shader": "",
	"scope_style": "",
	"title_override": "",
}

const WEAPON_SKINS := {
	"awp": [
		{"id": "classic", "name": "原厂经典", "mesh_variant": "", "shader": "", "scope_style": "", "title_override": ""},
		{"id": "m200_phantom", "name": "CF M200-幻影", "mesh_variant": "m200_phantom", "shader": "m200_phantom", "scope_style": "phantom", "title_override": "AWP · M200-幻影"},
	],
}

# Delta Force (三角洲行动) popular 1x optics for Rifles & SMGs
const DEFAULT_OPTIC_1X := "panoramic"
const OPTICS_1X: Array[String] = ["panoramic", "holo2", "osight", "cobra"]
const OPTIC_1X_NAMES := {
	"panoramic": "全景红点",
	"holo2": "全息二型",
	"osight": "Osight 微型",
	"cobra": "Cobra 准直",
}
const OPTIC_1X_WEAPONS: Array[String] = ["m4", "ak", "wsp", "latron"]

static func get_skins_for_weapon(gun_id: String) -> Array:
	if WEAPON_SKINS.has(gun_id):
		return WEAPON_SKINS[gun_id]
	return [DEFAULT_SKIN_DESCRIPTOR]

static func default_skin_for_weapon(gun_id: String) -> String:
	var list := get_skins_for_weapon(gun_id)
	return String(list[0].get("id", DEFAULT_WEAPON_SKIN))

static func validate_weapon_skin(gun_id: String, value: Variant) -> String:
	var list := get_skins_for_weapon(gun_id)
	if value is String:
		for item: Dictionary in list:
			if String(item.get("id", "")) == value:
				return value
	return String(list[0].get("id", DEFAULT_WEAPON_SKIN))

static func get_skin_descriptor(gun_id: String, skin_id: String) -> Dictionary:
	var list := get_skins_for_weapon(gun_id)
	for item: Dictionary in list:
		if String(item.get("id", "")) == skin_id:
			return item
	return list[0]

static func get_weapon_skin_name(gun_id: String, skin_id: String) -> String:
	return String(get_skin_descriptor(gun_id, skin_id).get("name", "默认涂装"))

static func validate_lance(value: Variant) -> String:
	if value is String and value in LANCE_SKINS:
		return value
	return DEFAULT_LANCE

static func validate_optic_1x(value: Variant) -> String:
	if value is String and value in OPTICS_1X:
		return value
	return DEFAULT_OPTIC_1X

static func uses_optic_1x(gun_id: String) -> bool:
	return gun_id in OPTIC_1X_WEAPONS

static func optic_1x_index(optic_id: String) -> int:
	var idx := OPTICS_1X.find(optic_id)
	return idx if idx >= 0 else 0
