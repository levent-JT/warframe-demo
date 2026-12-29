extends SceneTree

# Deterministic eye offsets after impulses and sweeps against real static geometry.
var rig := PlayerCameraRig.new()
var cfg := ParkourConfig.new()
var camera := Camera3D.new()
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	root.add_child(camera)
	rig.setup(cfg,camera,Vector3.ZERO)
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0,4.0,0.2)
	col.shape = shape
	wall.add_child(col)
	wall.position = Vector3(1.0,1.7,1.5)
	root.add_child(wall)
	var roof := StaticBody3D.new()
	var ceiling := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(3.0,0.20,5.0)
	ceiling.shape = slab
	roof.add_child(ceiling)
	roof.position = Vector3(6.0,1.20,1.6)
	root.add_child(roof)
	var floor_body := StaticBody3D.new()
	var ground := CollisionShape3D.new()
	var tile := BoxShape3D.new()
	tile.size = Vector3(6.0,0.2,6.0)
	ground.shape = tile
	floor_body.add_child(ground)
	floor_body.position = Vector3(-8,-0.10,1.5)
	root.add_child(floor_body)
	await physics_frame
	await physics_frame
	var baseline := trajectory(120)
	for fps in [30,60,240]:
		var values := trajectory(fps)
		var delta := Vector3.ZERO
		for i in values.size():
			var diff := (values[i]-baseline[i]).abs()
			delta = delta.max(diff)
		print("physics ",fps," Hz, max differences (eye, tilt, FOV) ",delta)
		expect(delta.x<0.003 and delta.y<0.001 and delta.z<0.05,"Simulation step dependence at %d Hz"%fps)
	test_render_samples()
	test_boom()
	for fps in [30,60,120,240]:
		test_corner(fps,8.0)
		test_corner(fps,24.0)
	test_roof()
	test_floor_drop()
	quit(1 if failures else 0)

func step(dt: float, state: String, t := 0.0) -> void:
	var roll := cfg.roll_duration-t-dt if state=="ROLL" else 0.0
	rig.update_physics_feel(dt,false,Vector3(3.0,0,-19),state,"NONE",state in ["ROLL","SLIDE"],"rifle","carbine",0,roll,1.0,Vector3.ZERO)

func trajectory(hz: int) -> Array[Vector3]:
	rig.reset(Vector3.ZERO)
	var dt := 1.0/hz
	var values: Array[Vector3] = []
	var last_height := rig.eye_height
	var last_dy := 0.0
	var max_delta := 0.0
	var max_step := 0.0
	var max_pitch_step := 0.0
	for i in range(2*hz):
		var t := float(i)/hz
		var state := "RUN"
		if t < 0.2:
			state = "SLIDE"
		elif t < 0.3:
			state = "BULLET_JUMP"
		elif t < 0.5:
			state = "DOUBLE_JUMP"
		elif t < 0.8:
			state = "ROLL"
		elif t < 1.1:
			state = "AIR"
		var last_pitch := rig.cam_pitch_offset
		if i==0:
			rig.add_fov_kick(4.8)
		if i==hz/5:
			rig.add_fov_kick(5.0)
			rig.add_dip_impulse(-1.0)
			rig.set_pitch_offset(-0.012)
		if i==11*hz/10:
			rig.add_dip_impulse(-2.1)
		step(dt,state,t-0.5)
		max_pitch_step = maxf(max_pitch_step,absf(last_pitch-rig.cam_pitch_offset))
		var height := rig.eye_height+rig.cam_dip
		var dy := height-last_height
		max_step = maxf(max_step,absf(dy))
		max_delta = maxf(max_delta,absf(dy-last_dy))
		last_height = height
		last_dy = dy
		if (i+1)%(hz/30)==0:
			values.append(Vector3(height,rig.cam_roll,rig.current_fov))
	if hz==120:
		print("120 Hz, peak vertical step ",max_step," delta ",max_delta," pitch ",max_pitch_step)
		expect(max_step<0.06 and max_delta<0.025 and max_pitch_step<0.004,"Abrupt slide, launch or landing")
	return values

func test_boom() -> void:
	rig.reset(Vector3.ZERO)
	rig.snap_to(Vector3(0,0,0))
	var near := rig.boom_length
	expect(camera.global_position.z<1.4, "Blocked camera passed through wall")
	var bounce := 0.0
	for frame in 10:
		var eye := Vector3(-2.0 if frame%2==0 else 0.0,rig.eye_height,0.0)
		camera.global_position = eye
		rig._apply_boom(1.0/60.0)
		bounce = maxf(bounce,rig.boom_length-near)
	print("Wall flicker excursion ",bounce)
	expect(bounce<0.001,"Wall edge jitter")
	for frame in 60:
		camera.global_position = Vector3(-2,rig.eye_height,0)
		rig._apply_boom(1.0/60.0)
	expect(rig.boom_length>2.84,"Boom did not recover")

func test_corner(fps: int,speed: float) -> void:
	var dt := 1.0/fps
	var pos := Vector3(-2.0,0,0)
	rig.reset(pos)
	rig.snap_to(pos)
	var previous := rig.boom_length
	var largest := 0.0
	for i in ceili(4.0/(speed*dt)):
		rig.save_sample(pos)
		pos.x += speed*dt
		rig.update_physics_feel(dt,false,Vector3(speed,0,0),"RUN","NONE",false,"rifle","carbine",0,0,1,Vector3.ZERO)
		rig._render_sample(pos,Vector2.ZERO,0.0,dt,1.0)
		largest = maxf(largest,absf(previous-rig.boom_length))
		previous = rig.boom_length
	print("Wall pass ",fps," Hz at ",speed," m/s, max arm step ",largest)
	expect(largest*fps<30.0,"Corner pop")

func test_roof() -> void:
	var dt := 1.0/120.0
	var pos := Vector3(6,0,0)
	rig.reset(pos)
	var min_boom := INF
	var max_h := 0.0
	for i in 60:
		rig.save_sample(pos)
		step(dt,"ROLL",minf(0.33,i*dt))
		rig.update_render_pose(pos,Vector2.ZERO,0,dt)
		min_boom = minf(min_boom,rig.boom_length)
		max_h = maxf(max_h,camera.global_position.y)
	print("Roof, minimum boom ",min_boom," height ",max_h)
	expect(min_boom>2.75 and max_h<0.94,"Low ceiling clip or camera collapsed")

func test_render_samples() -> void:
	var reference: Array[Vector3] = []
	for fps in [30,60,120,240]:
		var pos := Vector3(-8,0,0)
		rig.shoulder = 1.0
		rig.reset(pos)
		rig.snap_to(pos)
		var max_difference := 0.0
		var last_y := camera.global_position.y
		var last_dy := 0.0
		var landing := 0.0
		var dt := 1.0/120
		for tick in 240:
			rig.save_sample(pos)
			if tick==36:
				rig.shoulder = -1.0
			if tick==60:
				rig.add_dip_impulse(-2.1)
			var vy := 24.0 if tick<30 else (-24.0 if tick<60 else 0.0)
			pos.y += vy*dt
			rig.update_physics_feel(dt,tick>92 and tick<130,Vector3.UP*vy,"AIR" if tick<60 else "IDLE","NONE",false,"rifle","carbine",0,0,1,Vector3.ZERO)
			for sample in range(1,3):
				var elapsed: int = tick*2+sample
				if elapsed%(240/fps):
					continue
				var alpha := sample*0.5
				rig._render_sample(pos,Vector2.ZERO,0.0,1.0/fps,alpha)
				expect(absf(rig.render_body_position.y-(pos.y-vy*dt*(1.0-alpha)))<0.00001,"Body interpolation")
				if elapsed%8==0:
					if fps==30:
						reference.append(camera.global_position)
					else:
						max_difference = maxf(max_difference,camera.global_position.distance_to(reference[elapsed/8-1]))
				var y := camera.global_position.y
				var dy := y-last_y
				if tick>=60:
					landing = maxf(landing,absf(dy-last_dy))
				last_y = y
				last_dy = dy
		print("Render ",fps," FPS, max camera difference ",max_difference,", landing delta ",landing)
		expect(max_difference<0.001,"Render rate dependence")
		if fps==120:
			expect(landing<0.06,"Hard landing snap")
	rig.shoulder = 1.0
	rig.third_person = false
	var spawn := Vector3(-7,0,0)
	rig.reset(spawn)
	rig.apply_mouse_motion(Vector2(200,-30),"IDLE","carbine",Callable())
	rig.update_render_pose(spawn,Vector2.ZERO,0.0,1.0/60)
	expect(camera.global_position.is_equal_approx(spawn+Vector3.UP*rig.STAND_EYE_HEIGHT),"First person eye")
	expect(camera.global_basis.z.is_equal_approx(-rig.get_camera_forward()),"Mouse lag")
	expect(is_equal_approx(camera.rotation.y,-deg_to_rad(200*0.022)),"Raw sensitivity")
	rig.third_person = true

func test_floor_drop() -> void:
	var dt := 1.0/120.0
	var pos := Vector3(-8,4,0)
	rig.reset(pos)
	rig.pitch = 0.55
	rig.snap_to(pos)
	var min_reach := 1.0
	var min_height := INF
	for i in 60:
		rig.save_sample(pos)
		var vy := -24.0 if i<20 else 0.0
		pos.y = maxf(0,pos.y+vy*dt)
		rig.update_physics_feel(dt,false,Vector3.UP*vy,"AIR" if i<20 else "IDLE","NONE",false,"rifle","carbine",0,0,1,Vector3.ZERO)
		rig._render_sample(pos,Vector2.ZERO,0.0,dt,1.0)
		min_reach = minf(min_reach,rig._reach)
		min_height = minf(min_height,camera.global_position.y)
	print("Drop at +31 deg, minimum arm ratio ",min_reach," and height ",min_height)
	expect(min_reach>0.999 and min_height>0.17,"False landing occlusion")
