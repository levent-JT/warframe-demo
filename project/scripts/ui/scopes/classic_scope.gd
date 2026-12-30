extends RefCounted

const CARDINALS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

static func draw(canvas: Control, c: Vector2, player: PlayerController = null, font: Font = null) -> void:
	var size := canvas.size
	var gun_id := player.selected_gun if player != null else WeaponSpecs.DEFAULT_GUN
	var is_knell := WeaponSpecs.scope_style(gun_id) == "orokin" or WeaponSpecs.has_death_knell(gun_id)
	var radius: float = size.y * (0.40 if is_knell else 0.44)
	var zoom_mult := WeaponSpecs.zoom_multiplier(gun_id)
	var dark := Color(0.005, 0.010, 0.018, 0.90)

	# Outer matte scope vignette & crisp bezel ring
	canvas.draw_arc(c, radius + size.x * 0.5, 0.0, TAU, 128, Color(0.003, 0.009, 0.018, 0.88 if is_knell else 0.92), size.x)
	var ring_col := Color(0.95, 0.78, 0.28, 0.72) if is_knell else Color(0.18, 0.26, 0.34, 0.75)
	canvas.draw_arc(c, radius, 0.0, TAU, 96, ring_col, 2.2, true)

	# Precision crosshairs + mil-dot graduations
	var hair_col := Color(0.95, 0.84, 0.45, 0.88) if is_knell else Color(0.05, 0.08, 0.11, 0.95)
	var tick_col := Color(0.96, 0.80, 0.26, 0.92) if is_knell else Color.BLACK
	for dir: Vector2 in CARDINALS:
		if is_knell:
			canvas.draw_line(c + dir * 7.0, c + dir * radius, dark, 2.8, true)
		canvas.draw_line(c + dir * (7.0 if is_knell else 5.0), c + dir * radius, hair_col, 1.4, true)
		for i: int in range(1, 7):
			var p: Vector2 = c + dir * (float(i) * radius / 9.0)
			var half_w := 5.0 if i == 3 else 3.5
			canvas.draw_line(p - dir.orthogonal() * half_w, p + dir.orthogonal() * half_w, tick_col, 1.5)

	# Pinpoint illuminated center dot
	var dot_col := Color(0.24, 0.94, 1.0) if (is_knell and player != null and player.combat_sys.overdrive > 0.0) else (Color(0.98, 0.82, 0.24) if is_knell else Color.ORANGE_RED)
	canvas.draw_circle(c, 3.0, dark)
	canvas.draw_circle(c, 2.0, dot_col)

	if font != null and player != null:
		var mag_txt := "×%.1f" % zoom_mult
		var tag_pos := c + Vector2(-radius + 18.0, radius * 0.24)
		canvas.draw_string_outline(font, tag_pos, mag_txt, HORIZONTAL_ALIGNMENT_LEFT, 72, 12, 3, dark)
		canvas.draw_string(font, tag_pos, mag_txt, HORIZONTAL_ALIGNMENT_LEFT, 72, 12, Color(0.88, 0.94, 1.0, 0.86))

		# The three diamonds and arc show remaining full-auto time.
		if is_knell:
			var od := player.combat_sys.overdrive
			var duration := float(WeaponSpecs.get_gun_stats(gun_id).get("death_knell_duration", 2.0))
			var frac := clampf(od / maxf(duration, 0.001), 0.0, 1.0)
			var base_y := c.y + 44.0
			for k: int in 3:
				var dx := (float(k) - 1.0) * 18.0
				var center := Vector2(c.x + dx, base_y)
				var active := k < frac * 3.0
				var col := Color(0.98, 0.80, 0.22, 0.96) if active else Color(0.35, 0.42, 0.50, 0.45)
				var pts := PackedVector2Array([
					center + Vector2(0, -5.5),
					center + Vector2(5.5, 0),
					center + Vector2(0, 5.5),
					center + Vector2(-5.5, 0),
				])
				canvas.draw_colored_polygon(pts, col)
			if od > 0.0:
				canvas.draw_arc(c, 24.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 32, Color(0.98, 0.80, 0.22, 0.92), 2.4, true)
				var buff_txt := "全自动  %.1fs" % od
				canvas.draw_string_outline(font, Vector2(c.x - 64.0, base_y + 22.0), buff_txt, HORIZONTAL_ALIGNMENT_CENTER, 128, 12, 3, dark)
				canvas.draw_string(font, Vector2(c.x - 64.0, base_y + 22.0), buff_txt, HORIZONTAL_ALIGNMENT_CENTER, 128, 12, Color(0.98, 0.82, 0.26, 0.96))
