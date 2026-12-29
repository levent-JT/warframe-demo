extends RefCounted

# Delta Force (三角洲行动) popular 1x optics HUD overlay for Rifles & SMGs in ADS:
# - panoramic: 全景红点 (ultra-thin wide rectangular frame + pure 2-MOA crimson pinpoint dot)
# - holo2:     全息二型 (chamfered tactical holographic hood + 65-MOA segmented ring, ticks & dot)
# - osight:    Osight 微型红点 (compact square narrow housing + crisp emerald-green dot & mini-V)
# - cobra:     Cobra 准直瞄准镜 (open-top Russian/modern riser + inverted-V chevron & horizontal bars)

const CARDINALS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

static func draw(canvas: Control, c: Vector2, optic_id: String, alpha: float, kick: float, impact: Vector2) -> void:
	if alpha <= 0.01:
		return
	var a := clampf(alpha, 0.0, 1.0)
	var scale_f := lerpf(0.84, 1.0, a)
	var frame_c := c + impact * 10.0 + Vector2(0.0, kick * 3.5)
	var ret_c := c + impact * 4.0

	match optic_id:
		"holo2":
			_draw_holo2(canvas, frame_c, ret_c, a, scale_f, kick)
		"osight":
			_draw_osight(canvas, frame_c, ret_c, a, scale_f, kick)
		"cobra":
			_draw_cobra(canvas, frame_c, ret_c, a, scale_f, kick)
		_:
			_draw_panoramic(canvas, frame_c, ret_c, a, scale_f, kick)

static func _draw_rounded_frame(
	canvas: Control,
	center: Vector2,
	half_size: Vector2,
	radius: float,
	col_outer: Color,
	col_inner: Color,
	glass_col: Color,
	thickness: float
) -> void:
	var pts := PackedVector2Array()
	var r := minf(radius, minf(half_size.x, half_size.y) * 0.45)
	var corners := [
		Vector2(half_size.x - r, -half_size.y + r),
		Vector2(half_size.x - r, half_size.y - r),
		Vector2(-half_size.x + r, half_size.y - r),
		Vector2(-half_size.x + r, -half_size.y + r),
	]
	var starts := [-PI * 0.5, 0.0, PI * 0.5, PI]
	for ci in 4:
		var cc: Vector2 = center + corners[ci]
		var a0: float = starts[ci]
		for s in 7:
			var ang := a0 + (float(s) / 6.0) * (PI * 0.5)
			pts.append(cc + Vector2(cos(ang), sin(ang)) * r)
	if glass_col.a > 0.001:
		canvas.draw_colored_polygon(pts, glass_col)
	pts.append(pts[0])
	canvas.draw_polyline(pts, col_outer, thickness + 2.0, true)
	canvas.draw_polyline(pts, col_inner, thickness, true)

static func _draw_panoramic(canvas: Control, fc: Vector2, rc: Vector2, a: float, sc: float, kick: float) -> void:
	# Ultra-thin panoramic rectangular window (near-zero obstruction)
	var half := Vector2(72.0, 48.0) * sc
	var outer := Color(0.03, 0.045, 0.065, 0.62 * a)
	var bezel := Color(0.14, 0.17, 0.21, 0.72 * a)
	var glass := Color(0.06, 0.18, 0.22, 0.045 * a)
	_draw_rounded_frame(canvas, fc, half, 13.0 * sc, outer, bezel, glass, 2.2)

	# Subtle low-profile riser base foot under bottom rim
	var foot_y := fc.y + half.y + 3.0 * sc
	canvas.draw_line(Vector2(fc.x - 24.0 * sc, foot_y), Vector2(fc.x + 24.0 * sc, foot_y), outer, 4.5, true)
	canvas.draw_line(Vector2(fc.x - 21.0 * sc, foot_y), Vector2(fc.x + 21.0 * sc, foot_y), bezel, 2.2, true)

	# Pure ultra-crisp 2-MOA crimson pinpoint dot (zero clutter)
	var red := Color(1.0, 0.16, 0.24, 0.98 * a)
	var hot := Color(1.0, 0.88, 0.86, 0.96 * a)
	var glow := Color(1.0, 0.12, 0.20, (0.24 + kick * 0.18) * a)
	var dark := Color(0.02, 0.02, 0.03, 0.68 * a)
	canvas.draw_circle(rc, 5.2 + kick * 1.4, glow)
	canvas.draw_circle(rc, 3.0, dark)
	canvas.draw_circle(rc, 2.0, red)
	canvas.draw_circle(rc, 0.95, hot)

static func _draw_holo2(canvas: Control, fc: Vector2, rc: Vector2, a: float, sc: float, kick: float) -> void:
	# Chamfered Holographic II hood + outer shroud brackets
	var half := Vector2(76.0, 54.0) * sc
	var outer := Color(0.025, 0.038, 0.055, 0.70 * a)
	var bezel := Color(0.16, 0.19, 0.24, 0.78 * a)
	var glass := Color(0.04, 0.15, 0.16, 0.055 * a)
	_draw_rounded_frame(canvas, fc, half, 9.0 * sc, outer, bezel, glass, 3.4)

	# Protective side shroud shoulders & lower battery housing silhouette
	var w := half.x + 5.5 * sc
	var h_top := half.y * 0.62
	var h_bot := half.y + 4.0 * sc
	for side: float in [-1.0, 1.0]:
		var pts := PackedVector2Array([
			fc + Vector2(side * (half.x - 10.0 * sc), -half.y - 4.5 * sc),
			fc + Vector2(side * w, -h_top),
			fc + Vector2(side * w, h_bot),
			fc + Vector2(side * (half.x - 14.0 * sc), h_bot),
		])
		canvas.draw_polyline(pts, outer, 3.2, true)
		canvas.draw_polyline(pts, Color(0.22, 0.26, 0.32, 0.62 * a), 1.4, true)
	var base_w := 34.0 * sc
	var base_y := fc.y + half.y + 5.0 * sc
	canvas.draw_line(Vector2(fc.x - base_w, base_y), Vector2(fc.x + base_w, base_y), outer, 5.5, true)
	canvas.draw_line(Vector2(fc.x - base_w + 3.0, base_y), Vector2(fc.x + base_w - 3.0, base_y), bezel, 2.4, true)

	# Authentic 65-MOA Holographic ring + 4 cardinal stadia ticks + 1-MOA dot
	var ring_r := (22.0 + kick * 2.2) * sc
	var red := Color(1.0, 0.17, 0.26, 0.94 * a)
	var dark := Color(0.03, 0.015, 0.02, 0.56 * a)
	var glow := Color(1.0, 0.14, 0.22, 0.22 * a)
	canvas.draw_arc(rc, ring_r, 0.0, TAU, 48, dark, 3.2, true)
	canvas.draw_arc(rc, ring_r, 0.0, TAU, 48, glow, 4.4, true)
	canvas.draw_arc(rc, ring_r, 0.0, TAU, 48, red, 1.5, true)
	for dir: Vector2 in CARDINALS:
		var p0 := rc + dir * (ring_r - 4.2 * sc)
		var p1 := rc + dir * (ring_r + 4.0 * sc)
		canvas.draw_line(p0, p1, dark, 3.2, true)
		canvas.draw_line(p0, p1, red, 1.6, true)
	canvas.draw_circle(rc, 4.2, glow)
	canvas.draw_circle(rc, 2.6, dark)
	canvas.draw_circle(rc, 1.6, red)
	canvas.draw_circle(rc, 0.85, Color(1.0, 0.90, 0.88, 0.95 * a))

static func _draw_osight(canvas: Control, fc: Vector2, rc: Vector2, a: float, sc: float, kick: float) -> void:
	# Compact narrow chamfered square micro-reflex housing (Osight)
	var half := Vector2(58.0, 49.0) * sc
	var ch := 11.0 * sc
	var pts := PackedVector2Array([
		fc + Vector2(-half.x + ch, -half.y),
		fc + Vector2(half.x - ch, -half.y),
		fc + Vector2(half.x, -half.y + ch),
		fc + Vector2(half.x, half.y - 4.0 * sc),
		fc + Vector2(half.x - 5.0 * sc, half.y),
		fc + Vector2(-half.x + 5.0 * sc, half.y),
		fc + Vector2(-half.x, half.y - 4.0 * sc),
		fc + Vector2(-half.x, -half.y + ch),
	])
	canvas.draw_colored_polygon(pts, Color(0.05, 0.16, 0.12, 0.04 * a))
	pts.append(pts[0])
	var outer := Color(0.025, 0.04, 0.055, 0.66 * a)
	var bezel := Color(0.18, 0.22, 0.26, 0.76 * a)
	canvas.draw_polyline(pts, outer, 4.4, true)
	canvas.draw_polyline(pts, bezel, 2.2, true)

	# Osight signature crisp emerald-green pinpoint dot + compact lower V-chevron indicator
	var grn := Color(0.18, 1.0, 0.44, 0.98 * a)
	var hot := Color(0.88, 1.0, 0.92, 0.95 * a)
	var glow := Color(0.14, 0.95, 0.38, (0.24 + kick * 0.18) * a)
	var dark := Color(0.015, 0.03, 0.02, 0.64 * a)
	# Compact flanking micro-arc brackets
	var br_r := (14.5 + kick * 1.6) * sc
	for side_a: float in [0.0, PI]:
		canvas.draw_arc(rc, br_r, side_a - 0.36, side_a + 0.36, 12, dark, 3.0, true)
		canvas.draw_arc(rc, br_r, side_a - 0.36, side_a + 0.36, 12, Color(grn.r, grn.g, grn.b, 0.78 * a), 1.4, true)
	# Subtle V-drop guide below dot
	var v_tip := rc + Vector2(0.0, 8.5 * sc)
	var v_l := rc + Vector2(-5.5 * sc, 13.5 * sc)
	var v_r := rc + Vector2(5.5 * sc, 13.5 * sc)
	canvas.draw_line(v_l, v_tip, dark, 2.8, true)
	canvas.draw_line(v_r, v_tip, dark, 2.8, true)
	canvas.draw_line(v_l, v_tip, Color(grn.r, grn.g, grn.b, 0.80 * a), 1.3, true)
	canvas.draw_line(v_r, v_tip, Color(grn.r, grn.g, grn.b, 0.80 * a), 1.3, true)
	canvas.draw_circle(rc, 4.8 + kick * 1.2, glow)
	canvas.draw_circle(rc, 2.8, dark)
	canvas.draw_circle(rc, 1.85, grn)
	canvas.draw_circle(rc, 0.9, hot)

static func _draw_cobra(canvas: Control, fc: Vector2, rc: Vector2, a: float, sc: float, kick: float) -> void:
	# Authentic open-top Cobra collimator: NO top bezel, sleek open U-wings + high stepped riser!
	var w := 66.0 * sc
	var h_bot := 44.0 * sc
	var h_wing := 18.0 * sc
	var outer := Color(0.025, 0.04, 0.055, 0.68 * a)
	var bezel := Color(0.18, 0.21, 0.25, 0.78 * a)
	var u_pts := PackedVector2Array([
		fc + Vector2(-w, -h_wing),
		fc + Vector2(-w + 4.0 * sc, h_bot - 12.0 * sc),
		fc + Vector2(-w + 18.0 * sc, h_bot),
		fc + Vector2(w - 18.0 * sc, h_bot),
		fc + Vector2(w - 4.0 * sc, h_bot - 12.0 * sc),
		fc + Vector2(w, -h_wing),
	])
	canvas.draw_polyline(u_pts, outer, 5.2, true)
	canvas.draw_polyline(u_pts, bezel, 2.6, true)
	# Stepped collimator riser pedestal
	var ped_y := fc.y + h_bot + 5.5 * sc
	canvas.draw_line(Vector2(fc.x - 26.0 * sc, ped_y), Vector2(fc.x + 26.0 * sc, ped_y), outer, 6.5, true)
	canvas.draw_line(Vector2(fc.x - 22.0 * sc, ped_y), Vector2(fc.x + 22.0 * sc, ped_y), bezel, 3.0, true)

	# Iconic Cobra sharp inverted-V chevron (tip pinned at rc) + flanking horizontal bars + dot
	var red := Color(1.0, 0.16, 0.22, 0.96 * a)
	var hot := Color(1.0, 0.88, 0.85, 0.94 * a)
	var glow := Color(1.0, 0.12, 0.18, (0.24 + kick * 0.16) * a)
	var dark := Color(0.03, 0.015, 0.02, 0.66 * a)
	var chev_w := 8.5 * sc
	var chev_h := 8.5 * sc
	var c_l := rc + Vector2(-chev_w, chev_h)
	var c_r := rc + Vector2(chev_w, chev_h)
	canvas.draw_line(c_l, rc, dark, 3.6, true)
	canvas.draw_line(c_r, rc, dark, 3.6, true)
	canvas.draw_line(c_l, rc, red, 1.8, true)
	canvas.draw_line(c_r, rc, red, 1.8, true)
	# Horizontal lead stadia bars left & right
	var bar_in := (13.0 + kick * 1.4) * sc
	var bar_out := (25.0 + kick * 1.4) * sc
	for s: float in [-1.0, 1.0]:
		var b0 := rc + Vector2(s * bar_in, 0.0)
		var b1 := rc + Vector2(s * bar_out, 0.0)
		canvas.draw_line(b0, b1, dark, 3.4, true)
		canvas.draw_line(b0, b1, red, 1.6, true)
	# Crisp pinpoint center dot right on chevron apex
	canvas.draw_circle(rc, 4.4, glow)
	canvas.draw_circle(rc, 1.5, red)
	canvas.draw_circle(rc, 0.8, hot)
