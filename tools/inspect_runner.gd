extends SceneTree

# Offline contact sheet for checking the actual game mesh and solver.
const Runner = preload("res://scripts/characters/runner_rig.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	root.msaa_3d = Viewport.MSAA_4X
	var stage := Node3D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.1
	camera.position = Vector3(0,1.25,5.5)
	camera.look_at(Vector3(0,0.91,0))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("343f49")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c2d1db")
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	camera.environment = env
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.scale = Vector3.ONE*12
	var surface := StandardMaterial3D.new()
	surface.albedo_color = Color("28303a")
	ground.material_override = surface
	stage.add_child(ground)
	_light(stage,Vector3(-0.71,-0.75,0),Color("ffe8d0"),1.4,true)
	_light(stage,Vector3(-0.36,2.55,0),Color("b1e4ff"),1.84,false)
	_light(stage,Vector3(-0.29,1.13,0),Color("d7ecff"),0.65,false)
	var rigs: Array[Runner] = []
	var duo := "--duo" in args
	var cast := "--cast" in args
	var face := "--portrait" in args
	var layout := 2 if cast or duo else 3
	var mid := (layout-1)*0.5
	if face:
		camera.size = 0.69
		camera.position = Vector3(0,1.453,5.5)
		camera.rotation = Vector3.ZERO
	if "--grip" in args:
		camera.size = .93
		camera.position = Vector3(0,1.105,5.5)
		camera.rotation = Vector3.ZERO
	if "--portrait" in args and "--roster" in args: camera.position.y = 1.392
	RenderingServer.global_shader_parameter_set("main_light_direction",Vector3(-0.48,0.76,0.54).normalized())
	for i in layout:
		var rig := Runner.new()
		rig.setup(false)
		stage.add_child(rig)
		rig.position.x = (i-1)*1.23
		if duo:
			rig.position.x = (i-mid)*((.685 if "--gesture" in args else .521) if face else (.94 if "--grip" in args else 1.25))
			if face: rig.position.y = -.050
			rig.choose(["jifeng","qizou"][i])
		elif "--roster" in args:
			rig.position.x = (i-1)*(0.47 if face else (0.79 if "--grip" in args else 1.12))
			if face: rig.position.y = -0.104
			rig.choose(["lanxi","feijin","yetang"][i])
		elif cast:
			rig.position.x = (i-0.5)*(0.58 if face else 1.25)
			if face: rig.position.y = [-0.104,0.132][i]
			rig.choose(["keqing","nahida"][i])
		elif "--keqing" in args or "--nahida" in args:
			rig.choose("keqing" if "--keqing" in args else "nahida")
		if "--gesture" in args and rig.costume:
			rig.costume.cloth.age = 1.54
			rig.clock = 1.54
		rigs.append(rig)
	# A real-time turntable of the playable models. Set --fixed-fps 60.
	var turntable := "--turntable" in args
	var stream: FileAccess
	if turntable:
		if not (("--roster" in args or duo) and "--preview" in args and args[0].ends_with(".mjpg")):
			printerr("Turntable requires a .mjpg output with --preview and either --duo or --roster")
			quit(1)
			return
		stream = FileAccess.open(args[0],FileAccess.WRITE)
		if not stream:
			printerr("Cannot write the turntable")
			quit(1)
			return
	var fps := 60.0 if turntable else 30.0
	var frames := 600 if turntable else (240 if "--motion" in args else 1)
	for frame in range(-int(fps),frames):
		var seconds := maxf(frame/fps,0.0)
		var close := 1.0-smoothstep(.74,2.63,seconds)+.90*smoothstep(7.93,9.55,seconds)
		if turntable:
			camera.size = lerpf(2.064,.797,close)
			var target := Vector3(0,lerpf(.901,1.50,close),0)
			camera.position.y = target.y+.53*(1.-close)
			camera.look_at(target)
		for i in layout:
			var rig := rigs[i]
			var yaw: float = [3.57,1.58,-0.25][i]
			if "--roster" in args: yaw = PI+(1.0-i)*0.31
			if duo: yaw = PI+(mid-i)*.48
			if "--rear" in args: yaw += PI
			if "--side" in args: yaw = PI*.5
			if "--other" in args: yaw = PI*1.5
			if cast: yaw = PI+(i*2.0-1.0)*0.26
			if turntable:
				var t := clampf((seconds-1.96)/6.42,0.,1.)
				rig.position.x = (i-mid)*lerpf(1.27 if duo else 1.14,.655 if duo else .465,close)
				yaw = PI+(mid-i)*.23 + TAU*t - sin(TAU*t)*.78
			var speed := 0.0
			if "--motion" in args:
				rig.position.x = (i-1)*1.23+0.12
			var pitch := -0.14
			if "--stride" in args:
				speed = 8.4
				rig.stride = i*0.21
			if "--motion" in args:
				yaw = [3.08,1.58,-0.16][i]+0.17*sin(frame*PI/120.0)
				speed = 8.4*smoothstep(36,71,frame)*(1-smoothstep(167,205,frame))
				rig.duck = smoothstep(97,109,frame)*(1.0-smoothstep(119,132,frame))
				rig.dive = rig.duck
				if frame>=148 and frame<168:
					rig.roll = (frame-148)/20.0
				else:
					rig.roll = 0.0
				rig.ads = smoothstep(191,222,frame)
				pitch = -0.23+rig.ads*0.29
			if "--parkour" in args:
				yaw = 1.58
				rig.dive = 1.0 if i==0 else 0.0
				rig.duck = rig.dive
				rig.roll = 0.39 if i==1 else 0.0
				rig.air = 1.0 if i==2 else 0.0
				rig._launch = rig.air
			if "--slide" in args:
				yaw = [3.1,1.58,-0.16][i]
				rig.dive = 1.0
				rig.duck = 1.0
			if "--roll" in args:
				yaw = 1.58
				rig.roll = [0.22,0.41,0.58][i]
			if "--low" in args:
				rig.set_distance(18)
			var vel := Basis(Vector3.UP,yaw)*Vector3.FORWARD*speed
			if "--preview" in args: rig.preview = true
			var gun: String = ["triad","breach","loom"][i] if "--roster" in args else "carbine"
			if duo: gun = ["kite","triad"][i]
			if "--heavy" in args: gun = "cyclone"
			rig.pose(1.0/fps,yaw,pitch,vel,gun,0)
			if rig.costume:
				if "--blink" in args: rig.costume.cloth.age = 2.74
				rig.costume.follow(rig.skeleton,rig.weapon,rig._grip_anchor,1.0/fps,vel,yaw,rig.grip)
		await RenderingServer.frame_post_draw
		if frame>=0:
			if stream:
				stream.store_buffer(root.get_texture().get_image().save_jpg_to_buffer(.97))
				continue
			var path := args[0] if frames==1 else args[0]+"/stride_%04d.png"%frame
			if root.get_texture().get_image().save_png(path)!=OK:
				quit(1)
				return
	if stream: stream.close()
	quit()

func _light(group: Node,angles: Vector3,tint: Color,energy: float,shadows: bool) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = angles
	sun.light_color = tint
	sun.light_energy = energy
	sun.shadow_enabled = shadows
	sun.directional_shadow_max_distance = 12.0
	group.add_child(sun)
