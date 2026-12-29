extends RefCounted

var _rng := RandomNumberGenerator.new()

const ActiveSlots = preload("res://scripts/core/active_slots.gd")
const Assets = preload("res://scripts/world/combat_vfx_assets.gd")
const SPARK_POOL_SIZE := 128
const IMPACT_FLASH_POOL_SIZE := 32
const HOLE_POOL_SIZE := 96
var _spark_pool: Array[Dictionary] = []
var _sparks_active := ActiveSlots.new(SPARK_POOL_SIZE)
var _impact_flash_pool: Array[Dictionary] = []
var _flashes_active := ActiveSlots.new(IMPACT_FLASH_POOL_SIZE)
var _hole_pool: Array[MeshInstance3D] = []
var _next_hole: int = 0

var _centers := PackedVector3Array()
var _normals := PackedVector3Array()
var _clusters := 0

func setup(parent: Node3D) -> void:
	_centers.resize(4)
	_normals.resize(4)
	# 1. Sleek tapered ballistic impact spark pool (metal, armor, concrete chip contrast)
	for _i: int in range(SPARK_POOL_SIZE):
		var mi := MeshInstance3D.new()
		mi.mesh = Assets.spark_mesh
		mi.material_override = Assets.spark_mat_gold
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		parent.add_child(mi)
		_spark_pool.append({"node": mi, "vel": Vector3.ZERO, "is_chip": false})

	# 2. Brief high-contrast impact starburst flash pool (instant hit confirmation in 1P & 3P)
	for _i: int in range(IMPACT_FLASH_POOL_SIZE):
		var fmi := MeshInstance3D.new()
		fmi.mesh = Assets.flash_quad
		fmi.material_override = Assets.flash_mat_metal
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fmi.visible = false
		parent.add_child(fmi)
		_impact_flash_pool.append({"node": fmi, "base_scale": 1.0})
	# 4. High-contrast procedural bullet-impact craters with dark scorch ring & radial cracks
	for _i: int in range(HOLE_POOL_SIZE):
		var hmi := MeshInstance3D.new()
		hmi.mesh = Assets.hole_mesh
		hmi.material_override = Assets.hole_mat
		hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hmi.visible = false
		parent.add_child(hmi)
		_hole_pool.append(hmi)

func spawn_bullet_hole(point: Vector3, normal: Vector3, _surface: String) -> void:
	var mi := _hole_pool[_next_hole]
	_next_hole = (_next_hole + 1) % _hole_pool.size()
	mi.position = point + normal * 0.009
	var up_ref := Vector3.UP if absf(normal.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	mi.look_at(point + normal * 2.0, up_ref, true)
	mi.rotate_object_local(Vector3.FORWARD, _rng.randf() * TAU)
	mi.scale = Vector3.ONE * _rng.randf_range(0.84, 1.16)
	mi.visible = true

func begin_discharge() -> void:
	_clusters = 0

func accept_impact(point: Vector3, normal: Vector3) -> bool:
	for i in _clusters:
		if point.distance_squared_to(_centers[i]) < 0.16 and normal.dot(_normals[i]) > 0.86:
			return false
	if _clusters >= _centers.size(): return false
	_centers[_clusters] = point
	_normals[_clusters] = normal
	_clusters += 1
	return true

func spawn_sparks(point: Vector3, normal: Vector3, count: int, is_armor: bool, is_metal: bool) -> void:
	var nrm := normal.normalized() if normal.length_squared() > 0.001 else Vector3.UP

	# Spawn one razor-brief starburst impact flash right at the strike point
	_spawn_impact_flash(point + nrm * 0.032, is_armor, is_metal)

	# Build orthonormal tangent frame around surface normal for crisp hemisphere scatter
	var ref := Vector3.UP if absf(nrm.y) < 0.92 else Vector3.RIGHT
	var t1 := nrm.cross(ref).normalized()
	var t2 := nrm.cross(t1).normalized()

	for i: int in range(count):
		var index := _sparks_active.acquire()
		var slot: Dictionary = _spark_pool[index]
		var mi: MeshInstance3D = slot["node"]

		var is_chip := false
		if is_armor:
			mi.material_override = Assets.spark_mat_armor if (i % 3 != 0) else Assets.spark_mat_gold
		elif is_metal:
			mi.material_override = Assets.spark_mat_gold
		else:
			# Concrete: mix bright hot-amber ricochet sparks + dark kinetic chips for sunlit contrast
			is_chip = (i % 2 == 0)
			mi.material_override = Assets.spark_mat_chip if is_chip else Assets.spark_mat_gold

		var ang := _rng.randf() * TAU
		var tan_spd := _rng.randf_range(1.6, 5.4) if not is_chip else _rng.randf_range(1.2, 3.6)
		var out_spd := _rng.randf_range(2.6, 7.6) if not is_chip else _rng.randf_range(1.8, 4.8)
		var vel := nrm * out_spd + (t1 * cos(ang) + t2 * sin(ang)) * tan_spd + Vector3(0.0, _rng.randf_range(0.6, 2.2), 0.0)

		mi.position = point + nrm * 0.018
		if vel.length_squared() > 0.001:
			mi.basis = Basis.looking_at(vel, Vector3.RIGHT if absf(vel.normalized().y) > 0.98 else Vector3.UP)
		mi.scale = Vector3(1.2, 1.2, 0.45) if is_chip else Vector3.ONE
		mi.visible = true

		slot["vel"] = vel
		slot["is_chip"] = is_chip
		var lf := _rng.randf_range(0.16, 0.34) if not is_chip else _rng.randf_range(0.20, 0.38)
		_sparks_active.life[index] = lf
		_sparks_active.duration[index] = lf


func _spawn_impact_flash(pos: Vector3, is_armor: bool, is_metal: bool) -> void:
	var index := _flashes_active.acquire()
	var slot: Dictionary = _impact_flash_pool[index]
	var mi: MeshInstance3D = slot["node"]
	if is_armor:
		mi.material_override = Assets.flash_mat_armor
		slot["base_scale"] = _rng.randf_range(1.05, 1.38)
	elif is_metal:
		mi.material_override = Assets.flash_mat_metal
		slot["base_scale"] = _rng.randf_range(0.88, 1.18)
	else:
		mi.material_override = Assets.flash_mat_concrete
		slot["base_scale"] = _rng.randf_range(0.70, 0.95)
	mi.position = pos
	mi.scale = Vector3.ONE * float(slot["base_scale"]) * 0.55
	mi.visible = true
	var dur := 0.062 if is_armor else 0.052
	_flashes_active.life[index] = dur
	_flashes_active.duration[index] = dur


func advance(dt: float) -> void:
	var drag := exp(-2.2 * dt)
	for j in range(_sparks_active.count-1,-1,-1):
		var index := _sparks_active.ids[j]
		var p := _spark_pool[index]
		var life := _sparks_active.advance(j,dt)
		var node: MeshInstance3D = p["node"]
		if life <= 0.0:
			node.visible = false
			continue
		var v: Vector3 = p["vel"]
		v.y -= 19.5 * dt
		v *= drag
		p["vel"] = v
		node.position += v * dt
		var spd := v.length()
		if spd > 0.03:
			node.basis = Basis.looking_at(v, Vector3.RIGHT if absf(v.y / spd) > 0.98 else Vector3.UP)
		var fade := clampf(life / maxf(_sparks_active.duration[index], 0.001), 0.05, 1.0)
		if bool(p["is_chip"]):
			var cs := 1.15 * fade
			node.scale = Vector3(cs, cs, cs * 0.42)
		else:
			var w := lerpf(0.28, 1.05, fade)
			var stretch := clampf(spd * 0.16, 0.35, 1.95) * fade
			node.scale = Vector3(w, w, stretch)

	for j in range(_flashes_active.count-1,-1,-1):
		var index := _flashes_active.ids[j]
		var f := _impact_flash_pool[index]
		var life := _flashes_active.advance(j,dt)
		var node: MeshInstance3D = f["node"]
		if life <= 0.0:
			node.visible = false
			continue
		var frac := clampf(life / maxf(_flashes_active.duration[index], 0.001), 0.0, 1.0)
		var pulse := sin(frac * PI) * 0.65 + frac * 0.55
		node.scale = Vector3.ONE * float(f["base_scale"]) * clampf(pulse, 0.12, 1.25)
