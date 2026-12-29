class_name CharacterFx
extends Node3D

var _rng := RandomNumberGenerator.new()

# Zero-allocation pooled stylized VFX component for anime combat targets:
# - Elimination burst: 12 crisp faceted geometric elemental/gold diamond shards (THE FINALS meets Genshin)
# - Headshot CRIT: 4 snappy micro-sparks around the impact point
# - Respawn: crisp rising elemental materialization shimmer ring + ascending motes

const SHARD_COUNT := 12

const SHIMMER_RING_SHADER_CODE := """shader_type spatial;
render_mode unshaded, depth_draw_never, blend_add, cull_disabled;

uniform vec4 ring_color : source_color = vec4(0.76, 0.34, 1.0, 1.0);
uniform vec4 accent_color : source_color = vec4(1.0, 0.86, 0.28, 1.0);
uniform float ring_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float sweep_phase = 0.0;

varying float v_norm_y;
varying float v_angle;

void vertex() {
	v_norm_y = clamp(VERTEX.y / 0.13, -1.0, 1.0);
	v_angle = atan(VERTEX.z, VERTEX.x);
}

void fragment() {
	float v = abs(v_norm_y);
	float core = (1.0 - smoothstep(0.0, 0.42, v));
	float band = (1.0 - smoothstep(0.08, 1.0, v));
	float shimmer = 0.78 + 0.22 * sin(v_angle * 6.0 + sweep_phase * 9.0);
	vec3 col = mix(ring_color.rgb, accent_color.rgb, core * 0.68) * shimmer * 1.45;
	float alpha = (band * 0.55 + core * 0.85) * ring_alpha;
	if (alpha < 0.005) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
"""

static var _diamond_mesh: ArrayMesh
static var _ring_mesh_res: CylinderMesh
static var _ring_shader: Shader

var _shards: Array[MeshInstance3D] = []
var _vel := PackedVector3Array()
var _spin_axis := PackedVector3Array()
var _life := PackedFloat32Array()
var _max_life := PackedFloat32Array()
var _base_scale := PackedFloat32Array()
var _spin_speed := PackedFloat32Array()
var _gravity := PackedFloat32Array()
var _next_crit_idx: int = 0

var _ring_node: MeshInstance3D
var _ring_mat: ShaderMaterial
var _ring_mode: int = 0 # 0=off, 1=elimination burst pulse, 2=respawn upward sweep
var _ring_time: float = 0.0
var _ring_dur: float = 0.38
var _ring_base_y: float = 0.95
var _fx_height: float = 1.56
var _active: bool = false

static func _ensure_shared() -> void:
	if _diamond_mesh == null:
		_diamond_mesh = _build_diamond_mesh()
	if _ring_mesh_res == null:
		_ring_mesh_res = CylinderMesh.new()
		_ring_mesh_res.top_radius = 0.44
		_ring_mesh_res.bottom_radius = 0.44
		_ring_mesh_res.height = 0.26
		_ring_mesh_res.radial_segments = 24
		_ring_mesh_res.rings = 1
		_ring_mesh_res.cap_top = false
		_ring_mesh_res.cap_bottom = false
	if _ring_shader == null:
		_ring_shader = Shader.new()
		_ring_shader.code = SHIMMER_RING_SHADER_CODE

static func _build_diamond_mesh() -> ArrayMesh:
	var top := Vector3(0.0, 1.0, 0.0)
	var bot := Vector3(0.0, -1.0, 0.0)
	var p0 := Vector3(0.56, 0.0, 0.0)
	var p1 := Vector3(0.0, 0.0, 0.56)
	var p2 := Vector3(-0.56, 0.0, 0.0)
	var p3 := Vector3(0.0, 0.0, -0.56)
	var verts := PackedVector3Array([
		top, p1, p0,  top, p2, p1,  top, p3, p2,  top, p0, p3,
		bot, p0, p1,  bot, p1, p2,  bot, p2, p3,  bot, p3, p0,
	])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

func setup(spec: Dictionary) -> void:
	_ensure_shared()
	_fx_height = float(spec.get("fx_height", 1.56))
	var primary_col: Color = spec.get("fx_primary", Color(0.76, 0.34, 1.0))
	var secondary_col: Color = spec.get("fx_secondary", Color(1.0, 0.84, 0.22))

	var mat_primary := _make_shard_material(primary_col, 1.38)
	var mat_secondary := _make_shard_material(secondary_col, 1.42)

	_vel.resize(SHARD_COUNT)
	_spin_axis.resize(SHARD_COUNT)
	_life.resize(SHARD_COUNT)
	_max_life.resize(SHARD_COUNT)
	_base_scale.resize(SHARD_COUNT)
	_spin_speed.resize(SHARD_COUNT)
	_gravity.resize(SHARD_COUNT)

	for i: int in SHARD_COUNT:
		var mi := MeshInstance3D.new()
		mi.mesh = _diamond_mesh
		mi.material_override = mat_primary if (i % 2 == 0) else mat_secondary
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_shards.append(mi)
		_life[i] = 0.0
		_max_life[i] = 0.5
		_spin_axis[i] = Vector3.UP

	_ring_node = MeshInstance3D.new()
	_ring_node.mesh = _ring_mesh_res
	_ring_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_node.visible = false
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = _ring_shader
	_ring_mat.set_shader_parameter(&"ring_color", primary_col)
	_ring_mat.set_shader_parameter(&"accent_color", secondary_col)
	_ring_mat.set_shader_parameter(&"ring_alpha", 0.0)
	_ring_node.material_override = _ring_mat
	add_child(_ring_node)

func _make_shard_material(col: Color, boost: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(col.r * boost, col.g * boost, col.b * boost, 1.0)
	return mat

func play_elimination(local_center: Vector3) -> void:
	_active = true
	for i: int in SHARD_COUNT:
		var angle := (float(i) / float(SHARD_COUNT)) * TAU + _rng.randf_range(-0.22, 0.22)
		var radial := _rng.randf_range(1.25, 2.75)
		var up_v := _rng.randf_range(2.4, 4.35)
		var start_p := local_center + Vector3(cos(angle) * 0.14, _rng.randf_range(-0.28, 0.30), sin(angle) * 0.14)
		var sc := _rng.randf_range(0.068, 0.104)
		var dur := _rng.randf_range(0.46, 0.64)
		_activate_shard(i, start_p, Vector3(cos(angle) * radial, up_v, sin(angle) * radial), sc, dur, 4.6)

	_ring_mode = 1
	_ring_time = 0.0
	_ring_dur = 0.28
	_ring_base_y = local_center.y
	_ring_node.position = Vector3(0.0, _ring_base_y, 0.0)
	_ring_node.scale = Vector3(0.48, 0.55, 0.48)
	_ring_node.visible = true

func play_crit_sparks(local_hit_pos: Vector3) -> void:
	_active = true
	for k: int in 4:
		var idx := (_next_crit_idx + k) % SHARD_COUNT
		var angle := float(k) * (TAU * 0.25) + _rng.randf_range(-0.35, 0.35)
		var speed := _rng.randf_range(2.2, 3.6)
		var v := Vector3(cos(angle) * speed, _rng.randf_range(1.2, 2.8), sin(angle) * speed)
		_activate_shard(idx, local_hit_pos, v, _rng.randf_range(0.036, 0.052), _rng.randf_range(0.22, 0.30), 6.2)
	_next_crit_idx = (_next_crit_idx + 4) % SHARD_COUNT

func play_respawn() -> void:
	_active = true
	_ring_mode = 2
	_ring_time = 0.0
	_ring_dur = 0.42
	_ring_node.position = Vector3(0.0, 0.08, 0.0)
	_ring_node.scale = Vector3(0.88, 1.0, 0.88)
	_ring_node.visible = true

	for k: int in 4:
		var idx := k * 3
		var angle := float(k) * (TAU * 0.25) + _rng.randf_range(-0.25, 0.25)
		var p := Vector3(cos(angle) * 0.34, _rng.randf_range(0.08, 0.28), sin(angle) * 0.34)
		var v := Vector3(cos(angle) * 0.22, _rng.randf_range(1.9, 2.8), sin(angle) * 0.22)
		_activate_shard(idx, p, v, _rng.randf_range(0.042, 0.058), _rng.randf_range(0.36, 0.48), 0.8)

func _activate_shard(idx: int, pos: Vector3, vel: Vector3, sc: float, dur: float, grav: float) -> void:
	var mi := _shards[idx]
	mi.position = pos
	mi.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)
	mi.scale = Vector3(sc * 0.82, sc * 1.38, sc * 0.82)
	mi.visible = true
	_vel[idx] = vel
	_life[idx] = dur
	_max_life[idx] = dur
	_base_scale[idx] = sc
	_gravity[idx] = grav
	_spin_speed[idx] = _rng.randf_range(7.0, 13.5)
	var ax := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))
	_spin_axis[idx] = ax.normalized() if ax.length_squared() > 0.01 else Vector3.UP

func tick(delta: float) -> void:
	if not _active:
		return
	var any_alive := false
	var drag := exp(-2.8 * delta)

	for i: int in SHARD_COUNT:
		var rem := _life[i]
		if rem <= 0.0:
			continue
		rem -= delta
		_life[i] = rem
		var mi := _shards[i]
		if rem <= 0.0:
			mi.visible = false
			continue
		any_alive = true
		var v := _vel[i]
		v.y -= _gravity[i] * delta
		v.x *= drag
		v.z *= drag
		_vel[i] = v
		mi.position += v * delta
		mi.rotate(_spin_axis[i], _spin_speed[i] * delta)

		var u := 1.0 - (rem / _max_life[i])
		var env := 1.0 + 0.24 * (1.0 - smoothstep(0.0, 0.14, u))
		var fade := 1.0 - smoothstep(0.45, 1.0, u)
		var sc := _base_scale[i] * env * fade
		mi.scale = Vector3(sc * 0.82, sc * 1.38, sc * 0.82)

	if _ring_mode != 0:
		_ring_time += delta
		var t := clampf(_ring_time / _ring_dur, 0.0, 1.0)
		if t >= 1.0:
			_ring_mode = 0
			_ring_node.visible = false
		else:
			any_alive = true
			if _ring_mode == 1:
				var rad := lerpf(0.45, 1.48, 1.0 - pow(1.0 - t, 2.0))
				_ring_node.position.y = _ring_base_y + t * 0.22
				_ring_node.scale = Vector3(rad, lerpf(0.60, 0.22, t), rad)
				_ring_mat.set_shader_parameter(&"ring_alpha", (1.0 - t) * (1.0 - t))
			else:
				var ease_t := 1.0 - pow(1.0 - t, 2.2)
				var rad := lerpf(0.95, 0.68, ease_t)
				_ring_node.position.y = lerpf(0.06, _fx_height, ease_t)
				_ring_node.scale = Vector3(rad, lerpf(1.15, 0.72, t), rad)
				var alpha := sin(t * PI) * 0.92
				_ring_mat.set_shader_parameter(&"ring_alpha", alpha)
			_ring_mat.set_shader_parameter(&"sweep_phase", t)

	_active = any_alive
