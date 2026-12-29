extends "res://scripts/weapons/geometry/weapon_components.gd"

const BUILDERS := {
	"warden": preload("res://scripts/weapons/geometry/warden_geometry.gd"),
	"chime": preload("res://scripts/weapons/geometry/chime_geometry.gd"),
	"lance": preload("res://scripts/weapons/geometry/lance_geometry.gd"),
	"kite": preload("res://scripts/weapons/geometry/kite_geometry.gd"),
	"triad": preload("res://scripts/weapons/geometry/triad_geometry.gd"),
	"breach": preload("res://scripts/weapons/geometry/breach_geometry.gd"),
	"cyclone": preload("res://scripts/weapons/geometry/cyclone_geometry.gd"),
	"loom": preload("res://scripts/weapons/geometry/loom_geometry.gd"),
}

func blade() -> void:
	preload("res://scripts/weapons/geometry/blade_geometry.gd").build_into(self)

func generate(id: String) -> void:
	var geometry: String = WeaponSpecs.STATS[id].geometry
	if BUILDERS.has(geometry):
		BUILDERS[geometry].build_into(self)
	else:
		_gun_fallback_lod(id)

# Clean simplified distant LOD fallback for carbine, shotgun & smg (>12m).
func _gun_fallback_lod(id: String) -> void:
	var spec := WeaponSpecs.get_gun_spec(id)
	var tip := -float(spec.muzzle_offset.z)
	var shroud := tip*0.76
	_prism(Vector3(0,0.090,0.030),Vector3(0.044,0.052,0.270),PLATE)
	_prism(Vector3(0,0.078,-shroud*0.52),Vector3(0.042,0.046,shroud),ANODIZED)
	_cyl(Vector3(0,0.086,-shroud*0.9),Vector3(0,0.086,-tip),0.012,0.012,IRON,8)
	_ergo_grip_and_trigger()
	if id!="shotgun":
		_curved_mag(-0.012,0.030,0.14,0.052,0.028,0.14,ANODIZED)
	_tactical_stock(3 if id=="shotgun" else 0,IRON)
	_reflex_optic(0.01,0.118,IRON)
