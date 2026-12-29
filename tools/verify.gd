extends SceneTree

const Maps = preload("res://scripts/world/circuit_maps.gd")
var issues := 0
var rays := 0
var game

func _initialize() -> void:
	verify.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		issues += 1

func verify() -> void:
	seed(13)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var p: PlayerController = game.player
	check(p.cam_rig.third_person,"Default perspective")
	verify_rig(p)
	for id in range(1,11):
		if id!=1:
			game.load_arena(id)
		game.world.process_mode = Node.PROCESS_MODE_INHERIT
		await physics_frame
		await physics_frame
		var session = game.session
		check(get_nodes_in_group("target_bots").size()==5,"Rival count")
		var grid: AStarGrid2D = session.grid
		var shape := CapsuleShape3D.new()
		shape.radius = p.PLAYER_RADIUS
		shape.height = p.STAND_HEIGHT
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.collision_mask = 1
		var space := p.get_world_3d().direct_space_state
		for pos: Vector3 in Maps.SPAWNS:
			var cell := Vector2i(roundi(pos.x),roundi(pos.z))
			check(not grid.is_point_solid(cell) and not grid.get_id_path(Vector2i(0,28),cell).is_empty(),"Map %d inaccessible spawn %s" % [id,pos])
			q.transform = Transform3D(Basis.IDENTITY,pos+Vector3.UP*p.STAND_HEIGHT*0.5)
			check(space.intersect_shape(q).is_empty(),"Map %d occupied spawn %s" % [id,pos])
			check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(pos,pos-Vector3.UP,1)).is_empty(),"Missing floor")
		game._enter_play_mode()
		for tick in 480:
			await physics_frame
		if id==1 and '--quick' not in OS.get_cmdline_user_args():
			for f in 6500:
				await process_frame
				if session.winner>=0:
					break
			print("After ",session.seconds," s  ",session.scores)
			check(session.winner>0,"AI did not finish a match")
		var moved := 0
		for slot in range(1,6):
			if session.fighters[slot].position.distance_to(Maps.SPAWNS[slot])>1.0:
				moved += 1
		print("MAP ",id,"  bots moved ",moved,"  score ",session.scores,"  player hp ",session.hp)
		check(moved>=4,"Map %d path stalled" % id)
		game._enter_menu_mode(false)
		var stamp: float = session.seconds
		await physics_frame
		check(stamp==session.seconds,"Clock didn't pause")
	var last_round = game.session
	last_round.scores[0] = 14
	var opponent = last_round.fighters[1]
	opponent.return_to(Maps.SPAWNS[1])
	opponent.take_damage(120.0,Vector3.FORWARD)
	check(last_round.winner==0 and not game._is_playing,"Win condition")
	game._enter_play_mode()
	check(game.session.winner==-1 and game.session.scores[0]==0,"Restart score")
	await shooting(p)
	game.load_arena(0)
	game._enter_play_mode()
	await physics_frame
	check(get_nodes_in_group("target_bots").size()==10,"Range restore")
	await movement(p)
	await air_links(p)
	p.shot_fired.connect(func(_a,_b,_n,_w,_s): rays += 1)
	for third in [true,false]:
		p.set_perspective(third)
		await process_frame
		check(game.vm_layer.visible!=third,"Viewport switch")
		for gun in WeaponSpecs.GUN_ORDER:
			var event := InputEventKey.new()
			var slot := WeaponSpecs.GUN_ORDER.find(gun)
			event.physical_keycode = [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,KEY_0,KEY_MINUS][slot]
			event.pressed = true
			p.handle_input_event(event)
			check(p.selected_gun==gun,"Key selection "+gun)
			rays = 0
			p.combat_sys.shoot_cooldown = 0
			p.combat_sys.queue_fire_tap()
			p.combat_sys.tick_trigger(0.01,false,true,false)
			check(p.get_current_ammo()==p.get_current_max_ammo()-1,"Magazine "+gun)
			check(rays==int({"shotgun":9,"breach":9,"loom":5}.get(gun,1)),"Shot pattern "+gun)
			if gun=="triad":
				for i in 30: p.combat_sys.tick_trigger(1.0/120,true,true,false)
				check(p.get_current_ammo()==24,"One press must fire exactly three rounds")
				p.combat_sys.shoot_cooldown = 0.0
				p.combat_sys.queue_fire_tap()
				p.combat_sys.tick_trigger(0.01,false,true,false)
				p.combat_sys.tick_trigger(0.01,false,false,false)
				check(p.combat_sys._burst_left==0,"Burst survived menu")
			if gun=="cyclone":
				var slow := p.combat_sys.shoot_cooldown
				for i in 120: p.combat_sys.tick_trigger(1.0/120,true,true,false)
				check(p.get_current_ammo()<=62 and slow>0.13,"Machine gun spin-up")
			p.combat_sys.try_start_reload()
			p.combat_sys.tick_timers(3.0)
			check(p.get_current_ammo()==p.get_current_max_ammo(),"Reload "+gun)
			await process_frame
	game._enter_menu_mode(false)
	print("CHECKS FAILED ",issues)
	quit(1 if issues else 0)

func verify_rig(p: PlayerController) -> void:
	var rig := p.avatar
	check(rig.skeleton.get_bone_count()==15,"Humanoid bone count")
	check(rig.suit.skin.get_bind_count()==15,"Suit bind count")
	for mesh: ArrayMesh in [rig.CLOSE,rig.FAR]:
		check(mesh.get_surface_count()==1,"Expected one draw surface per suit")
		var arrays := mesh.surface_get_arrays(0)
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var valid: bool = weights.size()==arrays[Mesh.ARRAY_VERTEX].size()*4
		for k in range(0,weights.size(),4):
			if absf(weights[k]+weights[k+1]+weights[k+2]+weights[k+3]-1)>0.0001:
				valid = false
				break
		check(valid,"Invalid skin weights")
	var rival = game.session.fighters[1].rig
	rival.set_distance(5.0)
	check(rival.suit.mesh==rig.CLOSE,"Near suit")
	rival.set_distance(10.0)
	check(rival.suit.mesh==rig.CLOSE,"LOD near threshold")
	rival.set_distance(18.0)
	rival.set_distance(10.0)
	check(rival.suit.mesh==rig.FAR,"LOD far threshold")
	for frame in 41:
		rival.roll = frame/40.0
		rival.pose(1.0/120.0,0.0,-0.15,Vector3.FORWARD*9,"carbine",0)
		var head: Transform3D = rival.skeleton.get_bone_global_pose(2)
		check(head.is_finite() and head.origin.y>0.107,"Roll head clearance %d"%frame)
		for bone in [4,5,7,10,11,13]:
			var segment: Transform3D = rival.skeleton.get_bone_pose(bone)
			var rest: Transform3D = rival.skeleton.get_bone_rest(bone)
			check(segment.is_finite() and absf(segment.origin.length()-rest.origin.length())<0.001,"Length change in bone %d"%bone)
	rival.roll = 0.0

func movement(p: PlayerController) -> void:
	p.config.reset_defaults()
	p.config.from_dict({"gravity":1.0,"bullet_jump_speed":1000})
	check(p.config.mobility==1.0 and p.config.bullet_jump_speed==21,"Legacy physics import")
	for rate in [0.1,1.0,4.0]:
		p.config.mobility = rate
		check(p.config.mobility==clampf(rate,0.5,1.5),"Mobility range")
		p.reset_position()
		for f in 24:
			await physics_frame
		p.pitch = -0.46
		p.input_buf.jump_buffer = 0.1
		p.input_buf.crouch_tap_timer = 0.1
		await physics_frame
		check(p.velocity.y>0 and not p.bullet_jump_available,"Ground launch failed")
		print("Mobility ",p.config.mobility," launch ",p.velocity)
		for f in 3:
			await physics_frame
		p.input_buf.jump_buffer = 0.1
		await physics_frame
		check(p.velocity.y>5.0 and not p.double_jump_available,"Double jump")
		p.input_buf.roll_buffer = 0.1
		await physics_frame
		check(p.locomotion=="ROLL" and p.roll_timer>0,"Air roll")
	p.config.mobility = 1
	p.reset_position()
	p.position = Vector3(0,3,17)
	p.velocity = Vector3(9,-18,0)
	p.input_buf.crouch_toggled = true
	p.snap_camera()
	await physics_frame
	for f in 80:
		if p.is_on_floor():
			break
		await physics_frame
	print("Landing ",p.velocity," state ",p.locomotion)
	check(p.locomotion=="SLIDE" and p.velocity.x>8 and absf(p.velocity.z)<0.05 and p.velocity.x<=9.0,"Slide changed heading or speed")
	check(p.bullet_jump_available and p.double_jump_available,"Landing resource reset")
	p.reset_position()
	for f in 18:
		await physics_frame
	p.input_buf.jump_buffer = 0.1
	p.input_buf.crouch_tap_timer = 0.1
	p.pitch = -1.45
	await physics_frame
	check(p.velocity.y>20 and absf(p.velocity.z)<0.1,"Vertical jump")
	p.reset_position()

func shooting(p: PlayerController) -> void:
	game.session.active = false
	p.mouse_captured = false
	var victim = game.session.fighters[1]
	for third in [true,false]:
		p.reset_position()
		p.set_perspective(third)
		p.selected_gun = "chime"
		await process_frame
		await process_frame
		var pos := p.camera.global_position-p.camera.global_basis.z*5.0
		pos.y = 0
		victim.return_to(pos)
		for i in 9:
			var delta := pos+Vector3.UP*1.61-p.camera.global_position
			p.pitch = atan2(delta.y,-delta.z)
			p.snap_camera()
		await physics_frame
		p.combat_sys.tick_trigger(0.1,true,true,false)
		check(victim.alive and p.get_current_ammo()==1,"Unprimed pistol should require tap")
		p.combat_sys.queue_fire_tap()
		p.combat_sys.tick_trigger(0.01,true,true,false)
		check(not victim.alive and p.combat_sys.overdrive>2,"Headshot didn't engage overdrive, third=%s" % third)
		p.reset_position()
		p.selected_gun = "kite"
		p.combat_sys.tick_trigger(0.01,true,true,false)
		for i in 60:
			p.combat_sys.tick_trigger(1.0/60.0,true,true,false)
		check(p.get_current_ammo() in [28,29],"Automatic fire cadence")
	p.set_perspective(true)
	p.selected_gun = "carbine"

func air_links(p: PlayerController) -> void:
	p.config.reset_defaults()
	var jump := InputEventKey.new()
	jump.physical_keycode = KEY_SPACE
	jump.pressed = true
	var roll := InputEventKey.new()
	roll.physical_keycode = KEY_CTRL
	roll.pressed = true
	p.keybinds.reset_defaults()
	for action in [jump,roll]:
		for delay in [0,1,6,14,25,44]:
			p.reset_position()
			for i in 22:
				await physics_frame
			p.pitch = 0.43
			p.input_buf.crouch_tap_timer = 0.1
			p.handle_input_event(jump)
			for frame in delay:
				await physics_frame
			var speed := p.get_horizontal_speed()
			var vertical := p.velocity.y
			var before := p.cam_rig.eye_height
			p.handle_input_event(action)
			await physics_frame
			if delay==0 and action==jump:
				await physics_frame
			var expected := "ROLL" if action==roll else "DOUBLE_JUMP"
			check(p.locomotion==expected and p.bullet_jump_timer<=0,"Link state %s %d" % [expected,delay])
			check(p.velocity.y>=vertical-0.5 and p.get_horizontal_speed()>=speed-0.2,"Velocity drop %s %d" % [expected,delay])
			check(absf(p.cam_rig.eye_height-before)<0.05,"Eye height snap")
			for i in 9:
				await physics_frame
			check(p.get_horizontal_speed()>14.0 and not p.is_on_floor(),"Air stall")
		print("Linked ",action.physical_keycode," at 0, 1, 6, 14, 25, 44 physics ticks")
	p.reset_position()
