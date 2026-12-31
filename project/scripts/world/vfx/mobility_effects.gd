extends RefCounted

var _rng := RandomNumberGenerator.new()

const ActiveSlots = preload("res://scripts/core/active_slots.gd")
const Assets = preload("res://scripts/world/vfx/mobility_vfx_assets.gd")
const RING_POOL_SIZE := 6
const BULLET_JUMP_POOL_SIZE := 4
const SLASH_POOL_SIZE := 6
var _ring_pool: Array[Dictionary] = []
var _rings_active := ActiveSlots.new(RING_POOL_SIZE)
var _bullet_jump_pool: Array[Dictionary] = []
var _bullet_jumps_active := ActiveSlots.new(BULLET_JUMP_POOL_SIZE)
var _slash_pool: Array[Dictionary] = []
var _slashes_active := ActiveSlots.new(SLASH_POOL_SIZE)
var _slam_preview_ring: MeshInstance3D

func setup(parent: Node3D) -> void:
	_build_slam_preview(parent)
	# 5. Parkour shockwave rings (bullet jump & melee slam)
	for _i: int in range(RING_POOL_SIZE):
		var rmi := MeshInstance3D.new()
		rmi.mesh = Assets.ring_mesh
		rmi.material_override = Assets.ring_mat_cyan
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rmi.visible = false
		parent.add_child(rmi)
		_ring_pool.append({"node": rmi, "max_scale": 3.0})

	# 6. Warframe-authentic Bullet-Jump Corkscrew Air-Vortex pool (zero-GC dual helical rings + slipstream)
	for _i: int in range(BULLET_JUMP_POOL_SIZE):
		var bj_root := Node3D.new()
		bj_root.visible = false
		parent.add_child(bj_root)

		var ring_a := MeshInstance3D.new()
		ring_a.mesh = Assets.bj_ring_mesh
		ring_a.material_override = Assets.bj_ring_mat
		ring_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bj_root.add_child(ring_a)

		var ring_b := MeshInstance3D.new()
		ring_b.mesh = Assets.bj_ring_mesh
		ring_b.material_override = Assets.bj_ring_mat
		ring_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bj_root.add_child(ring_b)

		var helix := MeshInstance3D.new()
		helix.mesh = Assets.bj_helix_mesh
		helix.material_override = Assets.bj_vortex_mat
		helix.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bj_root.add_child(helix)

		var streaks := MeshInstance3D.new()
		streaks.mesh = Assets.bj_slipstream_mesh
		streaks.material_override = Assets.bj_vortex_mat
		streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bj_root.add_child(streaks)

		_bullet_jump_pool.append({
			"root": bj_root,
			"ring_a": ring_a,
			"ring_b": ring_b,
			"helix": helix,
			"streaks": streaks,


			"spin_sign": 1.0,
		})

	# 7. Zero-GC 3P World Melee Blade Slash Arc pool (per-instance ShaderMaterial!)
	for _i: int in range(SLASH_POOL_SIZE):
		var smi := MeshInstance3D.new()
		smi.mesh = Assets.slash_arc_mesh
		var smat := ShaderMaterial.new()
		smat.shader = Assets.SLASH_SHADER
		smi.material_override = smat
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smi.visible = false
		parent.add_child(smi)
		_slash_pool.append({"node": smi, "mat": smat, "base_scale": Vector3.ONE, "spin_rate": 0.0})


func _build_slam_preview(parent: Node3D) -> void:
	_slam_preview_ring = MeshInstance3D.new()
	_slam_preview_ring.mesh = Assets.preview_mesh
	_slam_preview_ring.material_override = Assets.preview_mat
	_slam_preview_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slam_preview_ring.scale = Vector3(1.0, 0.25, 1.0)
	_slam_preview_ring.visible = false
	parent.add_child(_slam_preview_ring)


func set_slam_preview(show_ring: bool, world_pos: Vector3) -> void:
	if _slam_preview_ring == null:
		return
	_slam_preview_ring.visible = show_ring
	if show_ring:
		_slam_preview_ring.position = world_pos + Vector3(0.0, 0.06, 0.0)


func spawn_bullet_jump_ring(pos: Vector3, dir: Vector3) -> void:
	if _bullet_jump_pool.is_empty():
		return
	var index := _bullet_jumps_active.acquire()
	var slot: Dictionary = _bullet_jump_pool[index]

	var launch_dir := dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
	var up_ref := Vector3.RIGHT if absf(launch_dir.y) > 0.96 else Vector3.UP
	var aligned_basis := Basis.looking_at(launch_dir, up_ref)
	aligned_basis = aligned_basis.rotated(launch_dir, _rng.randf() * TAU)

	var bj_root: Node3D = slot["root"]
	# Anchor cleanly at launch core with hollow center axis for unobstructed 1P/3P sightlines
	bj_root.transform = Transform3D(aligned_basis, pos + Vector3(0.0, 0.82, 0.0) - launch_dir * 0.14)
	bj_root.visible = true

	_bullet_jumps_active.life[index] = 0.36
	_bullet_jumps_active.duration[index] = 0.36
	slot["spin_sign"] = 1.0 if (index % 2 == 0) else -1.0
	_advance_bullet_jump(index, 0.001)


func _advance_bullet_jump(index: int, dt: float) -> void:
	var slot := _bullet_jump_pool[index]
	_bullet_jumps_active.life[index] -= dt
	var life := _bullet_jumps_active.life[index]
	var bj_root: Node3D = slot["root"]
	if life <= 0.0:
		bj_root.visible = false
		return

	var max_life := maxf(_bullet_jumps_active.duration[index], 0.001)
	var prog := clampf(1.0 - (life / max_life), 0.0, 1.0)
	var inv := 1.0 - prog
	var ease_out := 1.0 - inv * inv * inv
	var ease_fast := 1.0 - inv * inv * inv * inv
	var fade := clampf(1.0 - smoothstep(0.52, 1.0, prog), 0.0, 1.0)
	var spin_sign := float(slot["spin_sign"])

	# Primary pneumatic shockwave ring: crisp rapid radial burst with golden-cyan flash
	var ring_a: MeshInstance3D = slot["ring_a"]
	var scale_a := lerpf(0.42, 2.24, ease_fast)
	ring_a.position = Vector3(0.0, 0.0, lerpf(0.04, 0.36, ease_out))
	ring_a.rotation = Vector3(0.0, 0.0, spin_sign * prog * 4.4)
	ring_a.scale = Vector3(scale_a, scale_a, lerpf(1.18, 0.42, prog))
	ring_a.set_instance_shader_parameter("fx_prog", prog)
	ring_a.set_instance_shader_parameter("fx_fade", fade)
	ring_a.set_instance_shader_parameter("fx_gold_mix", 0.28)

	# Secondary staggered counter-rotating helical shockwave ring ahead along launch trajectory
	var ring_b: MeshInstance3D = slot["ring_b"]
	var scale_b := lerpf(0.32, 1.66, ease_out)
	var fade_b := clampf(smoothstep(0.02, 0.14, prog) * (1.0 - smoothstep(0.58, 1.0, prog)), 0.0, 1.0)
	ring_b.position = Vector3(0.0, 0.0, lerpf(-0.18, -0.96, ease_out))
	ring_b.rotation = Vector3(0.0, 0.0, -spin_sign * prog * 5.8)
	ring_b.scale = Vector3(scale_b, scale_b, lerpf(1.10, 0.50, prog))
	ring_b.set_instance_shader_parameter("fx_prog", prog)
	ring_b.set_instance_shader_parameter("fx_fade", fade_b * 0.92)
	ring_b.set_instance_shader_parameter("fx_gold_mix", 0.68)

	# Twin intertwined corkscrew air-vortex ribbons spiralling briskly along launch dir (-Z)
	var helix: MeshInstance3D = slot["helix"]
	var rad_h := lerpf(0.76, 1.36, ease_out)
	helix.position = Vector3(0.0, 0.0, -prog * 0.56)
	helix.rotation = Vector3(0.0, 0.0, spin_sign * prog * 11.8)
	helix.scale = Vector3(rad_h, rad_h, lerpf(0.72, 1.26, ease_out))
	helix.set_instance_shader_parameter("fx_prog", prog)
	helix.set_instance_shader_parameter("fx_fade", fade * 0.96)
	helix.set_instance_shader_parameter("fx_gold_mix", 0.46)

	# Directional 6-way aerodynamic slipstream streaks slicing forward along launch dir (-Z)
	var streaks: MeshInstance3D = slot["streaks"]
	var rad_s := lerpf(0.84, 1.30, ease_out)
	streaks.position = Vector3(0.0, 0.0, -prog * 1.12)
	streaks.rotation = Vector3(0.0, 0.0, spin_sign * prog * 3.6)
	streaks.scale = Vector3(rad_s, rad_s, lerpf(0.78, 1.44, ease_out))
	streaks.set_instance_shader_parameter("fx_prog", prog)
	streaks.set_instance_shader_parameter("fx_fade", fade * 0.86)
	streaks.set_instance_shader_parameter("fx_gold_mix", 0.30)


func spawn_melee_slash(pos: Vector3, basis: Basis, kind: String, color: Color, slash_scale: float = 1.0, slash_alpha: float = 0.92) -> void:
	if _slash_pool.is_empty():
		return
	var index := _slashes_active.acquire()
	var slot := _slash_pool[index]
	var node: MeshInstance3D = slot["node"]
	var mat: ShaderMaterial = slot["mat"]
	var tilt := Basis.IDENTITY
	var flip := 1.0
	var sc := Vector3(1.12, 1.0, 1.12)
	var dur := 0.22
	var spin_r := 0.0
	match kind:
		"THRUST":
			sc = Vector3(.21, .72, 1.78)
			dur = .15
		"MELEE_1":
			tilt = Basis.from_euler(Vector3(0.18, 0.0, -0.48))
		"MELEE_2":
			tilt = Basis.from_euler(Vector3(-0.14, 0.0, 0.44))
			flip = -1.0
		"MELEE_3":
			tilt = Basis.from_euler(Vector3(0.08, 0.0, 0.14))
			sc = Vector3(1.10, 1.0, 1.55)
			dur = 0.26
		"MELEE_SPIN":
			tilt = Basis.IDENTITY
			sc = Vector3(1.62, 1.0, 1.62)
			dur = 0.28
			spin_r = 10.5
		"MELEE_AIR":
			tilt = Basis.from_euler(Vector3(0.24, 0.0, -0.62))
			sc = Vector3(1.24, 1.0, 1.24)
		"MELEE_AIR_2":
			tilt = Basis.from_euler(Vector3(-0.20, 0.0, 0.58))
			sc = Vector3(1.24, 1.0, 1.24)
			flip = -1.0
		"MELEE_WALL":
			tilt = Basis.from_euler(Vector3(0.0, 0.0, 0.22))
			sc = Vector3(1.32, 1.0, 1.85)
			dur = 0.28
	var s_xz := maxf(0.2, slash_scale)
	sc *= Vector3(s_xz, lerpf(0.72, 1.0, clampf(s_xz, 0.0, 1.0)), s_xz)
	if s_xz < 0.75:
		dur *= 1.15
	node.transform = Transform3D(basis * tilt, pos)
	node.scale = sc * 0.85
	node.visible = true
	mat.set_shader_parameter("slash_color", Color(color.r, color.g, color.b, 1.0))
	mat.set_shader_parameter("flip_dir", flip)
	mat.set_shader_parameter("slash_progress", 0.0)
	mat.set_shader_parameter("slash_alpha", slash_alpha)
	_slashes_active.life[index] = dur
	_slashes_active.duration[index] = dur
	slot["base_scale"] = sc
	slot["spin_rate"] = spin_r
	slot["peak_alpha"] = slash_alpha

func spawn_ring(pos: Vector3, axis: Vector3, is_crimson: bool, duration: float, max_scale: float) -> void:
	var index := _rings_active.acquire()
	var slot: Dictionary = _ring_pool[index]
	var mi: MeshInstance3D = slot["node"]
	mi.material_override = Assets.ring_mat_crimson if is_crimson else Assets.ring_mat_cyan
	mi.position = pos
	mi.rotation = Vector3.ZERO
	if absf(axis.dot(Vector3.UP)) < 0.96:
		mi.look_at(pos + axis, Vector3.UP)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	mi.scale = Vector3(0.5, 0.35, 0.5)
	mi.visible = true
	_rings_active.life[index] = duration
	_rings_active.duration[index] = duration
	slot["max_scale"] = max_scale



func advance(dt: float) -> void:
	for j in range(_rings_active.count-1,-1,-1):
		var index := _rings_active.ids[j]
		var r := _ring_pool[index]
		var life := _rings_active.advance(j,dt)
		var node: MeshInstance3D = r["node"]
		if life <= 0.0:
			node.visible = false
			continue
		var prog := 1.0 - (life / _rings_active.duration[index])
		var s := 0.5 + prog * float(r["max_scale"])
		node.scale = Vector3(s, 0.35, s)

	for j in range(_bullet_jumps_active.count-1,-1,-1):
		var index := _bullet_jumps_active.ids[j]
		_advance_bullet_jump(index,dt)
		if _bullet_jumps_active.life[index] <= 0.0: _bullet_jumps_active.release(j)

	for j in range(_slashes_active.count-1,-1,-1):
		var index := _slashes_active.ids[j]
		var s := _slash_pool[index]
		var life := _slashes_active.advance(j, dt)
		var node: MeshInstance3D = s["node"]
		if life <= 0.0:
			node.visible = false
			continue
		var prog := 1.0 - (life / maxf(0.001, _slashes_active.duration[index]))
		var mat: ShaderMaterial = s["mat"]
		mat.set_shader_parameter("slash_progress", prog)
		mat.set_shader_parameter("slash_alpha", sin(PI * clampf(prog, 0.0, 1.0)) * float(s.get("peak_alpha", 0.95)))
		var bs: Vector3 = s["base_scale"]
		node.scale = bs * lerpf(0.84, 1.16, prog)
		var sr: float = float(s["spin_rate"])
		if sr != 0.0:
			node.rotate_object_local(Vector3.UP, sr * dt)
