class_name StartOverlay
extends ColorRect

# Clean 4-Option Opening Hub + Offline Mode Map Selector + Embedded 10-Slot Loadout Editor
# + Live 3D Character & Equipped Primary/Secondary Showcase Stage.

signal resume_requested()
signal open_settings_requested()
signal launch(id: int)
signal loadout_preview(hero_id: String, gun_id: String, gun_skin: String, optic_1x: String)
signal loadout_saved(slot_idx: int, slot_data: Dictionary)
signal loadout_equipped(slot_idx: int, slot_data: Dictionary)
signal preview_turn(radians: float)
signal preview_zoom(amount: float)
signal preview_reset()

const Roster = preload("res://scripts/characters/roster.gd")
const Maps = preload("res://scripts/world/circuit_maps.gd")
const LoadoutEditor = preload("res://scripts/ui/loadout_panel.gd")

const INK := Color("101722")
const ICE := Color("73ebea")
const PALE := Color("b9c9da")
const GOLD := Color("ffd45c")
const MUTED := Color("6e7d8f")

const TITLE_SUB := {
	"aha": "欢愉 · 阿哈", "firefly": "星穹铁道 · 流萤", "kafka": "星穹铁道 · 卡芙卡", "acheron": "星穹铁道 · 黄泉",
	"keqing": "原神 · 刻晴", "nahida": "原神 · 纳西妲", "furina": "原神 · 芙宁娜", "raiden": "原神 · 雷电将军", "hutao": "原神 · 胡桃",
}

var studio := true
var spinning := false
var _page: String = "home" # "home" | "offline" | "loadout"
var _loadouts: LoadoutManager
var _drag := false

var _display: Control
var _backdrop: Button
var _rotate: Button
var _title: Label
var _number: Label
var _subtitle: Label
var _btn_prev_pri: Button
var _btn_prev_sec: Button
var _weapon_label: Label

# Left sidebar page containers
var _page_home: VBoxContainer
var _page_offline: VBoxContainer
var _loadout_panel: LoadoutEditor

# Home page widgets
var _home_mode_lbl: Label
var _btn_resume_match: Button
var _home_loadout_title: Label
var _home_loadout_detail: Label
var _keys: Label

# Offline map select widgets
var _offline_loadout_lbl: Label
var _tip: Label
var _play: Button
var _buttons: Array[Button] = []

var _selected := 1
var _current := 1
var _started := false
var _won := false
var _previewing_secondary := false

func setup(loadout_mgr: LoadoutManager = null) -> void:
	_loadouts = loadout_mgr if loadout_mgr != null else LoadoutManager.new()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	color = Color(0.01, 0.025, 0.05, 0.07)

	# Left Command Glass Panel (522px)
	var side := PanelContainer.new()
	side.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	side.offset_right = 522
	side.add_theme_stylebox_override("panel", HudStyles.make_pill_style(Color("0c1421f4"), Color("304150"), 0, 28, 18))
	add_child(side)

	var root_box := VBoxContainer.new()
	root_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_theme_constant_override("separation", 8)
	side.add_child(root_box)

	root_box.add_child(HudStyles.make_label("W A R G A M E       /       P A R K O U R", 13, ICE))

	_build_home_page(root_box)
	_build_offline_page(root_box)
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

	# Mid-match quick resume button (shown only when paused inside an active match)
	_btn_resume_match = _button(_page_home, "继续当前对局   [Esc]", 46, 16)
	HudStyles.style_button(_btn_resume_match, Color("29a675"), Color("34c48b"), Color("1e855c"), Color.WHITE, 6)
	_btn_resume_match.visible = false
	_btn_resume_match.pressed.connect(resume_requested.emit)

	# Active Loadout Summary Pill
	var summary := PanelContainer.new()
	summary.add_theme_stylebox_override("panel", HudStyles.make_pill_style(Color("132031f0"), Color("365066"), 6, 14, 10))
	_page_home.add_child(summary)
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 3)
	summary.add_child(svb)
	_home_loadout_title = HudStyles.make_label("", 14, ICE)
	_home_loadout_detail = HudStyles.make_label("", 12, PALE)
	svb.add_child(_home_loadout_title)
	svb.add_child(_home_loadout_detail)

	# 4 Core Navigation Options: 离线模式 | 在线模式 | 配装 | 配置
	var b_offline := _button(_page_home, "离线模式     ·     选择地图开始游戏", 54, 17)
	HudStyles.style_button(b_offline, ICE, Color("acfdf1"), Color("5dcece"), INK, 6)
	b_offline.pressed.connect(func(): show_page("offline"))

	var b_loadout := _button(_page_home, "配装     ·     自定义角色 / 属性 / 主副武器 (10 槽位)", 50, 15)
	b_loadout.pressed.connect(func(): show_page("loadout"))

	var b_config := _button(_page_home, "配置     ·     画面 / 灵敏度 / 按键 / 声音", 50, 15)
	b_config.pressed.connect(open_settings_requested.emit)

	var b_online := _button(_page_home, "在线模式     ·     暂未开放", 48, 15)
	b_online.disabled = true
	b_online.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
	b_online.add_theme_stylebox_override("disabled", HudStyles.make_button_style(Color("141b26cc"), 6, Color("2a3444"), 12, 8))
	b_online.add_theme_color_override("font_disabled_color", MUTED)

	_keys = HudStyles.make_label("", 12, PALE)
	_keys.add_theme_constant_override("line_spacing", 4)
	_page_home.add_child(_keys)

func _build_offline_page(parent: VBoxContainer) -> void:
	_page_offline = VBoxContainer.new()
	_page_offline.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_offline.add_theme_constant_override("separation", 7)
	_page_offline.visible = false
	parent.add_child(_page_offline)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	_page_offline.add_child(hdr)
	var back := _button(hdr, "‹ 返回", 30, 13)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.custom_minimum_size.x = 76
	back.pressed.connect(func(): show_page("home"))
	var ttl := HudStyles.make_label("离线模式  /  选择地图", 18, Color.WHITE)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(ttl)

	# Quick active loadout cycler right before deploying
	var lo_row := HBoxContainer.new()
	lo_row.add_theme_constant_override("separation", 6)
	_page_offline.add_child(lo_row)
	var prev_lo := _button(lo_row, "<", 32, 13)
	prev_lo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	prev_lo.custom_minimum_size.x = 34
	prev_lo.pressed.connect(_cycle_active_loadout.bind(-1))
	var lo_pill := PanelContainer.new()
	lo_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lo_pill.add_theme_stylebox_override("panel", HudStyles.make_pill_style(Color("132031f0"), Color("365066"), 5, 10, 4))
	lo_row.add_child(lo_pill)
	_offline_loadout_lbl = HudStyles.make_label("", 12, ICE, HORIZONTAL_ALIGNMENT_CENTER)
	lo_pill.add_child(_offline_loadout_lbl)
	var next_lo := _button(lo_row, ">", 32, 13)
	next_lo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	next_lo.custom_minimum_size.x = 34
	next_lo.pressed.connect(_cycle_active_loadout.bind(1))
	var edit_lo := _button(lo_row, "改配装", 32, 12)
	edit_lo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	edit_lo.custom_minimum_size.x = 66
	edit_lo.pressed.connect(func(): show_page("loadout"))

	_page_offline.add_child(HudStyles.make_label("竞技地图 (1 人 + 5 AI · 先到 15 分)", 12, PALE))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 5)
	_page_offline.add_child(grid)

	_buttons.resize(Maps.NAMES.size())
	var grid_max := mini(11, Maps.NAMES.size())
	for i: int in range(1, grid_max):
		var btn := _button(grid, "%02d     %s" % [i, Maps.NAMES[i]], 34, 14)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(_select.bind(i))
		_buttons[i] = btn
	for i: int in range(grid_max, Maps.NAMES.size()):
		var feat := _button(_page_offline, "%02d     %s     /     原神实景大地图" % [i, Maps.NAMES[i]], 36, 14)
		feat.pressed.connect(_select.bind(i))
		_buttons[i] = feat
	_buttons[0] = _button(_page_offline, "自由训练场     /     全武器试枪与跑酷", 34, 14)
	_buttons[0].pressed.connect(_select.bind(0))

	_tip = HudStyles.make_label("", 13, ICE)
	_page_offline.add_child(_tip)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_offline.add_child(spacer)

	_play = _button(_page_offline, "开始混战", 48, 16)
	HudStyles.style_button(_play, ICE, Color("acfdf1"), Color("5dcece"), INK, 6)
	_play.pressed.connect(_launch)

func _build_loadout_page(parent: VBoxContainer) -> void:
	_loadout_panel = LoadoutEditor.new()
	_loadout_panel.visible = false
	parent.add_child(_loadout_panel)
	_loadout_panel.setup(_loadouts)
	_loadout_panel.back_requested.connect(func():
		show_page("home")
		_preview_active_loadout()
	)
	_loadout_panel.preview_changed.connect(func(hid: String, gid: String, skin_id: String, optic_id: String):
		highlight_hero(hid)
		_show_preview_weapon(gid)
		loadout_preview.emit(hid, gid, skin_id, optic_id)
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

	# Top Showcase Bar: Primary / Secondary live weapon preview toggle
	var guns := HBoxContainer.new()
	guns.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	guns.grow_horizontal = Control.GROW_DIRECTION_BOTH
	guns.offset_top = 22
	guns.offset_bottom = 64
	guns.add_theme_constant_override("separation", 6)
	_display.add_child(guns)

	_btn_prev_pri = _button(guns, "主武器", 40, 13)
	_btn_prev_pri.custom_minimum_size.x = 84
	_btn_prev_pri.pressed.connect(_toggle_preview_slot.bind(false))

	var tag := PanelContainer.new()
	tag.custom_minimum_size.x = 290
	tag.add_theme_stylebox_override("panel", HudStyles.make_pill_style(Color("101c2af4"), Color("475b6a"), 5, 10, 4))
	guns.add_child(tag)
	_weapon_label = HudStyles.make_label("", 15, ICE, HORIZONTAL_ALIGNMENT_CENTER)
	tag.add_child(_weapon_label)

	_btn_prev_sec = _button(guns, "副武器", 40, 13)
	_btn_prev_sec.custom_minimum_size.x = 84
	_btn_prev_sec.pressed.connect(_toggle_preview_slot.bind(true))

	var nameplate := VBoxContainer.new()
	nameplate.position = Vector2(42, 103)
	nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_display.add_child(nameplate)
	_number = HudStyles.make_label("", 15, ICE)
	_title = HudStyles.make_label("", 40, Color.WHITE)
	_subtitle = HudStyles.make_label("", 14, GOLD)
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
	_backdrop = _button(controls, "切换场景", 40, 14)
	_backdrop.custom_minimum_size.x = 110
	_backdrop.pressed.connect(func(): set_studio(not studio))
	_rotate = _button(controls, "自动旋转", 40, 14)
	_rotate.custom_minimum_size.x = 110
	_rotate.pressed.connect(func(): set_spin(not spinning))

	var hint := HudStyles.make_label("拖动旋转    ·    滚轮缩放    ·    双击复位", 14, PALE)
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
	_page_home.visible = (page_name == "home")
	_page_offline.visible = (page_name == "offline")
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
	_style(_btn_prev_pri, not secondary)
	_style(_btn_prev_sec, secondary)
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
	var sk := String(slot.secondary_skin) if _previewing_secondary else String(slot.primary_skin)
	highlight_hero(String(slot.hero))
	_show_preview_weapon(gid)
	loadout_preview.emit(String(slot.hero), gid, sk, String(slot.optic_1x))

func _show_preview_weapon(gid: String) -> void:
	var info: Dictionary = WeaponSpecs.STATS.get(gid, WeaponSpecs.Standard.M4)
	var tag := "副武器" if WeaponSpecs.is_secondary(gid) else "主武器"
	_weapon_label.text = "%s  ·  %s  /  %d 发" % [tag, WeaponSpecs.get_gun_title(gid), int(info.mag)]
	var is_sec := WeaponSpecs.is_secondary(gid)
	_style(_btn_prev_pri, not is_sec)
	_style(_btn_prev_sec, is_sec)

func refresh_loadout_summary() -> void:
	if _loadouts == null:
		return
	var slot := _loadouts.get_active()
	var idx := _loadouts.active_index
	var hero_name := String(Roster.NAMES.get(slot.hero, slot.hero))
	var hp := LoadoutManager.health_for_mobility(float(slot.mobility))
	var pri_name := String(WeaponSpecs.STATS[slot.primary].title).get_slice(" ", 0)
	var sec_name := String(WeaponSpecs.STATS[slot.secondary].title).get_slice(" ", 0)
	_home_loadout_title.text = "当前出战 [%02d]  %s" % [idx + 1, String(slot.name)]
	_home_loadout_detail.text = "%s · 机动 %.1f× (%d血+100盾)  |  主: %s  /  副: %s" % [hero_name, float(slot.mobility), hp, pri_name, sec_name]
	_offline_loadout_lbl.text = "[%02d] %s  ·  %s / %s" % [idx + 1, hero_name, pri_name, sec_name]
	_subtitle.text = "%s  ·  机动 %.1f× (%d血+100盾)" % [String(slot.name), float(slot.mobility), hp]

func show_weapon(id: String, _kb: KeybindManager) -> void:
	_show_preview_weapon(id)

func set_studio(enabled: bool) -> void:
	studio = enabled
	_backdrop.text = "切换场景" if studio else "展示棚"

func set_spin(enabled: bool) -> void:
	spinning = enabled
	_rotate.text = "暂停旋转" if enabled else "自动旋转"
	_style(_rotate, enabled)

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

func _button(parent: Control, caption: String, h: int, font_sz: int = 16) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(0, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", font_sz)
	_style(b, false)
	parent.add_child(b)
	return b

func _style(b: Button, selected: bool) -> void:
	var pad_v := 3 if b.custom_minimum_size.y <= 38 else 6
	var border := ICE if selected else Color("354154")
	var normal_bg := Color("183f49") if selected else Color("1d293a")
	var text_col := ICE if selected else Color.WHITE
	b.add_theme_stylebox_override("normal", HudStyles.make_button_style(normal_bg, 5, border, 10, pad_v))
	b.add_theme_stylebox_override("hover", HudStyles.make_button_style(Color("285262"), 5, border, 10, pad_v))
	b.add_theme_stylebox_override("pressed", HudStyles.make_button_style(Color("29606b"), 5, border, 10, pad_v))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", text_col)
	b.add_theme_color_override("font_hover_color", text_col)
	b.add_theme_color_override("font_pressed_color", text_col)

func refresh(id: int, round_state) -> void:
	_current = id
	_started = round_state != null and round_state.seconds > 0
	_won = round_state != null and round_state.winner >= 0
	_home_mode_lbl.text = "对局暂停" if _started and not _won else ("%s  获胜" % round_state.NAMES[round_state.winner] if _won else "主菜单")
	_btn_resume_match.visible = _started and not _won
	_select(id)
	refresh_loadout_summary()

func highlight_hero(id: String) -> void:
	var heroes := Roster.NAMES.keys()
	_title.text = String(TITLE_SUB.get(id, Roster.NAMES.get(id, id)))
	var idx: int = heroes.find(id)
	_number.text = "NO.  %02d     /     %02d" % [maxi(1, idx + 1), heroes.size()]
	_number.add_theme_color_override("font_color", Roster.ACCENT.get(id, ICE))

func _select(id: int) -> void:
	_selected = id
	for i: int in _buttons.size():
		if _buttons[i] != null:
			_style(_buttons[i], i == id)
	var caption := "1 人 + 5 AI   ·   先到 15 分" if id > 0 else "自由训练"
	_tip.text = caption + "     /     " + Maps.TIPS[id]
	if id == _current and _started:
		_play.text = "再来一局" if _won else "继续对局"
	else:
		_play.text = "进入训练场" if id == 0 else "开始混战"
		if _started and not _won:
			_play.text = "结束本局并切图"

func _launch() -> void:
	if _selected != _current or _won:
		launch.emit(_selected)
	resume_requested.emit()

func refresh_keybinds(kb: KeybindManager) -> void:
	_keys.text = "%s+%s 子弹跳 · %s 翻滚 · %s 近战 · %s 视角 · %s 换肩" % [
		kb.get_binding_label("crouch_slide"), kb.get_binding_label("jump"), kb.get_binding_label("roll"),
		kb.get_binding_label("melee"), kb.get_binding_label("perspective"), kb.get_binding_label("shoulder")]
