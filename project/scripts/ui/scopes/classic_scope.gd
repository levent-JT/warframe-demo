extends RefCounted

const Marks = preload("res://scripts/ui/scopes/optic_marks.gd")
const Optics = preload("res://scripts/weapons/optic_registry.gd")
const CARDINALS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

static func draw(canvas: Control, c: Vector2, player: PlayerController = null, font: Font = null) -> void:
	var size := canvas.size
	var gun_id := player.selected_gun if player != null else WeaponSpecs.DEFAULT_GUN
	var item := Optics.get_optic("scope", WeaponSpecs.scope_style(gun_id))
	var gold_trim: bool = item.id == "orokin"
	var custom: bool = not item.builtin
	var radius: float = size.y * (0.40 if gold_trim else 0.44)
	var zoom_mult := WeaponSpecs.zoom_multiplier(gun_id)
	var dark := Color(0.005, 0.010, 0.018, 0.90)

	# Outer matte scope vignette & crisp bezel ring
	canvas.draw_arc(c, radius + size.x * 0.5, 0.0, TAU, 128, Color(0.003, 0.009, 0.018, 0.88 if gold_trim else 0.92), size.x)
	var ring_col := Color(0.95, 0.78, 0.28, 0.72) if gold_trim else Color(0.18, 0.26, 0.34, 0.75)
	if custom:
		ring_col = item.frame_color
		if item.frame == "twin":
			canvas.draw_arc(c, radius - 5.0, 0.0, TAU, 96, Color(ring_col, 0.55), 1.3, true)
	canvas.draw_arc(c, radius, 0.0, TAU, 96, ring_col, 2.2, true)

	# Precision crosshairs + mil-dot graduations
	var hair_col := Color(0.95, 0.84, 0.45, 0.88) if gold_trim else Color(0.05, 0.08, 0.11, 0.95)
	var tick_col := Color(0.96, 0.80, 0.26, 0.92) if gold_trim else Color.BLACK
	var mark_radius := clampf(radius*0.076, 10.0, 52.0)
	var gap := 7.0 if gold_trim else 5.0
	var weight := 1.4
	if custom:
		gap = mark_radius * float(item.size) * 1.24
		weight *= float(item.thickness)
	for dir: Vector2 in CARDINALS:
		if gold_trim:
			canvas.draw_line(c + dir * 7.0, c + dir * radius, dark, 2.8, true)
		canvas.draw_line(c + dir * gap, c + dir * radius, hair_col, weight, true)
		for i: int in range(1, 7):
			if custom and float(i) * radius / 9.0 < gap: continue
			var p: Vector2 = c + dir * (float(i) * radius / 9.0)
			var half_w := 5.0 if i == 3 else 3.5
			canvas.draw_line(p - dir.orthogonal() * half_w, p + dir.orthogonal() * half_w, tick_col, 1.5)

	# Pinpoint illuminated center dot
	if custom:
		Marks.draw(canvas, c, mark_radius, item)
	else:
		var dot_col := Color(0.98, 0.82, 0.24) if gold_trim else Color.ORANGE_RED
		canvas.draw_circle(c, 3.0, dark)
		canvas.draw_circle(c, 2.0, dot_col)

	if font != null and player != null:
		var mag_txt := "×%.1f" % zoom_mult
		var tag_pos := c + Vector2(-radius + 18.0, radius * 0.24)
		canvas.draw_string_outline(font, tag_pos, mag_txt, HORIZONTAL_ALIGNMENT_LEFT, 72, 12, 3, dark)
		canvas.draw_string(font, tag_pos, mag_txt, HORIZONTAL_ALIGNMENT_LEFT, 72, 12, Color(0.88, 0.94, 1.0, 0.86))
