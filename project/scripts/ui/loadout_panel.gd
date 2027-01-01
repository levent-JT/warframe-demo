class_name LoadoutPanel
extends VBoxContainer

# 10-Slot Custom Loadout Editor (embedded inside StartOverlay):
# Configures per-slot: Custom Name, Hero (9), Mobility & Health (0.6..1.2 -> 175..25 HP + 100 Shield),
# Primary Weapon + Primary Skin + 1x Optic, Secondary Weapon + Secondary Skin, with Save & Equip.

signal back_requested()
signal preview_changed(hero_id: String, gun_id: String, gun_skin: String, optic_1x: String)
signal loadout_saved(slot_idx: int, slot_data: Dictionary)
signal loadout_equipped(slot_idx: int, slot_data: Dictionary)

const Roster = preload("res://scripts/characters/roster.gd")
const Skins = preload("res://scripts/weapons/definitions/weapon_skins.gd")

var _manager: LoadoutManager
var _edit_index: int = 0
var _draft: Dictionary = {}
var _dirty: bool = false
var _preview_secondary: bool = false

var _slot_btns: Array[Button] = []
var _hero_btns: Dictionary = {}
var _primary_btns: Dictionary = {}
var _secondary_btns: Dictionary = {}
var _optic_btns: Dictionary = {}

var _status_lbl: Label
var _name_edit: LineEdit
var _mob_lbl: Label
var _mob_slider: HSlider
var _pri_stats_lbl: Label
var _pri_skin_btn: Button
var _optic_box: VBoxContainer
var _sec_stats_lbl: Label
var _sec_skin_btn: Button

func setup(manager: LoadoutManager) -> void:
	_manager = manager
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)

	# Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	add_child(hdr)
	var btn_back := HudStyles.make_menu_button(hdr, "‹ 返回", 30, 13)
	btn_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn_back.custom_minimum_size.x = 76
	btn_back.pressed.connect(back_requested.emit)
	var title := HudStyles.make_label("自定义配装  (10 槽位)", 17, Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	_status_lbl = HudStyles.make_label("已保存", 12, HudStyles.MENU_ICE, HORIZONTAL_ALIGNMENT_RIGHT)
	hdr.add_child(_status_lbl)

	# 10 Saved Loadout Slot Selector (2x5)
	var slot_grid := GridContainer.new()
	slot_grid.columns = 5
	slot_grid.add_theme_constant_override("h_separation", 5)
	slot_grid.add_theme_constant_override("v_separation", 4)
	add_child(slot_grid)
	for i: int in LoadoutManager.MAX_SLOTS:
		var sb := HudStyles.make_menu_button(slot_grid, "%02d" % (i + 1), 28, 12)
		sb.pressed.connect(_select_slot.bind(i))
		_slot_btns.append(sb)

	# Scrollable Editor Body
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 7)
	scroll.add_child(body)

	# Slot Name Row
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	body.add_child(name_row)
	name_row.add_child(HudStyles.make_label("方案名称", 12, HudStyles.MENU_PALE))
	_name_edit = LineEdit.new()
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.max_length = 18
	_name_edit.add_theme_font_size_override("font_size", 13)
	_name_edit.add_theme_stylebox_override("normal", HudStyles.make_button_style(Color("162131"), 5, Color("384b5f"), 8, 4))
	_name_edit.add_theme_stylebox_override("focus", HudStyles.make_button_style(Color("192a3d"), 5, HudStyles.MENU_ICE, 8, 4))
	_name_edit.add_theme_color_override("font_color", Color.WHITE)
	_name_edit.text_changed.connect(func(txt: String):
		_draft["name"] = txt
		_mark_dirty()
	)
	name_row.add_child(_name_edit)

	# 1. Hero Selector (3x3)
	body.add_child(HudStyles.make_label("① 出战角色", 12, HudStyles.MENU_ICE))
	var hero_grid := GridContainer.new()
	hero_grid.columns = 3
	hero_grid.add_theme_constant_override("h_separation", 6)
	hero_grid.add_theme_constant_override("v_separation", 4)
	body.add_child(hero_grid)
	for hid: String in Roster.NAMES.keys():
		var hb := HudStyles.make_menu_button(hero_grid, String(Roster.NAMES[hid]), 28, 12)
		hb.pressed.connect(_pick_hero.bind(hid))
		_hero_btns[hid] = hb

	# 2. Mobility & Health Attribute Slider
	body.add_child(HudStyles.make_label("② 角色属性 · 机动性与生命值", 12, HudStyles.MENU_ICE))
	_mob_lbl = HudStyles.make_label("", 12, HudStyles.MENU_GOLD)
	body.add_child(_mob_lbl)
	_mob_slider = HSlider.new()
	_mob_slider.min_value = ParkourConfig.MOBILITY_MIN
	_mob_slider.max_value = ParkourConfig.MOBILITY_MAX
	_mob_slider.step = ParkourConfig.MOBILITY_STEP
	_mob_slider.value = ParkourConfig.DEFAULT_MOBILITY
	_mob_slider.value_changed.connect(_on_mobility_changed)
	body.add_child(_mob_slider)

	# 3. Primary Weapon + Skin + Optional 1x Optic
	var primary_list := LoadoutManager.primary_weapons()
	body.add_child(HudStyles.make_label("③ 主武器 (%d 款)" % primary_list.size(), 12, HudStyles.MENU_ICE))
	var pri_grid := GridContainer.new()
	pri_grid.columns = 3
	pri_grid.add_theme_constant_override("h_separation", 6)
	pri_grid.add_theme_constant_override("v_separation", 4)
	body.add_child(pri_grid)
	for gid: String in primary_list:
		var short_name := String(WeaponSpecs.STATS[gid].title).get_slice(" ", 0)
		var pb := HudStyles.make_menu_button(pri_grid, short_name, 28, 12)
		pb.pressed.connect(_pick_primary.bind(gid))
		_primary_btns[gid] = pb

	_pri_stats_lbl = HudStyles.make_label("", 11, HudStyles.MENU_PALE)
	_pri_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_pri_stats_lbl)

	var pri_skin_row := HBoxContainer.new()
	pri_skin_row.add_theme_constant_override("separation", 6)
	body.add_child(pri_skin_row)
	pri_skin_row.add_child(HudStyles.make_label("主武器皮肤", 12, HudStyles.MENU_PALE))
	_pri_skin_btn = HudStyles.make_menu_button(pri_skin_row, "默认涂装", 28, 12)
	_pri_skin_btn.pressed.connect(_cycle_primary_skin)

	_optic_box = VBoxContainer.new()
	_optic_box.add_theme_constant_override("separation", 4)
	body.add_child(_optic_box)
	_optic_box.add_child(HudStyles.make_label("主武器一倍镜 (三角洲 1×)", 11, HudStyles.MENU_PALE))
	var optic_row := HBoxContainer.new()
	optic_row.add_theme_constant_override("separation", 5)
	_optic_box.add_child(optic_row)
	for oid: String in Skins.OPTICS_1X:
		var ob := HudStyles.make_menu_button(optic_row, String(Skins.OPTIC_1X_NAMES[oid]), 26, 11)
		ob.pressed.connect(_pick_optic.bind(oid))
		_optic_btns[oid] = ob

	# 4. Secondary Weapon (Pistols + Melee Weapons in one shared slot!)
	var sec_list := LoadoutManager.secondary_weapons()
	body.add_child(HudStyles.make_label("④ 副武器 · 手枪 / 近战二选一 (%d 款)" % sec_list.size(), 12, HudStyles.MENU_ICE))
	var sec_grid := GridContainer.new()
	sec_grid.columns = 2
	sec_grid.add_theme_constant_override("h_separation", 6)
	sec_grid.add_theme_constant_override("v_separation", 4)
	body.add_child(sec_grid)
	for gid: String in sec_list:
		var lbl := (WeaponSpecs.get_melee_short_name(gid) + " [近战]") if WeaponSpecs.is_melee_weapon(gid) else LoadoutManager.secondary_short_name(gid)
		var sb2 := HudStyles.make_menu_button(sec_grid, lbl, 28, 12)
		sb2.pressed.connect(_pick_secondary.bind(gid))
		_secondary_btns[gid] = sb2

	_sec_stats_lbl = HudStyles.make_label("", 11, HudStyles.MENU_PALE)
	_sec_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_sec_stats_lbl)

	var sec_skin_row := HBoxContainer.new()
	sec_skin_row.add_theme_constant_override("separation", 6)
	body.add_child(sec_skin_row)
	sec_skin_row.add_child(HudStyles.make_label("副武器皮肤", 12, HudStyles.MENU_PALE))
	_sec_skin_btn = HudStyles.make_menu_button(sec_skin_row, "默认涂装", 28, 12)
	_sec_skin_btn.pressed.connect(_cycle_secondary_skin)

	# Fixed Bottom Save / Equip Bar
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	add_child(foot)
	var btn_save_equip := HudStyles.make_menu_button(foot, "保存并设为出战", 38, 14)
	btn_save_equip.size_flags_stretch_ratio = 1.4
	HudStyles.style_primary_cta(btn_save_equip, 5)
	btn_save_equip.pressed.connect(_save_and_equip)

	var btn_save_only := HudStyles.make_menu_button(foot, "仅保存槽位", 38, 13)
	btn_save_only.pressed.connect(_save_only)

	open_slot(_manager.active_index if _manager != null else 0)

func open_slot(idx: int) -> void:
	if _manager == null:
		return
	_edit_index = clampi(idx, 0, LoadoutManager.MAX_SLOTS - 1)
	_draft = _manager.get_slot(_edit_index)
	_dirty = false
	_preview_secondary = false
	_sync_ui()
	_emit_preview()

func set_preview_weapon_slot(show_secondary: bool) -> void:
	_preview_secondary = show_secondary
	_emit_preview()

func _select_slot(idx: int) -> void:
	open_slot(idx)

func _pick_hero(hid: String) -> void:
	_draft["hero"] = hid
	_mark_dirty()
	_sync_ui()
	_emit_preview()

func _on_mobility_changed(v: float) -> void:
	var snapped_v := ParkourConfig.snap_mobility(v)
	if absf(float(_draft.get("mobility", ParkourConfig.DEFAULT_MOBILITY)) - snapped_v) < 0.001:
		return
	_draft["mobility"] = snapped_v
	_mark_dirty()
	_sync_mobility_label()

func _pick_primary(gid: String) -> void:
	if gid != _draft.get("primary", ""):
		_draft["primary_skin"] = Skins.initial_skin_for_weapon(gid)
	_draft["primary"] = gid
	_preview_secondary = false
	_mark_dirty()
	_sync_ui()
	_emit_preview()

func _cycle_primary_skin() -> void:
	var gid := String(_draft.get("primary", WeaponSpecs.DEFAULT_GUN))
	var list := Skins.get_skins_for_weapon(gid)
	var cur := String(_draft.get("primary_skin", ""))
	var idx := 0
	for i: int in list.size():
		if String(list[i].id) == cur:
			idx = i
			break
	var next_skin := String(list[(idx + 1) % list.size()].id)
	_draft["primary_skin"] = next_skin
	_preview_secondary = false
	if list.size() > 1:
		_mark_dirty()
	_sync_ui()
	_emit_preview()

func _pick_optic(oid: String) -> void:
	_draft["optic_1x"] = oid
	_mark_dirty()
	_sync_ui()
	_emit_preview()

func _pick_secondary(gid: String) -> void:
	if gid != _draft.get("secondary",""):
		_draft["secondary_skin"] = Skins.initial_skin_for_weapon(gid)
	_draft["secondary"] = gid
	_preview_secondary = true
	_mark_dirty()
	_sync_ui()
	_emit_preview()

func _cycle_secondary_skin() -> void:
	var gid := String(_draft.get("secondary", WeaponSpecs.DEFAULT_SECONDARY))
	var list := Skins.get_skins_for_weapon(gid)
	var cur := String(_draft.get("secondary_skin", ""))
	var idx := 0
	for i: int in list.size():
		if String(list[i].id) == cur:
			idx = i
			break
	var next_skin := String(list[(idx + 1) % list.size()].id)
	_draft["secondary_skin"] = next_skin
	_preview_secondary = true
	if list.size() > 1:
		_mark_dirty()
	_sync_ui()
	_emit_preview()

func _save_only() -> void:
	if _manager == null:
		return
	var saved := _manager.save_slot(_edit_index, _draft)
	_draft = saved
	_dirty = false
	_status_lbl.text = "已保存 · 槽位 %02d" % (_edit_index + 1)
	_status_lbl.add_theme_color_override("font_color", HudStyles.MENU_MINT)
	_sync_ui()
	loadout_saved.emit(_edit_index, saved)

func _save_and_equip() -> void:
	if _manager == null:
		return
	var saved := _manager.save_slot(_edit_index, _draft)
	_manager.set_active(_edit_index)
	_draft = saved
	_dirty = false
	_status_lbl.text = "已保存并出战 · %02d" % (_edit_index + 1)
	_status_lbl.add_theme_color_override("font_color", HudStyles.MENU_MINT)
	_sync_ui()
	loadout_saved.emit(_edit_index, saved)
	loadout_equipped.emit(_edit_index, saved)

func _mark_dirty() -> void:
	_dirty = true
	_status_lbl.text = "有未保存修改"
	_status_lbl.add_theme_color_override("font_color", HudStyles.MENU_GOLD)

func _emit_preview() -> void:
	var default_hero := String(Roster.NAMES.keys()[0])
	var hero_id := String(_draft.get("hero", default_hero))
	var gun_id := String(_draft.get("secondary", WeaponSpecs.DEFAULT_SECONDARY)) if _preview_secondary else String(_draft.get("primary", WeaponSpecs.DEFAULT_GUN))
	var skin_id := String(_draft.get("secondary_skin", Skins.DEFAULT_WEAPON_SKIN)) if _preview_secondary else String(_draft.get("primary_skin", Skins.DEFAULT_WEAPON_SKIN))
	var optic_id := String(_draft.get("optic_1x", Skins.DEFAULT_OPTIC_1X))
	preview_changed.emit(hero_id, gun_id, skin_id, optic_id)

func _sync_mobility_label() -> void:
	var mob := float(_draft.get("mobility", ParkourConfig.DEFAULT_MOBILITY))
	var hp := LoadoutManager.health_for_mobility(mob)
	_mob_lbl.text = "机动 %.1f×   ·   生命 %d + 护盾 100  (总 %d EHP)" % [mob, hp, hp + 100]

func _sync_ui() -> void:
	if _draft.is_empty():
		return
	for i: int in _slot_btns.size():
		var is_active := _manager != null and i == _manager.active_index
		var is_editing := i == _edit_index
		_slot_btns[i].text = ("★%02d" % (i + 1)) if is_active else ("%02d" % (i + 1))
		HudStyles.style_menu_button(_slot_btns[i], is_editing, is_active and not is_editing, 8)

	var nm := String(_draft.get("name", ""))
	if _name_edit.text != nm:
		_name_edit.text = nm

	var cur_hero := String(_draft.get("hero", Roster.NAMES.keys()[0]))
	for hid: String in _hero_btns.keys():
		HudStyles.style_menu_button(_hero_btns[hid] as Button, hid == cur_hero, false, 8)

	var mob := float(_draft.get("mobility", ParkourConfig.DEFAULT_MOBILITY))
	_mob_slider.set_value_no_signal(mob)
	_sync_mobility_label()

	var pri := String(_draft.get("primary", WeaponSpecs.DEFAULT_GUN))
	for gid: String in _primary_btns.keys():
		HudStyles.style_menu_button(_primary_btns[gid] as Button, gid == pri, false, 8)
	_pri_stats_lbl.text = _format_weapon_stats(pri)
	var pri_skin := String(_draft.get("primary_skin", Skins.DEFAULT_WEAPON_SKIN))
	var pri_skins := Skins.get_skins_for_weapon(pri)
	_pri_skin_btn.text = "%s%s" % [Skins.get_weapon_skin_name(pri, pri_skin), ("  (%d款 · 点击切换)" % pri_skins.size()) if pri_skins.size() > 1 else ""]
	HudStyles.style_menu_button(_pri_skin_btn, pri_skins.size() > 1, false, 8)

	var show_optic := Skins.uses_optic_1x(pri)
	_optic_box.visible = show_optic
	var cur_optic := String(_draft.get("optic_1x", Skins.DEFAULT_OPTIC_1X))
	for oid: String in _optic_btns.keys():
		HudStyles.style_menu_button(_optic_btns[oid] as Button, oid == cur_optic, false, 8)

	var sec := String(_draft.get("secondary", WeaponSpecs.DEFAULT_SECONDARY))
	for gid: String in _secondary_btns.keys():
		HudStyles.style_menu_button(_secondary_btns[gid] as Button, gid == sec, false, 8)
	var sec_skin := String(_draft.get("secondary_skin", Skins.DEFAULT_WEAPON_SKIN))
	if WeaponSpecs.is_melee_weapon(sec):
		var ms := WeaponSpecs.get_melee_stats(sec)
		var title := String(Skins.get_skin_descriptor(sec, sec_skin).get("title_override", ""))
		_sec_stats_lbl.text = "%s · 连击 %d/%d/%d · 范围 %.2f m\n首击 %.0f ms · 旋风 %d · 空击 %d · 飞扑 %d · 下砸 %d" % [
			title if title != "" else ms.title, int(ms.damage_1), int(ms.damage_2), int(ms.damage_3), float(ms.reach),
			ms.dur_1*ms.get("hit_phase",.22)*1000., int(ms.damage_spin), int(ms.damage_air), int(ms.damage_wall), int(ms.damage_slam)
		]
	else:
		_sec_stats_lbl.text = _format_weapon_stats(sec) + "\n未携近战：按 E 改用枪托近战 (50伤 · 0.5×范围 · 2.0×僵直 · 短空移)"
	var sec_skins := Skins.get_skins_for_weapon(sec)
	_sec_skin_btn.text = "%s%s" % [Skins.get_weapon_skin_name(sec, sec_skin), ("  (%d款 · 点击切换)" % sec_skins.size()) if sec_skins.size() > 1 else ""]
	HudStyles.style_menu_button(_sec_skin_btn, sec_skins.size() > 1, false, 8)

	if not _dirty:
		var is_active := _manager != null and _edit_index == _manager.active_index
		_status_lbl.text = "当前出战" if is_active else "已保存"
		_status_lbl.add_theme_color_override("font_color", HudStyles.MENU_ICE if is_active else HudStyles.MENU_PALE)

func _format_weapon_stats(gid: String) -> String:
	if not WeaponSpecs.STATS.has(gid):
		return ""
	var st := WeaponSpecs.get_gun_stats(gid)
	if st.has("beam_duration"):
		return "蓄力 %.1fs · 每秒 %d 次 × %d 伤 · 末段 %d\n每匣 %d 次 · 间隔 %.2fs · 换弹 %.1f / %.1fs" % [
			st.beam_duration, st.beam_hz, st.beam_damage, st.damage, int(st.mag / st.ammo_cost),
			60.0 / float(st.rpm), st.tactical_reload, st.reload]
	if int(st.pellets) > 1:
		var rate := "不限射速" if st.get("uncapped", false) else "%.0f 发/秒" % (float(st.rpm) / 60.0)
		var reload_text: String
		if st.has("shell_time"):
			reload_text = "准备 %.1fs + %.1fs/颗" % [st.reload_start, st.shell_time]
		else:
			reload_text = "换弹 %.1fs" % st.reload
		var curve := ""
		if st.has("falloff_steps"):
			for threshold: Vector2 in st.falloff_steps:
				curve += " · %.0f m 起 %.0f" % [threshold.x, float(st.damage) * threshold.y]
		else:
			curve = " · %.0f m 内满伤，%.0f m 降至 %.0f" % [st.falloff_start, st.falloff_end,
				float(st.damage) * WeaponSpecs.falloff_multiplier(st, st.falloff_end)]
		return "%s · 弹匣 %d · %s\n每发 %d 颗 × %.0f 伤害%s" % [rate, st.mag, reload_text, st.pellets, st.damage, curve]
	var end_m := float(st.get("falloff_end", 0.0))
	var retained := WeaponSpecs.falloff_multiplier(st, end_m)
	var range_text := "\n全距离满伤"
	if retained < 1.0:
		range_text = "\n%s m 内满伤，至 %s m 线性衰减，之后保留 %s%%" % [
			String.num(float(st.falloff_start), 2), String.num(end_m, 2), String.num(retained * 100.0, 2)
		]
	var rpm_f: float = float(st.get("effective_rpm", st.get("rpm", 600.0)))
	var extra := ""
	if WeaponSpecs.is_bolt_action(gid):
		extra = " · 拉栓 0.5s · 3.0×镜"
	elif WeaponSpecs.is_scoped(gid):
		extra = " · %.1f×镜" % float(st.get("zoom_mult", 3.0))
	elif WeaponSpecs.is_bow(gid):
		return "伤害 50–300 (拉弓 2.5s 每 0.5s +50) · 箭袋 %d · 换弹 %.1fs" % [int(st.mag), float(st.reload)] + range_text
	elif WeaponSpecs.is_smart_aim(gid):
		extra = " · %.0f m 视野自瞄" % WeaponSpecs.smart_range(gid)
	elif st.has("burst"):
		extra = " · %d 连发" % st.burst
		if WeaponSpecs.has_recoil(gid):
			extra += "(带后坐力)"
	return "伤害 %d · %.0f RPM · 弹匣 %d · 换弹 %.1fs%s" % [int(st.damage), rpm_f, int(st.mag), float(st.reload), extra] + range_text
