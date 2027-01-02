extends Node3D

# Thin Top-Level Application Coordinator:
# Wires config/keybinds/loadouts persistence, audio, PlayerController, WorldBuilder,
# OfflineRound session, ShowcaseCameraController, TacticalHud, and input mode routing.

const Quality = preload("res://scripts/core/graphics_quality.gd")
const GunViewport = preload("res://scripts/weapons/viewmodel_viewport.gd")
const ShowcaseCam = preload("res://scripts/presentation/showcase_camera_controller.gd")
const Round = preload("res://scripts/world/offline_round.gd")
const Maps = preload("res://scripts/world/circuit_maps.gd")
const ZoneBoundary = preload("res://scripts/world/vfx/zone_boundary.gd")
var _boundary: ZoneBoundary

var config: ParkourConfig
var keybinds: KeybindManager
var loadouts: LoadoutManager
var audio: TacticalAudio
var world: WorldBuilder
var player: PlayerController
var hud: TacticalHud
var vm_camera: Camera3D
var vm_layer: GunViewport
var svp: SubViewport
var quality := Quality.MAXED
const OnlineRoom = preload("res://scripts/network/online_room.gd")
var room: OnlineRoom
var session: Round
var sys_font := SystemFont.new()

var _showcase: ShowcaseCam
var _feedback := preload("res://scripts/core/combat_feedback_router.gd").new()
var _capture := preload("res://scripts/presentation/capture_director.gd").new()
var _save_delay := 0.0
var _is_playing: bool = false
var _settings_from_menu: bool = false
var _first_deployment := true

func _ready() -> void:
	if "--check-cosmetics" in OS.get_cmdline_user_args():
		process_mode = Node.PROCESS_MODE_DISABLED
		# If a third-party builder fails to run, fail closed on the next frame.
		var tree := get_tree()
		var result := [1]
		tree.process_frame.connect(func(): tree.quit(result[0]), CONNECT_ONE_SHOT)
		result[0] = preload("res://scripts/core/cosmetic_check.gd").run()
		return
	_showcase = ShowcaseCam.new()
	process_priority = 20
	Input.use_accumulated_input = false

	config = ParkourConfig.new()
	keybinds = KeybindManager.new()
	loadouts = LoadoutManager.new()
	keybinds.load_all(config, loadouts)
	loadouts.apply_to_config(loadouts.active_index, config)
	WeaponSpecs.lance_skin = config.lance_skin
	WeaponSpecs.optic_1x = config.optic_1x
	quality = config.graphics_level
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--hero=") and arg.get_slice("=", 1) in preload("res://scripts/characters/roster.gd").NAMES:
			config.hero = arg.get_slice("=", 1)
		if arg.begins_with("--quality=") and arg.get_slice("=", 1).is_valid_int():
			quality = Quality.clamp_level(arg.get_slice("=", 1).to_int())
	Quality.apply_global(quality)

	audio = TacticalAudio.new()
	add_child(audio)
	audio.apply_volumes(config.master_volume, config.sfx_volume, config.muted)

	sys_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Segoe UI"])

	player = PlayerController.new()
	add_child(player)
	player.avatar.detail = quality == Quality.MAXED
	player.setup(config, keybinds, audio)
	_showcase.attach_to(player.camera, quality)
	player.mouse_captured = false

	var initial := 1
	var cli_gun := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--gun=") and arg.get_slice("=", 1) in WeaponSpecs.GUN_ORDER:
			cli_gun = arg.get_slice("=", 1)
		if arg.begins_with("--map="):
			var map_arg := arg.get_slice("=", 1)
			var selected := map_arg.to_int() if map_arg.is_valid_int() else Maps.id_for_tag(map_arg.to_upper())
			if selected >= 0 and selected < Maps.MAP_SPECS.size():
				initial = selected
	load_arena(initial)
	if cli_gun != "":
		player.selected_gun = cli_gun
	_build_viewmodel_viewport()

	hud = TacticalHud.new()
	add_child(hud)
	hud.setup(player, config, keybinds, sys_font, loadouts)

	_connect_signals()
	_enter_menu_mode(false)
	_capture.parse(self)

func _apply_loadout(slot_idx: int, restrict_loadout: bool, equip_primary: bool = true) -> void:
	var slot := loadouts.apply_to_config(slot_idx, config)
	if player == null:
		return
	var pri := String(slot.primary)
	var sec := String(slot.secondary)
	player.avatar.weapon_skin_override = ""
	player.avatar.optic_override = ""
	player.avatar.choose(slot.hero, slot.character_id)
	player.viewmodel.set_avatar(player.avatar.hero, player.avatar.detail, player.avatar.character_id)
	player.viewmodel.set_weapon_skin(pri, String(slot.primary_skin))
	if WeaponSpecs.is_melee_weapon(sec):
		player.viewmodel.set_melee_weapon(sec, String(slot.secondary_skin))
	else:
		player.viewmodel.set_weapon_skin(sec, String(slot.secondary_skin))
	player.avatar.refresh_weapon_skin()
	player.viewmodel.set_optic_1x(WeaponSpecs.optic_1x)
	player.combat_sys.set_loadout_weapons(pri, sec, restrict_loadout, equip_primary)

func _preview_loadout(slot: Dictionary, secondary: bool) -> void:
	# The showroom shares the player rig and is hidden after first deployment.
	if not _first_deployment or player == null:
		return
	player.avatar.choose(slot.hero, slot.character_id)
	var gun_id: String = slot.secondary if secondary else slot.primary
	# Keep the draft local to the visible rig. A preview must never change
	# the gun picked later in free training or persist an uncommitted skin.
	player.avatar.weapon_skin_override = slot.secondary_skin if secondary else slot.primary_skin
	player.avatar.optic_override = slot.optic_scope if WeaponSpecs.is_scoped(gun_id) else slot.optic_1x
	if WeaponSpecs.is_melee_weapon(gun_id):
		player.combat_sys.selected_melee = gun_id
		player.active_weapon = "blade"
	else:
		player.combat_sys.selected_gun = gun_id
		player.active_weapon = "rifle"
	player.avatar.refresh_weapon_skin()

func load_arena(id: int, online := false) -> void:
	_feedback.bind_world(null)
	if audio:
		audio.stop_world()
	if world:
		world.free()
	_boundary = null
	session = null
	world = WorldBuilder.new()
	add_child(world)
	world.build_all(sys_font, id)
	if Maps.get_spec(id).get("safe_zone", false) and DisplayServer.get_name() != "headless":
		_boundary = ZoneBoundary.new()
		world.add_child(_boundary)
		_boundary.configure(Round.Zone.RADIUS)
		_boundary.hide()
	_feedback.bind_world(world)
	Quality.apply_world(quality, world)
	_showcase.sync_arena_sun(world)
	_apply_loadout(loadouts.active_index, Maps.restricts_loadout(id), true)
	if Maps.is_arena(id) and not online:
		session = Round.new()
		world.add_child(session)
		session.setup(world, player, world.arena.grid, sys_font)
		session.finished.connect(_enter_menu_mode.bind(false))
		session.player_died.connect(_on_player_died)
		session.player_respawned.connect(_on_player_respawned)
	var large_map := world.arena != null and world.arena.is_large_world
	player.camera.far = 1400.0 if large_map else 360.0
	var default_sp: Vector3 = Maps.get_spec(id).get("default_spawn", Vector3(0, 0.08, 16)) as Vector3
	player.spawn_pos = world.arena.spawns[0] if (Maps.is_arena(id) and world.arena and not world.arena.spawns.is_empty()) else default_sp
	if session:
		player.spawn_pos = session.initial_spawn
	player.reset_position()
	if Maps.is_arena(id) and world.arena:
		player.yaw = session.spawn_yaw(player.position) if session else world.arena.spawn_yaw
	player.pitch = -0.11
	player.snap_camera()
	if hud:
		hud.set_respawn_overlay(false)
		hud.configure_menu(id, quality, session)

func _build_viewmodel_viewport() -> void:
	var studio := GunViewport.new()
	add_child(studio)
	studio.setup(player)
	vm_layer = studio
	vm_camera = studio.camera
	svp = studio.viewport_3d
	Quality.apply_viewport(quality, get_viewport(), svp)

func set_quality(level: int) -> void:
	var lvl := Quality.clamp_level(level)
	if lvl == quality:
		return
	quality = lvl
	player.avatar.set_detail(lvl >= Quality.MAXED)
	player.viewmodel.set_avatar(player.avatar.hero, player.avatar.detail, player.avatar.character_id)
	Quality.apply(lvl, get_viewport(), svp, world)
	_showcase.apply_quality(lvl)

func _queue_save() -> void:
	_save_delay = 0.28

func _flush_save() -> void:
	if _save_delay <= 0.0:
		return
	_save_delay = 0.0
	keybinds.save_all(config, loadouts)

func _exit_tree() -> void:
	_flush_save()

func _connect_signals() -> void:
	player.cancel_triggered.connect(func(f: String, t: String, s: float): hud.push_cancel_event(f, t, s))
	player.preferences_changed.connect(_queue_save)
	_feedback.connect_player(player, hud, audio)

	hud.connect_menu(load_arena, func(level: int):
		set_quality(level)
		config.graphics_level = level
		keybinds.save_all(config, loadouts)
	)
	hud.join_room.connect(join_room)
	hud.cancel_join.connect(func():
		if room and not room.active: room.close()
	)
	hud.resume_requested.connect(_enter_play_mode)
	hud.open_settings_requested.connect(func():
		_settings_from_menu = true
		_enter_menu_mode(true)
	)
	hud.close_settings_requested.connect(_close_settings)
	hud.settings_changed.connect(func():
		loadouts.sync_live_tuning(config)
		if session:
			session.sync_player_max_hp()
		_queue_save()
	)
	hud.audio_changed.connect(func():
		audio.apply_volumes(config.master_volume, config.sfx_volume, config.muted)
	)
	hud.audio_test_requested.connect(func():
		audio.apply_volumes(config.master_volume, config.sfx_volume, config.muted)
		audio.play("hitmarker", -4.0, 1.0, 0.0)
	)
	hud.optic_1x_changed.connect(func(optic_id: String):
		config.optic_1x = optic_id
		WeaponSpecs.optic_1x = WeaponSpecs.Skins.validate_optic_1x(optic_id)
		loadouts.sync_live_tuning(config)
		player.avatar.refresh_weapon_skin()
		keybinds.save_all(config, loadouts)
	)
	hud.loadout_preview.connect(_preview_loadout)
	hud.loadout_saved.connect(func(_slot_idx: int, _data: Dictionary):
		keybinds.save_all(config, loadouts)
	)
	hud.loadout_equipped.connect(func(slot_idx: int, _data: Dictionary):
		var in_arena := world != null and Maps.restricts_loadout(world.map_id)
		_apply_loadout(slot_idx, in_arena, _first_deployment)
		if session:
			session.sync_player_max_hp()
		keybinds.save_all(config, loadouts)
	)
	hud.respawn_confirmed.connect(_on_respawn_confirmed)

func join_room(address: String, port: int) -> void:
	if room: return
	room = OnlineRoom.new()
	add_child(room)
	room.joined.connect(_deploy_online)
	room.population.connect(func(n: int): hud.room_size = n)
	room.closed.connect(_leave_room)
	room.begin(player, address, port, loadouts.get_active())

func _deploy_online(spawn: Vector3) -> void:
	if world.map_id != room.map_id:
		load_arena(room.map_id, true)
	elif session:
		session.free()
		session = null
		hud.configure_menu(room.map_id, quality, null)
	audio.stop_world()
	_apply_loadout(loadouts.active_index, true)
	hud.round_display.room = room
	room.duel.world = world
	player.spawn_pos = spawn
	player.reset_position()
	player.yaw = room.spawn_yaw
	player.pitch = -0.11
	player.snap_camera()
	_enter_play_mode()

func _leave_room(reason: String) -> void:
	var deployed := _is_playing
	room.queue_free()
	room = null
	hud.round_display.room = null
	hud.room_size = 0
	if deployed:
		audio.stop_world()
		_first_deployment = true
		player.reset_position()
		_enter_menu_mode(false)
	if reason != "":
		hud.show_start_page("online")
	hud.room_status(false, reason)

func _on_player_died(killer_name: String) -> void:
	if hud == null or session == null:
		return
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.set_respawn_overlay(true, killer_name, session.respawn)

func _on_respawn_confirmed(slot_idx: int) -> void:
	if session == null or not session.awaiting_respawn_confirm or session.respawn > 0.0:
		return
	_apply_loadout(slot_idx, true, true)
	keybinds.save_all(config, loadouts)
	session.confirm_respawn()

func _on_player_respawned() -> void:
	if hud:
		hud.set_respawn_overlay(false)
		hud.refresh_keybind_texts()
	if _is_playing:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _close_settings() -> void:
	if _settings_from_menu or _first_deployment:
		_settings_from_menu = false
		_enter_menu_mode(false)
	else:
		_enter_play_mode()

func _enter_play_mode() -> void:
	_flush_save()
	_settings_from_menu = false
	_showcase.deactivate(player.camera, player.avatar, world)
	player.avatar.preview = false
	_is_playing = true
	hud.show_inspection(false)
	if not room and not session and Maps.is_arena(world.map_id):
		load_arena(world.map_id)
	elif session and session.winner >= 0:
		load_arena(world.map_id)
	# Map loads and respawns already deploy their own loadout. A resume must
	# preserve the current weapon, reload and magazines, including in the range.
	if _first_deployment:
		_apply_loadout(loadouts.active_index, Maps.restricts_loadout(world.map_id))
		if session:
			session.sync_player_max_hp()
		_first_deployment = false
	world.process_mode = Node.PROCESS_MODE_INHERIT
	if session:
		session.active = true
	var dead_wait := session != null and (session.respawn > 0.0 or session.awaiting_respawn_confirm)
	player.mouse_captured = not dead_wait
	hud.set_start_overlay(false)
	hud.set_tuning_open(false)
	if dead_wait:
		hud.set_respawn_overlay(true, session.killed_by, session.respawn)
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		hud.set_respawn_overlay(false)
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _enter_menu_mode(open_tuning: bool) -> void:
	_is_playing = false
	if _boundary:
		_boundary.hide()
	hud.set_respawn_overlay(false)
	hud.show_inspection(_first_deployment)
	world.process_mode = Node.PROCESS_MODE_DISABLED
	if session:
		session.active = false
	player.mouse_captured = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.configure_menu(world.map_id, quality, session)
	hud.set_tuning_open(open_tuning)
	hud.set_start_overlay(not open_tuning)

func _input(event: InputEvent) -> void:
	if hud.tuning_open and hud.awaiting_rebind_action != "":
		if hud.try_capture_rebind(event):
			get_viewport().set_input_as_handled()
			return

	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_ESCAPE and room:
				get_viewport().set_input_as_handled()
				room.close()
				return
			if ke.physical_keycode == KEY_TAB and (room or (not _is_playing and hud.get_start_page() == "online")):
				return
			if ke.physical_keycode == KEY_TAB:
				get_viewport().set_input_as_handled()
				if hud.tuning_open:
					_close_settings()
				else:
					_settings_from_menu = not _is_playing
					_enter_menu_mode(true)
				return
			elif ke.physical_keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				if hud.tuning_open:
					_close_settings()
				elif _is_playing:
					_enter_menu_mode(false)
				elif hud.get_start_page() != "home":
					hud.show_start_page("home")
				elif not _first_deployment:
					_enter_play_mode()
				return

	if hud.respawn_open:
		if hud.try_handle_respawn_input(event):
			get_viewport().set_input_as_handled()
		return

	if session and keybinds.matches_event("reset_pos", event):
		return
	player.handle_input_event(event)

func _process(dt: float) -> void:
	if _save_delay > 0.0:
		if _save_delay <= dt:
			_flush_save()
		else:
			_save_delay -= dt
	_showcase.update(
		dt, _first_deployment, hud.round_display.overlay,
		hud.is_showcase_spinning(), hud.is_studio_backdrop(),
		player, get_viewport().get_visible_rect().size.y, world
	)
	var dead_now := session != null and (session.respawn > 0.0 or session.awaiting_respawn_confirm)
	if _boundary and _is_playing:
		var zone: Round.Zone = session.zone if session else (room.zone if room and room.active else null)
		_boundary.visible = zone != null and not dead_now
		if _boundary.visible:
			_boundary.present(zone.center, player.global_position, dt)
	vm_layer.present(player, dead_now or player.avatar.preview or _capture.hide_weapon)
	if session:
		player.avatar.visible = player.avatar.visible and not dead_now
		if hud.respawn_open:
			hud.update_respawn_cooldown(session.respawn)
	hud.update_hud(world.get_zone_name(player.global_position), dt)
	_capture.tick(self)
