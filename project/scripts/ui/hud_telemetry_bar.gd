class_name HudTelemetryBar
extends Control

# THE FINALS / Fortnite minimalist gameplay telemetry HUD:
# Top-Left slim sector pill, Top-Right single-line hint pill, Bottom-Left cancel chips,
# Bottom-Center shadowed speedometer + slim momentum bar + compact air-resource pips,
# and Bottom-Right modern high-contrast weapon & katana cards.

var _zone := ""
var _fps_delay := 0.0
var _mobility := preload("res://scripts/ui/telemetry/mobility_readout.gd").new()
var _weapons := preload("res://scripts/ui/telemetry/weapon_readout.gd").new()
var _lbl_zone: Label
var _lbl_fps: Label
var _lbl_keys_hint: Label

var _cancel_box: VBoxContainer
var _cancel_life := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _cancel_slots: Array[PanelContainer] = []
var _cancel_labels: Array[Label] = []
var _cancel_next: int = 0

func setup() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_build_top_bar()
	_build_cancel_feed()
	_mobility.setup(self)
	_weapons.setup(self)

func refresh_keybinds(keybinds: KeybindManager, online := false) -> void:
	_weapons.refresh_keybinds(keybinds)
	var hint := "[TAB] 得分   [ESC] 离开" if online else "[TAB] 设置   [ESC] 地图"
	_lbl_keys_hint.text = "[%s] 视角   [%s] 换肩   %s" % [keybinds.get_short_label("perspective"), keybinds.get_short_label("shoulder"), hint]

func push_cancel_event(from_s: String, to_s: String, speed: float) -> void:
	var idx: int = _cancel_next
	_cancel_next = (idx + 1) % _cancel_slots.size()
	var panel: PanelContainer = _cancel_slots[idx]
	_cancel_life[idx] = 1.65
	panel.visible = true
	panel.modulate.a = 1.0
	_cancel_box.move_child(panel, 0)
	_cancel_labels[idx].text = "%s  →  %s  ·  %.1f m/s" % [from_s, to_s, speed]

func update_telemetry(player: PlayerController, config: ParkourConfig, zone_name: String, dt: float) -> void:
	if _zone != zone_name:
		_zone = zone_name
		_lbl_zone.text = zone_name.get_slice(" & ",0).replace(" // ", " · ")
	_fps_delay -= dt
	if _fps_delay <= 0.0:
		_fps_delay = 0.125
		var fps := "%d FPS · SENS %.2f" % [Engine.get_frames_per_second(), config.cs_sensitivity]
		if fps != _lbl_fps.text: _lbl_fps.text = fps
	_mobility.update(player)
	_weapons.update(player)

	for i: int in _cancel_slots.size():
		if _cancel_life[i] > 0.0:
			_cancel_life[i] -= dt
			_cancel_slots[i].visible = _cancel_life[i] > 0.0
			_cancel_slots[i].modulate.a = clampf(_cancel_life[i] / 0.35, 0.0, 1.0)

func _build_top_bar() -> void:
	var tl_panel := PanelContainer.new()
	tl_panel.position = Vector2(20, 18)
	tl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_panel.add_theme_stylebox_override("panel", HudStyles.make_pill_style(HudStyles.GLASS_BG, HudStyles.GLASS_BORDER, 7, 11, 6))
	add_child(tl_panel)

	var tl_row := HBoxContainer.new()
	tl_row.add_theme_constant_override("separation", 9)
	tl_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tl_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_panel.add_child(tl_row)

	tl_row.add_child(HudStyles.make_bar(3, 14, HudStyles.ACCENT_CRIMSON))
	_lbl_zone = HudStyles.make_label("SECTOR 01", 12, HudStyles.TEXT_PRIMARY)
	tl_row.add_child(_lbl_zone)
	tl_row.add_child(HudStyles.make_bar(1, 12, Color(1.0, 1.0, 1.0, 0.18)))
	_lbl_fps = HudStyles.make_label("60 FPS · SENS 1.00", 11, HudStyles.TEXT_MUTED)
	tl_row.add_child(_lbl_fps)

	var tr_wrap := HBoxContainer.new()
	tr_wrap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_wrap.offset_left = -360
	tr_wrap.offset_top = 18
	tr_wrap.offset_right = -20
	tr_wrap.offset_bottom = 52
	tr_wrap.alignment = BoxContainer.ALIGNMENT_END
	tr_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr_wrap)

	var tr_panel := PanelContainer.new()
	tr_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tr_panel.add_theme_stylebox_override("panel", HudStyles.make_pill_style(HudStyles.GLASS_BG_SUBTLE, HudStyles.GLASS_BORDER, 7, 12, 6))
	tr_wrap.add_child(tr_panel)

	_lbl_keys_hint = HudStyles.make_label("[TAB] 灵敏度 / 键位  ·  [ESC] 暂停", 11, HudStyles.TEXT_SOFT, HORIZONTAL_ALIGNMENT_RIGHT)
	tr_panel.add_child(_lbl_keys_hint)

func _build_cancel_feed() -> void:
	_cancel_box = VBoxContainer.new()
	_cancel_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_cancel_box.offset_left = 22
	_cancel_box.offset_top = -238
	_cancel_box.offset_right = 380
	_cancel_box.offset_bottom = -112
	_cancel_box.alignment = BoxContainer.ALIGNMENT_END
	_cancel_box.add_theme_constant_override("separation", 4)
	_cancel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cancel_box)

	for i: int in 4:
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		panel.add_theme_stylebox_override("panel", HudStyles.make_pill_style(HudStyles.GLASS_BG, HudStyles.GLASS_BORDER, 6, 10, 4))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		panel.add_child(hb)
		hb.add_child(HudStyles.make_bar(2, 13, HudStyles.ACCENT_GOLD))
		var lbl := HudStyles.make_label("", 12, HudStyles.TEXT_PRIMARY)
		hb.add_child(lbl)
		_cancel_box.add_child(panel)
		panel.visible = false
		_cancel_slots.append(panel)
		_cancel_labels.append(lbl)
