extends RefCounted

var _last_speed := -1
var _last_alt := -1
var _combo := -1
var _state := ""
var _lbl_state: Label
var _lbl_speed: Label
var _speed_bar: ColorRect
var _lbl_sub: Label

var _pip_bj: PanelContainer
var _pip_2j: PanelContainer
var _pip_roll: PanelContainer
var _pip_bj_dot: ColorRect
var _pip_2j_dot: ColorRect
var _pip_roll_dot: ColorRect
var _glide_row: HBoxContainer
var _glide_fill: ColorRect
var _lbl_glide: Label

func update(player: PlayerController) -> void:
	var spd := player.velocity.length()
	# Wind is removed from stored momentum after sliding. Report the combined
	# motion that actually cleared the walls, including the stop at the eye.
	if player.movement.wind and player.movement.wind.pulling:
		spd = player.get_real_velocity().length()
	var speed := roundi(spd*10.0)
	if speed != _last_speed:
		_last_speed = speed
		_lbl_speed.text = "%.1f m/s" % (speed*0.1)
		_speed_bar.size.x = 176.0 * clampf(spd / 31.0, 0.0, 1.0)
		_speed_bar.color = HudStyles.ACCENT_GOLD if spd > 20.0 else (HudStyles.ACCENT_CYAN if spd > 12.0 else HudStyles.TEXT_PRIMARY)
	var loco_label := player.locomotion
	if loco_label == "ROLL":
		if player.roll_gliding or player.roll_kind == "GLIDE_ROLL":
			loco_label = "GLIDE_ROLL"
		elif player.roll_kind == "BACKFLIP":
			loco_label = "BACKFLIP"
		elif player.roll_kind.begins_with("SIDE_"):
			loco_label = "SIDE_ROLL"
	var state := player.combat if player.combat != "NONE" else ("RELOAD" if player.reload_timer>0.0 else loco_label)
	var state_key := (state + "_BUTT") if (player.combat != "NONE" and WeaponSpecs.is_gun_butt(player.selected_melee)) else state
	if _state != state_key:
		_state = state_key
		var st_col := HudStyles.ACCENT_GOLD
		if player.combat != "NONE":
			var tbl := HudStyles.GUN_BUTT_LABELS if WeaponSpecs.is_gun_butt(player.selected_melee) else HudStyles.COMBAT_LABELS
			_lbl_state.text = str(tbl.get(state, state))
			if WeaponSpecs.is_gun_butt(player.selected_melee):
				st_col = HudStyles.TEXT_SOFT
		elif state == "RELOAD":
			_lbl_state.text = "RELOADING · 换弹中"
		elif HudStyles.STATE_INFO.has(state):
			_lbl_state.text = HudStyles.STATE_INFO[state][0]
			st_col = HudStyles.STATE_INFO[state][1]
		else:
			_lbl_state.text = state
			st_col = HudStyles.TEXT_PRIMARY
		_lbl_state.add_theme_color_override("font_color",st_col)

	var bj_ready := player.bullet_jump_available and player.bullet_jump_cooldown <= 0.0
	var roll_ready := player.roll_timer <= 0.0 and player.roll_cooldown <= 0.0 and (player.is_on_floor() or player.air_roll_available)
	_set_pip_state(_pip_bj, _pip_bj_dot, bj_ready, HudStyles.ACCENT_CYAN)
	_set_pip_state(_pip_2j, _pip_2j_dot, player.double_jump_available, HudStyles.ACCENT_CYAN)
	_set_pip_state(_pip_roll, _pip_roll_dot, roll_ready, HudStyles.ACCENT_GOLD)

	var gliding := player.locomotion == "AIM_GLIDE" or player.locomotion == "WALL_LATCH" or player.roll_gliding
	var show_glide := gliding or player.aim_glide_energy < 0.995
	_glide_row.visible = show_glide
	if show_glide:
		var e := clampf(player.aim_glide_energy, 0.0, 1.0)
		_glide_fill.size.x = 112.0 * e
		_glide_fill.color = HudStyles.ACCENT_GOLD if e < 0.25 else HudStyles.ACCENT_CYAN
		var sec_left := e * (player.config.wall_latch_duration if player.locomotion == "WALL_LATCH" else player.config.aim_glide_duration)
		_lbl_glide.text = ("%s %.1fs" % ["LATCH" if player.locomotion == "WALL_LATCH" else "GLIDE", sec_left])

	var alt := roundi(player.global_position.y*10.0) if player.global_position.y>1.8 and player.melee_combo_count==0 else -1
	if _combo != player.melee_combo_count or _last_alt != alt:
		_combo = player.melee_combo_count
		_last_alt = alt
		_lbl_sub.text = ("COMBO ×%d" % _combo) if _combo>0 else ("ALT %.1fm" % (alt*0.1) if alt>=0 else "")

func setup(parent: Control) -> void:
	var bc := VBoxContainer.new()
	bc.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bc.offset_left = -160
	bc.offset_right = 160
	bc.offset_top = -126
	bc.offset_bottom = -14
	bc.alignment = BoxContainer.ALIGNMENT_END
	bc.add_theme_constant_override("separation", 4)
	bc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bc)

	_lbl_state = HudStyles.make_label("", 11, HudStyles.TEXT_SOFT, HORIZONTAL_ALIGNMENT_CENTER, true)
	bc.add_child(_lbl_state)
	_lbl_speed = HudStyles.make_label("0.0 m/s", 26, HudStyles.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER, true)
	bc.add_child(_lbl_speed)

	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(176, 4)
	bar_bg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar_bg.color = Color(0.04, 0.06, 0.09, 0.62)
	bc.add_child(bar_bg)

	_speed_bar = ColorRect.new()
	_speed_bar.size = Vector2(0, 4)
	_speed_bar.color = HudStyles.TEXT_PRIMARY
	bar_bg.add_child(_speed_bar)

	var pip_row := HBoxContainer.new()
	pip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pip_row.add_theme_constant_override("separation", 6)
	pip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bc.add_child(pip_row)

	var bj_pair: Array = _make_air_pip("BJ", HudStyles.ACCENT_CYAN)
	_pip_bj = bj_pair[0] as PanelContainer
	_pip_bj_dot = bj_pair[1] as ColorRect
	pip_row.add_child(_pip_bj)

	var dj_pair: Array = _make_air_pip("2J", HudStyles.ACCENT_CYAN)
	_pip_2j = dj_pair[0] as PanelContainer
	_pip_2j_dot = dj_pair[1] as ColorRect
	pip_row.add_child(_pip_2j)

	var rl_pair: Array = _make_air_pip("ROLL", HudStyles.ACCENT_GOLD)
	_pip_roll = rl_pair[0] as PanelContainer
	_pip_roll_dot = rl_pair[1] as ColorRect
	pip_row.add_child(_pip_roll)

	_glide_row = HBoxContainer.new()
	_glide_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_glide_row.add_theme_constant_override("separation", 6)
	_glide_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glide_row.visible = false
	bc.add_child(_glide_row)

	_lbl_glide = HudStyles.make_label("GLIDE 3.0s", 10, HudStyles.ACCENT_CYAN, HORIZONTAL_ALIGNMENT_RIGHT, true)
	_glide_row.add_child(_lbl_glide)
	var g_bg := ColorRect.new()
	g_bg.custom_minimum_size = Vector2(112, 4)
	g_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g_bg.color = Color(0.04, 0.06, 0.09, 0.65)
	_glide_row.add_child(g_bg)
	_glide_fill = ColorRect.new()
	_glide_fill.size = Vector2(112, 4)
	_glide_fill.color = HudStyles.ACCENT_CYAN
	g_bg.add_child(_glide_fill)

	_lbl_sub = HudStyles.make_label("", 10, HudStyles.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true)
	bc.add_child(_lbl_sub)

func _make_air_pip(tag: String, accent: Color) -> Array:
	var pill := PanelContainer.new()
	pill.custom_minimum_size = Vector2(46, 20)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", HudStyles.make_pill_style(HudStyles.GLASS_BG, HudStyles.GLASS_BORDER, 5, 6, 2))
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 4)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(hb)

	var dot := HudStyles.make_bar(5, 5, accent)
	hb.add_child(dot)
	hb.add_child(HudStyles.make_label(tag, 10, HudStyles.TEXT_PRIMARY))
	return [pill, dot]

func _set_pip_state(pill: PanelContainer, dot: ColorRect, ready: bool, accent: Color) -> void:
	pill.modulate.a = 1.0 if ready else 0.36
	dot.color = accent if ready else HudStyles.TEXT_MUTED
