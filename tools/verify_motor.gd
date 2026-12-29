extends SceneTree

# Isolate the real 120 Hz controller and collision solver from the renderer.
const DT := 1.0/120.0
var body := CharacterBody3D.new()
var controller := ParkourMovement.new()
var config := ParkourConfig.new()
var buffer := PlayerInputBuffer.new()
var camera := PlayerCameraRig.new()
var issues := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		issues += 1

func solid(at: Vector3, size: Vector3) -> void:
	var block := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	block.position = at
	block.add_child(collider)
	root.add_child(block)

func run() -> void:
	solid(Vector3(0,-1,0), Vector3(80,2,80))
	solid(Vector3(0,6,-0.5), Vector3(10,12,1))
	body.collision_layer = 4
	body.collision_mask = 1
	body.floor_max_angle = deg_to_rad(52.0)
	body.floor_constant_speed = true
	body.wall_min_slide_angle = 0.0
	body.max_slides = 6
	root.add_child(body)
	var sfx := TacticalAudio.new()
	root.add_child(sfx)
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = controller.PLAYER_RADIUS
	capsule.height = controller.STAND_HEIGHT
	collider.shape = capsule
	collider.position.y = capsule.height*0.5
	body.add_child(collider)
	buffer.setup(config,KeybindManager.new())
	controller.setup(body,capsule,collider,config,sfx,buffer,camera,cancel,func(_a,_b): pass)
	await physics_frame
	for multiplier in [0.5,1.0,1.5]:
		config.mobility = multiplier
		for linked in [false,true]:
			for roll in [false,true]:
				await reversal(roll,linked)
	config.mobility = 1.0
	await wall_departure()
	await ground_transfer()
	await inputs()
	await early_links()
	await landing_turns()
	await cross_contact()
	await wall_tangent()
	print("MOTOR failed ",issues)
	quit(1 if issues else 0)

func cancel(_name: String) -> bool:
	if controller.roll_timer>0.0:
		controller.roll_timer = 0.0
		return true
	return false

func tick(direction := Vector3.ZERO, crouch := false, jump_held := false, aim := false) -> void:
	await physics_frame
	buffer.tick_buffers(DT)
	controller.tick_cooldowns(DT)
	var grounded := body.is_on_floor()
	buffer.update_coyote(grounded,DT)
	controller.update_grounded_resources(grounded,DT)
	controller.probe_nearby_wall()
	controller.update_capsule_stance(crouch)
	grounded = controller.process_priority_maneuvers(direction,grounded,crouch,jump_held)
	controller.execute_locomotion(DT,direction,grounded,crouch,aim,"NONE",Vector3.ZERO,Callable())
	controller.begin_move_and_slide()
	body.move_and_slide()
	controller.finish_move_and_slide(crouch,"NONE",Callable())

func spawn(at: Vector3) -> void:
	buffer.reset()
	controller.reset()
	body.position = at
	body.floor_snap_length = 0.0
	body.velocity = Vector3.DOWN*0.1
	await physics_frame
	body.move_and_slide()
	body.velocity = Vector3.ZERO

func reversal(roll: bool, linked: bool) -> void:
	await spawn(Vector3(12,8,12))
	body.velocity = Vector3(0,5,-20*config.mobility)
	var start := controller.get_horizontal_speed()
	if linked:
		controller.maneuvers.chain_window = 0.23
	if roll:
		buffer.roll_buffer = 0.14
	else:
		buffer.jump_buffer = 0.14
	var peak := 0.0
	var worst := start
	for i in 16:
		var old := Vector2(body.velocity.x,body.velocity.z)
		await tick(Vector3.BACK)
		var now := Vector2(body.velocity.x,body.velocity.z)
		peak = maxf(peak,absf(rad_to_deg(old.angle_to(now))))
		worst = minf(worst,now.length())
		if i==0:
			check(absf(old.angle_to(now))>0.001,"Action failed to start immediately")
	print("Turn %.1f roll=%s linked=%s peak=%.2f deg min=%.3f final=%s"%[config.mobility,roll,linked,peak,worst,body.velocity])
	check(peak<26.0,"Direction snapped in one tick")
	check(worst>=start*0.95,"Lost momentum during reversal")
	check(body.velocity.z>=start*0.95 and absf(body.velocity.x)<0.1,"Turn did not reach the target")

func wall_departure() -> void:
	await spawn(Vector3(0,4,0.45))
	body.velocity = Vector3(0,3,-19)
	controller.maneuvers.chain_window = 0.35
	controller.wall.lockout_after_bullet_jump()
	await tick()
	check(body.is_on_wall(),"Wall test missed its wall")
	buffer.roll_buffer = 0.14
	for i in 14:
		await tick(Vector3.BACK)
	print("Wall exit ",body.velocity)
	check(body.velocity.z>14.0,"Contact swallowed the outward roll")
	await spawn(Vector3(0,4,0.6))
	body.velocity = Vector3.RIGHT*12.0
	buffer.roll_buffer = 0.14
	await tick(Vector3.RIGHT)
	await tick(Vector3.RIGHT,false,true)
	check(controller.locomotion=="ROLL","Held Space interrupted a roll without a new press")
	await spawn(Vector3(0,4,0.6))
	buffer.jump_buffer = 0.15
	await tick(Vector3.RIGHT,false,true)
	check(controller.locomotion=="WALL_HOP","Explicit wall jump failed")

func ground_transfer() -> void:
	await spawn(Vector3(12,0.04,12))
	body.velocity = Vector3(0,-12,-20)
	await tick(Vector3.FORWARD,true)
	check(controller.locomotion=="SLIDE","Failed to land into slide")
	await tick(Vector3.FORWARD)
	check(controller.locomotion=="RUN" and not controller.crouching,"Extra crouch tick after slide release")
	body.velocity = Vector3.RIGHT*17
	buffer.roll_buffer = 0.14
	await tick()
	check(body.velocity.x>15,"Coasting roll changed heading without input")
	while controller.roll_timer>0.0:
		await tick()
	var speed := controller.get_horizontal_speed()
	await tick()
	var loss := speed-controller.get_horizontal_speed()
	print("Post-roll one-tick speed loss %.3f m/s"%loss)
	check(loss<0.75,"Post-roll brake spike")

func inputs() -> void:
	await spawn(Vector3(12,0.0,12))
	for key in [KEY_ALT,KEY_SPACE,KEY_SPACE]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = true
		buffer.handle_event(event,null)
	await tick()
	check(controller.locomotion=="BULLET_JUMP","Buffered first jump lost")
	await tick()
	check(controller.locomotion=="DOUBLE_JUMP","Buffered second jump lost")

func early_links() -> void:
	for linked in [false,true]:
		var vertical := 0.0
		for dir in [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK]:
			await spawn(Vector3(12,8,12))
			body.velocity = Vector3(0,5,-20)
			buffer.jump_buffer = 0.14
			if linked:
				controller.maneuvers.chain_window = 0.3
			for i in 14:
				await tick(dir)
			if dir==Vector3.FORWARD:
				vertical = body.velocity.y
			check(absf(body.velocity.y-vertical)<0.001,"Turn angle changed jump height")
		if not linked:
			check(absf(vertical-(config.double_jump_up_speed+1.25-14*DT*config.gravity))<0.001,"Unlinked jump gravity interrupted")
	await spawn(Vector3(12,6,12))
	buffer.jump_buffer = 0.14
	await tick()
	await tick(Vector3.RIGHT)
	check(body.velocity.x>0.1,"Fresh steering input was swallowed")
	var initial := 0.0
	for drift in [0.0,0.24,0.26]:
		await spawn(Vector3(12,0.0,12))
		body.velocity = Vector3.FORWARD*drift
		buffer.roll_buffer = 0.14
		await tick(Vector3.FORWARD)
		if drift==0.0:
			initial = -body.velocity.z
		check(absf(-body.velocity.z-initial)<0.5,"Tiny drift changed roll response")
	await spawn(Vector3(12,0.0,12))
	for key in [KEY_ALT,KEY_SPACE,KEY_SPACE,KEY_CTRL]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = true
		buffer.handle_event(event,null)
	await tick()
	await tick()
	check(controller.roll_timer>0.0 and not controller.double_jump_available,"Buffered jump then roll reversed")

func landing_turns() -> void:
	var residual := 0.0
	for z in [-0.001,0.0,0.001]:
		await spawn(Vector3(12,0.04,12))
		body.velocity = Vector3(0,-12,-20)
		await tick()
		await tick(Vector3(1,0,z).normalized())
		if z<0:
			residual = -body.velocity.z
		check(absf(residual+body.velocity.z)<0.02,"Landing turn has a brake cliff near 90 degrees")
		check(body.velocity.x>0.6,"Landing carry blocked directional control")
	await spawn(Vector3(12,0.04,12))
	body.velocity = Vector3(0,-23,-16)
	await tick()
	check(controller.locomotion=="HARD_LAND","Uncancelled hard landing missing")
	await tick(Vector3.FORWARD,true)
	check(controller.locomotion=="SLIDE","Late slide cancel lagged by one tick")

func cross_contact() -> void:
	await spawn(Vector3(12,0.04,12))
	body.velocity = Vector3(0,-15,-18)
	buffer.roll_buffer = 0.14
	await tick(Vector3.BACK)
	check(body.is_on_floor() and controller.roll_timer>0,"Roll contact fixture")
	for i in 15:
		await tick(Vector3.BACK)
	print("Reversing roll after landing ",body.velocity)
	check(body.velocity.z>18.0 and absf(body.velocity.x)<0.1,"Landing cancelled the active horizontal turn")
	await spawn(Vector3(0,4,0.6))
	controller.maneuvers.chain_window = 0.25
	buffer.jump_buffer = 0.14
	await tick(Vector3.ZERO,false,false,true)
	check(body.velocity.y>4.0,"Wall latch ate the fresh linked jump")
	await spawn(Vector3(0,4,0.6))
	await tick(Vector3.ZERO,false,false,true)
	check(controller.locomotion=="WALL_LATCH","Ordinary wall latch lost")

func wall_tangent() -> void:
	await spawn(Vector3(0,4,0.45))
	body.velocity = Vector3(13,2,-9)
	await tick()
	check(body.is_on_wall(),"Missing glancing contact")
	buffer.roll_buffer = 0.14
	for i in 12:
		await tick(Vector3.FORWARD)
	print("Tangent speed ",body.velocity.x)
	check(body.velocity.x>10.0,"A blocked roll erased the wall tangent")
	for drift in [0.24,0.26]:
		await spawn(Vector3(12,0,12))
		body.velocity = Vector3.BACK*drift
		buffer.roll_buffer = 0.14
		await tick()
		check(body.velocity.z<0.0,"Tiny residual drift reversed a neutral roll")
