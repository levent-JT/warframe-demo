extends SceneTree

# Test local animation goals without camera, terrain or a rendering device.
const Plan = preload("res://scripts/characters/body_plan.gd")
const Stride = preload("res://scripts/characters/ground_stride.gd")
var issues := 0
var longest_leg := 0.0
var narrowest_stance := INF
var max_slip := 0.0

func _initialize() -> void:
	if "--joints" in OS.get_cmdline_user_args():
		replay_joints.call_deferred()
		return
	for k in 36:
		var heading := Vector3(sin(k*PI/18),0,-cos(k*PI/18))
		for speed in [0.4,0.7,1.1,1.5,3.0,6.0,9.0,13.5]:
			steady(heading*speed,0.0)
		steady(heading*3.4,1.0)
	var reference := reversal(240)
	for fps in [30,60,90,120,144,240]:
		var end := reversal(fps)
		check(absf(end-reference)<0.003,"Cadence diverged at %d FPS"%fps)
		acceleration(fps)
	check(longest_leg<Plan.THIGH+Plan.CALF,"Knee overextension")
	check(narrowest_stance>0.132,"Boots overlap")
	check(max_slip<0.00015,"Foot drifted in steady stance")
	print("Stride: reach %.4f m, minimum width %.4f m, steady slip %.5f m/frame, failures %d" % [
		longest_leg,narrowest_stance,max_slip,issues])
	quit(0 if issues==0 else 1)

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		issues += 1

func measure(g: Stride, crouch: float) -> void:
	var axis := Basis.from_euler(Vector3(-crouch*0.13,g.twist,g.bank)).x
	var width := (g.ankles[1]-g.ankles[0]).dot(axis)
	narrowest_stance = minf(narrowest_stance,width)
	for i in 2:
		var hip := g.hips+(2.0*i-1.0)*axis*Plan.HIP
		longest_leg = maxf(longest_leg,g.ankles[i].distance_to(hip))

func steady(v: Vector3,crouch: float) -> void:
	var g := Stride.new()
	var dt := 1.0/120.0
	var last := -1
	for frame in 360:
		var prev := g.ankles[0]
		var phase := g.phase
		g.advance(dt,v,1.0,crouch)
		if frame<120:
			continue
		measure(g,crouch)
		if g.landed>=0:
			check(last!=g.landed,"Footfalls out of sequence")
			last = g.landed
		if phase<g.phase and g.phase<g.contact and g.gait>0.995:
			var drift := g.ankles[0]-prev+v*dt
			drift.y = 0.0
			max_slip = maxf(max_slip,drift.length())
	if v.length()>1.0:
		check(last>=0,"No footfall during travel")

func reversal(fps: int) -> float:
	var g := Stride.new()
	var dt := 1.0/fps
	var peak := 0.0
	var rise := 0.0
	for v: Vector3 in [Vector3.ZERO,Vector3.FORWARD*9,Vector3.BACK*9,Vector3.LEFT*13.5,Vector3.RIGHT*6,Vector3.ZERO]:
		for frame in fps:
			var prev := g.ankles[0]
			var y := g.hips.y
			g.advance(dt,v,1.0,0.0)
			measure(g,0.0)
			if v!=Vector3.ZERO or g.gait>0.001:
				peak = maxf(peak,prev.distance_to(g.ankles[0])/dt)
				rise = maxf(rise,absf(y-g.hips.y)/dt)
	check(peak<16.0 and rise<1.5,"Reversal snap at %d FPS"%fps)
	check(g.gait<0.001 and g.hips.is_equal_approx(Stride.REST_HIPS),"Idle recovery")
	for frame in fps:
		g.advance(dt,Vector3.FORWARD*13.5,0.0,0.0)
		check(g.landed<0,"Footstep during flight")
	return g.phase

func acceleration(fps: int) -> void:
	var dt := 1.0/fps
	var slip := 0.0
	var duration := 0.0
	var peak := 0.0
	for i in 8:
		var g := Stride.new()
		g.phase = i*0.125
		for frame in fps*4:
			var t := frame*dt
			var speed := 6.0+3.0*smoothstep(0.5,0.8,t)-5.0*smoothstep(1.5,1.8,t)
			speed += 5.0*smoothstep(2.5,2.8,t)-9.0*smoothstep(3.4,3.8,t)
			var velocity := Vector3.FORWARD*speed
			var prev := g.ankles[0]
			var phase := g.phase
			g.advance(dt,velocity,1.0,0.0)
			measure(g,0.0)
			if t>0.5 and phase<g.phase and g.phase<g.contact and g.gait>0.85:
				var drift := g.ankles[0]-prev+velocity*dt
				drift.y = 0.0
				slip += drift.length()
				duration += dt
				peak = maxf(peak,drift.length()/dt)
	print("Stride %d FPS, support slip mean %.5f m/s, peak %.4f m/s"%[fps,slip/duration,peak])
	check(duration>0.0 and slip/duration<0.002 and peak<0.1,"Foot lock at %d FPS"%fps)

# Optional per-action diagnostic. Use the same real controls and collision
# floor as verify_motion, with --fixed-fps 120 -- --joints. No camera recording.
func replay_joints() -> void:
	const Replay = preload("verify_motion.gd")
	seed(17)
	var floor_body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(240,.4,430)
	collider.shape = slab
	floor_body.position.y = -.2
	floor_body.add_child(collider)
	root.add_child(floor_body)
	var actor := PlayerController.new()
	var keys := Replay.Controls.new()
	keys.reset_defaults()
	var sequence := Replay.Sequence.new()
	sequence.keys = keys
	sequence.player = actor
	sequence.process_physics_priority = -100
	root.add_child(sequence)
	var audio := TacticalAudio.new()
	root.add_child(audio)
	root.add_child(actor)
	actor.spawn_pos = Vector3(0,.06,0)
	actor.setup(ParkourConfig.new(),keys,audio)
	actor.mouse_captured = true
	actor.reset_position()
	actor.pitch = .23
	actor.snap_camera()
	var skel := actor.avatar.skeleton
	var old_rotation: Array[Quaternion] = []
	var angular_step: Array[Quaternion] = []
	var old_offset := PackedVector3Array()
	var prev_position := PackedVector3Array()
	var segment := 0
	var peak := Vector2.ZERO
	while keys.tick<900:
		await process_frame
		var tick := keys.tick
		if tick<0: continue
		# Boundaries are input ticks from verify_motion.Sequence.
		if tick in [120,135,186,260,331,360,375,415,512,548,591,701,773,813,900]:
			print("Ticks %d-%d peak second differences %.2f mm/frame² %.3f deg/frame²"%[
				segment,tick-1,peak.x*1000.,peak.y])
			segment = tick
			peak = Vector2.ZERO
		for i in skel.get_bone_count():
			var at := skel.get_bone_global_pose(i).origin
			var local := skel.get_bone_pose(i).basis.get_rotation_quaternion()
			check(at.is_finite() and local.is_finite(),"Invalid pose at %d"%tick)
			if old_rotation.size()<=i:
				old_rotation.append(local)
				angular_step.append(Quaternion.IDENTITY)
				prev_position.append(at)
				old_offset.append(Vector3.ZERO)
			var shift := at-prev_position[i]
			var turn := local*old_rotation[i].inverse()
			if tick>1:
				peak.x = maxf(peak.x,(shift-old_offset[i]).length())
				peak.y = maxf(peak.y,rad_to_deg(turn.angle_to(angular_step[i])))
			old_rotation[i] = local
			prev_position[i] = at
			old_offset[i] = shift
			angular_step[i] = turn
	quit(1 if issues else 0)
