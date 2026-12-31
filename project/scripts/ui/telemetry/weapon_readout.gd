extends RefCounted

var _weapon := ""
var _secondary := ""
var _boost := -1
var _extra_tag := ""
var _ammo := -1
var _reload := -1
var _inf_ammo := false
var _lbl_ammo: Label
var _lbl_gun_name: Label
var _lbl_blade_key: Label
var _lbl_blade_name: Label
var _melee_id := ""
var _reload_bar_bg: ColorRect
var _reload_bar_fill: ColorRect
var _card_rifle: PanelContainer
var _card_blade: PanelContainer

func refresh_keybinds(keybinds: KeybindManager) -> void:
	_weapon = ""
	if _lbl_blade_key:
		_lbl_blade_key.text = "[%s]" % keybinds.get_short_label("melee")

func update(player: PlayerController) -> void:
	var cs := player.combat_sys
	var boost := roundi(cs.overdrive * 10.0) if cs.overdrive > 0.0 else -1
	var extra_tag := ""
	if WeaponSpecs.is_bow(player.selected_gun) and cs.bow_drawing:
		extra_tag = "蓄力 %d 伤" % int(roundf(cs.get_bow_damage()))
	elif cs.beam.active:
		extra_tag = "蓄力 %d%%" % roundi(cs.beam.progress() * 100.0)
	elif WeaponSpecs.is_smart_aim(player.selected_gun) and cs.smart_lock_target != null:
		extra_tag = "锁定 %.0fm" % cs.smart_lock_dist

	if _weapon != player.selected_gun or _secondary != cs.secondary_gun or _boost != boost or _extra_tag != extra_tag:
		_weapon = player.selected_gun
		_secondary = cs.secondary_gun
		_boost = boost
		_extra_tag = extra_tag
		if boost >= 0 and WeaponSpecs.has_death_knell(_weapon):
			_lbl_gun_name.text = "%s · 全自动  %.1fs" % [WeaponSpecs.get_gun_title(_weapon).get_slice(" ", 0), boost * 0.1]
		elif extra_tag != "":
			_lbl_gun_name.text = "%s  ·  %s" % [WeaponSpecs.get_gun_title(_weapon).get_slice(" ", 0), extra_tag]
		elif cs.restrict_loadout:
			var is_pri := (_weapon == cs.primary_gun)
			var key_lbl := player.keybinds.get_short_label("weapon_1" if is_pri else "weapon_2")
			var holstered_id := cs.secondary_gun if is_pri else cs.primary_gun
			var holstered_name := LoadoutManager.secondary_short_name(holstered_id) if is_pri else String(WeaponSpecs.STATS[holstered_id].title).get_slice(" ", 0)
			_lbl_gun_name.text = "[%s] %s  ·  备: %s" % [key_lbl, WeaponSpecs.get_gun_title(_weapon).get_slice(" ", 0), holstered_name]
		else:
			var slot := WeaponSpecs.GUN_ORDER.find(_weapon) + 1
			_lbl_gun_name.text = "%s   %s" % [player.keybinds.get_short_label("weapon_%d" % slot), WeaponSpecs.get_gun_title(_weapon)]

	var reload := roundi(player.reload_timer * 10.0) if player.reload_timer > 0.0 else -1
	var ammo := player.get_current_ammo()
	var inf_ammo := cs.overdrive > 0.0 and WeaponSpecs.has_death_knell(_weapon)
	var max_ammo := player.get_current_max_ammo()
	if reload != _reload or ammo != _ammo or inf_ammo != _inf_ammo:
		var low_thresh := 1 if max_ammo <= 5 else 3
		var tint := HudStyles.ACCENT_GOLD if (reload >= 0 or inf_ammo) else (HudStyles.TEXT_PRIMARY if ammo > low_thresh else HudStyles.ACCENT_CRIMSON)
		_lbl_ammo.add_theme_color_override("font_color", tint)
		_reload = reload
		_ammo = ammo
		_inf_ammo = inf_ammo
		if reload >= 0 and WeaponSpecs.get_gun_stats(_weapon).has("shell_time"):
			_lbl_ammo.text = "%d/%d  %.1fs" % [ammo, max_ammo, reload * 0.1]
		elif reload >= 0:
			_lbl_ammo.text = "RELOAD %.1fs" % (reload * 0.1)
		elif inf_ammo:
			_lbl_ammo.text = "∞ / %d" % max_ammo
		else:
			_lbl_ammo.text = "%d / %d" % [ammo, max_ammo]
		_reload_bar_bg.visible = reload >= 0
	if reload >= 0:
		var prog := 1.0 - player.reload_timer / maxf(0.01, player.reload_duration)
		_reload_bar_fill.size.x = 166.0 * clampf(prog, 0.0, 1.0)
	var melee_active := (player.active_weapon == "blade") or (player.combat != "NONE" and WeaponSpecs.is_gun_butt(player.selected_melee))
	_card_rifle.modulate.a = 1.0 if player.active_weapon == "rifle" else 0.76
	_card_blade.modulate.a = 1.0 if melee_active else 0.72
	if _melee_id != player.selected_melee and _lbl_blade_name:
		_melee_id = player.selected_melee
		_lbl_blade_name.text = WeaponSpecs.get_melee_short_name(_melee_id)
		var is_butt := WeaponSpecs.is_gun_butt(_melee_id)
		_lbl_blade_name.add_theme_color_override("font_color", HudStyles.TEXT_SOFT if is_butt else HudStyles.TEXT_PRIMARY)

func setup(parent: Control) -> void:
	var br := HBoxContainer.new()
	br.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br.offset_left = -390
	br.offset_top = -92
	br.offset_right = -22
	br.offset_bottom = -20
	br.alignment = BoxContainer.ALIGNMENT_END
	br.add_theme_constant_override("separation", 8)
	br.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(br)

	_card_rifle = PanelContainer.new()
	_card_rifle.custom_minimum_size = Vector2(212, 66)
	_card_rifle.add_theme_stylebox_override("panel", HudStyles.make_pill_style(HudStyles.GLASS_BG, HudStyles.GLASS_BORDER, 8, 12, 8))
	var r_row := HBoxContainer.new()
	r_row.add_theme_constant_override("separation", 10)
	_card_rifle.add_child(r_row)

	var rvb := VBoxContainer.new()
	rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rvb.add_theme_constant_override("separation", 1)
	_lbl_gun_name = HudStyles.make_label("3  M4  突击步枪", 11, HudStyles.TEXT_SOFT)
	_lbl_ammo = HudStyles.make_label("35 / 35", 24, HudStyles.TEXT_PRIMARY)
	rvb.add_child(_lbl_gun_name)
	rvb.add_child(_lbl_ammo)

	_reload_bar_bg = ColorRect.new()
	_reload_bar_bg.custom_minimum_size = Vector2(166, 2)
	_reload_bar_bg.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_reload_bar_bg.color = Color(1.0, 1.0, 1.0, 0.16)
	_reload_bar_bg.visible = false
	_reload_bar_fill = ColorRect.new()
	_reload_bar_fill.size = Vector2(0, 2)
	_reload_bar_fill.color = HudStyles.ACCENT_GOLD
	_reload_bar_bg.add_child(_reload_bar_fill)
	rvb.add_child(_reload_bar_bg)
	r_row.add_child(rvb)
	r_row.add_child(HudStyles.make_bar(3, 44, HudStyles.ACCENT_CRIMSON))
	br.add_child(_card_rifle)

	_card_blade = PanelContainer.new()
	_card_blade.custom_minimum_size = Vector2(88, 66)
	_card_blade.add_theme_stylebox_override("panel", HudStyles.make_pill_style(HudStyles.GLASS_BG, HudStyles.GLASS_BORDER, 8, 10, 8))
	var b_row := HBoxContainer.new()
	b_row.add_theme_constant_override("separation", 8)
	_card_blade.add_child(b_row)

	var bvb := VBoxContainer.new()
	bvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bvb.alignment = BoxContainer.ALIGNMENT_CENTER
	bvb.add_theme_constant_override("separation", 2)
	_lbl_blade_key = HudStyles.make_label("[E]", 11, HudStyles.ACCENT_GOLD)
	bvb.add_child(_lbl_blade_key)
	_lbl_blade_name = HudStyles.make_label(WeaponSpecs.get_melee_short_name(WeaponSpecs.DEFAULT_MELEE), 12, HudStyles.TEXT_PRIMARY)
	bvb.add_child(_lbl_blade_name)
	b_row.add_child(bvb)
	b_row.add_child(HudStyles.make_bar(3, 44, HudStyles.ACCENT_GOLD))
	br.add_child(_card_blade)
