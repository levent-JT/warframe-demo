extends RefCounted

var _rng := RandomNumberGenerator.new()

const ActiveSlots = preload("res://scripts/core/active_slots.gd")
const Hardware = preload("res://scripts/weapons/geometry/reload_hardware.gd")
const Assets = preload("res://scripts/weapons/viewmodel_vfx_assets.gd")
const SHELL_POOL_SIZE := 18
const SMOKE_POOL_SIZE := 12
var _shell_pool: Array[Dictionary] = []
var _shells_active := ActiveSlots.new(SHELL_POOL_SIZE)
var _smoke_pool: Array[Dictionary] = []
var _smokes_active := ActiveSlots.new(SMOKE_POOL_SIZE)
var _brass_mat: StandardMaterial3D
var _red_shell_mat: ShaderMaterial

func setup(parent: Node3D) -> void:
	_brass_mat = StandardMaterial3D.new()
	_brass_mat.albedo_color = Color(0.96, 0.79, 0.34)
	_brass_mat.metallic = 0.96
	_brass_mat.roughness = 0.18

	_red_shell_mat = ShaderMaterial.new()
	_red_shell_mat.shader = preload("res://shaders/weapon_finish.gdshader")

	for _i: int in range(SHELL_POOL_SIZE):
		var mi := MeshInstance3D.new()
		mi.mesh = Assets.shell_mesh
		mi.material_override = _brass_mat
		mi.visible = false
		parent.add_child(mi)
		_shell_pool.append({"node": mi, "vel": Vector3.ZERO, "pitch": 1.0, "rot_v": Vector3.ZERO})

	for _i: int in range(SMOKE_POOL_SIZE):
		var smat := StandardMaterial3D.new()
		smat.albedo_texture = Assets.smoke_tex
		smat.albedo_color = Color(0.84, 0.88, 0.93, 0.0)
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		smat.billboard_keep_scale = true
		smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

		var smi := MeshInstance3D.new()
		smi.mesh = Assets.smoke_mesh
		smi.material_override = smat
		smi.visible = false
		parent.add_child(smi)
		_smoke_pool.append({
			"node": smi,
			"mat": smat,
			"vel": Vector3.ZERO,
			"base_scale": 0.54,


		})


func reset_visual_state() -> void:
	for i in _shells_active.count:
		(_shell_pool[_shells_active.ids[i]].node as MeshInstance3D).visible = false
	for i in _smokes_active.count:
		(_smoke_pool[_smokes_active.ids[i]].node as MeshInstance3D).visible = false
	_shells_active.count = 0
	_smokes_active.count = 0

func eject_shell(gun_transform: Transform3D, gun_id: String, port := Transform3D.IDENTITY) -> void:
	if WeaponSpecs.is_bow(gun_id):
		return
	var spec: Dictionary = WeaponSpecs.get_gun_spec(gun_id)
	var index := _shells_active.acquire()
	var slot: Dictionary = _shell_pool[index]

	var is_heavy := WeaponSpecs.is_heavy_caliber(gun_id)
	var is_pistol := WeaponSpecs.is_pistol(gun_id)
	var mi: MeshInstance3D = slot["node"] as MeshInstance3D
	var shell := WeaponSpecs.pellet_count(gun_id) > 1
	mi.mesh = Hardware.get_mesh(&"Round") if shell else Assets.shell_mesh
	mi.material_override = _red_shell_mat if shell else _brass_mat
	mi.scale = Vector3(1.36, 1.50, 1.36) if is_heavy else (Vector3(1.06, 0.78, 1.06) if is_pistol else Vector3.ONE)
	mi.position = gun_transform * (spec["eject_offset"] as Vector3)
	mi.rotation = Vector3(_rng.randf_range(-0.28, 0.28), _rng.randf_range(-0.24, 0.24), PI * 0.5)
	mi.visible = true
	slot["vel"] = Vector3(
		_rng.randf_range(0.95, 1.48),
		_rng.randf_range(0.62, 1.04),
		_rng.randf_range(-0.12, 0.26)
	)
	slot["rot_v"] = Vector3(
		_rng.randf_range(-28.0, 28.0),
		_rng.randf_range(-20.0, 20.0),
		_rng.randf_range(-36.0, -16.0)
	)
	if shell:
		mi.scale = Vector3.ONE
		if port != Transform3D.IDENTITY:
			mi.transform = gun_transform * port
			slot.vel = mi.basis * Vector3(_rng.randf_range(.48,.92),.16,1.05)
	if is_pistol:
		slot.vel *= 1.12
	slot.pitch = 0.78 if is_heavy else (1.14 if is_pistol else 1.0)
	_shells_active.life[index] = 0.46 if is_heavy else 0.40


func spawn_smoke(gun_transform: Transform3D, gun_id: String) -> void:
	if WeaponSpecs.is_bow(gun_id):
		return
	var spec: Dictionary = WeaponSpecs.get_gun_spec(gun_id)
	var index := _smokes_active.acquire()
	var slot: Dictionary = _smoke_pool[index]

	var mi: MeshInstance3D = slot["node"] as MeshInstance3D
	var mat: StandardMaterial3D = slot["mat"] as StandardMaterial3D
	var muzzle_off: Vector3 = (spec["muzzle_offset"] as Vector3) + Vector3(0.0, 0.004, -0.020)
	mi.position = gun_transform * muzzle_off
	var is_heavy := WeaponSpecs.is_heavy_caliber(gun_id)
	var base_scale: float = 0.88 if is_heavy else (0.38 if WeaponSpecs.is_pistol(gun_id) else 0.52)
	mi.scale = Vector3.ONE * base_scale
	mi.visible = true
	mat.albedo_color = Color(0.84, 0.88, 0.93, 0.0)
	slot["vel"] = Vector3(_rng.randf_range(-0.10, 0.10), _rng.randf_range(0.24, 0.42), _rng.randf_range(-0.22, -0.08))
	slot["base_scale"] = base_scale
	var dur: float = 0.32 if is_heavy else 0.25
	_smokes_active.life[index] = dur
	_smokes_active.duration[index] = dur


func advance(dt: float, ads_blend: float, audio: TacticalAudio) -> void:
	for j in range(_shells_active.count-1,-1,-1):
		var index := _shells_active.ids[j]
		var slot := _shell_pool[index]
		var life := _shells_active.advance(j,dt)
		var mi: MeshInstance3D = slot["node"] as MeshInstance3D
		if life <= 0.0:
			mi.visible = false
			audio.play("brass", -17.0, slot.pitch, 0.12)
			continue
		var v: Vector3 = slot["vel"]
		v.y -= 8.4 * dt
		slot["vel"] = v
		mi.position += v * dt
		mi.rotation += (slot["rot_v"] as Vector3) * dt

	var smoke_ads_dim: float = lerpf(1.0, 0.36, clampf(ads_blend, 0.0, 1.0))
	for j in range(_smokes_active.count-1,-1,-1):
		var index := _smokes_active.ids[j]
		var slot := _smoke_pool[index]
		var life := _smokes_active.advance(j,dt)
		var mi: MeshInstance3D = slot["node"] as MeshInstance3D
		if life <= 0.0:
			mi.visible = false
			continue
		var v: Vector3 = slot["vel"]
		v.x *= exp(-4.5 * dt)
		v.z *= exp(-4.5 * dt)
		v.y += 0.52 * dt
		slot["vel"] = v
		mi.position += v * dt

		var age: float = clampf(1.0 - life / maxf(_smokes_active.duration[index], 0.001), 0.0, 1.0)
		var base_s: float = float(slot["base_scale"])
		mi.scale = Vector3.ONE * (base_s + age * 1.35)
		var fade_in: float = smoothstep(0.0, 0.16, age)
		var fade_out: float = pow(1.0 - age, 1.45)
		var mat: StandardMaterial3D = slot["mat"] as StandardMaterial3D
		mat.albedo_color.a = 0.17 * fade_in * fade_out * smoke_ads_dim
