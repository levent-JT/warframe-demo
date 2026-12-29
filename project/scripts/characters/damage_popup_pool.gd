class_name DamagePopupPool
extends Node3D

var _rng := RandomNumberGenerator.new()

# Gen-2 Ultra-Clean THE FINALS / Fortnite Minimalist 3D Combat Feedback Widget:
# - Sleek thin dark-translucent pill HP bar with crisp 1px hairline border, vibrant dual-stop
#   elemental fill, and snappy pure-white delayed damage-drain trail
# - Razor-clean minimal uppercase callsign badge ("KEQING" / "NAHIDA") legible at 15-25m in daylight
# - Pre-allocated 8-slot bold 3D damage & CRIT number popup pool (zero runtime allocations!)

const POOL_SIZE := 8
const MAX_CACHED_DMG := 500
const TRAIL_HOLD_SEC := 0.14
const TRAIL_DRAIN_SPEED := 3.2

const HP_BAR_SHADER_CODE := """shader_type spatial;
render_mode unshaded, depth_draw_never, blend_mix, cull_disabled;

uniform float hp_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float trail_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float crit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 accent_color : source_color = vec4(0.84, 0.22, 0.54, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.58, 0.28, 0.96, 1.0);

void vertex() {
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sy, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * sz, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 uv = UV;
	// Ultra-clean rounded-pill SDF (sleek 13.3:1 aspect ratio)
	float aspect = 13.33;
	float rad = 0.28;
	vec2 p = vec2((uv.x - 0.5) * aspect, uv.y - 0.5);
	vec2 q = abs(p) - vec2(aspect * 0.5 - rad, 0.5 - rad);
	float sdf = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - rad;
	if (sdf > 0.0) {
		discard;
	}

	// Crisp 1px hairline border + inner fill track
	float is_border = smoothstep(-0.11, -0.055, sdf);
	float in_track = 1.0 - smoothstep(-0.13, -0.085, sdf);
	float u_bar = clamp((uv.x - 0.014) / 0.972, 0.0, 1.0);

	// Clean dark-translucent slate backdrop readable against bright white walls & azure sky
	vec3 backdrop = vec3(0.048, 0.062, 0.090);
	float low_hp = 1.0 - smoothstep(0.14, 0.30, hp_ratio);
	vec3 grad_fill = mix(secondary_color.rgb, accent_color.rgb, u_bar);
	vec3 fill_base = mix(grad_fill, vec3(0.92, 0.14, 0.25), low_hp);
	float sheen = mix(0.86, 1.06, 1.0 - smoothstep(0.12, 0.88, uv.y));
	vec3 fill_col = fill_base * sheen * 0.86;

	// Subtle crisp leading edge on active HP tip
	float tip = (1.0 - smoothstep(0.0, 0.016, abs(u_bar - hp_ratio))) * step(0.02, hp_ratio) * step(hp_ratio, 0.99);
	fill_col += vec3(0.28, 0.28, 0.32) * tip;

	// Snappy bright pure-white delayed damage-drain trail
	float in_fill = step(u_bar, hp_ratio) * in_track;
	float in_trail = step(hp_ratio, u_bar) * step(u_bar, trail_ratio) * step(0.002, trail_ratio - hp_ratio) * in_track;

	vec3 inner = mix(backdrop, vec3(0.96, 0.97, 1.0), in_trail);
	inner = mix(inner, fill_col, in_fill);

	// Hairline 1px neutral-silver border flashing THE FINALS crimson-gold on CRIT
	vec3 border_col = mix(vec3(0.76, 0.80, 0.88) * 0.72, vec3(1.18, 0.36, 0.28), crit_flash);
	vec3 col = mix(inner, border_col, is_border * 0.88);
	col += vec3(0.32, 0.12, 0.08) * crit_flash * in_fill;

	float base_a = mix(0.84, 0.96, max(in_fill, in_trail));
	ALBEDO = col;
	ALPHA = max(base_a, is_border * 0.95);
}
"""

static var _numbers := PackedStringArray()
static var _crits := PackedStringArray()
static var _bar_shader: Shader
static var _bar_quad: QuadMesh

var _bar_root: Node3D
var _bar_mesh: MeshInstance3D
var _bar_mat: ShaderMaterial
var _name_label: Label3D
var _dmg_pool: Array[Dictionary] = []
var _next_dmg_idx: int = 0

var _hp_ratio: float = 1.0
var _trail_ratio: float = 1.0
var _trail_hold: float = 0.0
var _crit_flash: float = 0.0
var _dirty_bar: bool = true

static func _ensure_shared() -> void:
	if _numbers.is_empty():
		for n: int in MAX_CACHED_DMG + 1:
			_numbers.append(str(n))
			_crits.append(str(n) + "!")
	if _bar_shader == null:
		_bar_shader = Shader.new()
		_bar_shader.code = HP_BAR_SHADER_CODE
	if _bar_quad == null:
		_bar_quad = QuadMesh.new()
		_bar_quad.size = Vector2(0.56, 0.042)

func setup(spec: Dictionary, ui_font: Font = null) -> void:
	_ensure_shared()

	var bar_y := float(spec.get("bar_y", 1.76))
	var accent: Color = spec.get("accent_color", Color(0.84, 0.22, 0.54))
	var secondary: Color = spec.get("bar_secondary_color", accent)
	var name_col: Color = spec.get("name_color", Color(0.98, 0.98, 1.0))
	var display_name := str(spec.get("display_name", "TARGET"))

	_bar_root = Node3D.new()
	_bar_root.position = Vector3(0.0, bar_y, 0.0)
	add_child(_bar_root)

	_bar_mesh = MeshInstance3D.new()
	_bar_mesh.mesh = _bar_quad
	_bar_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar_mat = ShaderMaterial.new()
	_bar_mat.shader = _bar_shader
	_bar_mat.set_shader_parameter(&"accent_color", accent)
	_bar_mat.set_shader_parameter(&"secondary_color", secondary)
	_bar_mat.set_shader_parameter(&"hp_ratio", 1.0)
	_bar_mat.set_shader_parameter(&"trail_ratio", 1.0)
	_bar_mat.set_shader_parameter(&"crit_flash", 0.0)
	_bar_mesh.material_override = _bar_mat
	_bar_root.add_child(_bar_mesh)

	_name_label = Label3D.new()
	if ui_font:
		_name_label.font = ui_font
	_name_label.text = display_name
	_name_label.font_size = 30
	_name_label.pixel_size = 0.0023
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.shaded = false
	_name_label.modulate = name_col
	_name_label.outline_size = 11
	_name_label.outline_modulate = Color(0.05, 0.07, 0.11, 0.98)
	_name_label.position = Vector3(0.0, 0.054, 0.0)
	_bar_root.add_child(_name_label)

	# Pre-allocate reusable 3D damage/CRIT popup labels (ZERO runtime allocations!)
	for i: int in POOL_SIZE:
		var lbl := Label3D.new()
		if ui_font:
			lbl.font = ui_font
		lbl.pixel_size = 0.0040
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.shaded = false
		lbl.outline_size = 8
		lbl.outline_modulate = Color(0.05, 0.06, 0.10, 0.96)
		lbl.visible = false
		add_child(lbl)
		_dmg_pool.append({
			"node": lbl,
			"life": 0.0,
			"max_life": 0.62,
			"vx": 0.0,
			"vy": 1.4,
			"vz": 0.0,
			"is_crit": false,
		})

func set_hp_ratio(ratio: float, is_crit: bool = false) -> void:
	var next_r := clampf(ratio, 0.0, 1.0)
	if next_r < _hp_ratio:
		_trail_ratio = maxf(_trail_ratio, _hp_ratio)
		_trail_hold = TRAIL_HOLD_SEC
	else:
		_trail_ratio = next_r
	_hp_ratio = next_r
	if is_crit:
		_crit_flash = 1.0
	_dirty_bar = true

func reset_hp() -> void:
	_hp_ratio = 1.0
	_trail_ratio = 1.0
	_trail_hold = 0.0
	_crit_flash = 0.0
	_dirty_bar = true
	set_bar_visible(true)

func set_bar_visible(vis: bool) -> void:
	if _bar_root:
		_bar_root.visible = vis

func spawn_popup(dmg: int, is_crit: bool, local_pos: Vector3) -> void:
	var clamped_dmg := clampi(dmg, 0, MAX_CACHED_DMG)
	var slot: Dictionary = _dmg_pool[_next_dmg_idx]
	_next_dmg_idx = (_next_dmg_idx + 1) % POOL_SIZE
	var lbl: Label3D = slot["node"] as Label3D
	lbl.text = _crits[clamped_dmg] if is_crit else _numbers[clamped_dmg]
	lbl.font_size = 58 if is_crit else 40
	lbl.modulate = Color(1.0, 0.22, 0.28, 1.0) if is_crit else Color(1.0, 0.88, 0.24, 1.0)
	var spread_x := _rng.randf_range(-0.18, 0.18)
	lbl.position = local_pos + Vector3(spread_x, 0.14, _rng.randf_range(-0.12, 0.12))
	lbl.scale = Vector3.ONE * (1.30 if is_crit else 1.08)
	lbl.visible = true
	slot["life"] = 0.64 if is_crit else 0.56
	slot["max_life"] = slot["life"]
	slot["vx"] = spread_x * 1.4
	slot["vy"] = 1.80 if is_crit else 1.28
	slot["vz"] = _rng.randf_range(-0.10, 0.10)
	slot["is_crit"] = is_crit

func tick(delta: float) -> void:
	if _trail_ratio > _hp_ratio:
		if _trail_hold > 0.0:
			_trail_hold = maxf(0.0, _trail_hold - delta)
		else:
			_trail_ratio = maxf(_hp_ratio, _trail_ratio - maxf(0.32, (_trail_ratio - _hp_ratio) * TRAIL_DRAIN_SPEED) * delta)
		_dirty_bar = true

	if _crit_flash > 0.0:
		_crit_flash = maxf(0.0, _crit_flash - delta * 4.8)
		_dirty_bar = true

	if _dirty_bar and _bar_mat:
		_bar_mat.set_shader_parameter(&"hp_ratio", _hp_ratio)
		_bar_mat.set_shader_parameter(&"trail_ratio", _trail_ratio)
		_bar_mat.set_shader_parameter(&"crit_flash", _crit_flash)
		_dirty_bar = false

	for slot: Dictionary in _dmg_pool:
		var life := float(slot["life"])
		if life <= 0.0:
			continue
		life -= delta
		slot["life"] = life
		var lbl: Label3D = slot["node"] as Label3D
		if life <= 0.0:
			lbl.visible = false
			continue
		var vy := float(slot["vy"])
		lbl.position.x += float(slot["vx"]) * delta
		lbl.position.y += vy * delta
		lbl.position.z += float(slot["vz"]) * delta
		slot["vy"] = vy * maxf(0.0, 1.0 - 3.0 * delta)
		slot["vx"] = float(slot["vx"]) * maxf(0.0, 1.0 - 4.0 * delta)
		var norm := life / float(slot["max_life"])
		var sc := lerpf(1.0, 1.30 if bool(slot["is_crit"]) else 1.08, clampf((norm - 0.72) / 0.28, 0.0, 1.0))
		lbl.scale = Vector3.ONE * sc
		lbl.modulate.a = clampf(norm * 1.45, 0.0, 1.0)
