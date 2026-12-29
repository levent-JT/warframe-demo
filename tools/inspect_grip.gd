extends SceneTree

# Close camera fixed to the weapon for checking the rear grip, finger
# articulation and trigger guard, independent of recoil and breathing.
const Rig = preload("res://scripts/characters/runner_rig.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var options := OS.get_cmdline_user_args()
	if options.is_empty() or not options[0].ends_with(".png"):
		printerr("Provide a .png output path")
		quit(1)
		return
	var gun := "carbine"
	var hero := "lanxi"
	for option in options:
		if option.begins_with("--hero="): hero = option.trim_prefix("--hero=")
		if option.begins_with("--gun="): gun = option.trim_prefix("--gun=")
	root.msaa_3d = Viewport.MSAA_4X
	var rig := Rig.new()
	rig.setup(false)
	root.add_child(rig)
	rig.choose(hero)
	if not rig.costume or gun not in WeaponSpecs.GUN_ORDER:
		quit(1)
		return
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = .018
	cam.size = .212
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("364251")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("cee3ff")
	sky.ambient_light_energy = 0.8
	sky.tonemap_mode = Environment.TONE_MAPPER_ACES
	cam.environment = sky
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-33,51,0)
	sun.light_energy = 1.57
	root.add_child(sun)
	RenderingServer.global_shader_parameter_set("main_light_direction",Vector3(.76,.62,.32).normalized())
	for k in 47:
		if k==44 and "--fire" in options: rig.fired(gun)
		rig.ads = 1.
		rig.pose(1./60.,0.,0.,Vector3.ZERO,gun,0.)
		rig.costume.follow(rig.skeleton,rig.weapon,rig._grip_anchor,1./60.,Vector3.ZERO,0.,gun)
	var pose := rig.weapon.global_transform
	var offset := Vector3(.31,-.128,-.18)
	if "--left" in options: offset.x *= -1.
	var origin := pose*(rig._grip_anchor+Vector3(0.,0.,-.089))
	cam.position = origin+pose.basis*offset
	cam.look_at(origin,pose.basis.y.normalized())
	await RenderingServer.frame_post_draw
	quit(root.get_texture().get_image().save_png(options[0]))
