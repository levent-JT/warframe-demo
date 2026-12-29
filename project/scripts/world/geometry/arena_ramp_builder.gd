extends RefCounted

const Writer = preload("res://scripts/world/geometry/arena_surface_writer.gd")

static func build(batch, center: Vector3, size: Vector3, rise_dir: String, mat_key: String = "ramp", accent_key: String = "accent_red") -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var h := size.y

	# Exact 6-vertex wedge vertices (shared by batched visual geometry & ConvexPolygon collider!)
	var b00 := Vector3(-hx, 0.0, -hz); var b10 := Vector3(hx, 0.0, -hz)
	var b11 := Vector3(hx, 0.0, hz); var b01 := Vector3(-hx, 0.0, hz)
	var t0: Vector3; var t1: Vector3; var low0: Vector3; var low1: Vector3
	var hi0: Vector3; var hi1: Vector3; var back_n: Vector3
	if rise_dir == "+z":
		t0 = Vector3(-hx, h, hz); t1 = Vector3(hx, h, hz); low0 = b00; low1 = b10; hi0 = b01; hi1 = b11; back_n = Vector3.BACK
	elif rise_dir == "-z":
		t0 = Vector3(hx, h, -hz); t1 = Vector3(-hx, h, -hz); low0 = b11; low1 = b01; hi0 = b10; hi1 = b00; back_n = Vector3.FORWARD
	elif rise_dir == "+x":
		t0 = Vector3(hx, h, hz); t1 = Vector3(hx, h, -hz); low0 = b01; low1 = b00; hi0 = b11; hi1 = b10; back_n = Vector3.RIGHT
	else:
		t0 = Vector3(-hx, h, -hz); t1 = Vector3(-hx, h, hz); low0 = b10; low1 = b11; hi0 = b00; hi1 = b01; back_n = Vector3.LEFT

	var rb: Writer._MeshBucket = batch._get_bucket(mat_key,true,center+Vector3.UP*h*0.5,size)
	var w_low0 := center + low0; var w_low1 := center + low1
	var w_hi0 := center + hi0; var w_hi1 := center + hi1
	var w_t0 := center + t0; var w_t1 := center + t1
	var slope_n := (w_low1 - w_low0).cross(w_t0 - w_low0).normalized()
	if slope_n.y < 0.0:
		slope_n = -slope_n
	var side0_n := (w_low0 - w_low1).normalized()
	var side1_n := -side0_n
	Writer._emit_ramp_surface(rb, w_low0, w_low1, w_t1, w_t0, slope_n)
	Writer._emit_quad(rb, w_hi0, w_hi1, w_t1, w_t0, back_n)
	Writer._emit_quad(rb, w_low0, w_low1, w_hi1, w_hi0, Vector3.DOWN)
	Writer._emit_tri(rb, w_low0, w_hi0, w_t0, side0_n)
	Writer._emit_tri(rb, w_low1, w_hi1, w_t1, side1_n)

	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.set_meta("surface", "concrete")
	sb.position = center
	var cs := CollisionShape3D.new()
	var cv := ConvexPolygonShape3D.new()
	cv.points = PackedVector3Array([b00, b10, b11, b01, t0, t1])
	cs.shape = cv
	sb.add_child(cs)
	batch.col_root.add_child(sb)

	# Sleek architectural charcoal stringers + clean brand accent side runner (visual-only)
	var out_a := (low0 - low1).normalized() * 0.13
	var out_b := (low1 - low0).normalized() * 0.13
	batch.add_beam_between(center + low0 + out_a + Vector3(0.0, 0.12, 0.0), center + t0 + out_a + Vector3(0.0, 0.12, 0.0), Vector2(0.18, 0.24), "dark_steel", true)
	batch.add_beam_between(center + low1 + out_b + Vector3(0.0, 0.12, 0.0), center + t1 + out_b + Vector3(0.0, 0.12, 0.0), Vector2(0.18, 0.24), "dark_steel", true)
	batch.add_beam_between(center + low0 + out_a + Vector3(0.0, 0.27, 0.0), center + t0 + out_a + Vector3(0.0, 0.27, 0.0), Vector2(0.10, 0.06), accent_key, false)
	batch.add_beam_between(center + low1 + out_b + Vector3(0.0, 0.27, 0.0), center + t1 + out_b + Vector3(0.0, 0.27, 0.0), Vector2(0.10, 0.06), accent_key, false)
	batch.add_beam_between(center + low0 + Vector3(0.0, 0.015, 0.0), center + low1 + Vector3(0.0, 0.015, 0.0), Vector2(0.24, 0.025), "trim_metal", false)
	batch.add_beam_between(center + t0 + Vector3(0.0, -0.015, 0.0), center + t1 + Vector3(0.0, -0.015, 0.0), Vector2(0.22, 0.03), "trim_metal", false)
