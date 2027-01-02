class_name OfflineMapPanel
extends VBoxContainer

# Offline Mode Map Selector sub-page (extracted from StartOverlay):
# Cycle loadouts and select a battlefield from the map registry.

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

	add_child(HudStyles.make_label("选择战场", 12, HudStyles.MENU_PALE))

	_buttons.resize(Maps.MAP_SPECS.size())
	# Render arena maps first, followed by training range (auto-scales to any number of registered maps)
	for pass_arena: bool in [true, false]:
		for spec: Dictionary in Maps.MAP_SPECS:
			var mid: int = int(spec["id"])
			if bool(spec.get("has_match", false)) != pass_arena:
				continue
			var btn := HudStyles.make_menu_button(
				self,
				String(spec.get("menu_label", "%02d     %s" % [mid, String(spec["name"])])),
				int(spec.get("menu_height", 52)),
				int(spec.get("menu_font", 15))
			)
			btn.pressed.connect(select_map.bind(mid))
			_buttons[mid] = btn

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
	_selected = clampi(id, 0, Maps.MAP_SPECS.size() - 1)
	var spec := Maps.get_spec(_selected)
	var is_arena := bool(spec.get("has_match", false))
	for i: int in _buttons.size():
		if _buttons[i] != null:
			HudStyles.style_menu_button(_buttons[i], i == _selected)
	var caption := "1 人 + %d AI   ·   先到 15 分" % spec.rival_count if is_arena else "自由训练"
	_tip.text = caption + "     /     " + String(spec.get("tip", ""))
	if _selected == _current and _started:
		_play.text = "再来一局" if _won else "继续对局"
	else:
		_play.text = "开始单挑" if spec.mode == "duel" else ("开始混战" if is_arena else "进入训练场")
		if _started and not _won:
			_play.text = "结束本局并切图"

func _on_launch_pressed() -> void:
	if _selected != _current or _won:
		launch_requested.emit(_selected)
	resume_requested.emit()
