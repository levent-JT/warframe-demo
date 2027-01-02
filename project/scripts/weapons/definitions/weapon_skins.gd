extends RefCounted

# Per-weapon skin & 1x optic catalog.
# Skins are auto-discovered from res://skins/weapons/<weapon_id>/<skin_id>/skin.json
# via WeaponSkinRegistry — zero central edits required when adding new skins!

const Registry = preload("res://scripts/weapons/weapon_skin_registry.gd")
const Optics = preload("res://scripts/weapons/optic_registry.gd")

const DEFAULT_LANCE := "classic"
const LANCE_SKINS: Array[String] = ["classic", "m200_phantom"]
const LANCE_SKIN_NAMES := {
	"classic": "AWP · 原厂经典",
	"m200_phantom": "CF M200-幻影",
}
const DEFAULT_WEAPON_SKIN := "default"
const INITIAL_SKINS := {
	"725": "citori", "sk12": "saiga", "flux": "ion",
	"katana": "kuro", "greatsword": "montante", "spear": "ash", "whip": "rawhide",
}

const DEFAULT_OPTIC_1X := Optics.DEFAULT
static var OPTICS_1X: Array[String]:
	get:
		var result: Array[String] = []
		for item in Optics.list_for("1x"): result.append(item.id)
		return result
static var OPTIC_1X_NAMES: Dictionary:
	get:
		var result := {}
		for item in Optics.list_for("1x"): result[item.id] = item.name
		return result
const OPTIC_1X_WEAPONS: Array[String] = ["m4", "ak", "wsp", "knell", "latron"]

static func get_skins_for_weapon(gun_id: String) -> Array:
	return Registry.get_skins_for_weapon(gun_id)

static func default_skin_for_weapon(gun_id: String) -> String:
	return Registry.default_skin_id(gun_id)

# Fresh selections may prefer an installed skin. Keep factory IDs stable for
# saved loadouts, AI weapons and the viewmodel's procedural fallback mesh.
static func initial_skin_for_weapon(gun_id: String) -> String:
	if INITIAL_SKINS.has(gun_id):
		var id: String = INITIAL_SKINS[gun_id]
		var desc := Registry.get_descriptor(gun_id, id)
		if desc.get("glb_available", false) or desc.get("mesh_available",false):
			return id
	return default_skin_for_weapon(gun_id)

static func validate_weapon_skin(gun_id: String, value: Variant) -> String:
	return Registry.get_descriptor(gun_id, value if value is String else "").id

static func get_skin_descriptor(gun_id: String, skin_id: String) -> Dictionary:
	return Registry.get_descriptor(gun_id, skin_id)

static func get_weapon_skin_name(gun_id: String, skin_id: String) -> String:
	return String(get_skin_descriptor(gun_id, skin_id).get("name", "原厂涂装"))

static func validate_lance(value: Variant) -> String:
	return validate_weapon_skin("awp", value)

static func validate_optic_1x(value: Variant) -> String:
	return Optics.validate("1x", value)

static func uses_optic_1x(gun_id: String) -> bool:
	return gun_id in OPTIC_1X_WEAPONS

static func optic_1x_index(optic_id: String) -> int:
	return maxi(0, OPTICS_1X.find(optic_id))
