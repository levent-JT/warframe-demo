extends Node3D

const Quality = preload("res://scripts/core/graphics_quality.gd")
const GunViewport = preload("res://scripts/weapons/viewmodel_viewport.gd")

# Shared player, presentation and audio survive arena changes.
var config: ParkourConfig
var keybinds: KeybindManager
var audio: TacticalAudio
var world: WorldBuilder
var player: PlayerController
var hud: TacticalHud
var vm_camera: Camera3D
var vm_layer: CanvasLayer
var svp: SubViewport
var quality := Quality.MAXED
var fitting := preload("res://scripts/characters/fitting_stage.gd").new()
const Round = preload("res://scripts/world/offline_round.gd")
const Maps = preload("res://scripts/world/circuit_maps.gd")
var session: Round
var sys_font := SystemFont.new()

var _feedback := preload("res://scripts/core/combat_feedback_router.gd").new()
var _save_delay := 0.0
var _is_playing: bool = false
var _first_deployment := true
var _capture := preload("res://scripts/presentation/capture_director.gd").new()
var _display_zoom := 0.0

func _ready() -> void:
	# Sample both cameras and the HUD after the player has consumed this frame's input.
	process_priority = 20
	# Raw zero-coalescing mouse input for crisp CS-grade aiming!
	Input.use_accumulated_input = false

	config = ParkourConfig.new()
	keybinds = KeybindManager.new()
	keybinds.load_all(config)
	WeaponSpecs.lance_skin = config.lance_skin
	WeaponSpecs.optic_1x = config.optic_1x
	quality = config.graphics_level
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--hero=") and arg.get_slice("=",1) in preload("res://scripts/characters/roster.gd").NAMES:
			config.hero = arg.get_slice("=",1)
		if arg.begins_with("--quality=") and arg.get_slice("=",1).is_valid_int():
			quality = Quality.clamp_level(arg.get_slice("=",1).to_int())
	Quality.apply_global(quality)

	audio = TacticalAudio.new()
	add_child(audio)

	sys_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Segoe UI"])

	player = PlayerController.new()
	add_child(player)
	player.avatar.detail = quality==Quality.MAXED
	player.setup(config, keybinds, audio)
	player.camera.add_child(fitting)
	fitting.position.z = -1.0
	fitting.apply_quality(quality)
	player.mouse_captured = false

	var initial := 1
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--gun=") and arg.get_slice("=",1) in WeaponSpecs.GUN_ORDER:
			player.selected_gun = arg.get_slice("=",1)
		if arg.begins_with("--map="):
			initial = clampi(arg.get_slice("=",1).to_int(),0,Maps.NAMES.size()-1)
	load_arena(initial)
	_build_viewmodel_viewport()

	hud = TacticalHud.new()
	add_child(hud)
	hud.setup(player, config, keybinds, sys_font)

	_connect_signals()
	_enter_menu_mode(false)
	_capture.parse(self)

func load_arena(id: int) -> void:
	_feedback.bind_world(null)
	if audio: audio.stop_world()
	if world:
		world.free()
	session = null
	world = WorldBuilder.new()
	add_child(world)
	world.build_all(sys_font,id)
	_feedback.bind_world(world)
	Quality.apply_world(quality,world)
	var sun := world.get_node_or_null("StadiumSun") as DirectionalLight3D
	if sun:
		fitting.set_arena_sun_direction(sun.basis.z.normalized())
	_sync_studio_sun(fitting.visible)
	if id>0:
		session = Round.new()
		world.add_child(session)
		session.setup(world,player,world.arena.grid,sys_font)
		session.finished.connect(_enter_menu_mode.bind(false))
	var large_map := world.arena != null and world.arena.is_large_world
	player.camera.far = 1400.0 if large_map else 360.0
	player.spawn_pos = world.arena.spawns[0] if (id>0 and world.arena and not world.arena.spawns.is_empty()) else Vector3(0,0.08,16)
	player.reset_position()
	if id>0 and world.arena:
		player.yaw = world.arena.spawn_yaw
	player.pitch = -0.11
	player.snap_camera()
	if hud:
		hud.configure_menu(id,quality,session)

func _build_viewmodel_viewport() -> void:
	var studio := GunViewport.new()
	add_child(studio)
	studio.setup(player)
	vm_layer = studio
	vm_camera = studio.camera
	svp = studio.viewport_3d
	player.perspective_changed.connect(_set_viewport)
	_set_viewport(player.cam_rig.third_person)
	Quality.apply_viewport(quality,get_viewport(),svp)

func _set_viewport(third: bool) -> void:
	vm_layer.visible = not third
	svp.render_target_update_mode = SubViewport.UPDATE_DISABLED if third else SubViewport.UPDATE_ALWAYS

func _sync_studio_sun(studio_active: bool) -> void:
	if world == null:
		return
	var sun := world.get_node_or_null("StadiumSun") as DirectionalLight3D
	if sun:
		sun.visible = not studio_active

func set_quality(level: int) -> void:
	var lvl := Quality.clamp_level(level)
	if lvl==quality: return
	quality = lvl
	player.avatar.set_detail(lvl >= Quality.MAXED)
	Quality.apply(lvl,get_viewport(),svp,world)
	fitting.apply_quality(lvl)

func _queue_save() -> void:
	_save_delay = 0.28

func _flush_save() -> void:
	if _save_delay <= 0.0: return
	_save_delay = 0.0
	keybinds.save_all(config)

func _exit_tree() -> void:
	_flush_save()

func _connect_signals() -> void:
	player.cancel_triggered.connect(func(f: String, t: String, s: float): hud.push_cancel_event(f, t, s))
	player.preferences_changed.connect(_queue_save)
	_feedback.connect_player(player,hud,audio)

	hud.connect_menu(load_arena,func(level: int):
		set_quality(level)
		config.graphics_level = level
		keybinds.save_all(config)
	)
	hud.resume_requested.connect(_enter_play_mode)
	hud.settings_changed.connect(_queue_save)
	hud.sniper_skin_changed.connect(func(skin_id: String):
		config.lance_skin = skin_id
		player.avatar.refresh_weapon_skin()
		keybinds.save_all(config)
	)
	hud.optic_1x_changed.connect(func(optic_id: String):
		config.optic_1x = optic_id
		keybinds.save_all(config)
	)

func _enter_play_mode() -> void:
	_flush_save()
	fitting.present(player.camera,player.avatar,false)
	_sync_studio_sun(false)
	_first_deployment = false
	player.avatar.preview = false
	_is_playing = true
	hud.show_inspection(false)
	if session and session.winner>=0:
		load_arena(world.map_id)
	world.process_mode = Node.PROCESS_MODE_INHERIT
	if session:
		session.active = true
	player.mouse_captured = not session or session.respawn<=0
	hud.set_start_overlay(false)
	hud.set_tuning_open(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _enter_menu_mode(open_tuning: bool) -> void:
	_is_playing = false
	hud.show_inspection(_first_deployment)
	world.process_mode = Node.PROCESS_MODE_DISABLED
	if session:
		session.active = false
	player.mouse_captured = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.configure_menu(world.map_id,quality,session)
	hud.set_tuning_open(open_tuning)
	hud.set_start_overlay(not open_tuning)

func _input(event: InputEvent) -> void:
	# Priority 1: Active Keybind Capture in Settings UI
	if hud.tuning_open and hud.awaiting_rebind_action != "":
		if hud.try_capture_rebind(event):
			get_viewport().set_input_as_handled()
			return

	# Priority 2: Global Tab (Settings/Keybinds) & Esc (Pause/Resume)
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_TAB:
				get_viewport().set_input_as_handled()
				if hud.tuning_open:
					_enter_play_mode()
				else:
					_enter_menu_mode(true)
				return
			elif ke.physical_keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				if _is_playing:
					_enter_menu_mode(false)
				else:
					_enter_play_mode()
				return

	if session and keybinds.matches_event("reset_pos",event):
		return
	player.handle_input_event(event)

func _process(dt: float) -> void:
	if _save_delay > 0.0:
		if _save_delay <= dt: _flush_save()
		else: _save_delay -= dt
	# The initial menu frames the suit opposite the map list. An actual pause
	# always retains the player's own camera and pose.
	player.avatar.preview = _first_deployment and hud.round_display.overlay and player.cam_rig.third_person
	if player.avatar.preview:
		if hud._start_overlay.spinning: player.avatar.display_angle += dt*.72
		var camera := player.camera
		var small := player.avatar.hero=="nahida"
		_display_zoom = lerpf(_display_zoom,player.avatar.display_zoom,1.0-exp(-16.0*dt))
		var depth := 2.74 if small else 3.02
		const OfficialLayout = preload("res://scripts/characters/layouts/official_layout.gd")
		var head := 1.298 if small else (float(OfficialLayout.get_profile(player.avatar.hero).head_focus) if OfficialLayout.has_profile(player.avatar.hero) else (1.54 if player.avatar.hero=="aha" else 1.524))
		var focus := lerpf(0.765 if small else 0.882,head,_display_zoom)
		camera.fov = lerpf(43.5,13.0,_display_zoom)
		var panel_ratio := 522.0/get_viewport().get_visible_rect().size.y
		var offset := depth*tan(deg_to_rad(camera.fov/2))*panel_ratio
		camera.global_position = player.global_position+Vector3(-offset,focus+depth*0.052,depth)
		camera.rotation = Vector3(-0.052,0,0)
	var studio_active: bool = player.avatar.preview and hud._start_overlay.studio
	fitting.present(player.camera,player.avatar,studio_active)
	_sync_studio_sun(fitting.visible)
	vm_camera.global_transform = player.camera.global_transform
	if session:
		player.avatar.visible = player.avatar.visible and session.respawn<=0
	hud.update_hud(world.get_zone_name(player.global_position), dt)
	_capture.tick(self)
