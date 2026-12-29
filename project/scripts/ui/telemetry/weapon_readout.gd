extends RefCounted

var _weapon := ""
var _boost := -1
var _ammo := -1
var _reload := -1
var _lbl_ammo: Label
var _lbl_gun_name: Label
var _lbl_blade_key: Label
var _reload_bar_bg: ColorRect
var _reload_bar_fill: ColorRect
var _card_rifle: PanelContainer
var _card_blade: PanelContainer

func refresh_keybinds(keybinds: KeybindManager) -> void:
	_weapon = ""
	if _lbl_blade_key:
		_lbl_blade_key.text = "[%s]" % keybinds.get_short_label("melee")

func update(player: PlayerController) -> void:
	var boost := roundi(player.combat_sys.overdrive*10.0) if player.combat_sys.overdrive>0.0 else -1
	if _weapon != player.selected_gun or _boost != boost:
		_weapon = player.selected_gun
		_boost = boost
		var slot := WeaponSpecs.GUN_ORDER.find(_weapon)+1
		_lbl_gun_name.text = ("暮钟  ·  连射 %.1fs" % (boost*0.1)) if boost>=0 else ("%s   %s" % [player.keybinds.get_short_label("weapon_%d" % slot),WeaponSpecs.get_gun_title(_weapon)])
	var reload := roundi(player.reload_timer*10.0) if player.reload_timer>0.0 else -1
	var ammo := player.get_current_ammo()
	if reload != _reload or ammo != _ammo:
		if (reload>=0) != (_reload>=0) or (ammo>3) != (_ammo>3) or _ammo<0:
			var tint := HudStyles.ACCENT_GOLD if reload>=0 else (HudStyles.TEXT_PRIMARY if ammo>3 else HudStyles.ACCENT_CRIMSON)
			_lbl_ammo.add_theme_color_override("font_color",tint)
		_reload = reload
		_ammo = ammo
		_lbl_ammo.text = ("RELOAD %.1fs" % (reload*0.1)) if reload>=0 else ("%d / ∞" % ammo)
		_reload_bar_bg.visible = reload>=0
	if reload>=0:
		var prog := 1.0-player.reload_timer/maxf(0.01,player.reload_duration)
		_reload_bar_fill.size.x = 142.0*clampf(prog,0.0,1.0)
	_card_rifle.modulate.a = 1.0 if player.active_weapon == "rifle" else 0.76
	_card_blade.modulate.a = 1.0 if player.active_weapon == "blade" else 0.76

func setup(parent: Control) -> void:
	var br := HBoxContainer.new()
	br.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br.offset_left = -360
	br.offset_top = -92
	br.offset_right = -22
	br.offset_bottom = -20
	br.alignment = BoxContainer.ALIGNMENT_END
	br.add_theme_constant_override("separation", 8)
	br.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(br)

	_card_rifle = PanelContainer.new()
	_card_rifle.custom_minimum_size = Vector2(182, 66)
	_card_rifle.add_theme_stylebox_override("panel", HudStyles.make_pill_style(HudStyles.GLASS_BG, HudStyles.GLASS_BORDER, 8, 12, 8))
	var r_row := HBoxContainer.new()
	r_row.add_theme_constant_override("separation", 10)
	_card_rifle.add_child(r_row)

	var rvb := VBoxContainer.new()
	rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rvb.add_theme_constant_override("separation", 1)
	_lbl_gun_name = HudStyles.make_label("1  MK-18 CARBINE", 11, HudStyles.TEXT_SOFT)
	_lbl_ammo = HudStyles.make_label("30 / ∞", 24, HudStyles.TEXT_PRIMARY)
	rvb.add_child(_lbl_gun_name)
	rvb.add_child(_lbl_ammo)

	_reload_bar_bg = ColorRect.new()
	_reload_bar_bg.custom_minimum_size = Vector2(142, 2)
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
	bvb.add_child(HudStyles.make_label("KATANA", 12, HudStyles.TEXT_PRIMARY))
	b_row.add_child(bvb)
	b_row.add_child(HudStyles.make_bar(3, 44, HudStyles.ACCENT_GOLD))
	br.add_child(_card_blade)
