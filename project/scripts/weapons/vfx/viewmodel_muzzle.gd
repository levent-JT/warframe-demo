extends RefCounted

var _rng := RandomNumberGenerator.new()

const Assets = preload("res://scripts/weapons/viewmodel_vfx_assets.gd")
const SHELL_POOL_SIZE := 18
const SMOKE_POOL_SIZE := 12

var _muzzle_flash: Node3D
var _muzzle_light: OmniLight3D
var _muzzle_star_mat: StandardMaterial3D
var _muzzle_plume_mat: StandardMaterial3D
var _muzzle_timer: float = 0.0
var _muzzle_max_duration: float = 0.036
var _muzzle_roll: float = 0.0

func setup(parent: Node3D) -> void:
	_muzzle_flash = Node3D.new()
	parent.add_child(_muzzle_flash)

	# Standard blend_mix with soft procedural alpha-masked textures ensures crisp visibility
	# over the transparent_bg Viewmodel SubViewport against both sunlit white and dark arenas.
	_muzzle_star_mat = StandardMaterial3D.new()
	_muzzle_star_mat.albedo_texture = Assets.star_tex
	_muzzle_star_mat.albedo_color = Color(1.0, 0.95, 0.82, 0.92)
	_muzzle_star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_muzzle_star_mat.emission_enabled = true
	_muzzle_star_mat.emission_texture = _muzzle_star_mat.albedo_texture
	_muzzle_star_mat.emission = Color(1.0, 0.80, 0.42)
	_muzzle_star_mat.emission_energy_multiplier = 4.6
	_muzzle_star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_muzzle_star_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_muzzle_star_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_muzzle_plume_mat = StandardMaterial3D.new()
	_muzzle_plume_mat.albedo_texture = Assets.plume_tex
	_muzzle_plume_mat.albedo_color = Color(1.0, 0.90, 0.66, 0.84)
	_muzzle_plume_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_muzzle_plume_mat.emission_enabled = true
	_muzzle_plume_mat.emission_texture = _muzzle_plume_mat.albedo_texture
	_muzzle_plume_mat.emission = Color(1.0, 0.72, 0.28)
	_muzzle_plume_mat.emission_energy_multiplier = 4.0
	_muzzle_plume_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_muzzle_plume_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_muzzle_plume_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Front-facing 6-point compensator star burst
	var star_mi := MeshInstance3D.new()
	star_mi.mesh = Assets.star_quad
	star_mi.material_override = _muzzle_star_mat
	star_mi.position = Vector3(0.0, 0.0, -0.014)
	_muzzle_flash.add_child(star_mi)

	# Crossed supersonic forward flame jet planes aligned along -Z (3 axial fins)
	var base_align := Basis(Vector3.RIGHT, -PI * 0.5)
	for ang: float in [0.0, PI / 3.0, 2.0 * PI / 3.0]:
		var pmi := MeshInstance3D.new()
		pmi.mesh = Assets.plume_quad
		pmi.material_override = _muzzle_plume_mat
		pmi.position = Vector3(0.0, 0.0, -0.095)
		pmi.basis = Basis(Vector3.BACK, ang) * base_align
		_muzzle_flash.add_child(pmi)

	_muzzle_flash.visible = false

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(1.0, 0.78, 0.42)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 5.5
	parent.add_child(_muzzle_light)


func reset_visual_state() -> void:
	_muzzle_timer = 0.0
	_muzzle_flash.visible = false
	_muzzle_light.light_energy = 0.0

func trigger_muzzle(gun_transform: Transform3D, gun_id: String, ads_blend: float, visible_now: bool) -> void:
	var spec: Dictionary = WeaponSpecs.get_gun_spec(gun_id)
	_muzzle_max_duration = clampf(float(spec["muzzle_duration"]) * 0.78, 0.024, 0.046)
	_muzzle_timer = _muzzle_max_duration
	_muzzle_roll = _rng.randf() * TAU
	if WeaponSpecs.has_skin_fx_color(gun_id, "muzzle_color"):
		var mc := WeaponSpecs.get_skin_fx_color(gun_id, "muzzle_color", Color(1.0, 0.80, 0.42))
		var star_c := mc.lerp(Color.WHITE, 0.45)
		var plume_c := mc.lerp(Color.WHITE, 0.25)
		_muzzle_star_mat.albedo_color = Color(star_c.r, star_c.g, star_c.b, _muzzle_star_mat.albedo_color.a)
		_muzzle_star_mat.emission = mc
		_muzzle_plume_mat.albedo_color = Color(plume_c.r, plume_c.g, plume_c.b, _muzzle_plume_mat.albedo_color.a)
		_muzzle_plume_mat.emission = mc
		_muzzle_light.light_color = mc
	else:
		_muzzle_star_mat.albedo_color = Color(1.0, 0.95, 0.82, _muzzle_star_mat.albedo_color.a)
		_muzzle_star_mat.emission = Color(1.0, 0.80, 0.42)
		_muzzle_plume_mat.albedo_color = Color(1.0, 0.90, 0.66, _muzzle_plume_mat.albedo_color.a)
		_muzzle_plume_mat.emission = Color(1.0, 0.72, 0.28)
		_muzzle_light.light_color = Color(1.0, 0.78, 0.42)
	_update_muzzle_pose(gun_transform, gun_id, ads_blend, visible_now)


func advance(
	dt: float, gun_transform: Transform3D, gun_id: String, ads_blend: float, show_guns: bool
) -> void:
	_muzzle_timer -= dt
	if _muzzle_timer > 0.0 and show_guns:
		_update_muzzle_pose(gun_transform, gun_id, ads_blend, true)
	else:
		_muzzle_flash.visible = false
		_muzzle_light.light_energy = 0.0

func _update_muzzle_pose(gun_transform: Transform3D, gun_id: String, ads_blend: float, visible_now: bool) -> void:
	var spec: Dictionary = WeaponSpecs.get_gun_spec(gun_id)
	var ads := clampf(ads_blend, 0.0, 1.0)
	var frac := clampf(_muzzle_timer / maxf(_muzzle_max_duration, 0.001), 0.0, 1.0)

	# Keep muzzle flash compact, translucent, and subtly tucked below the optical axis in ADS
	# so it delivers crisp firing feedback without ever blinding the EOTech reticle.
	var ads_offset := Vector3(0.0, -0.009 * ads, -0.022 * ads)
	var muzzle_pos: Vector3 = (spec["muzzle_offset"] as Vector3) + ads_offset
	_muzzle_flash.visible = visible_now
	_muzzle_flash.transform = gun_transform * Transform3D(Basis(Vector3.BACK, _muzzle_roll), muzzle_pos)
	var scale_f: float = float(spec["muzzle_scale"]) * lerpf(1.0, 0.36, ads) * lerpf(0.62, 1.02, frac)
	_muzzle_flash.scale = Vector3.ONE * scale_f

	_muzzle_star_mat.albedo_color.a = lerpf(0.94, 0.34, ads) * sqrt(frac)
	_muzzle_plume_mat.albedo_color.a = lerpf(0.84, 0.28, ads) * frac

	_muzzle_light.position = _muzzle_flash.position
	_muzzle_light.light_energy = float(spec["muzzle_light_energy"]) * lerpf(1.0, 0.50, ads) * frac if visible_now else 0.0
