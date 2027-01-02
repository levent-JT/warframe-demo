extends RefCounted

# Developer entry point shared by the portable checkout and exported game.
const Characters = preload("res://scripts/characters/character_skins.gd")
const Weapons = preload("res://scripts/weapons/weapon_skin_registry.gd")
const Optics = preload("res://scripts/weapons/optic_registry.gd")
const Foundry = preload("res://scripts/characters/armor_foundry.gd")
const Flexible = preload("res://scripts/weapons/geometry/flexible_whip.gd")

static func run() -> int:
	var failures: Array[String] = []
	for category in ["characters", "optics", "weapons"]:
		var result: Dictionary
		match category:
			"characters": result = Characters.validate_all()
			"optics": result = Optics.validate_all()
			_: result = Weapons.validate_all()
		print(category, "  manifests=", result.checked, "  errors=", result.errors.size())
		failures.append_array(result.errors)
		if result.checked == 0: failures.append("No manifests found: " + category)
	if Weapons.FIREARM_IDS != WeaponSpecs.GUN_ORDER:
		failures.append("Weapon registry is out of sync with the weapon order")
	var models := 0
	for id in Weapons.all_weapon_ids():
		for skin: Dictionary in Weapons.get_skins_for_weapon(id):
			var problem := _model_error(id, skin)
			if problem != "":
				failures.append(id + "/" + skin.id + ": " + problem)
			models += 1
	for message in failures: printerr("  ", message)
	print("COSMETICS_", "OK" if failures.is_empty() else "FAILED", "  models=", models, "  errors=", failures.size())
	return 0 if failures.is_empty() else 1

static func _model_error(id: String, skin: Dictionary) -> String:
	for first_person in [false, true]:
		if Foundry.uses_native_glb(id, skin.id):
			var model := Foundry.instantiate_glb_skin(id, skin.id, first_person)
			if not model: return "invalid GLB scene"
			var has_geometry := not model.find_children("*","MeshInstance3D",true,false).is_empty() or model is MeshInstance3D
			var ready: bool = skin.get("grip_profile","") == "" or model.has_meta(&"handling")
			model.free()
			if not has_geometry: return "missing GLB mesh"
			if not ready: return "incompatible loading hardware"
		else:
			var mesh := Foundry.new().build(id, false, skin.id, first_person)
			if not mesh or mesh.get_surface_count() == 0: return "empty geometry"
			if not Foundry.material_for_skin(id, skin.id): return "missing material"
			if mesh.has_meta("whip_parts") and not Flexible.supports(mesh, skin):
				return "invalid whip assembly"
			if skin.shader != "" and skin.glb != "" and mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] == null:
				return "missing texture coordinates"
	return ""
