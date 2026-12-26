extends Node3D

# Main scene orchestrator: wires WorldBuilder (Poly Haven PBR + HDRI + Military Props),
# PlayerController (120Hz Parkour 2.0 + CS Standard Sensitivity + Custom Keybinds),
# Viewmodel SubViewport, TacticalAudio, and TacticalHud.

var config: ParkourConfig
var keybinds: KeybindManager
var audio: TacticalAudio
var world: WorldBuilder
var player: PlayerController
var hud: TacticalHud
var vm_camera: Camera3D

var _impact_frame := -1
var _is_playing: bool = false

func _ready() -> void:
	# Sample both cameras and the HUD after the player has consumed this frame's input.
	process_priority = 20
	# Raw zero-coalescing mouse input for crisp CS-grade aiming!
	Input.use_accumulated_input = false

	config = ParkourConfig.new()
	keybinds = KeybindManager.new()
	keybinds.load_all(config)

	audio = TacticalAudio.new()
	add_child(audio)

	var sys_font := SystemFont.new()
	sys_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Segoe UI"])

	world = WorldBuilder.new()
	add_child(world)
	world.build_all(sys_font)

	player = PlayerController.new()
	add_child(player)
	player.setup(config, keybinds, audio)
	player.mouse_captured = false

	# Dedicated Viewmodel SubViewport (layer 2 only, shares main World3D HDRI & lights, ZERO wall clipping!)
	var vm_layer := CanvasLayer.new()
	vm_layer.layer = 1
	add_child(vm_layer)

	var svc := SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vm_layer.add_child(svc)

	var svp := SubViewport.new()
	svp.transparent_bg = true
	svp.own_world_3d = false
	svp.world_3d = get_viewport().world_3d
	svp.msaa_3d = Viewport.MSAA_DISABLED
	svc.add_child(svp)

	vm_camera = Camera3D.new()
	vm_camera.cull_mask = 2
	vm_camera.fov = ViewmodelRig.VIEW_FOV
	vm_camera.near = 0.02
	vm_camera.far = 8.0
	svp.add_child(vm_camera)

	hud = TacticalHud.new()
	add_child(hud)
	hud.setup(player, config, keybinds, sys_font)

	player.cancel_triggered.connect(func(f: String, t: String, s: float): hud.push_cancel_event(f, t, s))
	player.hit_confirmed.connect(func(k: bool, hs: bool): hud.trigger_hitmarker(k, hs))
	player.shot_fired.connect(func(a: Vector3, b: Vector3, n: Vector3, hit_world: bool, surf: String):
		world.spawn_tracer(a, b)
		if hit_world:
			world.spawn_bullet_hole(b, n, surf)
			var sound := _impact_frame != Engine.get_process_frames()
			_impact_frame = Engine.get_process_frames()
			if surf == "metal":
				world.spawn_sparks(b, n, 9, Color(1.0, 0.78, 0.30))
				if sound:
					audio.play("impact_metal", -10.5, 1.0, 0.14)
			else:
				world.spawn_sparks(b, n, 6, Color(0.86, 0.82, 0.76))
				if sound:
					audio.play("impact_concrete", -11.5, 1.0, 0.12)
		elif surf == "armor":
			world.spawn_sparks(b, n, 10, Color(1.0, 0.54, 0.14))
	)
	player.wall_hop_fx.connect(func(pt: Vector3, n: Vector3): world.spawn_sparks(pt, n, 8, Color(0.98, 0.62, 0.16)))
	player.bullet_jump_fx.connect(func(pos: Vector3, dir: Vector3): world.spawn_bullet_jump_ring(pos, dir))
	player.slam_shockwave_fx.connect(func(pos: Vector3): world.spawn_slam_shockwave(pos))
	player.slam_preview_updated.connect(func(vis: bool, wp: Vector3): world.set_slam_preview(vis, wp))

	hud.resume_requested.connect(_enter_play_mode)
	hud.reset_pos_requested.connect(func(): player.reset_position())
	hud.settings_changed.connect(func(): keybinds.save_all(config))

	_enter_menu_mode(false)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_capture_path = arg.substr(10)
			hud.set_start_overlay(false)
			hud.set_tuning_open(false)

var _capture_path: String = ""
var _capture_frames: int = 0

func _enter_play_mode() -> void:
	_is_playing = true
	player.mouse_captured = true
	hud.set_start_overlay(false)
	hud.set_tuning_open(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _enter_menu_mode(open_tuning: bool) -> void:
	_is_playing = false
	player.mouse_captured = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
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

	player.handle_input_event(event)

func _process(dt: float) -> void:
	vm_camera.global_transform = player.camera.global_transform
	hud.update_hud(world.get_zone_name(player.global_position), dt)
	if _capture_path != "":
		_capture_frames += 1
		if _capture_frames == 8:
			get_viewport().get_texture().get_image().save_png(_capture_path)
			get_tree().quit()
