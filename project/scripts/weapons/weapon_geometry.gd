extends "res://scripts/weapons/geometry/weapon_components.gd"

const Arsenal = preload("res://scripts/weapons/geometry/melee_arsenal.gd")
const BUILDERS := {
	"flux": preload("res://scripts/weapons/geometry/flux_geometry.gd"),
	"over_under": preload("res://scripts/weapons/geometry/over_under_geometry.gd"),
	"auto_shotgun": preload("res://scripts/weapons/geometry/auto_shotgun_geometry.gd"),
	"awp": preload("res://scripts/weapons/geometry/awp_geometry.gd"),
	"barrett": preload("res://scripts/weapons/geometry/barrett_geometry.gd"),
	"ak": preload("res://scripts/weapons/geometry/ak_geometry.gd"),
	"knell": preload("res://scripts/weapons/geometry/knell_geometry.gd"),
	"latron": preload("res://scripts/weapons/geometry/latron_geometry.gd"),
	"bow": preload("res://scripts/weapons/geometry/bow_geometry.gd"),
	"smart_pistol": preload("res://scripts/weapons/geometry/smart_pistol_geometry.gd"),
	"deagle": preload("res://scripts/weapons/geometry/deagle_geometry.gd"),
	"furis": preload("res://scripts/weapons/geometry/furis_geometry.gd"),
	"glock": preload("res://scripts/weapons/geometry/glock_geometry.gd"),
}

func blade(melee_id: String = WeaponSpecs.DEFAULT_MELEE) -> void:
	var geom: String = String(WeaponSpecs.get_melee_stats(melee_id).get("geometry", "long_dagger"))
	match geom:
		"katana": Arsenal.katana(self)
		"greatsword": Arsenal.greatsword(self)
		"spear": Arsenal.spear(self)
		"whip": Arsenal.whip(self)
		_: preload("res://scripts/weapons/geometry/long_dagger_geometry.gd").build_into(self)

func generate(id: String) -> void:
	var geometry: String = String(WeaponSpecs.STATS.get(id, WeaponSpecs.Standard.M4).geometry)
	if BUILDERS.has(geometry):
		BUILDERS[geometry].build_into(self)
	else:
		_gun_fallback_lod(id)

# Clean simplified distant LOD fallback for M4 & WSP (>12m).
func _gun_fallback_lod(id: String) -> void:
	var spec := WeaponSpecs.get_gun_spec(id)
	var tip := -float(spec.muzzle_offset.z)
	var shroud := tip * 0.76
	_prism(Vector3(0, 0.090, 0.030), Vector3(0.044, 0.052, 0.270), PLATE)
	_prism(Vector3(0, 0.078, -shroud * 0.52), Vector3(0.042, 0.046, shroud), ANODIZED)
	_cyl(Vector3(0, 0.086, -shroud * 0.9), Vector3(0, 0.086, -tip), 0.012, 0.012, IRON, 8)
	_ergo_grip_and_trigger()
	_curved_mag(-0.012, 0.030, 0.14, 0.052, 0.028, 0.14, ANODIZED)
	var stock_kind := int(WeaponSpecs.STATS.get(id, {}).get("stock_style", 0))
	_tactical_stock(stock_kind, IRON)
	_reflex_optic(0.01, 0.118, IRON)
