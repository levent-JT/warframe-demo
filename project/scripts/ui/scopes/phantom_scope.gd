extends RefCounted

const CARDINALS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
const SCOPE_CORNERS: Array[float] = [-0.73, 0.73, PI - 0.73, PI + 0.73]

static func draw(canvas: Control, c: Vector2, pulse: float, player: PlayerController, font: Font, scope_time: float, hit_flare: float) -> void:
	var size := canvas.size
	var radius: float = size.y * 0.485
	var kick: float = clampf(player.recoil_kick, 0.0, 1.5)
	var breath: float = 0.5 + 0.5 * sin(scope_time * 4.2)

	var cyan := Color(0.14, 0.88, 1.0, 1.0)
	var gold := Color(0.97, 0.78, 0.22, 1.0)
	var crimson := Color(1.0, 0.30, 0.20, 1.0)
	var outline_dark := Color(0.012, 0.026, 0.048, 0.86)

	# 1. Wide-FOV sleek semi-transparent outer vignette mask & precision bezel ring
	canvas.draw_arc(c, radius + size.x * 0.5, 0.0, TAU, 128, Color(0.006, 0.014, 0.028, 0.74), size.x)
	canvas.draw_arc(c, radius + 1.0, 0.0, TAU, 128, Color(0.018, 0.036, 0.062, 0.92), 5.0, true)
	canvas.draw_arc(c, radius - 2.0, 0.0, TAU, 128, Color(cyan.r, cyan.g, cyan.b, 0.44 + kick * 0.36 + 0.08 * breath), 1.6, true)

	# Four angled futuristic aperture corner brackets at +-42 deg / +-138 deg
	for corner_a: float in SCOPE_CORNERS:
		canvas.draw_arc(c, radius - 6.0, corner_a - 0.14, corner_a + 0.14, 14, Color(gold.r, gold.g, gold.b, 0.58 + kick * 0.30), 2.2, true)
		var b_dir := Vector2(cos(corner_a), sin(corner_a))
		canvas.draw_line(c + b_dir * (radius - 13.0), c + b_dir * (radius - 4.0), Color(cyan.r, cyan.g, cyan.b, 0.62), 1.6, true)

	# Dynamic shot-kick optical shock ring
	if kick > 0.03:
		var flash_r: float = radius * (0.28 + kick * 0.18)
		canvas.draw_arc(c, flash_r, 0.0, TAU, 48, Color(cyan.r, cyan.g, cyan.b, kick * 0.28), 1.8, true)
		canvas.draw_arc(c, flash_r + 5.0, 0.0, TAU, 48, Color(gold.r, gold.g, gold.b, kick * 0.22), 1.1, true)

	# 2. Razor-clean dark-outlined cyan-white precision hairline crosshairs & ballistic mil-dot ticks
	var inner_gap: float = 6.5 + kick * 5.0 + maxf(0.0, pulse) * 0.35
	var stadia_start: float = radius * 0.64
	var hair_end: float = radius * 0.97
	var hair_col := Color(0.86, 0.98, 1.0, 0.92)
	var tick_col := Color(0.28, 0.92, 1.0, 0.88)

	for dir: Vector2 in CARDINALS:
		var ortho: Vector2 = dir.orthogonal()
		# Continuous slender outlined precision hairline
		canvas.draw_line(c + dir * inner_gap, c + dir * hair_end, outline_dark, 2.6, true)
		canvas.draw_line(c + dir * inner_gap, c + dir * hair_end, hair_col, 1.1, true)
		# Sleek tapered outer stadia framing posts
		canvas.draw_line(c + dir * stadia_start, c + dir * hair_end, outline_dark, 4.8, true)
		canvas.draw_line(c + dir * stadia_start, c + dir * hair_end, Color(0.42, 0.92, 1.0, 0.84), 1.8, true)
		# Fine ballistic mil-dot ticks along each axis
		var tick_count: int = 7 if dir == Vector2.DOWN else 6
		for i: int in range(1, tick_count + 1):
			var dist: float = float(i) * (radius * 0.095)
			if dist < inner_gap + 4.0 or dist > stadia_start - 4.0:
				continue
			var major: bool = (i % 2 == 0)
			var half_len: float = (5.8 if major else 3.2) + (2.0 if (dir == Vector2.DOWN and major) else 0.0)
			var p: Vector2 = c + dir * dist
			canvas.draw_line(p - ortho * (half_len + 0.8), p + ortho * (half_len + 0.8), outline_dark, 2.4, true)
			canvas.draw_line(p - ortho * half_len, p + ortho * half_len, gold if (major and i == 4) else tick_col, 1.2, true)

	# 3. Flanking sleek semi-transparent holographic CF 幻神 curved cyan/gold dual HUD arcs
	var arc_r: float = radius * 0.78 + kick * 10.0
	var arc_span: float = 0.56
	var arc_cyan := Color(cyan.r, cyan.g, cyan.b, 0.44 + kick * 0.36)
	var arc_gold := Color(gold.r, gold.g, gold.b, 0.38 + kick * 0.34)
	var arc_back := Color(0.010, 0.024, 0.044, 0.42)

	for side_i: int in 2:
		var base_a: float = PI if side_i == 0 else 0.0
		var a0: float = base_a - arc_span
		var a1: float = base_a + arc_span
		canvas.draw_arc(c, arc_r, a0, a1, 40, arc_back, 4.4, true)
		canvas.draw_arc(c, arc_r, a0, a1, 40, arc_cyan, 1.8, true)
		canvas.draw_arc(c, arc_r - 7.5, a0 + 0.08, a1 - 0.08, 32, arc_gold, 1.2, true)
		# 13 crisp radial tick graduations along each curved arc
		for t_i: int in 13:
			var frac: float = float(t_i) / 12.0
			var ang: float = lerpf(a0, a1, frac)
			var radial := Vector2(cos(ang), sin(ang))
			var is_major: bool = (t_i % 3 == 0)
			var r_in: float = arc_r - (12.5 if is_major else 6.0)
			var r_out: float = arc_r + (4.5 if is_major else 1.5)
			canvas.draw_line(c + radial * r_in, c + radial * r_out, outline_dark, 2.4, true)
			canvas.draw_line(c + radial * r_in, c + radial * r_out, arc_gold if is_major else arc_cyan, 1.2, true)

	# Left arc telemetry: dynamic pitch/elevation chevron + magnification badge
	var pitch_a: float = PI - clampf(player.pitch, -0.85, 0.85) * 0.50
	var pitch_dir := Vector2(cos(pitch_a), sin(pitch_a))
	_draw_scope_chevron(canvas, c + pitch_dir * (arc_r - 16.0), -pitch_dir, 5.5, gold, outline_dark)

	var mag_label := "×%.1f" % WeaponSpecs.zoom_multiplier(player.selected_gun)
	var left_tag_pos: Vector2 = c + Vector2(-arc_r - 72.0, -4.0)
	canvas.draw_string_outline(font, left_tag_pos, mag_label, HORIZONTAL_ALIGNMENT_RIGHT, 62, 11, 3, outline_dark)
	canvas.draw_string(font, left_tag_pos, mag_label, HORIZONTAL_ALIGNMENT_RIGHT, 62, 11, Color(cyan.r, cyan.g, cyan.b, 0.84))
	var sub_tag_pos: Vector2 = c + Vector2(-arc_r - 86.0, 10.0)
	canvas.draw_string_outline(font, sub_tag_pos, "PHANTOM", HORIZONTAL_ALIGNMENT_RIGHT, 76, 9, 3, outline_dark)
	canvas.draw_string(font, sub_tag_pos, "PHANTOM", HORIZONTAL_ALIGNMENT_RIGHT, 76, 9, Color(gold.r, gold.g, gold.b, 0.72))

	# Right arc telemetry: holographic precision ammo segments + telemetry chevron
	var ammo_cur: int = player.get_current_ammo()
	var ammo_max: int = maxi(1, player.get_current_max_ammo())
	var seg_span: float = (arc_span * 1.48) / float(ammo_max)
	var seg_start: float = -arc_span * 0.74
	for k: int in ammo_max:
		var sa0: float = seg_start + float(k) * seg_span + 0.025
		var sa1: float = seg_start + float(k + 1) * seg_span - 0.025
		var filled: bool = k < ammo_cur
		var pip_col: Color
		if not filled:
			pip_col = Color(0.24, 0.34, 0.44, 0.26)
		elif ammo_cur <= 1:
			pip_col = Color(crimson.r, crimson.g, crimson.b, 0.78 + 0.22 * breath)
		else:
			pip_col = Color(cyan.r, cyan.g, cyan.b, 0.82) if k < ammo_cur - 1 else Color(gold.r, gold.g, gold.b, 0.90)
		canvas.draw_arc(c, arc_r - 15.0, sa0, sa1, 8, outline_dark, 5.2, true)
		canvas.draw_arc(c, arc_r - 15.0, sa0, sa1, 8, pip_col, 3.0, true)

	var ammo_frac: float = clampf(float(ammo_cur) / float(ammo_max), 0.0, 1.0)
	var ammo_a: float = lerpf(-arc_span * 0.68, arc_span * 0.68, ammo_frac)
	var ammo_dir := Vector2(cos(ammo_a), sin(ammo_a))
	_draw_scope_chevron(canvas, c + ammo_dir * (arc_r + 11.0), -ammo_dir, 5.5, crimson if ammo_cur <= 1 else cyan, outline_dark)

	var right_tag_pos: Vector2 = c + Vector2(arc_r + 12.0, -4.0)
	var ammo_txt: String = "RELOAD" if player.reload_timer > 0.0 else ("%02d/%02d" % [ammo_cur, ammo_max])
	var ammo_txt_col: Color = gold if player.reload_timer > 0.0 else (crimson if ammo_cur <= 1 else Color(cyan.r, cyan.g, cyan.b, 0.88))
	canvas.draw_string_outline(font, right_tag_pos, ammo_txt, HORIZONTAL_ALIGNMENT_LEFT, 68, 11, 3, outline_dark)
	canvas.draw_string(font, right_tag_pos, ammo_txt, HORIZONTAL_ALIGNMENT_LEFT, 68, 11, ammo_txt_col)

	# 4. Glowing micro center pinpoint dot (bright cyan core flaring to crimson-orange on hit/kill/shot)
	var dot_flare: float = clampf(hit_flare + kick * 0.65, 0.0, 1.0)
	var core_col: Color = cyan.lerp(crimson, dot_flare)
	var halo_r: float = 4.6 + dot_flare * 2.4 + breath * 0.5
	canvas.draw_circle(c, halo_r, Color(core_col.r, core_col.g, core_col.b, 0.18 + 0.12 * breath + dot_flare * 0.28))
	canvas.draw_circle(c, 2.5, outline_dark)
	canvas.draw_circle(c, 1.55, core_col)

static func _draw_scope_chevron(canvas: Control, tip: Vector2, forward: Vector2, sz: float, col: Color, outline: Color) -> void:
	var ortho: Vector2 = forward.orthogonal()
	var back: Vector2 = tip - forward * sz
	var p_a: Vector2 = back + ortho * (sz * 0.72)
	var p_b: Vector2 = back - ortho * (sz * 0.72)
	canvas.draw_line(p_a, tip, outline, 3.2, true)
	canvas.draw_line(p_b, tip, outline, 3.2, true)
	canvas.draw_line(p_a, tip, col, 1.5, true)
	canvas.draw_line(p_b, tip, col, 1.5, true)
