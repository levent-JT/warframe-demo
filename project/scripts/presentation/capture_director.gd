extends RefCounted

const Round = preload("res://scripts/world/offline_round.gd")

var _capture_path: String = ""
var _capture_view: String = "spawn"
var _capture_frames: int = 0

func parse(game) -> void:
	var player: PlayerController = game.player
	var hud: TacticalHud = game.hud
	var session: Round = game.session
	var world: WorldBuilder = game.world
	for arg: String in OS.get_cmdline_user_args():
		if arg=="--close": player.avatar.display_zoom = 1.0
		if arg=="--arena-preview": hud._start_overlay.set_studio(false)
		if arg.begins_with("--capture="):
			_capture_path = arg.substr(10)
		elif arg.begins_with("--capture-view="):
			_capture_view = arg.substr(15).strip_edges().to_lower()
	if _capture_path != "":
		hud.set_start_overlay(_capture_view=="menu")
		hud.set_tuning_open(_capture_view=="settings")
		if _capture_view=="live" and session:
			world.process_mode = Node.PROCESS_MODE_INHERIT
			session.active = true
			player.position = Vector3(26,0.02,7)
			player.yaw = PI
			player.pitch = -0.08
			player.snap_camera()
		elif _capture_view not in ["menu","settings"]:
			apply_view(game,_capture_view)

func apply_view(game,view_name: String) -> void:
	var player: PlayerController = game.player
	var config: ParkourConfig = game.config
	var vm_camera: Camera3D = game.vm_camera
	player.reset_position()
	player.set_perspective(view_name not in ["ads","wsp","ak","katana","reload","first"])
	player.active_weapon = "rifle"
	player.selected_gun = WeaponSpecs.DEFAULT_GUN
	player.ads_blend = 0.0
	player.current_fov = config.base_fov

	match view_name:
		"shoulder":
			player.ads_blend = 1.0
			player.current_fov = WeaponSpecs.ads_vfov(player.selected_gun, config.base_fov)
		"scope","first_scope":
			player.set_perspective(view_name=="scope")
			player.selected_gun = "awp"
			player.current_fov = WeaponSpecs.ads_vfov("awp", config.base_fov)
			player.ads_blend = 1.0
		"first_awp","first_barrett","first_m4","first_ak","first_wsp","first_knell","first_latron","first_bow","first_smart_pistol","first_deagle","first_furis","first_glock":
			player.set_perspective(false)
			player.selected_gun = view_name.substr(6)
		"awp","barrett","m4","ak","wsp","knell","latron","bow","smart_pistol","deagle","furis","glock":
			player.selected_gun = view_name
		"closeup":
			player.position = Vector3(0.0, 0.08, 12.2)
			player.yaw = 0.0
			player.pitch = -0.09
		"closeup_keqing":
			player.position = Vector3(-2.5, 0.08, 11.4)
			var delta := Vector3(-3.2, 1.18, 9.5) - (player.position + Vector3(0.0, PlayerController.STAND_EYE_HEIGHT, 0.0))
			player.yaw = atan2(-delta.x, -delta.z)
			player.pitch = atan2(delta.y, Vector2(delta.x, delta.z).length())
		"closeup_nahida":
			player.position = Vector3(2.5, 0.08, 11.4)
			var delta := Vector3(3.2, 0.98, 9.5) - (player.position + Vector3(0.0, PlayerController.STAND_EYE_HEIGHT, 0.0))
			player.yaw = atan2(-delta.x, -delta.z)
			player.pitch = atan2(delta.y, Vector2(delta.x, delta.z).length())
		"ads":
			player.ads_blend = 1.0
			player.current_fov = WeaponSpecs.ads_vfov(player.selected_gun, config.base_fov)
		"katana":
			player.active_weapon = "blade"
		"reload":
			player.selected_gun = "m4"
			player.combat_sys.ammo["m4"] = 12
			player.reload_duration = 2.0
			player.reload_timer = player.reload_duration * 0.48
		"arena":
			player.position = Vector3(0.0, 33.0, 31.0)
			player.yaw = 0.0
			player.pitch = deg_to_rad(-47.0)
			player.set_perspective(false)
			game._set_viewport(true)
			player.viewmodel.visible = false
		_:
			pass

	player.snap_camera()
	player.viewmodel.update_rig(player, 0.35)
	vm_camera.global_transform = player.camera.global_transform

func tick(game: Node) -> void:
	if _capture_path != "":
		_capture_frames += 1
		if _capture_frames == 144:
			var error := game.get_viewport().get_texture().get_image().save_png(_capture_path)
			game.get_tree().quit(error)
