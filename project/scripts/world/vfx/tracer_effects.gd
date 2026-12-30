extends RefCounted

const ActiveSlots = preload("res://scripts/core/active_slots.gd")
const Assets = preload("res://scripts/world/combat_vfx_assets.gd")
const TRACER_POOL_SIZE := 48
var _tracer_pool: Array[Dictionary] = []
var _tracers_active := ActiveSlots.new(TRACER_POOL_SIZE)

func setup(parent: Node3D) -> void:
	# 3. Sleek tapered glowing tracer bolts (white-gold core + amber rim, daylight & night readable)
	for _i: int in range(TRACER_POOL_SIZE):
		var tmi := MeshInstance3D.new()
		tmi.mesh = Assets.tr_mesh
		tmi.material_override = Assets.tr_mat
		tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tmi.visible = false
		parent.add_child(tmi)
		_tracer_pool.append({
			"node": tmi,

			"origin": Vector3.ZERO,
			"axis": Vector3.ZERO,
			"distance": 0.0,
			"flight": 0.0,
			"tail": 0.0,
		})

func spawn_tracer(start_pos: Vector3, end_pos: Vector3, tint: Color = Color(1.0, 1.0, 1.0, 0.0)) -> void:
	var dist := start_pos.distance_to(end_pos)
	if dist < 0.25:
		return
	var index := _tracers_active.acquire()
	var slot: Dictionary = _tracer_pool[index]
	var mi: MeshInstance3D = slot["node"]
	var axis := (end_pos - start_pos) / dist
	var flight := clampf(dist / 450.0, 0.040, 0.22)
	slot["origin"] = start_pos
	slot["axis"] = axis
	slot["distance"] = dist
	slot["flight"] = flight
	slot["tail"] = minf(0.028, 5.0 * flight / dist)
	_tracers_active.life[index] = flight + float(slot["tail"])
	mi.transform = Transform3D(Basis.looking_at(axis, Vector3.RIGHT if absf(axis.y) > 0.98 else Vector3.UP), start_pos)
	mi.set_instance_shader_parameter("bolt_fade", 1.0)
	mi.set_instance_shader_parameter("bolt_tint", tint)
	mi.visible = true
	_advance_tracer(index, minf(0.004, float(slot["tail"]) * 0.5))


func _advance_tracer(index: int, dt: float) -> void:
	var slot := _tracer_pool[index]
	var mi: MeshInstance3D = slot["node"]
	_tracers_active.life[index] -= dt
	var life := _tracers_active.life[index]
	if life <= 0.0:
		mi.visible = false
		return
	var flight: float = slot["flight"]
	var tail: float = slot["tail"]
	var elapsed := flight + tail - life
	var speed := float(slot["distance"]) / maxf(flight, 0.001)
	var front := minf(elapsed, flight) * speed
	var back := maxf(elapsed - tail, 0.0) * speed
	var bolt_len := maxf(0.001, front - back)
	var axis: Vector3 = slot["axis"]
	var start: Vector3 = slot["origin"]
	mi.position = start + axis * ((front + back) * 0.5)

	# Smooth launch ramp just past barrel + crisp impact/velocity dissipation fade
	var muzzle_ramp := smoothstep(0.0, 0.45, front)
	var tail_fade := clampf(life / maxf(tail * 0.90, 0.001), 0.0, 1.0)
	var bolt_fade := muzzle_ramp * tail_fade
	mi.set_instance_shader_parameter("bolt_fade", bolt_fade)

	var width := lerpf(0.62, 1.55, clampf(front * 0.032, 0.0, 1.0)) * lerpf(0.45, 1.0, tail_fade)
	mi.scale = Vector3(width, width, bolt_len)


func advance(dt: float) -> void:
	for j in range(_tracers_active.count-1,-1,-1):
		var index := _tracers_active.ids[j]
		_advance_tracer(index,dt)
		if _tracers_active.life[index] <= 0.0: _tracers_active.release(j)
