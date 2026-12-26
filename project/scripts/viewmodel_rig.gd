class_name ViewmodelRig
extends Node3D

# Silky Zero-Allocation First-Person Weapon Rig (Real GLB Weapons + 6-DOF COD/CS Recoil Spring):
# All shell casings & muzzle smoke puffs are pre-allocated in fixed pools on boot -> ZERO shooting stutter!

var carbine_root: Node3D
var shotgun_root: Node3D
var smg_root: Node3D
var blade_root: Node3D

const VIEW_FOV := 66.0
const RIFLE_SIGHT := Vector3(0, 0.192, -0.012)
const SMG_SIGHT := Vector3(0, 0.156, -0.005)
const PUMP_SIGHT := Vector3(0, 0.139, 0.063)
var _pump: Node3D
var _pump_age := 1.0
var _pump_grip: Node3D
var _sprint := 0.0
var _lag := Vector3.ZERO
var _forehands: Array[Node3D] = []
var _supports: Array[Vector3] = []
var _muzzle_flash: Node3D
var _muzzle_light: OmniLight3D
var _slash_arc: MeshInstance3D
var _slash_arc_outer: MeshInstance3D
var _slash_mat: StandardMaterial3D

# Pre-allocated Zero-GC Pools
var _shell_pool: Array[Dictionary] = []
var _next_shell: int = 0
var _smoke_pool: Array[Dictionary] = []
var _next_smoke: int = 0
var _brass_mat: StandardMaterial3D
var _red_shell_mat: StandardMaterial3D

# Crisp 6-DOF Damped Spring Recoil (high stiffness, clean critically-damped return!)
var _rec_pos := Vector3.ZERO
var _rec_pos_vel := Vector3.ZERO
var _rec_rot := Vector3.ZERO
var _rec_rot_vel := Vector3.ZERO

var _sway := Vector2.ZERO
var _bob_time: float = 0.0
var _muzzle_timer: float = 0.0
var _swap_blend: float = 0.0
var _gun_draw_kick: float = 0.0
var _breath_time: float = 0.0

func setup() -> void:
	carbine_root = Node3D.new()
	shotgun_root = Node3D.new()
	smg_root = Node3D.new()
	blade_root = Node3D.new()
	add_child(carbine_root)
	add_child(shotgun_root)
	add_child(smg_root)
	add_child(blade_root)

	_mount_glb(carbine_root, "res://assets/weapons/carbine.glb", 0.76, Vector3(0, 0, -0.04))
	_mount_holo_optic(carbine_root, RIFLE_SIGHT, 0.123)

	_mount_glb(shotgun_root, "res://assets/weapons/shotgun.glb", 0.84, Vector3(0, 0, -0.02))
	_mount_ghost_sight(shotgun_root, PUMP_SIGHT)

	_mount_glb(smg_root, "res://assets/weapons/smg.glb", 0.64, Vector3(0, 0, -0.02))
	_mount_holo_optic(smg_root, SMG_SIGHT, 0.100)

	_mount_glb(blade_root, "res://assets/weapons/katana.glb", 0.88, Vector3(0, 0, 0.06))
	_build_grip(carbine_root, Vector3(0, 0.073, -0.218), Vector3(0, -0.021, 0.144))
	_build_grip(shotgun_root, Vector3(0, 0.039, -0.206), Vector3(0, -0.026, 0.183))
	_build_grip(smg_root, Vector3(0, 0.053, -0.154), Vector3(0, -0.020, 0.129))
	var fill := OmniLight3D.new()
	fill.light_cull_mask = 2
	fill.light_color = Color(0.84, 0.90, 1.0)
	fill.light_energy = 1.15
	fill.omni_range = 2.0
	fill.position = Vector3(-0.34, 0.32, -0.20)
	add_child(fill)
	_build_muzzle_flash()
	_build_slash_arcs()
	_build_pools()

	_set_layer_recursive(self, 2)

func _build_pools() -> void:
	var shell_mesh := CylinderMesh.new()
	shell_mesh.top_radius = 0.0055; shell_mesh.bottom_radius = 0.0055; shell_mesh.height = 0.026; shell_mesh.radial_segments = 8
	_brass_mat = StandardMaterial3D.new()
	_brass_mat.albedo_color = Color(0.92, 0.76, 0.32); _brass_mat.metallic = 0.92; _brass_mat.roughness = 0.22
	_red_shell_mat = StandardMaterial3D.new()
	_red_shell_mat.albedo_color = Color(0.82, 0.14, 0.12); _red_shell_mat.roughness = 0.42

	for i in 18:
		var mi := MeshInstance3D.new()
		mi.mesh = shell_mesh
		mi.material_override = _brass_mat
		mi.visible = false
		add_child(mi)
		_shell_pool.append({"node": mi, "vel": Vector3.ZERO, "rot_v": Vector3.ZERO, "life": 0.0})

	var smoke_mesh := SphereMesh.new()
	smoke_mesh.radius = 0.04; smoke_mesh.height = 0.08; smoke_mesh.radial_segments = 6; smoke_mesh.rings = 3
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_color = Color(0.85, 0.88, 0.92, 0.14)
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for i in 10:
		var smi := MeshInstance3D.new()
		smi.mesh = smoke_mesh
		smi.material_override = smoke_mat
		smi.visible = false
		add_child(smi)
		_smoke_pool.append({"node": smi, "vel": Vector3.ZERO, "life": 0.0, "max_life": 0.28})

func _mount_glb(parent: Node3D, res_path: String, scale_f: float, offset: Vector3) -> void:
	var sc := load(res_path) as PackedScene
	if not sc:
		return
	var inst := sc.instantiate()
	inst.rotation.y = PI
	inst.scale = Vector3.ONE * scale_f
	inst.position = offset
	parent.add_child(inst)

	_finish_weapon(inst)

func _finish_weapon(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i) as StandardMaterial3D
			if src == null:
				continue
			var mat := src.duplicate() as StandardMaterial3D
			if not mat.metallic_texture:
				# Crisp dark tactical gunmetal sheen (NEVER additive white emission!)
				mat.albedo_color = Color(1.25, 1.28, 1.34)
				mat.metallic = 0.48
				mat.roughness = 0.36
				mat.emission_enabled = false
			else:
				mat.metallic = 0.78
				mat.roughness = 0.84
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			mi.set_surface_override_material(i, mat)
	for child in node.get_children():
		_finish_weapon(child)

func _finish(color: Color, metal: float, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = rough
	return mat

func _oval(parent: Node3D, mat: Material, at: Vector3, radii: Vector3, angles := Vector3.ZERO) -> MeshInstance3D:
	var geo := SphereMesh.new()
	geo.radius = 1.0
	geo.height = 2.0
	geo.radial_segments = 16
	geo.rings = 8
	var part := _add_mesh(parent, geo, mat, at, angles)
	part.scale = radii
	return part

func _build_grip(gun: Node3D, front: Vector3, rear: Vector3) -> void:
	var textile := _finish(Color("#363f42"), 0.04, 0.88)
	var rubber := _finish(Color("#20262b"), 0.08, 0.63)
	var cuff := _finish(Color("#545c54"), 0.02, 0.82)
	var pad := _finish(Color("#384049"), 0.24, 0.48)
	var hand := Node3D.new()
	gun.add_child(hand)
	hand.position = front
	_forehands.append(hand)
	_supports.append(front)
	if gun == shotgun_root:
		_pump = Node3D.new()
		gun.add_child(_pump)
		_pump.position = front
		_pump_grip = hand
		_oval(_pump, rubber, Vector3.ZERO, Vector3(0.035, 0.028, 0.095))
		for i in 8:
			_oval(_pump, pad, Vector3(0, 0, i * 0.02 - 0.07), Vector3(0.036, 0.030, 0.005))
	# Sleeve, wrist strap, palm and curled fingers wrap around the underside of the rail.
	_oval(hand, cuff, Vector3(-0.143,-0.152,0.216), Vector3(0.059,0.060,0.262), Vector3(0.52,-0.46,0))
	_oval(hand, rubber, Vector3(-0.068,-0.068,0.075), Vector3(0.051,0.049,0.047), Vector3(0.52,-0.46,0))
	_oval(hand, textile, Vector3(-0.034,-0.029,0.012), Vector3(0.038,0.044,0.071), Vector3(0.35,-0.23,0))
	_oval(hand, rubber, Vector3(-0.041,0.026,0.004), Vector3(0.015,0.015,0.047), Vector3(0.41,0.08,0))
	for i in 4:
		var z := i * 0.021 - 0.037
		_oval(hand, textile, Vector3(0.003,-0.032,z), Vector3(0.042,0.015,0.012))
		_oval(hand, rubber, Vector3(0.033,-0.010,z), Vector3(0.012,0.029,0.011), Vector3(0,0,-0.12))
		_oval(hand, pad, Vector3(-0.059,-0.013,z + 0.012), Vector3(0.011,0.022,0.010), Vector3(0,0,-0.37))
	_oval(gun, cuff, rear + Vector3(0.113,-0.125,0.154), Vector3(0.063,0.060,0.195), Vector3(0.52,0.52,0))
	_oval(gun, rubber, rear + Vector3(0.054,-0.058,0.054), Vector3(0.053,0.048,0.043))
	_oval(gun, textile, rear + Vector3(0.026,0,0.013), Vector3(0.041,0.060,0.05), Vector3(-0.23,0,0))
	for i in 4:
		_oval(gun, pad, rear + Vector3(0.053,0.032 - 0.021*i,-0.011), Vector3(0.015,0.012,0.026))

func _ring(parent: Node3D, at: Vector3, radius: float, thickness: float, mat: Material) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = radius - thickness
	ring.outer_radius = radius
	ring.rings = 48
	ring.ring_segments = 8
	_add_mesh(parent, ring, mat, at, Vector3(PI * 0.5, 0, 0))

func _reticle(color: Color) -> StandardMaterial3D:
	var mat := _finish(color, 0.0, 1.0)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.8
	return mat

func _mount_holo_optic(parent: Node3D, pos: Vector3, rail: float) -> void:
	var frame := _finish(Color("#303944"), 0.53, 0.36)
	var lip := _finish(Color("#646e76"), 0.64, 0.32)
	var glass := _finish(Color(0.16,0.53,0.65,0.075), 0.1, 0.19)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ret := _reticle(Color(0.08,0.91,1.0))
	var h := Node3D.new()
	h.position = pos
	parent.add_child(h)
	var height := pos.y - rail - 0.023
	_add_mesh(h, _box(Vector3(0.052,height,0.076)), frame, Vector3(0,-0.023-height*0.5,0))
	_add_mesh(h, _box(Vector3(0.064,0.008,0.072)), lip, Vector3(0,-0.026,0))
	for side in [-1.0, 1.0]:
		var x := 0.026 * float(side)
		_add_mesh(h, _box(Vector3(0.004,0.040,0.025)), frame, Vector3(x,-0.003,0))
		_add_mesh(h, _box(Vector3(0.003,0.013,0.025)), frame, Vector3(x*0.86,0.021,0), Vector3(0,0,0.66*float(side)))
		_add_mesh(h, _box(Vector3(0.001,0.037,0.001)), lip, Vector3(x,-0.003,0.0126))
		_oval(h, frame, Vector3(x,-0.031,0.035), Vector3(0.005,0.005,0.003))
	_add_mesh(h, _box(Vector3(0.039,0.003,0.025)), frame, Vector3(0,0.026,0))
	_add_mesh(h, _box(Vector3(0.048,0.043,0.001)), glass, Vector3.ZERO)
	_ring(h, Vector3(0,0,0.002), 0.006, 0.00068, ret)
	_oval(h, ret, Vector3(0,0,0.002), Vector3.ONE * 0.00082)

func _mount_ghost_sight(parent: Node3D, pos: Vector3) -> void:
	var steel := _finish(Color("#374049"), 0.62, 0.37)
	var trit := _reticle(Color(1.0,0.42,0.085))
	_ring(parent, pos, 0.022, 0.0032, steel)
	_ring(parent, pos + Vector3.BACK * 0.001, 0.019, 0.0007, trit)
	_add_mesh(parent, _box(Vector3(0.033,0.023,0.032)), steel, pos + Vector3.DOWN * 0.031)
	_add_mesh(parent, _box(Vector3(0.005,0.023,0.009)), steel, Vector3(0,pos.y-0.014,-0.37))
	_oval(parent, trit, Vector3(0,pos.y,-0.37), Vector3.ONE * 0.002)

func _build_muzzle_flash() -> void:
	_muzzle_flash = Node3D.new()
	add_child(_muzzle_flash)

	var mf_mat := StandardMaterial3D.new()
	mf_mat.albedo_color = Color(1.0, 0.88, 0.48, 0.94)
	mf_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mf_mat.emission_enabled = true; mf_mat.emission = Color(1.0, 0.72, 0.24); mf_mat.emission_energy_multiplier = 7.0
	mf_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for ang in [0.0, PI / 3.0, -PI / 3.0]:
		_add_mesh(_muzzle_flash, _box(Vector3(0.18, 0.020, 0.012)), mf_mat, Vector3.ZERO, Vector3(0, 0, ang))
	var cone := CylinderMesh.new(); cone.top_radius = 0.005; cone.bottom_radius = 0.045; cone.height = 0.22; cone.radial_segments = 8
	_add_mesh(_muzzle_flash, cone, mf_mat, Vector3(0, 0, -0.10), Vector3(-PI * 0.5, 0, 0))
	_muzzle_flash.visible = false

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(1.0, 0.76, 0.36)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 6.0
	add_child(_muzzle_light)

func _build_slash_arcs() -> void:
	_slash_mat = StandardMaterial3D.new()
	_slash_mat.albedo_color = Color(0.22, 0.86, 1.0, 0.0)
	_slash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_slash_mat.emission_enabled = true; _slash_mat.emission = Color(0.22, 0.86, 1.0); _slash_mat.emission_energy_multiplier = 4.5
	_slash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_slash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var t1 := TorusMesh.new(); t1.inner_radius = 0.34; t1.outer_radius = 0.56; t1.rings = 28; t1.ring_segments = 6
	_slash_arc = _add_mesh(self, t1, _slash_mat, Vector3(0, -0.05, -0.72), Vector3(PI * 0.5, 0, 0))
	_slash_arc.scale = Vector3(1.22, 0.14, 0.90)
	_slash_arc.visible = false

	var t2 := TorusMesh.new(); t2.inner_radius = 0.56; t2.outer_radius = 0.65; t2.rings = 28; t2.ring_segments = 6
	_slash_arc_outer = _add_mesh(self, t2, _slash_mat, Vector3(0, -0.05, -0.74), Vector3(PI * 0.5, 0, 0))
	_slash_arc_outer.scale = Vector3(1.26, 0.08, 0.94)
	_slash_arc_outer.visible = false

func _box(sz: Vector3) -> BoxMesh:
	var m := BoxMesh.new(); m.size = sz; return m

func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _set_layer_recursive(node: Node, layer_mask: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layer_mask
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_set_layer_recursive(child, layer_mask)

func add_mouse_sway(rel: Vector2) -> void:
	_sway.x = clampf(_sway.x - rel.x * 0.00012, -0.048, 0.048)
	_sway.y = clampf(_sway.y + rel.y * 0.00012, -0.040, 0.040)

func trigger_gun_swap() -> void:
	_gun_draw_kick = 1.0
	_pump_age = 1.0
	_rec_rot_vel = Vector3.ZERO
	_rec_pos_vel = Vector3.ZERO

func trigger_shot_fx(gun_id: String, ads_blend: float) -> void:
	var is_sg := gun_id == "shotgun"
	var is_smg := gun_id == "smg"
	_muzzle_timer = 0.058 if is_sg else (0.032 if is_smg else 0.040)

	# Tight, snappy, critically-damped COD/Titanfall kickback (zero slushy wobble!)
	var ads_scale := lerpf(1.0, 0.52, ads_blend)
	if is_sg:
		_rec_pos_vel += Vector3(randf_range(-0.10, 0.10), 0.18, 2.20) * ads_scale
		_rec_rot_vel += Vector3(4.2, randf_range(-0.5, 0.5), randf_range(-1.2, 1.2)) * ads_scale
	elif is_smg:
		_rec_pos_vel += Vector3(randf_range(-0.07, 0.07), 0.04, 0.78) * ads_scale
		_rec_rot_vel += Vector3(1.15, randf_range(-0.35, 0.35), randf_range(-0.7, 0.7)) * ads_scale
	else:
		_rec_pos_vel += Vector3(randf_range(-0.08, 0.08), 0.06, 1.15) * ads_scale
		_rec_rot_vel += Vector3(1.85, randf_range(-0.35, 0.35), randf_range(-0.8, 0.8)) * ads_scale

	if is_sg:
		_pump_age = 0.0
	else:
		_eject_shell_pooled(gun_id)
	_spawn_smoke_pooled(gun_id)
	_show_muzzle(gun_id, ads_blend)

func _muzzle_offset(gun_id: String) -> Vector3:
	if gun_id == "shotgun": return Vector3(0, 0.077, -0.441)
	if gun_id == "smg": return Vector3(0, 0.059, -0.341)
	return Vector3(0, 0.086, -0.421)

func world_muzzle(gun_id: String, camera: Camera3D) -> Vector3:
	var p := _get_active_gun_node(gun_id).transform * _muzzle_offset(gun_id)
	# Correct for the different vertical FOVs of the shared world and weapon viewport.
	var ratio := tan(deg_to_rad(camera.fov * 0.5)) / tan(deg_to_rad(VIEW_FOV * 0.5))
	return camera.to_global(Vector3(p.x * ratio, p.y * ratio, p.z))

func _show_muzzle(gun_id: String, ads: float) -> void:
	var gun := _get_active_gun_node(gun_id)
	_muzzle_flash.visible = gun.visible
	_muzzle_flash.transform = gun.transform * Transform3D(Basis(Vector3.BACK, randf() * TAU), _muzzle_offset(gun_id))
	_muzzle_flash.scale = Vector3.ONE * (1.12 if gun_id == "shotgun" else 0.76) * (1.0 - ads * 0.56)
	_muzzle_light.position = _muzzle_flash.position
	_muzzle_light.light_energy = 1.6 if gun_id == "shotgun" else 0.86

func _get_active_gun_node(gun_id: String) -> Node3D:
	if gun_id == "shotgun": return shotgun_root
	if gun_id == "smg": return smg_root
	return carbine_root

func _eject_shell_pooled(gun_id: String) -> void:
	var slot: Dictionary = _shell_pool[_next_shell]
	_next_shell = (_next_shell + 1) % _shell_pool.size()
	var gun := _get_active_gun_node(gun_id)
	var mi: MeshInstance3D = slot["node"]
	mi.material_override = _red_shell_mat if gun_id == "shotgun" else _brass_mat
	mi.scale = Vector3(1.4, 1.6, 1.4) if gun_id == "shotgun" else Vector3.ONE
	mi.position = gun.transform * Vector3(0.039, 0.068, 0.045)
	mi.rotation = Vector3.ZERO
	mi.visible = true
	slot["vel"] = Vector3(randf_range(0.85, 1.35), randf_range(0.55, 0.95), randf_range(-0.18, 0.22))
	slot["rot_v"] = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
	slot["life"] = 0.45

func _spawn_smoke_pooled(gun_id: String) -> void:
	var slot: Dictionary = _smoke_pool[_next_smoke]
	_next_smoke = (_next_smoke + 1) % _smoke_pool.size()
	var gun := _get_active_gun_node(gun_id)
	var mi: MeshInstance3D = slot["node"]
	mi.position = gun.transform * _muzzle_offset(gun_id)
	mi.scale = Vector3.ONE * (1.2 if gun_id == "shotgun" else 0.7)
	mi.visible = true
	slot["vel"] = Vector3(randf_range(-0.14, 0.14), randf_range(0.32, 0.52), randf_range(-0.28, -0.10))
	slot["life"] = 0.26
	slot["max_life"] = 0.26

func update_rig(player: PlayerController, dt: float) -> void:
	_breath_time += dt
	var target_swap := 1.0 if player.active_weapon == "blade" else 0.0
	_swap_blend = lerpf(_swap_blend, target_swap, 1.0 - exp(-32.0 * dt))

	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-15.0 * dt))
	_gun_draw_kick = lerpf(_gun_draw_kick, 0.0, 1.0 - exp(-14.0 * dt))

	# Analytic critically damped springs stay stable across long frames.
	var omega := 18.5 if player.selected_gun == "shotgun" else (31.0 if player.selected_gun == "smg" else 24.0)
	var attenuation := exp(-omega * dt)
	var pv := _rec_pos_vel + _rec_pos * omega
	var rv := _rec_rot_vel + _rec_rot * omega
	_rec_pos = (_rec_pos + pv * dt) * attenuation
	_rec_rot = (_rec_rot + rv * dt) * attenuation
	_rec_pos_vel = (_rec_pos_vel - pv * omega * dt) * attenuation
	_rec_rot_vel = (_rec_rot_vel - rv * omega * dt) * attenuation

	if _pump_age < 0.6:
		var prev := _pump_age
		_pump_age += dt
		if prev < 0.19 and _pump_age >= 0.19:
			player.audio.play("pump_rack", -5.0, 1.0, 0.01)
		if prev < 0.26 and _pump_age >= 0.26:
			_eject_shell_pooled("shotgun")
	var pump := smoothstep(0.16, 0.28, _pump_age) - smoothstep(0.29, 0.405, _pump_age)
	_pump.position.z = _supports[1].z + pump * 0.075
	_pump_grip.position.z = _pump.position.z

	# Update pooled shells & smoke (zero allocation!)
	for slot in _shell_pool:
		var life := float(slot["life"])
		if life <= 0.0: continue
		life -= dt; slot["life"] = life
		var mi: MeshInstance3D = slot["node"]
		if life <= 0.0:
			mi.visible = false
			player.audio.play("brass", -17.0, 1.0, 0.12)
			continue
		var v: Vector3 = slot["vel"]; v.y -= 7.8 * dt; slot["vel"] = v
		mi.position += v * dt; mi.rotation += (slot["rot_v"] as Vector3) * dt

	for slot in _smoke_pool:
		var life := float(slot["life"])
		if life <= 0.0: continue
		life -= dt; slot["life"] = life
		var mi: MeshInstance3D = slot["node"]
		if life <= 0.0: mi.visible = false; continue
		mi.position += (slot["vel"] as Vector3) * dt
		var prog := 1.0 - life / float(slot["max_life"])
		mi.scale = Vector3.ONE * (0.7 + prog * 2.0)

	var h_speed := player.get_horizontal_speed()
	if player.is_on_floor() and h_speed > 1.2 and player.locomotion != "SLIDE":
		_bob_time += dt * (13.8 if player.locomotion == "SPRINT" else 9.6)
	var bob_amp := clampf(h_speed / 9.5, 0.0, 1.0) * (1.0 - player.ads_blend * 0.90) if (player.is_on_floor() and player.locomotion != "SLIDE") else 0.0
	var bob_x := cos(_bob_time * 0.5) * 0.010 * bob_amp
	var bob_y := absf(sin(_bob_time * 0.5)) * 0.012 * bob_amp
	var breath_y := sin(_breath_time * 2.1) * 0.0018 * (1.0 - player.ads_blend * 0.6)
	var air_y_lag := clampf(-player.velocity.y * 0.0024, -0.04, 0.04) * (1.0 - player.ads_blend * 0.78)

	var gun_id := player.selected_gun
	var ads := player.ads_blend
	var slide := player.slide_blend

	var hip_pos := Vector3(0.164, -0.246, -0.498)
	var sight := RIFLE_SIGHT
	var index := 0
	var depth := 0.323
	if gun_id == "shotgun":
		hip_pos = Vector3(0.162, -0.206, -0.51)
		sight = PUMP_SIGHT
		index = 1
		depth = 0.367
	elif gun_id == "smg":
		hip_pos = Vector3(0.151, -0.214, -0.435)
		sight = SMG_SIGHT
		index = 2
		depth = 0.289
	var ads_pos := Vector3(0, -sight.y, -depth)
	var speed_local := player.camera.global_basis.inverse() * player.velocity
	_lag = _lag.lerp((-speed_local * 0.0015).limit_length(0.036), 1.0 - exp(-11.0 * dt))
	var motion := Vector3(_sway.x + bob_x, _sway.y - bob_y + air_y_lag, 0.0) + _lag
	var pos := hip_pos.lerp(ads_pos, ads) + motion * (1.0 - ads)
	pos.y += breath_y - _gun_draw_kick * 0.24
	var rot := Vector3(-_gun_draw_kick * 0.48 - pump * 0.042, -_sway.x * 0.85, -_lag.x * 1.4)
	rot += _rec_rot
	var hand := _forehands[index]
	hand.position.y = _supports[index].y

	if player.reload_timer > 0.0:
		var rp := 1.0 - player.reload_timer / player.reload_duration
		var tilt := smoothstep(0.0, 0.25, rp) - smoothstep(0.62, 1.0, rp)
		var insert := sin(PI * smoothstep(0.44, 0.60, rp))
		var bolt := sin(PI * smoothstep(0.69, 0.91, rp))
		hand.position.y -= 0.23 * (smoothstep(0.04, 0.28, rp) - smoothstep(0.37, 0.57, rp))
		rot += Vector3(0.18 * tilt + 0.07 * insert, -0.21 * tilt, 0.59 * tilt - 0.12 * bolt)
		pos += Vector3(-0.065 * tilt, -0.052 * tilt + 0.022 * insert, bolt * 0.04)

	if slide > 0.0:
		var s := slide * (1.0 - ads)
		pos.x -= 0.075 * s; pos.y -= 0.025 * s
		rot.z += 0.56 * s; rot.y += 0.14 * s

	if player.bullet_jump_timer > 0.0:
		var p := player.bullet_jump_timer / 0.24
		pos.y -= sin(p * PI) * 0.11; pos.z += sin(p * PI) * 0.09
		rot.x -= sin(p * PI) * 0.34; rot.z += sin(p * PI) * 0.42

	if player.roll_timer > 0.0:
		var p := player.roll_timer / maxf(0.01, player.config.roll_duration)
		pos.y -= sin(p * PI) * 0.16
		rot.z += sin(p * PI) * 0.65 * player.roll_side_sign

	var sprint_target := 1.0 if player.locomotion == "SPRINT" and player.reload_timer <= 0.0 and player.recoil_kick < 0.035 else 0.0
	_sprint = lerpf(_sprint, sprint_target, 1.0 - exp(-16.0 * dt))
	var run := _sprint * (1.0 - ads)
	rot += Vector3(-0.105,0.17,0.065) * run
	pos += Vector3(-0.04,-0.03,0) * run

	pos.y -= _swap_blend * 0.46
	rot.x -= _swap_blend * 0.85

	var show_guns := _swap_blend < 0.96
	carbine_root.visible = show_guns and gun_id == "carbine"
	shotgun_root.visible = show_guns and gun_id == "shotgun"
	smg_root.visible = show_guns and gun_id == "smg"
	var active_gun := _get_active_gun_node(gun_id)
	var pivot := Vector3(0, sight.y - 0.083, depth - 0.025)
	var frame := Basis.from_euler(rot)
	pos += _rec_pos + pivot - frame * pivot
	# Pin optical axis at full ADS. Leave a sub-pixel breathing and firing impulse.
	var offset := pos + frame * sight
	var lock := ads * (1.0 - _swap_blend) * (1.0 - _gun_draw_kick)
	pos.x = lerpf(pos.x, pos.x - offset.x, lock)
	pos.y = lerpf(pos.y, pos.y - offset.y + breath_y * 0.36 + _rec_rot.x * 0.012, lock)
	active_gun.transform = Transform3D(frame, pos)

	_muzzle_timer -= dt
	if _muzzle_timer > 0.0 and show_guns:
		_show_muzzle(gun_id, ads)
	else:
		_muzzle_flash.visible = false
		_muzzle_light.light_energy = 0.0

	# --- REAL GLB KATANA POSE & SLASH ARCS ---
	blade_root.visible = _swap_blend > 0.04
	var hide_y := (1.0 - _swap_blend) * -0.50
	var bx := 0.28 + _sway.x * 1.1 + bob_x
	var by := -0.22 + _sway.y * 1.1 - bob_y + air_y_lag + hide_y
	var bz := -0.34
	var brot := Vector3(0.55, 0.25, 0.35)

	_slash_arc.visible = false
	_slash_arc_outer.visible = false

	if player.combat != "NONE":
		var t := clampf(player.combat_timer / maxf(0.01, player.combat_duration), 0.0, 1.0)
		var swing := sin(minf(1.0, t * 1.55) * PI * 0.5)
		var arc_alpha := sin(((t - 0.08) / 0.50) * PI) * 0.80 if (t > 0.08 and t < 0.58) else 0.0
		match player.combat:
			"MELEE_1":
				bx = lerpf(0.45, -0.38, swing); by = lerpf(-0.06, -0.22, swing); bz = -0.36 - sin(swing * PI) * 0.19
				brot = Vector3(-0.20, lerpf(-0.98, 1.50, swing), 1.40)
				_show_slash(Color(0.22, 0.86, 1.0), arc_alpha, Vector3(PI * 0.5 + 0.18, 0.0, -0.22))
			"MELEE_2":
				bx = lerpf(-0.44, 0.42, swing); by = lerpf(-0.22, -0.06, swing); bz = -0.36 - sin(swing * PI) * 0.19
				brot = Vector3(-0.15, lerpf(1.44, -1.04, swing), -1.34)
				_show_slash(Color(0.22, 0.86, 1.0), arc_alpha, Vector3(PI * 0.5 - 0.16, 0.0, 0.28))
			"MELEE_3":
				bx = lerpf(0.28, -0.24, swing); by = lerpf(0.26, -0.38, swing); bz = -0.32 - sin(swing * PI) * 0.25
				brot = Vector3(lerpf(1.14, -1.30, swing), lerpf(-0.35, 0.65, swing), 0.55)
				_show_slash(Color(1.0, 0.62, 0.14), arc_alpha * 1.15, Vector3(PI * 0.5, 0.0, 1.05))
			"MELEE_SPIN":
				bx = lerpf(0.52, -0.52, swing); by = -0.14; bz = -0.45 - sin(swing * PI) * 0.16
				brot = Vector3(-0.05, lerpf(-1.48, 1.98, swing), 1.55)
				_show_slash(Color(1.0, 0.62, 0.14), arc_alpha * 1.25, Vector3(PI * 0.5 + 0.28, 0.0, 0.0))
			"MELEE_AIR":
				bx = lerpf(0.32, -0.30, swing); by = lerpf(0.08, -0.18, swing); bz = -0.49
				brot = Vector3(-0.35, lerpf(-0.85, 1.25, swing), 0.95)
				_show_slash(Color(0.22, 0.86, 1.0), arc_alpha, Vector3(PI * 0.5 + 0.10, 0.0, 0.55))
			"MELEE_SLAM_DIVE":
				bx = 0.04; by = -0.12; bz = -0.47; brot = Vector3(-1.46, 0.0, 0.0)
			"MELEE_SLAM_RECOVERY":
				bx = lerpf(0.02, 0.28, t); by = lerpf(-0.38, -0.22, t); bz = -0.36
				brot = Vector3(lerpf(-1.25, 0.55, t), lerpf(0.0, 0.25, t), lerpf(0.0, 0.35, t))

	blade_root.position = Vector3(bx, by, bz)
	blade_root.rotation = brot

func _show_slash(col: Color, alpha: float, rot: Vector3) -> void:
	if alpha <= 0.02:
		return
	_slash_arc.visible = true
	_slash_arc_outer.visible = true
	_slash_arc.rotation = rot
	_slash_arc_outer.rotation = rot
	_slash_mat.albedo_color = Color(col.r, col.g, col.b, alpha)
	_slash_mat.emission = col
