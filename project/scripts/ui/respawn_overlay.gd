class_name RespawnOverlay
extends ColorRect

# Post-Death Custom Loadout Selector & Respawn Confirmation Overlay.
# Allows the player after death to pick any of their 10 saved custom loadouts
# and deploy/respawn with that hero, mobility/HP, primary & secondary weapons and skins.

signal respawn_confirmed(slot_idx: int)

const Roster = preload("res://scripts/characters/roster.gd")
const Skins = preload("res://scripts/weapons/definitions/weapon_skins.gd")

var _loadouts: LoadoutManager
var _selected_idx: int = 0
var _cooldown: float = 0.0

var _lbl_killer: Label
var _lbl_timer: Label
var _lbl_detail: Label
var _btn_respawn: Button
var _card_btns: Array[Button] = []
var _disabled_cta_style: StyleBoxFlat
var _last_cd_tenths: int = -1
var _last_cd_slot: int = -1
var _last_cd_ready: int = -1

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
	card.add_theme_stylebox_override("panel", HudStyles.make_pill_style(Color("0c1421f6"), HudStyles.MENU_CRIMSON, 8, 24, 18))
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
	title_box.add_child(HudStyles.make_label("已阵亡  /  选择出战配装复活", 22, HudStyles.MENU_CRIMSON))
	_lbl_killer = HudStyles.make_label("", 13, HudStyles.MENU_PALE)
	title_box.add_child(_lbl_killer)
	_lbl_timer = HudStyles.make_label("复活就绪", 15, HudStyles.MENU_ICE, HORIZONTAL_ALIGNMENT_RIGHT)
	_lbl_timer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(_lbl_timer)

	vb.add_child(HudStyles.make_label("点击选择已保存的自定义配装（数字键 1–9 / 0 亦可快速切换）：", 12, HudStyles.MENU_PALE))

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
	_lbl_detail = HudStyles.make_label("", 12, HudStyles.MENU_ICE)
	summary.add_child(_lbl_detail)

	# Respawn Confirmation Button
	_disabled_cta_style = HudStyles.make_button_style(Color("1c2635"), 6, Color("38485c"), 12, 8)
	_btn_respawn = Button.new()
	_btn_respawn.custom_minimum_size = Vector2(0, 48)
	_btn_respawn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_respawn.add_theme_font_size_override("font_size", 16)
	_btn_respawn.add_theme_stylebox_override("disabled", _disabled_cta_style)
	_btn_respawn.add_theme_color_override("font_disabled_color", HudStyles.MENU_PALE)
	HudStyles.style_primary_cta(_btn_respawn, 6)
	_btn_respawn.pressed.connect(_try_confirm)
	vb.add_child(_btn_respawn)

func open_for_death(killer_name: String, cooldown_sec: float) -> void:
	_selected_idx = _loadouts.active_index if _loadouts != null else 0
	_cooldown = maxf(0.0, cooldown_sec)
	_last_cd_tenths = -1
	_last_cd_slot = -1
	_last_cd_ready = -1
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
	var tenths: int = ceili(_cooldown * 10.0) if _cooldown > 0.01 else 0
	var ready_flag: int = 0 if tenths > 0 else 1
	if tenths == _last_cd_tenths and _selected_idx == _last_cd_slot and ready_flag == _last_cd_ready:
		return
	_last_cd_tenths = tenths
	_last_cd_slot = _selected_idx
	var slot_name := String(_loadouts.get_slot(_selected_idx).name) if _loadouts != null else ("配装 %02d" % (_selected_idx + 1))
	if tenths > 0:
		_lbl_timer.text = "复活冷却  %.1fs" % (tenths * 0.1)
		if _last_cd_ready != 0:
			_lbl_timer.add_theme_color_override("font_color", HudStyles.MENU_GOLD)
			_btn_respawn.disabled = true
			_last_cd_ready = 0
		_btn_respawn.text = "等待复活 (%.1fs)  ·  已选 [%02d] %s" % [tenths * 0.1, _selected_idx + 1, slot_name]
	else:
		_lbl_timer.text = "复活就绪"
		if _last_cd_ready != 1:
			_lbl_timer.add_theme_color_override("font_color", HudStyles.MENU_ICE)
			_btn_respawn.disabled = false
			_last_cd_ready = 1
		_btn_respawn.text = "使用 [%02d] %s 立即复活   [Space]" % [_selected_idx + 1, slot_name]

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
		var sec_n := LoadoutManager.secondary_short_name(String(s.secondary))
		var key_tag := "0" if i == 9 else str(i + 1)
		_card_btns[i].text = "[%s] %s\n     %s · %.1f×(%d血) · %s / %s" % [key_tag, String(s.name), hero_n, float(s.mobility), hp, pri_n, sec_n]
		HudStyles.style_menu_button(_card_btns[i], i == _selected_idx, false, 10)

	var cur := _loadouts.get_slot(_selected_idx)
	var h_name := String(Roster.NAMES.get(cur.hero, cur.hero))
	var hp_c := LoadoutManager.health_for_mobility(float(cur.mobility))
	var p_name := String(WeaponSpecs.STATS[cur.primary].title).get_slice(" ", 0)
	var p_skin := Skins.get_weapon_skin_name(String(cur.primary), String(cur.primary_skin))
	var sec_id := String(cur.secondary)
	var s_name := LoadoutManager.secondary_short_name(sec_id)
	var s_skin := Skins.get_weapon_skin_name(sec_id, String(cur.secondary_skin))
	var sec_role := "近战" if WeaponSpecs.is_melee_weapon(sec_id) else "手枪 · E=枪托"
	_lbl_detail.text = "已选方案：%s  |  角色：%s  |  机动 %.1f×（生命 %d + 护盾 100）\n主武器：%s [%s]   ·   副武器：%s [%s] (%s)" % [
		String(cur.name), h_name, float(cur.mobility), hp_c, p_name, p_skin, s_name, s_skin, sec_role
	]
