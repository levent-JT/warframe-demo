class_name TacticalHud
extends CanvasLayer

# THE FINALS / Fortnite Minimalist Tactical HUD Coordinator.
# Composes ReticleCanvas, HudTelemetryBar, StartOverlay & TuningPanel
# while strictly preserving 100% of the frozen public contract for Main.

signal resume_requested()
signal settings_changed()
signal sniper_skin_changed(skin_id: String)
signal optic_1x_changed(optic_id: String)

var player: PlayerController
var config: ParkourConfig
var keybinds: KeybindManager
var tuning_open: bool = false

var awaiting_rebind_action: String = "":
	get:
		return _tuning_panel.awaiting_rebind_action if _tuning_panel else awaiting_rebind_action
	set(v):
		awaiting_rebind_action = v
		if _tuning_panel:
			_tuning_panel.awaiting_rebind_action = v

const Display = preload("res://scripts/ui/round_display.gd")
var round_display := Display.new()
var _ui_font: Font
var _ui_root: Control
var _reticle: ReticleCanvas
var _telemetry: HudTelemetryBar
var _start_overlay: StartOverlay
var _tuning_panel: TuningPanel

func setup(p: PlayerController, cfg: ParkourConfig, kb: KeybindManager, ui_font: Font = null) -> void:
	layer = 10
	player = p
	config = cfg
	keybinds = kb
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
	_start_overlay = StartOverlay.new()
	WeaponSpecs.lance_skin = config.lance_skin
	WeaponSpecs.optic_1x = config.optic_1x
	_start_overlay.setup()
	_start_overlay.highlight_hero(config.hero)
	_start_overlay.cycle_weapon.connect(func(step: int):
		player.combat_sys.cycle_gun(step)
		_start_overlay.show_weapon(player.selected_gun,keybinds)
	)
	_start_overlay.toggle_sniper_skin.connect(func():
		var skins: Array[String] = WeaponSpecs.LANCE_SKINS
		var next_idx: int = (skins.find(WeaponSpecs.lance_skin) + 1) % skins.size()
		var next_skin: String = skins[next_idx]
		config.lance_skin = next_skin
		WeaponSpecs.lance_skin = next_skin
		player.viewmodel.set_sniper_skin(next_skin)
		sniper_skin_changed.emit(next_skin)
		refresh_keybind_texts()
	)
	_start_overlay.toggle_optic_1x.connect(func():
		var optics: Array[String] = WeaponSpecs.OPTICS_1X
		var next_idx: int = (optics.find(WeaponSpecs.optic_1x) + 1) % optics.size()
		var next_optic: String = optics[next_idx]
		config.optic_1x = next_optic
		WeaponSpecs.optic_1x = next_optic
		player.viewmodel.set_optic_1x(next_optic)
		optic_1x_changed.emit(next_optic)
		refresh_keybind_texts()
	)
	_start_overlay.preview_turn.connect(func(v: float): player.avatar.display_angle += v)
	_start_overlay.preview_zoom.connect(func(v: float): player.avatar.display_zoom = clampf(player.avatar.display_zoom+v,0,1))
	_start_overlay.preview_reset.connect(func():
		player.avatar.display_angle = 0.0
		player.avatar.display_zoom = 0.0
	)
	_start_overlay.appearance.connect(func(id: String):
		config.hero = id
		player.avatar.choose(id)
		settings_changed.emit()
	)
	_start_overlay.resume_requested.connect(func(): resume_requested.emit())
	_start_overlay.open_keybinds_requested.connect(func():
		set_start_overlay(false)
		set_tuning_open(true)
		_tuning_panel.switch_tab(false)
	)
	_ui_root.add_child(_start_overlay)

	_tuning_panel = TuningPanel.new()
	_tuning_panel.setup(config, keybinds)
	_tuning_panel.resume_requested.connect(func(): resume_requested.emit())
	_tuning_panel.settings_changed.connect(func(): settings_changed.emit())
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

func set_start_overlay(show_overlay: bool) -> void:
	_start_overlay.visible = show_overlay
	round_display.overlay = show_overlay
	_telemetry.visible = not show_overlay
	_reticle.visible = not show_overlay
	if show_overlay:
		refresh_keybind_texts()

func set_tuning_open(open: bool) -> void:
	tuning_open = open
	_tuning_panel.set_open(open)

func try_capture_rebind(event: InputEvent) -> bool:
	return _tuning_panel.try_capture_rebind(event)

func trigger_hitmarker(killed: bool, is_headshot: bool, heavy := false) -> void:
	_reticle.trigger_hitmarker(killed, is_headshot, heavy)

func push_cancel_event(from_s: String, to_s: String, speed: float) -> void:
	_telemetry.push_cancel_event(from_s, to_s, speed)

func refresh_keybind_texts() -> void:
	_telemetry.refresh_keybinds(keybinds)
	_start_overlay.refresh_keybinds(keybinds)
	_start_overlay.show_weapon(player.selected_gun,keybinds)

func update_hud(zone_name: String, dt: float) -> void:
	if player == null:
		return
	round_display.queue_redraw()
	if _start_overlay.visible:
		return
	_telemetry.update_telemetry(player, config, zone_name, dt)
	_reticle.tick(dt)

func configure_menu(id: int, quality: int, state) -> void:
	round_display.session = state
	_start_overlay.refresh(id,quality,state)
	_start_overlay.show_weapon(player.selected_gun,keybinds)

func connect_menu(launch: Callable,graphics: Callable) -> void:
	_start_overlay.launch.connect(launch)
	_start_overlay.graphics.connect(graphics)
