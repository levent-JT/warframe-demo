class_name TacticalHud
extends CanvasLayer

# THE FINALS / Fortnite Minimalist Tactical HUD Coordinator.
# Composes ReticleCanvas, HudTelemetryBar, StartOverlay (4-option Hub + 10-slot LoadoutPanel),
# TuningPanel (4-tab Config: Graphics/Sensitivity/Audio/Keybinds) & RespawnOverlay (Post-death Loadout Picker).

signal join_room(address: String, port: int)
signal cancel_join()
signal resume_requested()
var room_size := 0:
	set(value):
		room_size = value
		if _telemetry: _telemetry.refresh_keybinds(keybinds, room_size > 0)
signal open_settings_requested()
signal close_settings_requested()
signal settings_changed()
signal graphics_changed(level: int)
signal audio_changed()
signal audio_test_requested()
signal optic_1x_changed(optic_id: String)
signal loadout_preview(slot: Dictionary, secondary: bool)
signal loadout_saved(slot_idx: int, slot_data: Dictionary)
signal loadout_equipped(slot_idx: int, slot_data: Dictionary)
signal respawn_confirmed(slot_idx: int)

var player: PlayerController
var config: ParkourConfig
var keybinds: KeybindManager
var loadouts: LoadoutManager
var tuning_open: bool = false
var respawn_open: bool = false

var awaiting_rebind_action: String = "":
	get:
		return _tuning_panel.awaiting_rebind_action if _tuning_panel else awaiting_rebind_action
	set(v):
		awaiting_rebind_action = v
		if _tuning_panel:
			_tuning_panel.awaiting_rebind_action = v

const Display = preload("res://scripts/ui/round_display.gd")
const RespawnUI = preload("res://scripts/ui/respawn_overlay.gd")
var round_display := Display.new()
var _ui_font: Font
var _ui_root: Control
var _reticle: ReticleCanvas
var _telemetry: HudTelemetryBar
var _start_overlay: StartOverlay
var _tuning_panel: TuningPanel
var _respawn_overlay: RespawnUI

func setup(p: PlayerController, cfg: ParkourConfig, kb: KeybindManager, ui_font: Font = null, loadout_mgr: LoadoutManager = null) -> void:
	layer = 10
	player = p
	config = cfg
	keybinds = kb
	loadouts = loadout_mgr if loadout_mgr != null else LoadoutManager.new()
	_ui_font = ui_font if ui_font else ThemeDB.fallback_font

	_ui_root = Control.new()
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font = _ui_font
	_ui_root.theme = theme
	add_child(_ui_root)

	_reticle = ReticleCanvas.new()
	_reticle.setup(player, _ui_font)
	_ui_root.add_child(_reticle)

	_telemetry = HudTelemetryBar.new()
	_telemetry.setup()
	_ui_root.add_child(_telemetry)

	round_display.setup(_ui_font, player)
	_ui_root.add_child(round_display)

	_respawn_overlay = RespawnUI.new()
	_respawn_overlay.setup(loadouts)
	_respawn_overlay.respawn_confirmed.connect(func(slot_idx: int): respawn_confirmed.emit(slot_idx))
	_ui_root.add_child(_respawn_overlay)

	_start_overlay = StartOverlay.new()
	WeaponSpecs.lance_skin = config.lance_skin
	WeaponSpecs.optic_1x = config.optic_1x
	_start_overlay.setup(loadouts)
	_start_overlay.join_room.connect(join_room.emit)
	_start_overlay.cancel_join.connect(cancel_join.emit)
	_start_overlay.highlight_hero(config.hero, config.character_id)
	_start_overlay.loadout_preview.connect(loadout_preview.emit)
	_start_overlay.loadout_saved.connect(func(slot_idx: int, data: Dictionary):
		loadout_saved.emit(slot_idx, data)
	)
	_start_overlay.loadout_equipped.connect(func(slot_idx: int, data: Dictionary):
		loadout_equipped.emit(slot_idx, data)
	)
	_start_overlay.preview_turn.connect(func(v: float): player.avatar.display_angle += v)
	_start_overlay.preview_zoom.connect(func(v: float): player.avatar.display_zoom = clampf(player.avatar.display_zoom + v, 0.0, 1.0))
	_start_overlay.preview_reset.connect(func():
		player.avatar.display_angle = 0.0
		player.avatar.display_zoom = 0.0
	)
	_start_overlay.resume_requested.connect(func(): resume_requested.emit())
	_start_overlay.open_settings_requested.connect(func(): open_settings_requested.emit())
	_ui_root.add_child(_start_overlay)

	_tuning_panel = TuningPanel.new()
	_tuning_panel.setup(config, keybinds)
	_tuning_panel.close_requested.connect(func(): close_settings_requested.emit())
	_tuning_panel.settings_changed.connect(func(): settings_changed.emit())
	_tuning_panel.graphics_changed.connect(func(lvl: int): graphics_changed.emit(lvl))
	_tuning_panel.audio_changed.connect(func(): audio_changed.emit())
	_tuning_panel.audio_test_requested.connect(func(): audio_test_requested.emit())
	_tuning_panel.optic_1x_changed.connect(func(optic_id: String):
		WeaponSpecs.optic_1x = optic_id
		player.viewmodel.set_optic_1x(optic_id)
		optic_1x_changed.emit(optic_id)
		refresh_keybind_texts()
	)
	_tuning_panel.keybinds_changed.connect(refresh_keybind_texts)
	_ui_root.add_child(_tuning_panel)

	refresh_keybind_texts()

func show_inspection(value: bool) -> void:
	_start_overlay.show_inspection(value)

func set_start_overlay(show_overlay: bool, reset_to_home: bool = true) -> void:
	_start_overlay.visible = show_overlay
	if show_overlay and reset_to_home:
		_start_overlay.show_page("home")
	round_display.overlay = show_overlay
	_telemetry.visible = not show_overlay and not respawn_open
	_reticle.visible = not show_overlay and not respawn_open
	if show_overlay:
		refresh_keybind_texts()

func set_tuning_open(open: bool) -> void:
	tuning_open = open
	_tuning_panel.set_open(open)

func set_respawn_overlay(open: bool, killer_name: String = "", cooldown_sec: float = 0.0) -> void:
	respawn_open = open
	round_display.hide_respawn_banner = open
	if open:
		_respawn_overlay.open_for_death(killer_name, cooldown_sec)
		_telemetry.visible = false
		_reticle.visible = false
	else:
		_respawn_overlay.close_overlay()
		if not _start_overlay.visible:
			_telemetry.visible = true
			_reticle.visible = true

func update_respawn_cooldown(cooldown_sec: float) -> void:
	if respawn_open:
		_respawn_overlay.update_cooldown(cooldown_sec)

func try_handle_respawn_input(event: InputEvent) -> bool:
	return _respawn_overlay.handle_input_event(event) if respawn_open else false

func get_start_page() -> String:
	return _start_overlay.get_current_page() if _start_overlay else "home"

func show_start_page(page_name: String) -> void:
	if _start_overlay:
		_start_overlay.show_page(page_name)

func is_showcase_spinning() -> bool:
	return _start_overlay != null and _start_overlay.spinning

func is_studio_backdrop() -> bool:
	return _start_overlay != null and _start_overlay.studio

func set_studio_backdrop(enabled: bool) -> void:
	if _start_overlay != null:
		_start_overlay.set_studio(enabled)

func try_capture_rebind(event: InputEvent) -> bool:
	return _tuning_panel.try_capture_rebind(event)

func trigger_hitmarker(killed: bool, is_headshot: bool, heavy := false) -> void:
	_reticle.trigger_hitmarker(killed, is_headshot, heavy)

func push_cancel_event(from_s: String, to_s: String, speed: float) -> void:
	_telemetry.push_cancel_event(from_s, to_s, speed)

func refresh_keybind_texts() -> void:
	_telemetry.refresh_keybinds(keybinds,room_size > 0)
	_start_overlay.refresh_keybinds(keybinds)
	_start_overlay.refresh_loadout_summary()
	_start_overlay.show_weapon(player.selected_gun, keybinds)

func update_hud(zone_name: String, dt: float) -> void:
	if player == null:
		return
	round_display.update_display(not (_start_overlay.visible or tuning_open or respawn_open))
	if _start_overlay.visible or respawn_open:
		return
	if room_size > 0:
		var online := round_display.room
		var mode := "潮汐站单挑" if online.capacity == 2 else "联机混战"
		zone_name = "%s  %d/%d  ·  P%02d" % [mode, room_size, online.capacity, online.duel.slot]
	_telemetry.update_telemetry(player, config, zone_name, dt)
	_reticle.tick(dt)

func room_status(waiting: bool, hint: String) -> void:
	_start_overlay.online_panel.status(waiting, hint)

func configure_menu(id: int, _quality: int, state) -> void:
	round_display.session = state
	round_display.minimap.select_map(id)
	_start_overlay.refresh(id, state)
	_start_overlay.show_weapon(player.selected_gun, keybinds)

func connect_menu(launch: Callable, graphics: Callable) -> void:
	_start_overlay.launch.connect(launch)
	graphics_changed.connect(graphics)
