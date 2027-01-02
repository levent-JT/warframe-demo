class_name ViewmodelRig
extends Node3D

# Thin Gen-2 First-Person Weapon Rig Orchestrator:
# Coordinates WeaponModelFactory, WeaponAnimator, ViewmodelRecoilSpring, ViewmodelVfx,
# and complete model skins for ALL firearms (GLB & procedural) + melee weapons.

const Foundry = preload("res://scripts/characters/armor_foundry.gd")
const Flexible = preload("res://scripts/weapons/geometry/flexible_whip.gd")
const Arms = preload("res://scripts/characters/first_person_arms.gd")
const VIEW_FOV := WeaponSpecs.VIEW_FOV

var roots: Dictionary
var blade_root: Node3D

var _spring: ViewmodelRecoilSpring
var _animator: WeaponAnimator
var _arms: Arms
var _hero := ""
var _character_id := ""
var _detail := false
var _vfx: ViewmodelVfx
var _laser_beams: Array[MeshInstance3D] = []
var _holo_mats: Array[ShaderMaterial] = []
var _custom_meshes: Dictionary = {}
var _glb_guns: Dictionary = {}
var _base_weapon_mats: Dictionary = {}
var _skin_nodes: Dictionary = {}
var _applied_skins := {}
var _cache_revision := -1
var _melee_mesh: MeshInstance3D
var _flex: Flexible
var _melee_skin_node: Node3D


func setup() -> void:
	_spring = ViewmodelRecoilSpring.new()

	var factory := WeaponModelFactory.new()
	var built: Dictionary = factory.build_all(self)
	roots = built.roots
	blade_root = built["blade_root"] as Node3D
	_melee_mesh = built.get("melee_mesh") as MeshInstance3D
	_laser_beams = built["laser_beams"]
	_holo_mats = built.get("holo_mats", [])
	_custom_meshes = built.get("custom_meshes", {})
	_glb_guns = built.get("glb_guns", {})
	_base_weapon_mats = built.get("weapon_mats", {})

	_animator = WeaponAnimator.new()
	_animator.melee_hand = built.melee_hand
	_animator.setup(
		built["parts"] as Dictionary,
		blade_root,
		built["katana_edge_mat"] as StandardMaterial3D
	)

	_vfx = ViewmodelVfx.new()
	_vfx.name = "ViewmodelVfx"
	add_child(_vfx)
	_vfx.setup()

	for gid: String in WeaponSpecs.GUN_ORDER:
		var sid := WeaponSpecs.get_weapon_skin(gid)
		var body := _custom_meshes.get(gid) as MeshInstance3D
		if sid != WeaponSpecs.Skins.default_skin_for_weapon(gid) or (body and body.mesh.has_meta(&"moving_parts")):
			set_weapon_skin(gid, sid)
	var default_mskin := WeaponSpecs.get_weapon_skin(WeaponSpecs.DEFAULT_MELEE)
	if default_mskin != WeaponSpecs.Skins.default_skin_for_weapon(WeaponSpecs.DEFAULT_MELEE):
		set_melee_weapon(WeaponSpecs.DEFAULT_MELEE, default_mskin)


func set_avatar(hero: String, detail: bool, skin_id := "default") -> void:
	if hero == _hero and detail == _detail and skin_id == _character_id:
		return
	_hero = hero
	_character_id = skin_id
	_detail = detail
	if not _arms:
		_arms = Arms.new()
		add_child(_arms)
	_arms.visible = _arms.setup(hero, detail, skin_id)
	_animator.set_arms(_arms if _arms.visible else null)


func _clear_skin_node(gun_id: String) -> void:
	_animator.set_skin_model(gun_id, null)
	if _skin_nodes.has(gun_id):
		var old := _skin_nodes[gun_id] as Node
		if is_instance_valid(old):
			(old as Node3D).hide()
			old.queue_free()
		_skin_nodes.erase(gun_id)


# Reapplying the same descriptor must leave a live reload or bolt cycle
# untouched. A registry rescan replaces descriptors, even for identical IDs.
func _already_equipped(id: String, desc: Dictionary) -> bool:
	if _cache_revision != Foundry.cache_revision:
		_cache_revision = Foundry.cache_revision
		_applied_skins.clear()
	return is_same(_applied_skins.get(id), desc)

func set_weapon_skin(gun_id: String, skin_id: String) -> void:
	if not roots.has(gun_id):
		return
	var normalized := WeaponSpecs.Skins.validate_weapon_skin(gun_id, skin_id)
	var desc := WeaponSpecs.get_skin_descriptor(gun_id, normalized)
	if _already_equipped(gun_id, desc):
		return
	var root := roots[gun_id] as Node3D
	_clear_skin_node(gun_id)
	_applied_skins[gun_id] = desc

	if _glb_guns.has(gun_id):
		var glb_inst := _glb_guns[gun_id] as Node3D
		var has_custom_geom := String(desc.get("mesh_script", "")) != "" or String(desc.get("glb", "")) != ""
		if has_custom_geom:
			glb_inst.visible = false
			var custom_node := _build_override_node(gun_id, normalized)
			if custom_node != null:
				root.add_child(custom_node)
				WeaponModelFactory.set_layer_recursive(custom_node, 2)
				_skin_nodes[gun_id] = custom_node
				_animator.set_skin_model(gun_id,custom_node)
			else:
				_applied_skins.erase(gun_id)
				glb_inst.visible = true
		else:
			glb_inst.visible = true
			var spec: Dictionary = WeaponSpecs.GUN_SPECS[gun_id]
			if spec.has("fittings"):
				WeaponModelFactory.apply_fittings(glb_inst.get_node("Fittings"),gun_id,normalized)
			if spec.has("atlas") or String(desc.get("shader", "")) != "":
				WeaponModelFactory.apply_uniform_material(glb_inst, Foundry.material_for_skin(gun_id, normalized, false))
			else:
				WeaponModelFactory.apply_material_map(glb_inst, _base_weapon_mats)
		return

	if _custom_meshes.has(gun_id):
		var mi := _custom_meshes[gun_id] as MeshInstance3D
		if mi == null:
			return
		if Foundry.uses_native_glb(gun_id, normalized):
			var glb_node := Foundry.instantiate_glb_skin(gun_id, normalized, true)
			if glb_node != null:
				mi.visible = false
				WeaponModelFactory.mount_loading_shell(glb_node, mi)
				root.add_child(glb_node)
				WeaponModelFactory.set_layer_recursive(glb_node, 2)
				_skin_nodes[gun_id] = glb_node
				_animator.set_skin_model(gun_id,glb_node)
				return
			_applied_skins.erase(gun_id)
		mi.visible = true
		mi.mesh = Foundry.new().build(gun_id, false, normalized, true)
		mi.material_override = Foundry.material_for_skin(gun_id, normalized, false)
		WeaponModelFactory.apply_moving_parts(mi)
		_animator.set_skin_model(gun_id, mi)


func _build_override_node(weapon_id: String, skin_id: String) -> Node3D:
	if Foundry.uses_native_glb(weapon_id, skin_id):
		return Foundry.instantiate_glb_skin(weapon_id, skin_id, true)
	var mesh := Foundry.new().build(weapon_id, false, skin_id)
	if mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "SkinMeshOverride"
	mi.mesh = mesh
	mi.material_override = Foundry.material_for_skin(weapon_id, skin_id, false)
	return mi


func set_melee_weapon(melee_id: String, skin_id: String = "") -> void:
	if _melee_mesh == null:
		return
	var mid := WeaponSpecs.resolve_melee_id(melee_id)
	if WeaponSpecs.is_gun_butt(mid):
		return
	var mspec := WeaponSpecs.get_melee_stats(mid)
	var sid := WeaponSpecs.get_weapon_skin(mid) if skin_id == "" else WeaponSpecs.Skins.validate_weapon_skin(mid, skin_id)
	var desc := WeaponSpecs.get_skin_descriptor(mid, sid)
	if _already_equipped("blade", desc):
		return
	_applied_skins["blade"] = desc
	if _flex:
		_flex.hide()
		_flex.queue_free()
		_flex = null
	if is_instance_valid(_melee_skin_node):
		_melee_skin_node.hide()
		_melee_skin_node.queue_free()
		_melee_skin_node = null

	var vm_scale := Vector3.ONE * float(mspec.get("vm_scale", 0.84))
	var vm_pos := mspec.get("vm_offset", Vector3(0.0, 0.0, -0.02)) as Vector3
	if Foundry.uses_native_glb(mid, sid):
		var glb_node := Foundry.instantiate_glb_skin(mid, sid)
		if glb_node != null:
			_melee_mesh.visible = false
			glb_node.scale *= vm_scale
			glb_node.position += vm_pos
			blade_root.add_child(glb_node)
			WeaponModelFactory.set_layer_recursive(glb_node, 2)
			_melee_skin_node = glb_node
			return

		_applied_skins.erase("blade")
	_melee_mesh.visible = true
	_melee_mesh.mesh = Foundry.new().build(mid, false, sid)
	_melee_mesh.material_override = Foundry.material_for_skin(mid, sid, false)
	_melee_mesh.scale = vm_scale
	_melee_mesh.position = vm_pos
	if mspec.get("flexible",false) and Flexible.supports(_melee_mesh.mesh,desc):
		_flex = Flexible.new()
		_flex.mount(_melee_mesh)


func set_optic_1x(optic_id: String) -> void:
	for hm: ShaderMaterial in _holo_mats:
		WeaponMaterials.apply_optic_1x(hm, optic_id)
	for id: String in WeaponSpecs.GUN_ORDER:
		if WeaponSpecs.uses_optic_1x(id) or WeaponSpecs.is_scoped(id):
			var selection := optic_id if WeaponSpecs.uses_optic_1x(id) else WeaponSpecs.scope_style(id)
			WeaponModelFactory.apply_optic_frame(roots[id], id, selection, 2, true)


func reset_visual_state() -> void:
	_spring = ViewmodelRecoilSpring.new()
	_animator.reset_visual_state()
	_vfx.reset_visual_state()
	position = Vector3.ZERO

func add_mouse_sway(rel: Vector2) -> void:
	_spring.add_mouse_sway(rel)


func trigger_gun_swap() -> void:
	_spring.trigger_swap()
	_animator.on_swap()


func ready_firearm() -> void:
	_spring.swap_blend = 0.0

func trigger_shot_fx(gun_id: String, ads_blend: float) -> void:
	_spring.apply_shot_impulse(gun_id, ads_blend)
	_animator.on_shot(gun_id)

	var gun := _get_active_gun_node(gun_id)
	if not WeaponSpecs.is_bow(gun_id):
		var stats := WeaponSpecs.get_gun_stats(gun_id)
		if not stats.has("beam_duration") and not stats.get("break_action", false):
			_vfx.eject_shell(gun.transform, gun_id)
		_vfx.spawn_smoke(gun.transform, gun_id)
		_vfx.trigger_muzzle(gun.transform, gun_id, ads_blend, gun.visible)


func world_muzzle(gun_id: String, camera: Camera3D) -> Vector3:
	var spec: Dictionary = WeaponSpecs.get_gun_spec(gun_id)
	var p: Vector3 = position + _get_active_gun_node(gun_id).transform * (spec["muzzle_offset"] as Vector3)
	# Correct for the different vertical FOVs of the shared world and weapon viewport.
	var ratio: float = tan(deg_to_rad(camera.fov * 0.5)) / tan(deg_to_rad(VIEW_FOV * 0.5))
	return camera.to_global(Vector3(p.x * ratio, p.y * ratio, p.z))


func update_rig(player: PlayerController, dt: float) -> void:
	set_avatar(player.avatar.hero, player.avatar.detail, player.avatar.character_id)
	var impact := player.cam_rig.visual_impact
	position = Vector3(impact.x, -impact.y, 0.0) * 0.036
	_spring.step(player, dt)

	var gun_id: String = player.selected_gun
	var ads: float = player.cam_rig.render_ads
	var show_guns: bool = _spring.swap_blend < 0.96

	var active_gun := _animator.step_firearm(player, _spring, _vfx, dt, show_guns)
	_vfx.update_vfx(dt, active_gun.transform, gun_id, ads, show_guns, player.audio)

	# Keep tactical PEQ laser beam crisp in hip-fire and cleanly tucked away at full ADS
	var show_laser: bool = show_guns and ads < 0.72 and player.reload_timer <= 0.0 and player.combat == "NONE"
	for beam: MeshInstance3D in _laser_beams:
		beam.visible = show_laser

	_animator.step_katana(player, _spring, _vfx, dt)
	if _flex and blade_root.visible:
		_flex.update_motion(player,dt)


func _get_active_gun_node(gun_id: String) -> Node3D:
	return roots[gun_id]
