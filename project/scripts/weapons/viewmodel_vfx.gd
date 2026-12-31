class_name ViewmodelVfx
extends Node3D

# Zero-Runtime-Allocation First-Person VFX Manager:
# Pre-pooled bottleneck brass / crimson 12-gauge shells (18), silky fading gunsmoke wisps (12),
# crisp star-shaped warm-white/amber muzzle flash + ADS-attenuated OmniLight3D,
# and sculpted crescent katana slash arcs.

const Assets = preload("res://scripts/weapons/viewmodel_vfx_assets.gd")
var _particles := preload("res://scripts/weapons/vfx/viewmodel_particles.gd").new()
var _muzzle := preload("res://scripts/weapons/vfx/viewmodel_muzzle.gd").new()
var _slash_arc_inner: MeshInstance3D
var _slash_arc_outer: MeshInstance3D
var _slash_mat_inner: ShaderMaterial
var _slash_mat_outer: ShaderMaterial

func setup() -> void:
	Assets.ensure()
	_muzzle.setup(self)
	_build_slash_arcs()
	_particles.setup(self)
	WeaponModelFactory.set_layer_recursive(self, 2)


func reset_visual_state() -> void:
	_particles.reset_visual_state()
	_muzzle.reset_visual_state()
	hide_slash()

func trigger_muzzle(gun_transform: Transform3D, gun_id: String, ads_blend: float, visible_now: bool) -> void:
	_muzzle.trigger_muzzle(gun_transform, gun_id, ads_blend, visible_now)

func eject_shell(gun_transform: Transform3D, gun_id: String, port := Transform3D.IDENTITY) -> void:
	_particles.eject_shell(gun_transform, gun_id, port)

func spawn_smoke(gun_transform: Transform3D, gun_id: String) -> void:
	_particles.spawn_smoke(gun_transform, gun_id)

func update_vfx(
	dt: float, gun_transform: Transform3D, gun_id: String, ads_blend: float, show_guns: bool, audio: TacticalAudio
) -> void:
	_particles.advance(dt, ads_blend, audio)
	_muzzle.advance(dt, gun_transform, gun_id, ads_blend, show_guns)

func hide_slash() -> void:
	_slash_arc_inner.visible = false
	_slash_arc_outer.visible = false


func show_slash(col: Color, alpha: float, progress: float, rot: Vector3, flip_dir: float = 1.0) -> void:
	if alpha <= 0.02:
		hide_slash()
		return
	_slash_arc_inner.visible = true
	_slash_arc_outer.visible = true
	_slash_arc_inner.rotation = rot
	_slash_arc_outer.rotation = rot
	var core := col.lerp(Color(1.0, 1.0, 1.0), 0.78)
	_set_slash_params(_slash_mat_inner, col, core, progress, clampf(alpha, 0.0, 1.0), flip_dir)
	_set_slash_params(_slash_mat_outer, col, core, clampf(progress - 0.05, 0.0, 1.0), clampf(alpha * 0.65, 0.0, 1.0), flip_dir)


func _set_slash_params(mat: ShaderMaterial, col: Color, core: Color, prog: float, alpha: float, flip: float) -> void:
	mat.set_shader_parameter("slash_color", col)
	mat.set_shader_parameter("core_color", core)
	mat.set_shader_parameter("slash_progress", prog)
	mat.set_shader_parameter("slash_alpha", alpha)
	mat.set_shader_parameter("flip_dir", flip)


func _build_slash_arcs() -> void:
	_slash_mat_inner = ShaderMaterial.new(); _slash_mat_inner.shader = Assets.slash_shader; _slash_mat_inner.set_shader_parameter("emission_boost", 3.6)
	_slash_mat_outer = ShaderMaterial.new(); _slash_mat_outer.shader = Assets.slash_shader; _slash_mat_outer.set_shader_parameter("emission_boost", 2.8)

	_slash_arc_inner = MeshInstance3D.new()
	_slash_arc_inner.mesh = Assets.inner
	_slash_arc_inner.material_override = _slash_mat_inner
	_slash_arc_inner.position = Vector3(0.0, -0.06, -0.36); _slash_arc_inner.scale = Vector3(1.16, 1.0, 0.96); _slash_arc_inner.visible = false
	add_child(_slash_arc_inner)

	_slash_arc_outer = MeshInstance3D.new()
	_slash_arc_outer.mesh = Assets.outer
	_slash_arc_outer.material_override = _slash_mat_outer
	_slash_arc_outer.position = Vector3(0.0, -0.06, -0.38); _slash_arc_outer.scale = Vector3(1.22, 1.0, 1.0); _slash_arc_outer.visible = false
	add_child(_slash_arc_outer)
