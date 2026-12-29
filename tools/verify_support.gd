extends "verify_motion.gd"

# Repeatable support and rifle tests, no recording. Run with --fixed-fps 120.
class Trail extends Controls:
	func is_action_pressed(action_id: String) -> bool:
		match action_id:
			"move_forward": return tick>=0 and tick<1080
			"sprint": return tick<720
			"aim": return tick>=720
		return false

class Drive extends Sequence:
	func _physics_process(_dt: float) -> void:
		keys.tick += 1
		var t := keys.tick/120.
		if t>3.:
			player.yaw = 1.36*sin((t-3.)*2.5)
		if t>6.:
			player.pitch = sin((t-6.)*2.75)*1.1

var previous_foot: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var held := [false,false]
var windows := 0
var anchors := PackedFloat32Array()
var support_error := PackedFloat32Array()
var peak_at := 0
var slide_peak := 0.
var head_clearance := INF
var chest_clearance := INF
var grip_reach := 0.
var mapped_error := PackedFloat32Array()

func run() -> void:
	seed(17)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mobility="): mobility = arg.get_slice("=",1).to_float()
		if arg=="--detail": detail = true
	var stage := Node3D.new()
	root.add_child(stage)
	var floor_body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(400,0.4,430)
	collider.shape = slab
	floor_body.position = Vector3(0,-0.2,0)
	floor_body.add_child(collider)
	stage.add_child(floor_body)
	var audio := TacticalAudio.new()
	stage.add_child(audio)
	keys = Trail.new()
	keys.reset_defaults()
	var sequence := Drive.new()
	sequence.keys = keys
	sequence.player = p
	sequence.process_physics_priority = -100
	stage.add_child(sequence)
	stage.add_child(p)
	p.spawn_pos = Vector3(0,0.06,0)
	var config := ParkourConfig.new()
	if "--outfit" not in OS.get_cmdline_user_args(): config.hero = "runner"
	config.mobility = mobility
	p.setup(config,keys,audio)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--gun=") and arg.get_slice("=",1) in WeaponSpecs.GUN_ORDER:
			p.combat_sys.switch_gun(arg.get_slice("=",1))
	p.mouse_captured = true
	p.reset_position()
	p.snap_camera()
	var segment := ["straight","arc","aim","pivot"]
	while keys.tick<1440:
		await process_frame
		if keys.tick<0: continue
		sample()
		probe()
		frames += 1
		if keys.tick in [359,719,1079,1439]:
			report(segment[keys.tick/360])
	if windows!=4 or frames!=1441:
		push_error("Expected 1441 frames. Run with --fixed-fps 120.")
		passed = false
	if peak.y>24. or peak.z>.14 or hand_miss>.001 or boot_gap<-.02:
		push_error("Motion or ground contact regression")
		passed = false
	print("Peak motion ",peak," at ",worst," boot gap ",boot_gap," grip gap ",hand_miss)
	quit(0 if passed else 1)

func probe() -> void:
	var rendered := Transform3D(p.avatar.global_basis,p.cam_rig.render_body_position)
	var skel := p.avatar.skeleton
	for i in 2:
		var foot := rendered*skel.get_bone_global_pose(5+6*i)
		var position := foot.origin
		var touch := position.y<.103 and keys.tick%360>=60
		if touch and held[i]:
			var slip := (position-previous_foot[i]).slide(Vector3.UP).length()
			anchors.append(slip)
			if slip>slide_peak:
				slide_peak = slip
				peak_at = keys.tick
			if detail and keys.tick<130:
				print(keys.tick," ",i," shift ",slip," phase ",fposmod(p.avatar.stride+i*.5,1.)," y ",position.y)
		held[i] = touch
		previous_foot[i] = position
	if keys.tick>=780 and keys.tick<1440:
		var spec := WeaponSpecs.get_gun_spec(p.selected_gun)
		var grip: Vector3 = spec.front_grip+Vector3(-.015,-.042,.036)
		match p.selected_gun:
			"chime": grip = Vector3(-.041,-.019,.13)
			"cyclone": grip = Vector3(-.029,.008,-.202)
			"breach": grip = Vector3(-.015,.009,-.178)
			"loom": grip = Vector3(-.01,.004,-.164)
			"triad": grip = Vector3(-.018,.012,-.194)
		var hand := skel.get_bone_global_pose(8)*Vector3(.009,0,-.072)
		var gun := p.avatar.weapon.transform
		if p.avatar.costume:
			var actor := p.avatar.costume
			var tip := actor.body[8]*(Vector3(.009,0,-.072)*actor.profile.arm_scale)
			mapped_error.append(tip.distance_to(gun*grip))
			gun.basis = gun.basis.orthonormalized()
			gun.origin = skel.get_bone_global_pose(14).origin-gun.basis*p.avatar._grip_anchor
		var gap := hand.distance_to(gun*grip)
		var end := gun*Vector3(0,.074,.192 if p.selected_gun=="chime" else .350)
		var muzzle: Vector3 = gun*spec.muzzle_offset
		var head := skel.get_bone_global_pose(2).origin
		var chest := skel.get_bone_global_pose(1)*Vector3(0,.24,0)
		head_clearance = minf(head_clearance,head.distance_to(Geometry3D.get_closest_point_to_segment(head,end,muzzle)))
		chest_clearance = minf(chest_clearance,chest.distance_to(Geometry3D.get_closest_point_to_segment(chest,end,muzzle)))
		grip_reach = maxf(grip_reach,skel.get_bone_global_pose(6).origin.distance_to(skel.get_bone_global_pose(8).origin))
		support_error.append(gap)
		if detail and keys.tick%30==0:
			print(keys.tick," pitch ",p.pitch," support ",gap," head-clearance ",head.distance_to(Geometry3D.get_closest_point_to_segment(head,end,muzzle)))

func report(label: String) -> void:
	windows += 1
	if anchors.size()<20 or percentile(anchors,.95)>.012:
		push_error("Missing support or ankle drift in "+label)
		passed = false
	if not anchors.is_empty():
		print(label," n ",anchors.size()," p50/p95 mm ",snappedf(percentile(anchors,.50)*1000,.01)," / ",snappedf(percentile(anchors,.95)*1000,.01)," peak ",snappedf(slide_peak*1000,.01)," at ",peak_at)
		slide_peak = 0.
		anchors.clear()
	if label in ["aim","pivot"]:
		if support_error.size()<300 or percentile(support_error,.95)>.002:
			push_error("Offhand contact lost in "+label)
			passed = false
		if p.avatar.costume and (mapped_error.size()<300 or percentile(mapped_error,.95)>.005):
			push_error("Retargeted hand missed foregrip in "+label)
			passed = false
	if not support_error.is_empty():
		print("offhand ",p.selected_gun," n ",support_error.size()," p50/p95 mm ",snappedf(percentile(support_error,.50)*1000,.01)," / ",snappedf(percentile(support_error,.95)*1000,.01)," peak ",snappedf(percentile(support_error,1.)*1000,.01))
		print("head ",head_clearance," chest ",chest_clearance," reach ",grip_reach)
		support_error.clear()
		if mapped_error.size():
			print("outfit p95 ",snappedf(percentile(mapped_error,.95)*1000,.01)," peak ",snappedf(percentile(mapped_error,1.)*1000,.01))
			mapped_error.clear()
