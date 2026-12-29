class_name RespawnOverlay
extends ColorRect

# Post-Death Custom Loadout Selector & Respawn Confirmation Overlay.
# Allows the player after death to pick any of their 10 saved custom loadouts
# and deploy/respawn with that hero, mobility/HP, primary & secondary weapons and skins.

signal respawn_confirmed(slot_idx: int)

const Roster = preload("res://scripts/characters/roster.gd")
const Skins = preload("res://scripts/weapons/definitions/weapon_skins.gd")
const ICE := Color("73ebea")
const INK := Color("101722")
const PALE := Color("b9c9da")
const GOLD := Color("ffd45c")
const CRIMSON := Color("ff5d6c")

var _loadouts: LoadoutManager
var _selected_idx: int = 0
var _cooldown: float = 0.0

var _lbl_killer: Label
var _lbl_timer: Label
var _lbl_detail: Label
var _btn_respawn: Button
var _card_btns: Array[Button] = []

func setup(loadout_mgr: LoadoutManager) -> void:
	_loadouts = loadout_mgr
	set_anchors_preset(Control.PRESET_FULL_RECT)
	color = Color(0.02, 0.04, 0.07, 0.66)
	visible = false

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(780, 500)
	card.add_theme_stylebox_override("panel", HudStyles.make_pill_style(Color("0c1421f6"), CRIMSON, 8, 24, 18))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	# Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	vb.add_child(hdr)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	hdr.add_child(title_box)
	title_box.add_child(HudStyles.make_label("已阵亡  /  选择出战配装复活", 22, CRIMSON))
	_lbl_killer = HudStyles.make_label("", 13, PALE)
	title_box.add_child(_lbl_killer)
	_lbl_timer = HudStyles.make_label("复活就绪", 15, ICE, HORIZONTAL_ALIGNMENT_RIGHT)
	_lbl_timer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(_lbl_timer)

	vb.add_child(HudStyles.make_label("点击选择已保存的自定义配装（数字键 1–9 / 0 亦可快速切换）：", 12, PALE))

	# 10 Saved Loadouts Grid (2 columns x 5 rows)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)

	for i: int in LoadoutManager.MAX_SLOTS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 12)
		b.pressed.connect(_select_slot.bind(i))
		grid.add_child(b)
		_card_btns.append(b)

	# Selected Loadout Full Breakdown Pill
	var summary := PanelContainer.new()
	summary.add_theme_stylebox_override("panel", HudStyles.make_pill_style(Color("132031f0"), Color("365066"), 6, 14, 8))
	vb.add_child(summary)
	_lbl_detail = HudStyles.make_label("", 12, ICE)
	summary.add_child(_lbl_detail)

	# Respawn Confirmation Button
	_btn_respawn = Button.new()
	_btn_respawn.custom_minimum_size = Vector2(0, 48)
	_btn_respawn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_respawn.add_theme_font_size_override("font_size", 16)
	_btn_respawn.pressed.connect(_try_confirm)
	vb.add_child(_btn_respawn)

func open_for_death(killer_name: String, cooldown_sec: float) -> void:
	_selected_idx = _loadouts.active_index if _loadouts != null else 0
	_cooldown = maxf(0.0, cooldown_sec)
	_lbl_killer.text = ("被  %s  淘汰  ·  可更换任意已保存配装后重新部署" % killer_name) if not killer_name.is_empty() else "可更换任意已保存配装后重新部署"
	visible = true
	_refresh_cards()
	update_cooldown(_cooldown)

func close_overlay() -> void:
	visible = false

func update_cooldown(cooldown_sec: float) -> void:
	_cooldown = maxf(0.0, cooldown_sec)
	if not visible:
		return
	var slot_name := String(_loadouts.get_slot(_selected_idx).name) if _loadouts != null else ("配装 %02d" % (_selected_idx + 1))
	if _cooldown > 0.01:
		_lbl_timer.text = "复活冷却  %.1fs" % _cooldown
		_lbl_timer.add_theme_color_override("font_color", GOLD)
		_btn_respawn.disabled = true
		_btn_respawn.text = "等待复活 (%.1fs)  ·  已选 [%02d] %s" % [_cooldown, _selected_idx + 1, slot_name]
		_btn_respawn.add_theme_stylebox_override("disabled", HudStyles.make_button_style(Color("1c2635"), 6, Color("38485c"), 12, 8))
		_btn_respawn.add_theme_color_override("font_disabled_color", PALE)
	else:
		_lbl_timer.text = "复活就绪"
		_lbl_timer.add_theme_color_override("font_color", ICE)
		_btn_respawn.disabled = false
		_btn_respawn.text = "使用 [%02d] %s 立即复活   [Space]" % [_selected_idx + 1, slot_name]
		HudStyles.style_button(_btn_respawn, ICE, Color("acfdf1"), Color("5dcece"), INK, 6)

func handle_input_event(event: InputEvent) -> bool:
	if not visible:
		return false
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_SPACE or ke.physical_keycode == KEY_ENTER or ke.physical_keycode == KEY_KP_ENTER:
				_try_confirm()
				return true
			if ke.physical_keycode >= KEY_1 and ke.physical_keycode <= KEY_9:
				_select_slot(ke.physical_keycode - KEY_1)
				return true
			if ke.physical_keycode == KEY_0:
				_select_slot(9)
				return true
	return false

func _select_slot(idx: int) -> void:
	_selected_idx = clampi(idx, 0, LoadoutManager.MAX_SLOTS - 1)
	_refresh_cards()
	update_cooldown(_cooldown)

func _try_confirm() -> void:
	if _cooldown > 0.01:
		return
	respawn_confirmed.emit(_selected_idx)

func _refresh_cards() -> void:
	if _loadouts == null:
		return
	for i: int in LoadoutManager.MAX_SLOTS:
		var s := _loadouts.get_slot(i)
		var hero_n := String(Roster.NAMES.get(s.hero, s.hero))
		var hp := LoadoutManager.health_for_mobility(float(s.mobility))
		var pri_n := String(WeaponSpecs.STATS[s.primary].title).get_slice(" ", 0)
		var sec_n := String(WeaponSpecs.STATS[s.secondary].title).get_slice(" ", 0)
		var key_tag := "0" if i == 9 else str(i + 1)
		_card_btns[i].text = "[%s] %s\n     %s · %.1f×(%d血) · %s / %s" % [key_tag, String(s.name), hero_n, float(s.mobility), hp, pri_n, sec_n]
		var sel := (i == _selected_idx)
		var border := ICE if sel else Color("354154")
		var bg := Color("183f49") if sel else Color("1a2433")
		var col := ICE if sel else Color.WHITE
		_card_btns[i].add_theme_stylebox_override("normal", HudStyles.make_button_style(bg, 5, border, 10, 5))
		_card_btns[i].add_theme_stylebox_override("hover", HudStyles.make_button_style(Color("254e5d"), 5, border, 10, 5))
		_card_btns[i].add_theme_stylebox_override("pressed", HudStyles.make_button_style(Color("29606b"), 5, border, 10, 5))
		_card_btns[i].add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_card_btns[i].add_theme_color_override("font_color", col)
		_card_btns[i].add_theme_color_override("font_hover_color", col)
		_card_btns[i].add_theme_color_override("font_pressed_color", col)

	var cur := _loadouts.get_slot(_selected_idx)
	var h_name := String(Roster.NAMES.get(cur.hero, cur.hero))
	var hp_c := LoadoutManager.health_for_mobility(float(cur.mobility))
	var p_name := String(WeaponSpecs.STATS[cur.primary].title).get_slice(" ", 0)
	var p_skin := Skins.get_weapon_skin_name(String(cur.primary), String(cur.primary_skin))
	var s_name := String(WeaponSpecs.STATS[cur.secondary].title).get_slice(" ", 0)
	var s_skin := Skins.get_weapon_skin_name(String(cur.secondary), String(cur.secondary_skin))
	_lbl_detail.text = "已选方案：%s  |  角色：%s  |  机动 %.1f×（生命 %d + 护盾 100）\n主武器：%s [%s]    ·    副武器：%s [%s]" % [
		String(cur.name), h_name, float(cur.mobility), hp_c, p_name, p_skin, s_name, s_skin
	]
