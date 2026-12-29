extends SceneTree

# Run without saving settings. Exercise the actual selection callbacks,
# pre-baked weights, mesh substitution, and the fabric response to a gust.
const Plan = preload("res://scripts/characters/avatar_layout.gd")
const Fabric = preload("res://scripts/characters/fabric_motion.gd")
var failures := 0

# Exercise the production menu frame and deployment without loading an
# arena or connecting settings callbacks that write to the user's disk.
class PreviewGame extends "res://scripts/main.gd":
	func _ready() -> void:
		pass

func _initialize() -> void:
	run.call_deferred()

func check(value: bool,label: String) -> void:
	if not value:
		failures += 1
		push_error(label)

func check_quality() -> void:
	var original := ParkourConfig.new()
	for level in range(4):
		original.graphics_level = level
		var restored := ParkourConfig.new()
		restored.from_dict(original.to_dict())
		check(restored.graphics_level==level,"Lost graphics preset %d" % level)
	original.from_dict({"graphics_level":-1})
	check(original.graphics_level==0,"Negative quality not clamped")
	original.from_dict({"graphics_level":99})
	check(original.graphics_level==3,"Quality above maximum not clamped")
	original.from_dict({})
	check(original.graphics_level==3,"Missing graphics setting replaced current preset")

func check_layers(player: PlayerController) -> void:
	var rig := player.avatar
	var body := rig.costume.model if rig.costume else rig.suit
	var mask := player.camera.cull_mask
	check((body.layers & mask)!=0 and (rig.weapon.layers & mask)!=0,
		"Character or weapon missing from layer %d for %s" % [mask,rig.hero])

func check_studio(game: PreviewGame) -> void:
	var rig := game.player.avatar
	var menu := game.hud._start_overlay
	var cam := game.player.camera
	var stage := game.fitting
	var dt := 1./60.
	var mask := cam.cull_mask
	var env := cam.environment
	check(menu.studio and not menu.spinning,"Unexpected preview defaults")
	game._process(dt)
	check(stage.visible and stage.layers==4 and cam.cull_mask==4,"Studio must isolate the preview layer")
	check(cam.environment!=null and cam.environment!=env,"Studio failed to install its environment")
	var framing: float = stage.panel.get_shader_parameter("framing")
	check(is_finite(framing) and framing>0.,"Invalid studio framing")
	menu._rotate.pressed.emit()
	var angle := rig.display_angle
	game._process(dt)
	check(menu.spinning and rig.display_angle>angle,"Auto rotation did not advance")
	menu._rotate.pressed.emit()
	angle = rig.display_angle
	game._process(dt)
	check(not menu.spinning and rig.display_angle==angle,"Pause failed to stop rotation")
	menu._rotate.pressed.emit()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	menu._display.gui_input.emit(click)
	game._process(dt)
	check(not menu.spinning and rig.display_angle==angle,"Manual drag did not interrupt spin")
	click.pressed = false
	menu._display.gui_input.emit(click)
	menu.preview_turn.emit(TAU*8+.24)
	check(absf(rig.display_angle)<.4,"Accumulated extra turns in studio")
	rig._view_yaw = PI-.01
	rig.display_angle = -PI+.04
	rig.update_player(game.player,dt)
	check(absf(rig._view_yaw)>3.0,"Reversed at the studio turn seam")
	menu.preview_reset.emit()
	menu._backdrop.pressed.emit()
	game._process(dt)
	check(not menu.studio and not stage.visible and cam.cull_mask==mask and cam.environment==env,"Arena preview retained the studio")
	menu._backdrop.pressed.emit()
	game._process(dt)
	check(menu.studio and stage.visible and cam.cull_mask==4,"Re-entering the studio failed")

func check_deploy(game: PreviewGame) -> void:
	var cam := game.player.camera
	var menu := game.hud._start_overlay
	var rig := game.player.avatar
	menu._backdrop.pressed.emit()
	game._process(1./60.)
	# The next activation must take a fresh snapshot, even for cameras
	# with a non-default environment and more than one visible layer.
	var env := Environment.new()
	cam.environment = env
	cam.cull_mask = 9
	menu._backdrop.pressed.emit()
	menu._rotate.pressed.emit()
	for i in 3: game._process(1./60.)
	check(game.fitting.visible and cam.environment!=env and cam.cull_mask==4,"Second studio activation failed")
	var mode := Input.mouse_mode
	game._enter_play_mode()
	Input.mouse_mode = mode
	check(not game.fitting.visible and not rig.preview and not menu.spinning,"Studio or spin leaked into play")
	check(cam.cull_mask==9 and cam.environment==env,"Deployment did not restore the original camera")
	var angle := rig.display_angle
	game._process(1./60.)
	check(cam.cull_mask==9 and cam.environment==env and rig.display_angle==angle,"Studio returned on the first match frame")
	check_layers(game.player)

func check_grip(player: PlayerController) -> void:
	var rig := player.avatar
	var actor := rig.costume
	var dt := 1./120.
	var index := actor.skin_pose.size()-1
	var playing := rig.preview
	rig.preview = false
	rig.reset_motion()
	for side in 2:
		check(actor._soles[side].size()>=3,"Missing boot samples")
	for id in WeaponSpecs.GUN_ORDER:
		rig.pose(dt,0.,0.,Vector3.ZERO,id,0.)
		actor.follow(rig.skeleton,rig.weapon,rig._grip_anchor,dt,Vector3.ZERO,0.,id)
		var rear := Vector3(0,-.018,.144)
		if WeaponSpecs.GUN_SPECS.has(id): rear = WeaponSpecs.GUN_SPECS[id].rear_grip
		# Check the palm relative to the grip centre independently of the IK target.
		var offset := (rig.weapon.transform.affine_inverse()*actor.body[14].origin-rear)*actor._hand_scale
		check(offset.x>.019 and offset.x<.047 and offset.z>.04 and offset.z<.08,"Palm offset on "+id)
		var base := actor.body[14].basis.inverse()*actor.skin_pose[index].basis
		rig.fired(id)
		for frame in 4:
			rig.pose(dt,0.,0.,Vector3.ZERO,id,0.)
			actor.follow(rig.skeleton,rig.weapon,rig._grip_anchor,dt,Vector3.ZERO,0.,id)
		var curled := actor.body[14].basis.inverse()*actor.skin_pose[index].basis
		check(base.get_rotation_quaternion().angle_to(curled.get_rotation_quaternion())>.18,"Trigger did not respond on "+id)
		actor.reset_motion()
	rig.preview = playing

func check_gestures(player: PlayerController) -> void:
	var rig := player.avatar
	var actor := rig.costume
	var dt := 1./60.
	var old_position := Vector3.ZERO
	var peak := 0.
	var frame := 0
	var blink := 0.
	rig.reset_motion()
	rig.preview = true
	for k in 254:
		rig.update_player(player,dt)
		var here := actor.body[8].origin
		var delta := old_position.distance_to(here)
		if k>5 and delta>peak:
			peak = delta
			frame = k
		blink = maxf(blink,actor.blink)
		old_position = here
		if k==150:
			check(actor.listen>.99 if rig.hero=="jifeng" else rig._bow>.99,"Missing idle gesture")
			check(not actor._crown.is_empty(),"Head accessory has no support data")
	print(rig.hero," idle wrist step ",snappedf(peak,.0001)," m on frame ",frame)
	check(peak<.054,"Abrupt left hand movement")
	check(blink>.95 and actor.listen==0. and rig._bow==0.,"Gesture did not settle")
	rig.reset_motion()
	check(actor._next_blink==2.7 and actor.blink==0. and actor.cloth.age==0.,"Blink timer not reset")
	rig.preview = false
	rig.ads = 1.
	for k in 20: rig.update_player(player,dt)
	check(actor._focus>.98 and actor.listen==0.,"Expression did not switch to aim")
	rig.reset_motion()
	rig.preview = true

func run() -> void:
	check_quality()
	var player := PlayerController.new()
	var kb := KeybindManager.new()
	var config := ParkourConfig.new()
	var sound := TacticalAudio.new()
	var hud := TacticalHud.new()
	kb.reset_defaults()
	root.add_child(sound)
	root.add_child(player)
	player.setup(config,kb,sound)
	root.add_child(hud)
	hud.setup(player,config,kb)
	hud.set_start_overlay(true)
	var menu := hud._start_overlay
	var game := PreviewGame.new()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.player = player
	game.hud = hud
	game.world = WorldBuilder.new()
	game.add_child(game.world)
	game.vm_camera = Camera3D.new()
	game.add_child(game.vm_camera)
	player.camera.add_child(game.fitting)
	game.fitting.position.z = -1.
	check_studio(game)
	for i in WeaponSpecs.GUN_ORDER.size():
		menu.cycle_weapon.emit(1)
		var id: String = WeaponSpecs.GUN_ORDER[(i+1)%WeaponSpecs.GUN_ORDER.size()]
		check(player.selected_gun==id and menu._weapon_label.text.contains(WeaponSpecs.get_gun_title(id)),"Weapon preview")
	for slot in range(menu.HEROES.size())+[menu.HEROES.find("keqing"),0]:
		var id: String = menu.HEROES[slot]
		menu._heroes[slot].pressed.emit()
		game._process(1./60.)
		check_layers(player)
		check(game.fitting.panel.get_shader_parameter("accent")==menu.Roster.ACCENT[id],"Stale studio accent on "+id)
		var copy := ParkourConfig.new()
		copy.from_dict(config.to_dict())
		check(player.avatar.hero==id and copy.hero==id,"Selection not restored")
		check(player.avatar.suit.visible==(id=="runner"),"Hidden suit")
		if id=="runner":
			check(player.avatar.costume==null,"Old character still active")
			continue
		var actor := player.avatar.costume
		var counts := []
		for detail in [false,true]:
			player.avatar.set_detail(detail)
			var model := actor.model
			var mesh := model.mesh
			var count := 0
			for s in mesh.get_surface_count():
				check(model.get_active_material(s)!=null,"Material lost after switching geometry")
				count += mesh.surface_get_array_index_len(s)/3
				var arrays := mesh.surface_get_arrays(s)
				var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
				var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
				for j in range(0,weights.size(),4):
					var total := 0.0
					for k in 4:
						total += weights[j+k]
						if bones[j+k]>=actor.skin_rig.get_bone_count():
							check(false,"Unmapped skin joint")
							quit(1)
							return
					if absf(total-1.0)>0.00015:
						check(false,"Invalid total %f on %s %s"%[total,id,mesh.surface_get_name(s)])
						quit(1)
						return
			counts.append(count)
		check(counts[1]>3*counts[0],"Missing high resolution mesh")
		print(id," ",counts," skin ",actor.skin_rig.get_bone_count())
		if id in ["jifeng","qizou"]: check_gestures(player)
		if id in ["lanxi","nahida"]: check_grip(player)
		var baseline := gust(id,120)
		for fps in [30,60,240]:
			check(absf(gust(id,fps)-baseline)<0.07,"Frame-dependent cloth response")
		player.set_perspective(false)
		check(not player.avatar.visible,"Visible body in first person")
		player.set_perspective(true)
		for i in 5: await process_frame
		check(actor.skin_pose[0].basis.is_finite(),"Nonfinite skeleton")
	menu.preview_zoom.emit(1.0)
	menu.preview_turn.emit(0.8)
	check(player.avatar.display_zoom>0.99 and player.avatar.display_angle>0.79,"Preview controls")
	menu.preview_reset.emit()
	check(player.avatar.display_zoom==0 and player.avatar.display_angle==0,"Preview did not reset")
	check_deploy(game)
	print("Avatar failures ",failures)
	quit(1 if failures else 0)

func gust(id: String,fps: int) -> float:
	var profile := Plan.new(id)
	var solver := Fabric.new()
	solver.setup(profile)
	var pose: Array[Transform3D] = []
	for i in profile.names.size():
		pose.append(Transform3D.IDENTITY)
	var dt := 1.0/fps
	var last := int(profile.chains[0].first)+int(profile.chains[0].count)-1
	var peak := 0.0
	for i in range(fps*2):
		var speed := 17.0 if i>fps/4 and i<fps else 0.0
		solver.update(dt,Vector3.FORWARD*speed,0.0,pose,pose)
		peak = maxf(peak,absf(solver.angles[last].x))
	check(peak>0.19 and absf(solver.angles[last].x)<0.14,"No cloth reaction or damping")
	return peak
