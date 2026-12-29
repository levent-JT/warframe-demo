extends SceneTree

# Run with --fixed-fps 120 (physics at 120 Hz), or replay at a different render FPS.
# The input timeline below drives the real controller, including camera and collision.
class Controls extends KeybindManager:
	var tick := -60
	func is_action_pressed(action_id: String) -> bool:
		match action_id:
			"move_forward": return tick>=0 and tick<841
			"sprint": return tick<732
			"crouch_slide": return (tick>=86 and tick<122) or (tick>=275 and tick<331) or (tick>=548 and tick<591)
			"aim": return tick>=425 and tick<494
			"move_right": return tick>=685 and tick<728
			"move_left": return tick>=751 and tick<810
		return false

class Sequence extends Node:
	var keys: Controls
	var player: PlayerController
	var flat := false
	var pitch := 0.0
	var switch_view := false
	var resumed := false
	var turn := false
	func _physics_process(_dt: float) -> void:
		keys.tick += 1
		if turn:
			player.yaw = 2.37*smoothstep(546,570,keys.tick)-3.27*smoothstep(630,672,keys.tick)
		player.pitch = 0.23+0.26*smoothstep(316,359,keys.tick)-0.58*smoothstep(390,480,keys.tick)
		if flat:
			player.pitch = pitch
			if keys.tick in [120,360]:
				player.input_buf.crouch_tap_timer = 0.12
				player.input_buf.jump_buffer = 0.12
			if keys.tick==369:
				player.input_buf.roll_buffer = 0.12
			return
		if switch_view:
			if keys.tick in [192,206]:
				player.set_perspective(keys.tick==206)
			if keys.tick==209:
				var m := player.avatar._motion
				resumed = player.avatar._sampled and m.roll_time>0.17 and m.roll_time<0.22 and m.second_time>0.4
		match keys.tick:
			120,360:
				player.input_buf.crouch_tap_timer = 0.12
				player.input_buf.jump_buffer = 0.12
			135,628:
				player.input_buf.jump_buffer = 0.12
			186,375,773:
				player.input_buf.roll_buffer = 0.12

var p := PlayerController.new()
var keys := Controls.new()
var ticks := {}
var hidden_last_frame := false
var prev_state := ""
var previous := PackedVector3Array()
var prior_velocity := PackedVector3Array()
var rotations: Array[Quaternion] = []
var speeds := PackedFloat32Array()
var angular := PackedFloat32Array()
var jolts := PackedFloat32Array()
var peak := Vector3.ZERO
var worst := ["","",""]
var frames := 0
var passed := true
var detail := false
var follow_camera: Camera3D
var record := ""
var arena := 0
var mobility := 1.0
var flat := false
var angle := 0.0
var min_body := INF
var boot_gap := 2.0
var boot_tick := ""
var lowest := 2.0
var low_tick := ""
var hand_miss := 0.0
var miss_tick := ""
var stance_samples := PackedFloat32Array()
var previous_actor: Array[Quaternion] = []
var actor_peak := 0.0
var actor_peak_at := ""
var fabric_swing := 0.0
var actor_feet := [Vector3.ZERO,Vector3.ZERO]
var actor_shifts := PackedFloat32Array()
var actor_shoe := INF
var gpu: RefCounted
var contact_samples: Array[Array] = []
var rigid_gap := INF
var worst_vertex := ""
var panel_depth := 0.0
var panel_tick := 0
var panel_surface := ""
var panel_frames := 0
var checks := 0
var last_feet := [Vector3.ZERO,Vector3.ZERO]
var last_touch := [false,false]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(17)
	var args := OS.get_cmdline_user_args()
	detail = "--detail" in args
	for arg in args:
		if arg.begins_with("--pitch="):
			flat = true
			angle = float(arg.get_slice("=",1))
		if arg.begins_with("--map="):
			arena = int(arg.get_slice("=",1))
		if arg.begins_with("--mobility="):
			mobility = float(arg.get_slice("=",1))
		if arg.begins_with("--record="):
			record = arg.substr(9)
	var stage := Node3D.new()
	root.add_child(stage)
	var floor_body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(240,0.4,430)
	collider.shape = slab
	floor_body.position = Vector3(0,-0.2,0)
	floor_body.add_child(collider)
	if arena>0:
		floor_body.free()
		var world := WorldBuilder.new()
		stage.add_child(world)
		world.build_all(SystemFont.new(),arena)
	else:
		stage.add_child(floor_body)
	var audio := TacticalAudio.new()
	stage.add_child(audio)
	keys.reset_defaults()
	var sequence := Sequence.new()
	sequence.keys = keys
	sequence.switch_view = "--switch" in args
	sequence.flat = flat
	sequence.turn = "--turn" in args
	sequence.pitch = angle
	sequence.player = p
	sequence.process_physics_priority = -100
	stage.add_child(sequence)
	stage.add_child(p)
	p.spawn_pos = Vector3(0,0.06,28 if arena>0 else 0)
	p.setup(ParkourConfig.new(),keys,audio)
	for arg in args:
		if arg.begins_with("--hero="):
			p.avatar.choose(arg.get_slice("=",1))
		if arg.begins_with("--gun=") and arg.get_slice("=",1) in WeaponSpecs.GUN_ORDER:
			p.combat_sys.switch_gun(arg.get_slice("=",1))
	if "--gpu-contacts" in args:
		gpu = preload("gpu_contacts.gd").new()
		if not p.avatar.costume or not gpu.start():
			printerr("GPU contact check requires a skinned actor and a rendering device")
			quit(1)
			return
	if ("--contacts" in args or gpu) and p.avatar.costume: _collect_vertices()
	p.config.mobility = mobility
	p.mouse_captured = true
	p.reset_position()
	p.pitch = 0.23
	p.snap_camera()
	if record!="" and arena==0:
		RenderingServer.global_shader_parameter_set("main_light_direction",Vector3(0.64,0.74,0.41).normalized())
		_studio(stage)
		if "--showcase" in args: root.msaa_3d = Viewport.MSAA_4X
	var stream: FileAccess
	if record.ends_with(".mjpg"):
		stream = FileAccess.open(record,FileAccess.WRITE)
		if not stream:
			push_error("Cannot open replay output")
			quit(1)
			return
	var end_tick := 343 if arena>0 else (530 if flat else 900)
	while keys.tick<end_tick:
		await process_frame
		if keys.tick<0:
			continue
		sample()
		if not contact_samples.is_empty(): _sample_vertices()
		if follow_camera:
			var centre := p.avatar.global_position+Vector3(0,0.97,0)
			follow_camera.global_position = centre+Vector3(3.55,0.42,1.29)
			if "--showcase" in args:
				centre.y -= 0.09
				var azimuth := 1.03+0.41*sin(keys.tick*0.0068)
				if "--left" in args: azimuth = -azimuth
				if "--front" in args: azimuth = 2.30+0.44*cos(keys.tick*0.006)
				follow_camera.global_position = centre+Vector3(3.92*sin(azimuth),0.84,3.92*cos(azimuth))
			follow_camera.look_at(centre+Vector3.FORWARD*0.27)
		if record!="":
			await RenderingServer.frame_post_draw
			if stream:
				stream.store_buffer(root.get_texture().get_image().save_jpg_to_buffer(0.95))
			elif root.get_texture().get_image().save_png(record+"/move_%04d.png"%frames)!=OK:
				quit(1)
				return
		frames += 1
	if stream: stream.close()
	for state in ["SPRINT","SLIDE","BULLET_JUMP","DOUBLE_JUMP","ROLL","AIM_GLIDE"]:
		if arena==0 and not flat and mobility==1.0 and not ticks.has(state):
			push_error("Missing "+state)
			passed = false
	if sequence.switch_view and not sequence.resumed:
		push_error("Lost the active roll while changing perspective")
		passed = false
	# Ignore camera cuts and bind these limits to the standard 120 Hz replay.
	if arena==0 and not sequence.switch_view and not flat and mobility==1.0 and frames==901:
		if peak.y>24.0 or percentile(angular,0.99)>20.0 or peak.z>0.14:
			push_error("Joint discontinuity during the movement replay")
			passed = false
		if lowest< -0.04 or hand_miss>0.001 or stance_samples.is_empty() or percentile(stance_samples,0.95)>0.016:
			push_error("Lost ground contact or weapon grip")
			passed = false
	if arena==0:
		if min_body< -0.005 or boot_gap< -0.02:
			push_error("Ground penetration during the flat stage replay")
			passed = false
		print("Lowest capsule ",min_body," sole ",boot_gap," at ",boot_tick)
	print("States ",ticks," frames ",frames)
	if not stance_samples.is_empty():
		print("Sprint ankle shift / frame  p50 ",percentile(stance_samples,0.5)," p95 ",percentile(stance_samples,0.95)," samples ",stance_samples.size())
	if arena==0:
		print("Min joint clearance ",lowest," at ",low_tick)
	if p.avatar.costume:
		print("Animation ",p.avatar.hero," peak ",actor_peak," ",actor_peak_at," fabric swing ",fabric_swing)
		if arena==0 and actor_shifts.size():
			print("Retargeted shoe clearance ",actor_shoe," support shift p95 ",percentile(actor_shifts,0.95))
		if arena==0 and not sequence.switch_view and not flat and mobility==1.0 and frames==901:
			if actor_peak>21 or actor_shoe< -0.012 or actor_shifts.is_empty() or percentile(actor_shifts,0.95)>0.014:
				push_error("Retargeted limb discontinuity or support drift")
				passed = false
		if not sequence.switch_view and arena==0 and not flat and (fabric_swing<0.1 or hand_miss>0.001):
			push_error("Failed animated skin test")
			passed = false
	if gpu and not gpu.finish(): passed = false
	if checks:
		if arena==0 and not flat and mobility==1.0 and (rigid_gap< -0.005 or panel_depth>0.20):
			push_error("Excessive ground penetration before final vertex projection")
			passed = false
		print("Floor probes ",checks," rigid min (m) ",snappedf(rigid_gap,0.0001)," at ",worst_vertex)
		print("Before shader projection: max soft depth (m) ",snappedf(panel_depth,0.0001)," at ",panel_tick," ",panel_surface," frames ",panel_frames)
	print("Grip gap ",hand_miss," at ",miss_tick)
	print("Peaks ",peak," at ",worst)
	print("P95   ",Vector3(percentile(speeds,0.95),percentile(angular,0.95),percentile(jolts,0.95)))
	print("P99   ",Vector3(percentile(speeds,0.99),percentile(angular,0.99),percentile(jolts,0.99)))
	quit(0 if passed else 1)

func percentile(data: PackedFloat32Array, fraction: float) -> float:
	data.sort()
	return data[mini(int(data.size()*fraction),data.size()-1)]

func sample() -> void:
	min_body = minf(min_body,p.global_position.y)
	var state := p.locomotion
	if prev_state!=state:
		if detail:
			print(keys.tick," ",state," ",p.velocity)
		ticks[state] = ticks.get(state,0)+1
		prev_state = state
	# process_frame observes the last rendered skeleton before _process.
	var skip := hidden_last_frame
	hidden_last_frame = not p.cam_rig.third_person or not p.avatar._sampled
	if skip or hidden_last_frame:
		# No visible poses exist while the third-person rig is asleep.
		previous.clear()
		prior_velocity.clear()
		rotations.clear()
		previous_actor.clear()
		return
	var skeleton := p.avatar.skeleton
	# The physics parent has already moved to the next simulation tick.
	var rendered := Transform3D(p.avatar.global_basis,p.cam_rig.render_body_position)
	var actor := p.avatar.costume
	if actor:
		for j in actor.body.size():
			var parent: int = p.avatar.Plan.PARENT[j]
			var pose := actor.body[j].basis
			if parent>=0:
				pose = actor.body[parent].basis.inverse()*pose
			var current := pose.get_rotation_quaternion()
			if previous_actor.size()<=j:
				previous_actor.append(current)
			var degrees := rad_to_deg(previous_actor[j].angle_to(current))
			if degrees>actor_peak:
				actor_peak = degrees
				actor_peak_at = "%s %d %s"%[state,keys.tick,actor.profile.names[j]]
			previous_actor[j] = current
		for j in actor.skin_pose.size():
			if not actor.skin_pose[j].is_finite():
				passed = false
			fabric_swing = maxf(fabric_swing,actor.cloth.angles[j].length())
	var frame := Vector3.ZERO
	for i in skeleton.get_bone_count():
		var at := skeleton.get_bone_global_pose(i).origin
		if arena==0 and i not in [5,11]:
			var clearance := at.y+rendered.origin.y-(0.106 if i==2 else 0.055)
			if clearance<lowest:
				lowest = clearance
				low_tick = "%s %d %s"%[state,keys.tick,skeleton.get_bone_name(i)]
		if arena==0 and i in [5,11]:
			var boot := rendered*skeleton.get_bone_global_pose(i)
			if actor:
				var sole := rendered*actor.body[i]
				var h := actor.profile.lengths.z
				var base := sole*Vector3(0,-h,0.034)
				var tip := sole*Vector3(0,-h+0.015,-0.124 if not actor.profile.small else -0.086)
				actor_shoe = minf(actor_shoe,minf(tip.y,base.y))
			var gap := minf((boot*Vector3(0,-0.088,0.056)).y,(boot*Vector3(0,-0.079,-0.175)).y)-0.043*absf(boot.basis.x.y)
			if gap<boot_gap:
				boot_gap = gap
				boot_tick = "%s %d %s"%[state,keys.tick,skeleton.get_bone_name(i)]
		# Measure final skeleton contact, including interpolation and IK.
		if i in [5,11] and keys.tick>30 and keys.tick<86:
			var side := 0 if i==5 else 1
			var foot := rendered*at
			var touching := foot.y<0.103
			if touching and last_touch[side]:
				var slip: Vector3 = foot-last_feet[side]
				stance_samples.append(Vector2(slip.x,slip.z).length())
			if actor:
				var joint := rendered*actor.body[i].origin
				if touching and last_touch[side]:
					var shift: Vector3 = joint-actor_feet[side]
					actor_shifts.append(Vector2(shift.x,shift.z).length())
				actor_feet[side] = joint
			last_touch[side] = touching
			last_feet[side] = foot
		if i==14:
			var rear := Vector3(0,-0.018,0.144)
			if WeaponSpecs.GUN_SPECS.has(p.selected_gun):
				rear = WeaponSpecs.GUN_SPECS[p.selected_gun].rear_grip
			var handle := rear+Vector3(0.009,0,0.072)
			if actor: handle = actor.grip_point(handle,p.selected_gun)
			var target := p.avatar.weapon.transform*handle
			var hand := p.avatar.costume.body[i].origin if p.avatar.costume else at
			if hand.distance_to(target)>hand_miss:
				hand_miss = hand.distance_to(target)
				miss_tick = "%s %d"%[state,keys.tick]
		var rotation := skeleton.get_bone_pose(i).basis.get_rotation_quaternion()
		if not at.is_finite() or not rotation.is_finite():
			passed = false
		if previous.size()<=i:
			previous.append(at)
			prior_velocity.append(Vector3.ZERO)
			rotations.append(rotation)
		var delta := at-previous[i]
		# Metres per frame, degrees per frame and second difference in metres.
		var metrics := Vector3(delta.length(),rad_to_deg(rotation.angle_to(rotations[i])),(delta-prior_velocity[i]).length())
		for axis in 3:
			if metrics[axis]>peak[axis]:
				peak[axis] = metrics[axis]
				worst[axis] = "%s %d %s"%[state,keys.tick,skeleton.get_bone_name(i)]
			frame[axis] = maxf(metrics[axis],frame[axis])
		if detail and (metrics.y>22 or metrics.z>0.085):
			print("  ",keys.tick," ",skeleton.get_bone_name(i)," ",metrics)
		previous[i] = at
		prior_velocity[i] = delta
		rotations[i] = rotation
	speeds.append(frame.x)
	angular.append(frame.y)
	jolts.append(frame.z)

func _studio(stage: Node3D) -> void:
	root.msaa_3d = Viewport.MSAA_2X
	follow_camera = Camera3D.new()
	stage.add_child(follow_camera)
	follow_camera.fov = 39.0
	follow_camera.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("2e3b48")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c6dbf0")
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	follow_camera.environment = env
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.scale = Vector3.ONE*220
	var surface := StandardMaterial3D.new()
	surface.albedo_color = Color("384353")
	ground.material_override = surface
	stage.add_child(ground)
	var lane := MultiMeshInstance3D.new()
	var markers := MultiMesh.new()
	markers.transform_format = MultiMesh.TRANSFORM_3D
	var stripe := BoxMesh.new()
	stripe.size = Vector3(80.0,0.002,0.033)
	markers.mesh = stripe
	markers.instance_count = 70
	for i in 70:
		markers.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(0,0,6-i*3.0)))
	lane.multimesh = markers
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("536475")
	lane.material_override = paint
	lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(lane)
	for i in 3:
		var sun := DirectionalLight3D.new()
		sun.rotation = [Vector3(-0.91,0.84,0),Vector3(-0.34,-1.45,0),Vector3(-0.30,2.34,0)][i]
		sun.light_color = [Color("fff0d6"),Color("b3dbff"),Color("bbdeff")][i]
		sun.light_energy = [1.38,2.35,0.71][i]
		sun.shadow_enabled = i==0
		sun.directional_shadow_max_distance = 16
		stage.add_child(sun)

# Sample referenced vertices only, before GPU contact projection. Include the
# hair cap, heels and cuffs that cannot be detected by joint tests alone.
func _collect_vertices() -> void:
	var mesh := p.avatar.costume.model.mesh as ArrayMesh
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var data: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM1]
		var used := {}
		for i in arr[Mesh.ARRAY_INDEX]:
			if i%31!=0 or used.has(i): continue
			used[i] = true
			contact_samples.append([arr[0][i],arr[Mesh.ARRAY_BONES].slice(i*4,i*4+4),
				arr[Mesh.ARRAY_WEIGHTS].slice(i*4,i*4+4),data[i*4+2]>0.001 and data[i*4+3]<0.5, mesh.surface_get_name(s),
				Vector4(data[i*4],data[i*4+1],data[i*4+2],data[i*4+3])])

func _sample_vertices() -> void:
	var actor := p.avatar.costume
	var y := p.cam_rig.render_body_position.y
	var clipped := false
	if gpu: gpu.frame(actor)
	for row in contact_samples:
		var point: Vector3 = row[0]
		var bones: PackedInt32Array = row[1]
		var weights: PackedFloat32Array = row[2]
		var world := Vector3.ZERO
		for k in 4:
			if weights[k]>0: world += (actor.skin_pose[bones[k]]*point)*weights[k]
		var h := world.y+y
		if gpu and row[3]: gpu.sample(world,row[5])
		checks += 1
		if row[3]:
			if -h>panel_depth:
				panel_depth = -h
				panel_tick = keys.tick
				panel_surface = str(row[4]," ",point)
			if h<0: clipped = true
		elif h<rigid_gap:
			rigid_gap = h
			worst_vertex = str(keys.tick," ",row[4]," ",point)
	if clipped: panel_frames += 1
