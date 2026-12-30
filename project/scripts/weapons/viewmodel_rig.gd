class_name ViewmodelRig
extends Node3D

# Thin Gen-2 First-Person Weapon Rig Orchestrator:
# Coordinates WeaponModelFactory, WeaponAnimator, ViewmodelRecoilSpring, and ViewmodelVfx
# while strictly preserving the frozen ViewmodelRig public API contract.

const Foundry = preload("res://scripts/characters/armor_foundry.gd")
const VIEW_FOV := WeaponSpecs.VIEW_FOV

var roots: Dictionary
var blade_root: Node3D

var _spring: ViewmodelRecoilSpring
var _animator: WeaponAnimator
var _vfx: ViewmodelVfx
var _laser_beams: Array[MeshInstance3D] = []
var _holo_mats: Array[ShaderMaterial] = []
var _custom_meshes: Dictionary = {}
var _melee_mesh: MeshInstance3D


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

	_animator = WeaponAnimator.new()
	_animator.setup(
		built["parts"] as Dictionary,
		blade_root,
		built["katana_edge_mat"] as StandardMaterial3D
	)

	_vfx = ViewmodelVfx.new()
	_vfx.name = "ViewmodelVfx"
	add_child(_vfx)
	_vfx.setup()


func set_weapon_skin(gun_id: String, skin_id: String) -> void:
	if not _custom_meshes.has(gun_id):
		return
	var mi := _custom_meshes[gun_id] as MeshInstance3D
	if mi == null:
		return
	var normalized := WeaponSpecs.Skins.validate_weapon_skin(gun_id, skin_id)
	mi.mesh = Foundry.new().build(gun_id, false, normalized)
	mi.material_override = Foundry.material_for_skin(gun_id, normalized, false)


func set_melee_weapon(melee_id: String) -> void:
	if _melee_mesh == null:
		return
	var mid := WeaponSpecs.resolve_melee_id(melee_id)
	var mspec := WeaponSpecs.get_melee_stats(mid)
	_melee_mesh.mesh = Foundry.new().build(mid, false)
	_melee_mesh.scale = Vector3.ONE * float(mspec.get("vm_scale", 0.84))
	_melee_mesh.position = mspec.get("vm_offset", Vector3(0.0, 0.0, -0.02)) as Vector3


func set_sniper_skin(skin_id: String) -> void:
	set_weapon_skin("awp", skin_id)


func set_optic_1x(optic_id: String) -> void:
	for hm: ShaderMaterial in _holo_mats:
		WeaponMaterials.apply_optic_1x(hm, optic_id)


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
	var impact := player.cam_rig.visual_impact
	position = Vector3(impact.x,-impact.y,0.0)*0.036
	_spring.step(player, dt)

	var gun_id: String = player.selected_gun
	var ads: float = player.ads_blend
	var show_guns: bool = _spring.swap_blend < 0.96

	var active_gun := _animator.step_firearm(player, _spring, _vfx, dt, show_guns)
	_vfx.update_vfx(dt, active_gun.transform, gun_id, ads, show_guns, player.audio)

	# Keep tactical PEQ laser beam crisp in hip-fire and cleanly tucked away at full ADS
	var show_laser: bool = show_guns and ads < 0.72 and player.reload_timer <= 0.0 and player.combat == "NONE"
	for beam: MeshInstance3D in _laser_beams:
		beam.visible = show_laser

	_animator.step_katana(player, _spring, _vfx)


func _get_active_gun_node(gun_id: String) -> Node3D:
	return roots[gun_id]
