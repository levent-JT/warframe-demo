extends SceneTree

# Uniform front, back and portrait views of a live wardrobe. Render each
# panel at native resolution with the actual preview materials and pose.
const Rig = preload("res://scripts/characters/runner_rig.gd")
const Studio = preload("res://scripts/characters/fitting_stage.gd")

func _initialize() -> void:
	_capture.call_deferred()

func _capture() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or not args[0].ends_with(".png") or args[1] not in Studio.Roster.NAMES or args[1]=="runner":
		printerr("Supply a PNG path and wardrobe ID.")
		quit(1)
		return
	var rig := Rig.new()
	var stage := Node3D.new()
	root.add_child(stage)
	stage.add_child(rig)
	rig.setup()
	rig.choose(args[1])
	rig.preview = true
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var backdrop := Studio.new()
	camera.add_child(backdrop)
	backdrop.position.z = -1.
	root.msaa_3d = Viewport.MSAA_4X
	RenderingServer.global_shader_parameter_set("main_light_direction",Vector3(.58,.73,.49).normalized())
	var size := root.size
	var sheet := Image.create(3*size.x,size.y,false,Image.FORMAT_RGB8)
	var gun := "triad" if args[1]=="qizou" else "kite"
	var angles := [PI-.28,.48,PI+.30]
	for i in 3:
		rig.reset_motion()
		rig.clock = 0.
		var dt := 1./60.
		for tick in 60:
			rig.pose(dt,angles[i],0.,Vector3.ZERO,gun,0.)
			rig.costume.follow(rig.skeleton,rig.weapon,rig._grip_anchor,dt,Vector3.ZERO,angles[i],gun)
		rig._key.visible = true
		rig._rim.visible = true
		rig._key.position = rig.basis.inverse()*Vector3(-1.45,2.58,1.4)
		rig._rim.position = rig.basis.inverse()*Vector3(1.28,1.89,-1.01)
		rig._key.light_energy = 6.5
		rig._rim.light_energy = 8.1
		var pivot := Vector3(0.,.94,0.)
		camera.size = 2.15
		if i==2:
			camera.size = 1.03
			pivot = rig.to_global(rig.costume.body[2].origin)+Vector3.UP*.03
		camera.position = pivot+Vector3(0.,.26,4.)
		camera.look_at(pivot)
		backdrop.present(camera,rig,true)
		await RenderingServer.frame_post_draw
		var panel := root.get_texture().get_image()
		panel.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(panel,Rect2i(Vector2i.ZERO,size),Vector2i(i*size.x,0))
	quit(sheet.save_png(args[0]))
