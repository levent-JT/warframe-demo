extends RefCounted

const Foundry = preload("res://scripts/characters/armor_foundry.gd")
const Flexible = preload("res://scripts/weapons/geometry/flexible_whip.gd")
const Handling = preload("res://scripts/weapons/weapon_handling.gd")
const SkinRegistry = preload("res://scripts/weapons/weapon_skin_registry.gd")

var foundry := Foundry.new()
var skin_node: Node3D
var handling: Handling
var flex: Flexible
var _descriptor := {}
var _revision := -1
var _distant := false
var _optic := ""

func warm_meshes() -> void:
	for id in WeaponSpecs.GUN_ORDER + WeaponSpecs.MELEE_ORDER:
		if not Foundry.uses_native_glb(id):
			foundry.build(id)

func apply(grip: String, distant: bool, enemy: bool, weapon: MeshInstance3D,
		base_material: ShaderMaterial, flash_material: StandardMaterial3D,
		skin_override := "", optic_override := "") -> void:
	if grip == "":
		return
	var wid := WeaponSpecs.resolve_melee_id(grip) if WeaponSpecs.is_melee(grip) else grip
	var supports_skin := WeaponSpecs.STATS.has(wid) or WeaponSpecs.is_melee_weapon(wid)
	var skin_id := ""
	var desc := {}
	var optic := ""
	if supports_skin:
		if enemy:
			skin_id = WeaponSpecs.Skins.default_skin_for_weapon(wid)
		elif skin_override != "":
			skin_id = skin_override
			optic = optic_override
		else:
			skin_id = WeaponSpecs.get_weapon_skin(wid)
			if WeaponSpecs.uses_optic_1x(wid): optic = WeaponSpecs.optic_1x
			elif WeaponSpecs.is_scoped(wid): optic = WeaponSpecs.optic_scope
		desc = WeaponSpecs.get_skin_descriptor(wid, skin_id)
	if is_same(_descriptor, desc) and _distant == distant and _revision == Foundry.cache_revision and _optic == optic:
		return
	_optic = optic
	_revision = Foundry.cache_revision
	_descriptor = desc
	_distant = distant
	handling = null
	if flex:
		flex.hide()
		flex.queue_free()
		flex = null
		if weapon.has_meta(&"flex_tip"): weapon.remove_meta(&"flex_tip")
	if is_instance_valid(skin_node):
		skin_node.hide()
		skin_node.queue_free()
		skin_node = null
	if not enemy and supports_skin and Foundry.uses_native_glb(wid, skin_id):
		var glb_node := Foundry.instantiate_glb_skin(wid, skin_id)
		if glb_node != null:
			weapon.mesh = null
			_set_showcase_layers(glb_node, weapon.layers)
			weapon.add_child(glb_node)
			skin_node = glb_node
			if glb_node.has_meta(&"handling"):
				handling = glb_node.get_meta(&"handling")
		else:
			_descriptor = {} # Retry failed imports on the next refresh.
	if skin_node == null:
		weapon.mesh = foundry.build(wid, _distant, skin_id)
		var firearm := WeaponSpecs.STATS.has(wid) and not WeaponSpecs.is_bow(wid)
		var use_default := not firearm and (enemy or not SkinRegistry.has_custom_visual(desc))
		weapon.material_override = base_material if use_default else Foundry.material_for_skin(wid, skin_id, false)
		if WeaponSpecs.is_melee_weapon(wid) and WeaponSpecs.get_melee_stats(wid).get("flexible",false) and Flexible.supports(weapon.mesh,desc):
			flex = Flexible.new()
			flex.mount(weapon)
	var style := String(desc.get("scope_style","")) if optic == "auto" else optic
	WeaponModelFactory.apply_optic_frame(weapon, wid, style, weapon.layers)
	if flash_material != null:
		if (not enemy) and supports_skin and SkinRegistry.has_fx_color(desc, "muzzle_color"):
			var mc := SkinRegistry.resolve_fx_color(desc, "muzzle_color", Color(1.0, 0.65, 0.22))
			flash_material.albedo_color = Color(mc.r * 2.6, mc.g * 2.6, mc.b * 2.6)
		else:
			flash_material.albedo_color = Color(2.6, 1.7, 0.57)

func _set_showcase_layers(node: Node, layer_mask: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layer_mask
	for child: Node in node.get_children():
		_set_showcase_layers(child, layer_mask)
