class_name StartOverlay
extends ColorRect

# Clean 4-Option Opening Hub ("离线模式" / "配装" / "配置" / "在线模式")
# Composes OfflineMapPanel + LoadoutPanel + Live 3D Showcase Stage using shared HudStyles & Roster.

signal resume_requested()
signal open_settings_requested()
signal launch(id: int)
signal join_room(address: String, port: int)
signal cancel_join()
var online_panel := preload("res://scripts/ui/online_panel.gd").new()
signal loadout_preview(slot: Dictionary, secondary: bool)
signal loadout_saved(slot_idx: int, slot_data: Dictionary)
signal loadout_equipped(slot_idx: int, slot_data: Dictionary)
signal preview_turn(radians: float)
signal preview_zoom(amount: float)
signal preview_reset()

const Roster = preload("res://scripts/characters/roster.gd")
const LoadoutEditor = preload("res://scripts/ui/loadout_panel.gd")
const OfflineMaps = preload("res://scripts/ui/offline_map_panel.gd")

var studio := true
var spinning := false
var _page: String = "home" # "home" | "offline" | "loadout"
var _loadouts: LoadoutManager
var _drag := false
var _previewing_secondary := false

var _display: Control
var _backdrop: Button
var _rotate: Button
var _title: Label
var _number: Label
var _subtitle: Label
var _btn_prev_pri: Button
var _btn_prev_sec: Button
var _weapon_label: Label

var _page_home: VBoxContainer
var _offline_panel: OfflineMaps
var _loadout_panel: LoadoutEditor

var _home_mode_lbl: Label
var _btn_resume_match: Button
var _home_loadout_title: Label
var _home_loadout_detail: Label
var _keys: Label

func setup(loadout_mgr: LoadoutManager = null) -> void:
	_loadouts = loadout_mgr if loadout_mgr != null else LoadoutManager.new()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	color = Color(0.01, 0.025, 0.05, 0.07)

	var side := PanelContainer.new()
	side.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	side.offset_right = 522
	side.add_theme_stylebox_override("panel", HudStyles.make_pill_style(Color("0c1421f4"), Color("304150"), 0, 28, 18))
	add_child(side)

	var root_box := VBoxContainer.new()
	root_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_theme_constant_override("separation", 8)
	side.add_child(root_box)
	root_box.add_child(HudStyles.make_label("W A R G A M E       /       P A R K O U R", 13, HudStyles.MENU_ICE))

	_build_home_page(root_box)
	_build_offline_page(root_box)
	root_box.add_child(online_panel)
	online_panel.setup()
	online_panel.requested.connect(join_room.emit)
	online_panel.back.connect(func(): show_page("home"))
	_build_loadout_page(root_box)
	_build_showcase_stage()

	show_page("home")
	refresh(1, null)

func _build_home_page(parent: VBoxContainer) -> void:
	_page_home = VBoxContainer.new()
	_page_home.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_home.alignment = BoxContainer.ALIGNMENT_CENTER
	_page_home.add_theme_constant_override("separation", 12)
	parent.add_child(_page_home)

	_home_mode_lbl = HudStyles.make_label("主菜单", 32, Color.WHITE)
	_page_home.add_child(_home_mode_lbl)

	_btn_resume_match = HudStyles.make_menu_button(_page_home, "继续当前对局   [Esc]", 46, 16)
	HudStyles.style_button(_btn_resume_match, Color("29a675"), Color("34c48b"), Color("1e855c"), Color.WHITE, 6)
	_btn_resume_match.visible = false
	_btn_resume_match.pressed.connect(resume_requested.emit)

	var summary := PanelContainer.new()
	summary.add_theme_stylebox_override("panel", HudStyles.make_pill_style(Color("132031f0"), Color("365066"), 6, 14, 10))
	_page_home.add_child(summary)
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 3)
	summary.add_child(svb)
	_home_loadout_title = HudStyles.make_label("", 14, HudStyles.MENU_ICE)
	_home_loadout_detail = HudStyles.make_label("", 12, HudStyles.MENU_PALE)
	svb.add_child(_home_loadout_title)
	svb.add_child(_home_loadout_detail)

	# 4 Core Opening Hub Options
	var b_offline := HudStyles.make_menu_button(_page_home, "离线模式     ·     选择地图开始游戏", 54, 17)
	HudStyles.style_primary_cta(b_offline, 6)
	b_offline.pressed.connect(func(): show_page("offline"))

	var b_loadout := HudStyles.make_menu_button(_page_home, "配装     ·     自定义角色 / 属性 / 主副武器 (手枪·近战二选一)", 50, 15)
	b_loadout.pressed.connect(func(): show_page("loadout"))

	var b_config := HudStyles.make_menu_button(_page_home, "配置     ·     画面 / 灵敏度 / 按键 / 声音", 50, 15)
	b_config.pressed.connect(open_settings_requested.emit)

	var b_online := HudStyles.make_menu_button(_page_home, "在线模式     ·     潮汐站单挑 / 蒙德城混战", 48, 15)
	b_online.pressed.connect(func(): show_page("online"))

	_keys = HudStyles.make_label("", 12, HudStyles.MENU_PALE)
	_keys.add_theme_constant_override("line_spacing", 4)
	_page_home.add_child(_keys)

func _build_offline_page(parent: VBoxContainer) -> void:
	_offline_panel = OfflineMaps.new()
	_offline_panel.visible = false
	parent.add_child(_offline_panel)
	_offline_panel.setup()
	_offline_panel.back_requested.connect(func(): show_page("home"))
	_offline_panel.edit_loadout_requested.connect(func(): show_page("loadout"))
	_offline_panel.cycle_loadout_requested.connect(_cycle_active_loadout)
	_offline_panel.launch_requested.connect(launch.emit)
	_offline_panel.resume_requested.connect(resume_requested.emit)

func _build_loadout_page(parent: VBoxContainer) -> void:
	_loadout_panel = LoadoutEditor.new()
	_loadout_panel.visible = false
	parent.add_child(_loadout_panel)
	_loadout_panel.setup(_loadouts)
	_loadout_panel.back_requested.connect(func(): show_page("home"))
	_loadout_panel.preview_changed.connect(func(slot: Dictionary, secondary: bool):
		highlight_hero(slot.hero, slot.character_id)
		_show_preview_weapon(slot.secondary if secondary else slot.primary, slot.secondary_skin if secondary else slot.primary_skin)
		loadout_preview.emit(slot, secondary)
	)
	_loadout_panel.loadout_saved.connect(func(slot_idx: int, data: Dictionary):
		refresh_loadout_summary()
		loadout_saved.emit(slot_idx, data)
	)
	_loadout_panel.loadout_equipped.connect(func(slot_idx: int, data: Dictionary):
		refresh_loadout_summary()
		loadout_equipped.emit(slot_idx, data)
	)

func _build_showcase_stage() -> void:
	_display = Control.new()
	_display.set_anchors_preset(Control.PRESET_FULL_RECT)
	_display.offset_left = 522
	_display.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_display.gui_input.connect(_rotate_preview)
	add_child(_display)

	var guns := HBoxContainer.new()
	guns.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	guns.grow_horizontal = Control.GROW_DIRECTION_BOTH
	guns.offset_top = 22
	guns.offset_bottom = 64
	guns.add_theme_constant_override("separation", 6)
	_display.add_child(guns)

	_btn_prev_pri = HudStyles.make_menu_button(guns, "主武器", 40, 13)
	_btn_prev_pri.custom_minimum_size.x = 84
	_btn_prev_pri.pressed.connect(_toggle_preview_slot.bind(false))

	var tag := PanelContainer.new()
	tag.custom_minimum_size.x = 296
	tag.add_theme_stylebox_override("panel", HudStyles.make_pill_style(Color("101c2af4"), Color("475b6a"), 5, 10, 4))
	guns.add_child(tag)
	_weapon_label = HudStyles.make_label("", 15, HudStyles.MENU_ICE, HORIZONTAL_ALIGNMENT_CENTER)
	tag.add_child(_weapon_label)

	_btn_prev_sec = HudStyles.make_menu_button(guns, "副武器", 40, 13)
	_btn_prev_sec.custom_minimum_size.x = 92
	_btn_prev_sec.pressed.connect(_toggle_preview_slot.bind(true))

	var nameplate := VBoxContainer.new()
	nameplate.position = Vector2(42, 103)
	nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_display.add_child(nameplate)
	_number = HudStyles.make_label("", 15, HudStyles.MENU_ICE)
	_title = HudStyles.make_label("", 40, Color.WHITE)
	_subtitle = HudStyles.make_label("", 14, HudStyles.MENU_GOLD)
	for item: Label in [_number, _title, _subtitle]:
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_theme_constant_override("outline_size", 3)
		item.add_theme_color_override("font_outline_color", Color("091c2c69"))
		nameplate.add_child(item)

	var controls := HBoxContainer.new()
	controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	controls.grow_horizontal = Control.GROW_DIRECTION_BOTH
	controls.offset_top = -86
	controls.offset_bottom = -46
	controls.add_theme_constant_override("separation", 12)
	_display.add_child(controls)
	_backdrop = HudStyles.make_menu_button(controls, "切换场景", 40, 14)
	_backdrop.custom_minimum_size.x = 110
	_backdrop.pressed.connect(func(): set_studio(not studio))
	_rotate = HudStyles.make_menu_button(controls, "自动旋转", 40, 14)
	_rotate.custom_minimum_size.x = 110
	_rotate.pressed.connect(func(): set_spin(not spinning))

	var hint := HudStyles.make_label("拖动旋转    ·    滚轮缩放    ·    双击复位", 14, HudStyles.MENU_PALE)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top -= 12
	hint.offset_bottom -= 12
	hint.add_theme_constant_override("outline_size", 5)
	hint.add_theme_color_override("font_outline_color", Color("172132"))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_display.add_child(hint)

func show_page(page_name: String) -> void:
	var prev_page := _page
	_page = page_name
	online_panel.visible = page_name == "online"
	if prev_page == "online" and not online_panel.visible:
		cancel_join.emit()
		online_panel.status(false, "")
	_page_home.visible = (page_name == "home")
	_offline_panel.visible = (page_name == "offline")
	_loadout_panel.visible = (page_name == "loadout")
	if page_name == "loadout":
		_loadout_panel.open_slot(_loadouts.active_index)
	else:
		refresh_loadout_summary()
		if prev_page == "loadout":
			_preview_active_loadout()

func get_current_page() -> String:
	return _page

func _toggle_preview_slot(secondary: bool) -> void:
	_previewing_secondary = secondary
	HudStyles.style_menu_button(_btn_prev_pri, not secondary)
	HudStyles.style_menu_button(_btn_prev_sec, secondary)
	if _page == "loadout":
		_loadout_panel.set_preview_weapon_slot(secondary)
	else:
		_preview_active_loadout()

func _cycle_active_loadout(step: int) -> void:
	if _loadouts == null:
		return
	var next_idx := (_loadouts.active_index + step + LoadoutManager.MAX_SLOTS) % LoadoutManager.MAX_SLOTS
	var slot := _loadouts.set_active(next_idx)
	refresh_loadout_summary()
	_preview_active_loadout()
	loadout_equipped.emit(next_idx, slot)

func _preview_active_loadout() -> void:
	if _loadouts == null:
		return
	var slot := _loadouts.get_active()
	var gid := String(slot.secondary) if _previewing_secondary else String(slot.primary)
	highlight_hero(slot.hero, slot.character_id)
	_show_preview_weapon(gid, slot.secondary_skin if _previewing_secondary else slot.primary_skin)
	loadout_preview.emit(slot, _previewing_secondary)

func _show_preview_weapon(gid: String, skin_id := "") -> void:
	if WeaponSpecs.is_melee(gid):
		var mid := WeaponSpecs.resolve_melee_id(gid)
		var ms := WeaponSpecs.get_melee_stats(mid)
		_weapon_label.text = "副武器(近战) · %s / %.2fm" % [WeaponSpecs.get_melee_title(mid, skin_id), float(ms.reach)]
		HudStyles.style_menu_button(_btn_prev_pri, false)
		HudStyles.style_menu_button(_btn_prev_sec, true)
		return
	var info: Dictionary = WeaponSpecs.STATS.get(gid, WeaponSpecs.Standard.M4)
	var is_sec := WeaponSpecs.is_secondary(gid)
	var tag := "副武器" if is_sec else "主武器"
	_weapon_label.text = "%s  ·  %s  /  %d 发" % [tag, WeaponSpecs.get_gun_title(gid, skin_id), int(info.mag)]
	HudStyles.style_menu_button(_btn_prev_pri, not is_sec)
	HudStyles.style_menu_button(_btn_prev_sec, is_sec)

func refresh_loadout_summary() -> void:
	if _loadouts == null:
		return
	var slot := _loadouts.get_active()
	var idx := _loadouts.active_index
	var hero_name := LoadoutManager.character_name(slot)
	var hp := LoadoutManager.health_for_mobility(float(slot.mobility))
	var pri_name := String(WeaponSpecs.STATS[slot.primary].title).get_slice(" ", 0)
	var sec_id := String(slot.secondary)
	var sec_name := LoadoutManager.secondary_short_name(sec_id)
	var melee_note := "近战" if WeaponSpecs.is_melee_weapon(sec_id) else "E=枪托"
	_btn_prev_sec.text = "副·近战" if WeaponSpecs.is_melee_weapon(sec_id) else "副武器"
	_home_loadout_title.text = "当前出战 [%02d]  %s" % [idx + 1, String(slot.name)]
	_home_loadout_detail.text = "%s · 机动 %.1f× (%d血+100盾)  |  主: %s  /  副: %s (%s)" % [hero_name, float(slot.mobility), hp, pri_name, sec_name, melee_note]
	_offline_panel.set_loadout_caption("[%02d] %s  ·  %s / %s" % [idx + 1, hero_name, pri_name, sec_name])
	_subtitle.text = "%s  ·  机动 %.1f× (%d血+100盾)" % [String(slot.name), float(slot.mobility), hp]

func show_weapon(id: String, _kb: KeybindManager) -> void:
	_show_preview_weapon(id)

func set_studio(enabled: bool) -> void:
	studio = enabled
	_backdrop.text = "切换场景" if studio else "展示棚"

func set_spin(enabled: bool) -> void:
	spinning = enabled
	_rotate.text = "暂停旋转" if enabled else "自动旋转"
	HudStyles.style_menu_button(_rotate, enabled)

func show_inspection(value: bool) -> void:
	_display.visible = value
	if not value:
		_drag = false
		set_spin(false)

func _rotate_preview(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_drag = event.pressed
			if _drag: set_spin(false)
			if event.double_click: preview_reset.emit()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			preview_zoom.emit(0.18 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.18)
	elif event is InputEventMouseMotion and _drag:
		preview_turn.emit(event.relative.x * 0.009)

func refresh(id: int, round_state) -> void:
	var started: bool = round_state != null and round_state.seconds > 0
	var won: bool = round_state != null and round_state.winner >= 0
	_home_mode_lbl.text = "对局暂停" if started and not won else ("%s  获胜" % round_state.NAMES[round_state.winner] if won else "主菜单")
	_btn_resume_match.visible = started and not won
	_offline_panel.refresh_state(id, started, won)
	refresh_loadout_summary()

func highlight_hero(id: String, character_id := "default") -> void:
	var heroes := Roster.NAMES.keys()
	var ids := preload("res://scripts/characters/character_skins.gd").all_custom()
	var idx := heroes.find(id)
	_title.text = Roster.display_title(id)
	if character_id != "default":
		for i in ids.size():
			if ids[i].id == character_id and ids[i].rig == id:
				idx = heroes.size() + i
				_title.text = ids[i].name
				break
	_number.text = "NO.  %02d     /     %02d" % [maxi(1, idx + 1), heroes.size()+ids.size()]
	_number.add_theme_color_override("font_color", Roster.ACCENT.get(id, HudStyles.MENU_ICE) if character_id == "default" else HudStyles.MENU_ICE)

func refresh_keybinds(kb: KeybindManager) -> void:
	_keys.text = "%s+%s 子弹跳 · %s 翻滚 · %s 近战 · %s 视角 · %s 换肩" % [
		kb.get_binding_label("crouch_slide"), kb.get_binding_label("jump"), kb.get_binding_label("roll"),
		kb.get_binding_label("melee"), kb.get_binding_label("perspective"), kb.get_binding_label("shoulder")]
