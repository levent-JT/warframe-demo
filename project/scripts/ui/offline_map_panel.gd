class_name OfflineMapPanel
extends VBoxContainer

# Offline Mode Map Selector sub-page (extracted from StartOverlay):
# Quick active loadout cycler, 11 Arena maps + Training Range, map tip & deploy CTA.

signal back_requested()
signal edit_loadout_requested()
signal cycle_loadout_requested(step: int)
signal launch_requested(map_id: int)
signal resume_requested()

const Maps = preload("res://scripts/world/circuit_maps.gd")

var _loadout_lbl: Label
var _tip: Label
var _play: Button
var _buttons: Array[Button] = []

var _selected: int = 1
var _current: int = 1
var _started: bool = false
var _won: bool = false

func setup() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 7)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	add_child(hdr)
	var back := HudStyles.make_menu_button(hdr, "‹ 返回", 30, 13)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.custom_minimum_size.x = 76
	back.pressed.connect(back_requested.emit)
	var ttl := HudStyles.make_label("离线模式  /  选择地图", 18, Color.WHITE)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(ttl)

	var lo_row := HBoxContainer.new()
	lo_row.add_theme_constant_override("separation", 6)
	add_child(lo_row)
	var prev_lo := HudStyles.make_menu_button(lo_row, "<", 32, 13)
	prev_lo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	prev_lo.custom_minimum_size.x = 34
	prev_lo.pressed.connect(cycle_loadout_requested.emit.bind(-1))
	var lo_pill := PanelContainer.new()
	lo_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lo_pill.add_theme_stylebox_override("panel", HudStyles.make_pill_style(Color("132031f0"), Color("365066"), 5, 10, 4))
	lo_row.add_child(lo_pill)
	_loadout_lbl = HudStyles.make_label("", 12, HudStyles.MENU_ICE, HORIZONTAL_ALIGNMENT_CENTER)
	lo_pill.add_child(_loadout_lbl)
	var next_lo := HudStyles.make_menu_button(lo_row, ">", 32, 13)
	next_lo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	next_lo.custom_minimum_size.x = 34
	next_lo.pressed.connect(cycle_loadout_requested.emit.bind(1))
	var edit_lo := HudStyles.make_menu_button(lo_row, "改配装", 32, 12)
	edit_lo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	edit_lo.custom_minimum_size.x = 66
	edit_lo.pressed.connect(edit_loadout_requested.emit)

	add_child(HudStyles.make_label("竞技地图 (1 人 + 5 AI · 先到 15 分)", 12, HudStyles.MENU_PALE))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 5)
	add_child(grid)

	_buttons.resize(Maps.NAMES.size())
	var grid_max := mini(11, Maps.NAMES.size())
	for i: int in range(1, grid_max):
		var btn := HudStyles.make_menu_button(grid, "%02d     %s" % [i, Maps.NAMES[i]], 34, 14)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(select_map.bind(i))
		_buttons[i] = btn
	for i: int in range(grid_max, Maps.NAMES.size()):
		var feat := HudStyles.make_menu_button(self, "%02d     %s     /     原神实景大地图" % [i, Maps.NAMES[i]], 36, 14)
		feat.pressed.connect(select_map.bind(i))
		_buttons[i] = feat
	_buttons[0] = HudStyles.make_menu_button(self, "自由训练场     /     全武器试枪与跑酷", 34, 14)
	_buttons[0].pressed.connect(select_map.bind(0))

	_tip = HudStyles.make_label("", 13, HudStyles.MENU_ICE)
	add_child(_tip)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(spacer)

	_play = HudStyles.make_menu_button(self, "开始混战", 48, 16)
	HudStyles.style_primary_cta(_play, 6)
	_play.pressed.connect(_on_launch_pressed)
	select_map(1)

func set_loadout_caption(caption: String) -> void:
	if _loadout_lbl != null:
		_loadout_lbl.text = caption

func refresh_state(map_id: int, started: bool, won: bool) -> void:
	_current = map_id
	_started = started
	_won = won
	select_map(map_id)

func select_map(id: int) -> void:
	_selected = clampi(id, 0, Maps.NAMES.size() - 1)
	for i: int in _buttons.size():
		if _buttons[i] != null:
			HudStyles.style_menu_button(_buttons[i], i == _selected)
	var caption := "1 人 + 5 AI   ·   先到 15 分" if _selected > 0 else "自由训练"
	_tip.text = caption + "     /     " + Maps.TIPS[_selected]
	if _selected == _current and _started:
		_play.text = "再来一局" if _won else "继续对局"
	else:
		_play.text = "进入训练场" if _selected == 0 else "开始混战"
		if _started and not _won:
			_play.text = "结束本局并切图"

func _on_launch_pressed() -> void:
	if _selected != _current or _won:
		launch_requested.emit(_selected)
	resume_requested.emit()
