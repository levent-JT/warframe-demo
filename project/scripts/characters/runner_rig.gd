extends Node3D

const Wardrobe = preload("res://scripts/characters/playable_avatar.gd")
var costume: Wardrobe
var detail := true
var hero := "runner"
const Plan = preload("res://scripts/characters/body_plan.gd")
const Foundry = preload("res://scripts/characters/armor_foundry.gd")
const CLOSE = preload("res://assets/models/runner.res")
const FAR = preload("res://assets/models/runner_far.res")
const Pose = preload("res://scripts/characters/parkour_pose.gd")
const Stride = preload("res://scripts/characters/ground_stride.gd")
var _motion := Pose.new()
var _stride := Stride.new()
var _ik := preload("res://scripts/characters/runner_ik.gd").new()
var _poses := preload("res://scripts/characters/runner_pose_buffer.gd").new()
var _sampled := false
var _cycle := false
var _current_gun := Transform3D.IDENTITY
var _target_gun := Transform3D.IDENTITY
var _grip_anchor := Vector3.ZERO
var _foregrip := Vector3.ZERO
var _offhand := 0.0

var foundry := Foundry.new()
var skeleton := Skeleton3D.new()
var suit := MeshInstance3D.new()
var weapon := MeshInstance3D.new()
var _gun_material: ShaderMaterial
var _phantom_material: ShaderMaterial
var flash := MeshInstance3D.new()
var _flash_time := 0.0
var _bones: Array[Transform3D] = []
var _last_gun := Transform3D.IDENTITY
var _distant := false
var _ground_offset := [0.0,0.0]
var _slope := [Basis.IDENTITY,Basis.IDENTITY]
var _roll_axis := Vector3.LEFT
var _last_yaw := 0.0
var _turn := 0.0
var _running := 0.0
var _breath := 0.0
var _launch := 0.0
var _coil_angle := Vector2.ZERO
var _tuck := 0.0
var _backflip := 0.0
var _side_roll := 0.0
var _outfit_plane := Plane(Vector3.UP,0)
var _near_ground := false
var _ground_probe := PhysicsRayQueryParameters3D.new()
var grip := ""
var enemy := false
var preview := false
var _bow := 0.0
const Showcase = preload("res://scripts/characters/rig/runner_showcase.gd")
const LowerBody = preload("res://scripts/characters/rig/runner_lower_body.gd")
const WeaponPose = preload("res://scripts/characters/rig/runner_weapon_pose.gd")
const STANCES = Showcase.STANCES
var display_zoom := 0.0
var display_angle := 0.0:
	set(value): display_angle = wrapf(value,-PI,PI)
var _view_yaw := 0.0
var _key: OmniLight3D
var _rim: OmniLight3D
var clock := 0.0
var stride := 0.0
var gait := 0.0
var duck := 0.0
var dive := 0.0
var air := 0.0
var lift := 0.0
var roll := 0.0
var reload := 0.0
var swing := 0.0
var spin := 0.0
var slam := 0.0
var ads := 0.0
var lean := 0.0
var swap := 0.0
var compression := 0.0

func setup(is_enemy := false) -> void:
	enemy = is_enemy
	_distant = enemy
	add_child(skeleton)
	suit.mesh = FAR if enemy else CLOSE
	suit.material_override = Foundry.suit_finish(enemy,_distant)
	Plan.bind(skeleton,suit)
	for p in Plan.REST:
		_bones.append(Transform3D(Basis.IDENTITY,p))
	_poses.setup()
	_ground_probe.collision_mask = 1
	_gun_material = Foundry.finish(enemy)
	if not enemy:
		_phantom_material = Foundry.finish_m200_phantom()
	weapon.material_override = _gun_material
	add_child(weapon)
	var burst := SphereMesh.new()
	burst.radius = 0.052
	burst.height = 0.28
	burst.radial_segments = 10
	burst.rings = 5
	flash.mesh = burst
	flash.rotation.x = PI/2
	var flare := StandardMaterial3D.new()
	flare.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flare.albedo_color = Color(2.6,1.7,0.57)
	flash.material_override = flare
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.visible = false
	weapon.add_child(flash)
	if not enemy:
		suit.layers |= 4
		weapon.layers |= 4
		_key = Showcase.fill(self,Vector3(-1.4,2.65,1.38),Color("fff0d8"))
		_rim = Showcase.fill(self,Vector3(1.35,2.17,-1.2),Color("b7dcff"))
		for id in WeaponSpecs.GUN_ORDER + ["blade"]:
			foundry.build(id)

func choose(id: String) -> void:
	if enemy or id==hero or id not in Wardrobe.IDS: return
	hero = id
	var coating := 3 if hero=="aha" else 0
	_gun_material.set_shader_parameter("livery",coating)
	if costume:
		costume.free()
		costume = null
	suit.visible = false
	costume = Wardrobe.new()
	add_child(costume)
	costume.build(id,detail)
	weapon.basis = weapon.basis.orthonormalized()

func _apply_weapon_mesh() -> void:
	if grip == "":
		return
	var skin_id := WeaponSpecs.Skins.default_skin_for_weapon(grip) if (enemy and WeaponSpecs.STATS.has(grip)) else (WeaponSpecs.get_weapon_skin(grip) if WeaponSpecs.STATS.has(grip) else "")
	var desc := WeaponSpecs.get_skin_descriptor(grip, skin_id) if WeaponSpecs.STATS.has(grip) else {}
	var use_phantom := (not enemy) and String(desc.get("shader", "")) == "m200_phantom"
	weapon.mesh = foundry.build(grip, _distant, skin_id)
	weapon.material_override = _phantom_material if use_phantom else _gun_material

func refresh_weapon_skin() -> void:
	if grip != "" and WeaponSpecs.STATS.has(grip):
		_apply_weapon_mesh()

func set_detail(value: bool) -> void:
	detail = value
	if costume: costume.set_detail(value)

func reanchor_view() -> void:
	_sampled = false
	_poses.reset()
	_ik.reset()
	_flash_time = 0.0
	flash.visible = false
	if costume:
		var age := costume.cloth.age
		costume.cloth.reset()
		costume.cloth.age = age
		costume.obstacles.reset()

func reset_motion() -> void:
	_flash_time = 0.0
	flash.visible = false
	swap = 0.0
	grip = ""
	if costume: costume.reset_motion()
	_motion = Pose.new()
	_stride = Stride.new()
	_last_yaw = 0.0
	_turn = 0.0
	_near_ground = false
	_ground_offset.fill(0.0)
	_slope.fill(Basis.IDENTITY)
	_sampled = false
	_poses.reset()
	_cycle = false
	_ik.reset()
	stride = 0.0
	gait = 0.0
	duck = 0.0
	dive = 0.0
	air = 0.0
	lift = 0.0
	roll = 0.0
	_launch = 0.0
	_coil_angle = Vector2.ZERO
	_tuck = 0.0
	_backflip = 0.0
	_side_roll = 0.0
	lean = 0.0
	compression = 0.0
	swing = 0.0
	spin = 0.0
	slam = 0.0
	ads = 0.0
	reload = 0.0

# Calculate full poses at the simulation rate. Consuming state only on a
# render frame used to skip launch / landing events during short links.
func on_launch(_pos: Vector3, direction: Vector3) -> void:
	_motion.launched(direction)

func on_wall_push(_pos: Vector3, _normal: Vector3) -> void:
	_motion.pushed()

func sample_player(p: PlayerController, dt: float) -> void:
	_motion.advance(p,dt,stride)
	if not p.cam_rig.third_person:
		# Preserve action clocks during first person without solving the mesh.
		_sampled = false
		return
	# Keep the world-space plane from the physics tick, then evaluate it at
	# the interpolated body. Air blend is an animation weight, not a height.
	if costume:
		_near_ground = p.is_on_floor()
		if _near_ground:
			_outfit_plane = Plane(p.get_floor_normal(),p.global_position)
		else:
			_ground_probe.from = p.global_position+Vector3.UP*0.18
			_ground_probe.to = p.global_position-Vector3.UP*0.84
			var contact := p.get_world_3d().direct_space_state.intersect_ray(_ground_probe)
			if not contact.is_empty() and contact.normal.y>0.62:
				_outfit_plane = Plane(contact.normal,contact.position)
				_near_ground = true
	_cycle = true
	duck = _motion.crouch.x
	dive = _motion.slide.x
	air = _motion.flight.x
	lift = _motion.glide.x
	roll = _motion.roll
	# A slide starts with the toes on the floor. Give the knees time to
	# clear it before applying the full pitch, even on the shortest arc.
	_launch = minf(_motion.launch,smoothstep(0.,.087,_motion.launch_time))
	reload = sin(PI*clampf(p.reload_timer/maxf(0.01,p.reload_duration),0,1))
	var t := clampf(p.combat_timer/maxf(p.combat_duration,0.01),0,1)
	var slash := sin(PI*pow(t,0.64)) if p.combat.begins_with("MELEE_") else 0.0
	var blend := 1.0-exp(-17.0*dt)
	swing = lerpf(swing,slash*(-1.0 if p.combat=="MELEE_2" else 1.0),blend)
	spin = _motion.spin_angle
	slam = lerpf(slam,float(p.combat=="MELEE_SLAM_DIVE"),blend)
	compression = clampf(_motion.landing.x,0.0,0.157)*(1.0-dive)*(1.0-air)
	ads = p.ads_blend
	var displayed := weapon.transform
	pose(dt,p.yaw,p.pitch,p.velocity,"blade" if p.active_weapon=="blade" else p.selected_gun,p.recoil_kick)
	weapon.transform = displayed
	if _stride.landed>=0 and p.is_on_floor() and p.locomotion in ["RUN","SPRINT"]:
		var sprint := p.locomotion=="SPRINT"
		p.audio.play("footstep",-10.5 if sprint else -15.5,1.08 if sprint else 0.95,0.09)
	_cycle = false

func update_player(p: PlayerController, dt: float) -> void:
	var gun := "blade" if p.active_weapon=="blade" else p.selected_gun
	if grip != gun and not preview and _sampled:
		# A render-clock trigger can interrupt a sampled blade pose between ticks.
		_sampled = false
		_poses.reset()
		grip = gun
		swap = 0.0
		_apply_weapon_mesh()
	if _sampled and not preview:
		var alpha := clampf(Engine.get_physics_interpolation_fraction(),0.0,1.0)
		if not p.mouse_captured or p.hitstop_timer>0.0:
			alpha = 1.0
		basis = Basis(Vector3.UP,p.yaw)
		_poses.interpolate(skeleton,alpha)
		weapon.transform = _last_gun.interpolate_with(_current_gun,alpha)
		# Interpolating two world-space positions cuts across a rotating
		# wrist arc. Reattach the grip to the interpolated local chain.
		var palm := skeleton.get_bone_global_pose(14)
		weapon.position = palm.origin-weapon.basis*_grip_anchor
	else:
		pose(dt,p.yaw,0.0 if preview else p.pitch,p.velocity,"blade" if p.active_weapon=="blade" else p.selected_gun,p.recoil_kick)
	_key.visible = preview
	_rim.visible = preview
	if preview:
		_view_yaw = wrapf(lerp_angle(_view_yaw,display_angle,1.0-exp(-26.0*dt)),-PI,PI)
		rotation.y = PI-0.092+sin(clock*0.48)*0.076+_view_yaw
		Showcase.light_pose(self,_key,_rim)
	if costume:
		var supported := _near_ground and not preview
		costume.floor_up = basis.inverse()*_outfit_plane.normal if supported else Vector3.UP
		costume.ground = clampf(-_outfit_plane.distance_to(global_position),-0.84,0.1) if supported else (0.0 if preview else -0.84)
		var impact := maxf(maxf(_tuck, _backflip), maxf(compression * 7., _motion.firing * 4.2))
		costume.reload_weight = 0. if preview else reload
		costume.wall_brace = 0. if preview else minf(1.,_motion.wall_latch+_motion.wall_climb)
		costume.free_arm = 0. if preview else _motion.relaxed.x*(1.0-ads)*(1.0-reload)*(1.0-lift)*(1.0-_motion.wall_latch)
		costume.focus_target = 0. if preview else minf(1.,maxf(ads,impact))
		costume.follow(skeleton,weapon,_grip_anchor,dt,p.velocity if not preview else Vector3.ZERO,basis.get_euler().y,grip)

func set_distance(metres: float) -> void:
	if (_distant and metres>=9.0) or (not _distant and metres<=12.0):
		return
	_distant = not _distant
	suit.mesh = FAR if _distant else CLOSE
	(suit.material_override as ShaderMaterial).set_shader_parameter(&"far_suit",_distant)
	if grip!="":
		_apply_weapon_mesh()

func fired(gun: String) -> void:
	if costume: costume.trigger(gun)
	if WeaponSpecs.is_bow(gun):
		return
	_flash_time = 0.042
	flash.position = WeaponSpecs.get_gun_spec(gun).muzzle_offset+Vector3.FORWARD*0.10
	flash.visible = true

func pose(dt: float, yaw: float, pitch: float, velocity: Vector3, gun: String, kick: float) -> void:
	_flash_time = maxf(0,_flash_time-dt)
	flash.visible = _flash_time>0.0 and grip==gun
	if flash.visible:
		flash.scale = Vector3.ONE*(0.38+_flash_time*17.5)
	if grip != gun:
		swap = 1.0 if grip!="" else 0.0
		grip = gun
		_apply_weapon_mesh()
	swap = maxf(0.0,swap-5.8*dt)
	clock += dt
	_bow = Showcase.gesture(costume,preview,hero)
	basis = Basis(Vector3.UP,yaw)
	var local := basis.inverse()*velocity
	var follow := 1.0-exp(-14.0*dt)
	var yaw_rate := angle_difference(_last_yaw,yaw)/maxf(dt,0.001)
	_turn = lerpf(_turn,clampf(yaw_rate,-4,4),follow) if _sampled or not _cycle else 0.0
	# Previous contacts live in the preceding yaw frame. Carry them to
	# the new local frame before the stride subtracts the body translation.
	if _cycle and _sampled and absf(yaw_rate)>.0001:
		var yaw_step := Basis(Vector3.UP,-clampf(yaw_rate*dt,-.07,.07)*(1.-_stride._rapid*.7))
		for i in 2: _stride.ankles[i] = yaw_step*_stride.ankles[i]
	_last_yaw = yaw
	var is_backflip := roll > 0.0 and _motion.roll_kind == "BACKFLIP"
	var is_side_roll := roll > 0.0 and _motion.roll_kind.begins_with("SIDE_")
	_backflip = Pose.pulse(roll, 0.16, 0.78, 1.0) if is_backflip else 0.0
	_side_roll = Pose.pulse(roll, 0.22, 0.72, 1.0) if is_side_roll else 0.0
	# Forward & glide rolls use the compact shoulder tuck; Backflip uses an extended athletic handspring arch; Side Roll uses a sleek lateral dodge tuck.
	_tuck = 0.0 if is_backflip else (Pose.pulse(roll, 0.24, 0.68, 1.0) * 0.72 if is_side_roll else Pose.pulse(roll, 0.315, 0.63, 1.0))
	var dodge_w := maxf(_tuck, maxf(_backflip, _side_roll))
	var support := (1.0 - air) * (1.0 - dive) * (1.0 - dodge_w)
	_stride.phase = stride
	# Crouch and slide share a key. Do not lower the pelvis twice.
	_stride.advance(dt,local,support,maxf(duck-dive,slam))
	if _cycle and _sampled:
		_stride._pivot(dt,clampf(yaw_rate*dt,-.06,.06),support,duck)
	gait = _stride.gait
	stride = _stride.phase
	_running = _stride.running
	lean = lerpf(lean,clampf(_motion.bank.x-_turn*0.023,-0.31,0.31),follow)
	_breath = sin(clock*2.38)*(1.0-ads*0.72)
	if roll > 0.0 and _cycle:
		if is_backflip:
			# Pure backward handspring axis (+X) so backflips never skew awkwardly into a crooked side roll
			_roll_axis = Vector3.RIGHT
		elif is_side_roll:
			_roll_axis = Vector3.FORWARD * (1.0 if _motion.roll_kind == "SIDE_R" else -1.0)
		else:
			_roll_axis = Vector3.UP.cross(basis.inverse() * _motion.roll_direction).normalized()
			if _roll_axis.is_zero_approx():
				_roll_axis = Vector3.LEFT
	var wind := _motion.launch_turn-_motion.launch_recovery
	# The power curve has an infinite derivative at zero. Filter the
	# unwrapped angle, not the basis, to preserve the full revolution.
	var goal := _coil_angle.x+angle_difference(_coil_angle.x,wind)
	var response := lerpf(48.,64.,smoothstep(Pose.MIN_SHORT_SECONDS,.38,_motion.launch_duration))
	_coil_angle = Pose.follow(_coil_angle,goal,response,dt)
	if wind==0. and absf(_coil_angle.y)<.001:
		_coil_angle.x = wrapf(_coil_angle.x,-PI,PI)
	var pitch_down := (PI*.5-_motion.launch_pitch)*_launch
	var axis := Vector3.UP.cross(_motion.launch_local_dir).normalized()
	if axis.is_zero_approx(): axis = Vector3.LEFT
	var tumble := Basis(_roll_axis,TAU*smoothstep(0.0,1.0,roll))
	# Enter on the free shoulder for forward/glide rolls; keep backflips and sidesprings crisp and axis-pure.
	if roll>0.0 and (_motion.roll_kind=="FORWARD" or _motion.roll_kind=="GLIDE_ROLL"):
		var entry := Pose.pulse(roll,0.28,0.32,0.54)
		var shoulder := Pose.pulse(roll,0.43,0.57,0.90)
		tumble = tumble*Basis(Vector3.UP,-0.35*entry)*Basis(Vector3.BACK,-0.62*shoulder)
	var front_flip := Basis(Vector3.LEFT,_motion.flip_angle) if absf(_motion.flip_angle)>0.0001 else Basis.IDENTITY
	var coil := Basis(axis,pitch_down)*Basis(Vector3.UP,_coil_angle.x)
	var root := Basis(Vector3.UP,spin)*tumble*front_flip*coil
	var pivot := _stride.hips
	pivot.y -= compression
	pivot.z += _motion.brake.x*0.24*support
	pivot.x -= lean*0.073+compression*0.19*_motion.landing_side
	# The feet lead the slide. Transfer weight onto the hip a little later.
	var sink := dive*(0.78+0.22*dive)
	sink -= .73*dive*(1.-dive)*smoothstep(0.,3.,_motion.slide.y)*(1.-air)
	pivot = pivot.lerp(Vector3(0.057,0.136,0.04),sink)
	pivot = pivot.lerp(Vector3(0,0.91+0.06*_motion.ascent,0),air)
	pivot = pivot.lerp(Vector3(0,0.63+air*0.28,0),_tuck)
	if _backflip > 0.001:
		# Athletic Warframe Backspring: high arching aerial center-of-mass trajectory!
		pivot = pivot.lerp(Vector3(0.0, 0.98 + 0.24 * sin(PI * roll), 0.05), _backflip)
	var vault_w := _motion.mantle.x
	if vault_w>0.001:
		pivot = pivot.lerp(Vector3(0.0,0.82,-0.08),vault_w)
	var centre := Vector3(0,0.083,-0.165)*_tuck + Vector3(0,0.12,0.04)*_backflip
	pivot += centre-tumble*centre
	if _motion.flip_tuck>0.001:
		var flip_c := Vector3(0,0.08,-0.04)*_motion.flip_tuck
		pivot += flip_c-front_flip*flip_c
	var leap := _motion.scissor*_motion.lead
	var dash := _motion.wall_dash
	var climb := _motion.wall_climb
	var latch := _motion.wall_latch
	var n := _motion.wall_local_n
	var reach := _motion.hop*_motion.wall_sign*dash
	var brace := (1.-_launch)*(1.-dodge_w)
	var travel := _motion.glide_vel
	# Roll about the tangent, so the upper body always clears the face.
	var tangent := Vector3.UP.cross(n).normalized()
	var away := Basis.IDENTITY
	if not tangent.is_zero_approx():
		away = Basis(tangent,deg_to_rad(39.+6.*_motion.hop)*dash-.24*climb)
	# Across the gun side the left hand must reach past the torso.
	# Bring the hips gently closer on short builds while keeping hips & knees clear of the wall.
	var cross_reach := .048 if costume and costume.profile.small else .012
	var sit := .022+cross_reach*maxf(0.,-n.x)
	pivot += n*(.05*dash-sit*latch)*brace
	var idle := (1.0-gait)*(1.0-dive)*(1.0-air)*(1.0-dodge_w)*(1.0-ads)*(1.0-duck)
	var shift := sin(clock*1.13)*idle
	var stance: Dictionary = STANCES[hero] if preview and STANCES.has(hero) else Showcase.NO_STANCE
	var hip_roll := 0.0
	if stance:
		pivot += stance.hip
		pivot.x += .009*shift
		hip_roll = stance.roll+.011*shift
	var hip_yaw := 0.025*shift+_motion.drift+_stride.twist+0.35*dive+0.26*_motion.kick.x*air+leap*0.43+reach*0.26
	var hip_pitch := -0.13*duck-0.29*_tuck+0.28*_backflip+_stride.stride_pitch*support
	var hips := root*Basis.from_euler(Vector3(hip_pitch,hip_yaw,hip_roll+_stride.bank-0.17*dive-0.12*_motion.kick.x*air+0.15*leap))
	hips = hips.slerp(root,_launch)
	if lift>.01:
		var incline := signf(travel.y)*smoothstep(0.,.8,absf(travel.y))*deg_to_rad(40. if travel.y>0. else 24.)
		var lateral := deg_to_rad(37.)*signf(travel.x)*smoothstep(.10,.75,absf(travel.x))
		hips = hips.slerp(root*Basis.from_euler(Vector3(incline,-.13*travel.x,lateral)),lift*brace)
	hips = away*hips*Basis(Vector3.UP,climb*_motion.wall_step*.24+latch*n.x*.46)
	# Full-body cohesive running lean + double-frequency sagittal impact absorption & push-off surge
	var sprint_free := _motion.relaxed.x * (1.0 - ads) * (1.0 - air) * (1.0 - dive) * (1.0 - dodge_w)
	var jog_free := _motion.jog.x * (1.0 - sprint_free) * (1.0 - ads) * (1.0 - air) * (1.0 - dive) * (1.0 - dodge_w)
	var stride_nod := -(0.028 + 0.026 * _running) * _stride.pulse * support * (1.0 - ads * 0.65)
	var nod := -0.050 - _running * gait * 0.118 - sprint_free * gait * 0.088 + stride_nod + minf(_motion.brake.x, 0.0) * 0.65 - 0.40 * compression
	nod -= maxf(duck,slam)*0.61*(1.0-dive)*(1.0-air)
	nod = lerpf(nod,0.43,dive)
	nod = lerpf(nod,-0.23-0.22*_motion.extend+0.08*_motion.descent-0.26*lift,air)
	nod = lerpf(nod,0.26,_motion.kick.x*air*(1.0-lift)*(1.0-_launch))
	nod = lerpf(nod,-0.12,_launch)-0.23*_motion.scissor
	nod = lerpf(nod,-1.05,_tuck)-0.6*slam
	if _backflip > 0.001:
		# Athletic Warframe Backspring arches spine cleanly backward instead of curling forward!
		nod = lerpf(nod, 0.46, _backflip)
	if vault_w>0.001:
		nod = lerpf(nod,-0.46,vault_w)
	var loose := (1.0-dodge_w)*(1.0-dive)*(1.0-_launch)
	nod -= _motion.heave.x*loose
	# Elastic pelvis-to-thorax counter-rotation: shoulders wind opposite hips every step!
	var base_twist := lerpf(lerpf(-0.43, -0.18, jog_free), 0.0, sprint_free)
	var counter_rot := lerpf(lerpf(0.84, 0.78, jog_free), 0.96, sprint_free)
	var twist := base_twist - counter_rot * _stride.drive + swing * 1.24 + 0.14 * gait * (1.0 - sprint_free) * (1.0 - jog_free) * (1.0 - ads)
	twist += _motion.shoulder_turn.x*(1.0-0.75*ads)*loose
	twist -= leap*0.49+reach*0.34+0.21*dive+0.15*_motion.kick.x*air+0.24*_motion.wall.x*_motion.wall_sign
	nod -= .20*_bow
	twist += .22*_bow
	# True 180-deg anti-phase shoulder counter-tilt against pelvis bank + rhythmic arm-drive roll
	var shoulder_sway := (-1.18 * _stride.bank + (0.022 + 0.020 * sprint_free) * _stride.arm_pump) * support
	var bank := -hip_roll*.58-lean+0.016*shift+lift*0.24+shoulder_sway+0.22*dive+0.14*_motion.kick.x*air-0.28*reach

	# Let the hips drive the gait while a shouldered weapon limits chest swing.
	var sighted := ads*(1.0-air)*(1.0-dive)*(1.0-dodge_w)
	twist = lerpf(twist,-.50,.65*sighted)
	bank *= 1.-.58*sighted
	var look := pitch*(1.0-_launch)*(1.0-dodge_w)*(1.0-_motion.relaxed.x*0.57)
	var torso := root*Basis.from_euler(Vector3(nod+look*0.34+_breath*0.011,twist,bank))
	torso = torso.slerp(root*Basis(Vector3.UP,-.10),_launch)
	# Keep the shoulder line independent of the bank at the hips.
	torso = torso.slerp(root*Basis.from_euler(Vector3(-.08-.16*travel.y+pitch*.34,-.46,0)),lift*brace)
	torso = away*torso.slerp(root*Basis(Vector3.UP,-.26+.14*reach),maxf(dash,climb)*brace)
	# Lead with the free shoulder, including when facing away from a wall.
	var cross_turn := 1.32 if costume and costume.profile.small else .92
	var open_angle := -.69*n.z-cross_turn*maxf(0.,-n.x)
	torso = torso.slerp(root*Basis.from_euler(Vector3(pitch*.30,open_angle,.18*n.x)),latch*brace)
	var unwind := Basis(Vector3.UP,_motion.chest_spin-_motion.spin_angle)
	torso = unwind*torso
	var waist := hips.slerp(torso,0.44+0.26*_tuck)
	_bones[0] = Transform3D(hips,pivot)
	var chest := pivot+waist.y*Plan.SPINE
	_bones[1] = Transform3D(torso,chest)
	var neck := chest+torso*Vector3(0,0.408,-0.017)
	# Natural head stabilization with subtle vertical-impact bob, micro counter-roll & yaw inertia (never gyro-frozen!)
	var head_bob := -(0.024 + 0.022 * _running) * _stride.pulse * support * (1.0 - ads * 0.72)
	var head_level := -nod * 0.14 * gait * support * (1.0 - ads)
	var head_pitch := look * 0.82 + nod * (0.23 * (1.0 - gait * (1.0 - air))) + head_level + head_bob - 1.41 * _tuck + 0.52 * _backflip - 0.13 * reload + 0.56 * _launch
	head_pitch += (0.15*_motion.heave.x-0.3*_motion.wrist_load.x)*loose*(1.0-ads)
	var heading := -0.05 - 0.18 * _stride.drive * support * (1.0 - ads * 0.80) + _motion.gaze.x*loose*(1.0-ads)-0.22*_tuck
	var tilt := -lean*0.32 + 0.42 * _stride.bank * support * (1.0 - ads * 0.75) - ads*0.12 - 0.34*_tuck
	var head_angles := Vector3(head_pitch,heading,tilt)
	if preview:
		head_angles = Showcase.head_angles(costume,clock,shift,_breath,_bow,stance,heading,tilt)
	var head := unwind*root*Basis.from_euler(head_angles)
	head = head.slerp(away*head,.58*maxf(dash,climb))
	_bones[2] = Transform3D(head,neck+head*Vector3(0.015*ads,0.105,-0.036))
	LowerBody._legs(self,dt,root)
	WeaponPose._hold(self,unwind*root,lerpf(look,pitch,maxf(lift,latch)),kick,_stride.step,dt)
	# Backflip is an aerial handspring (never squash into the floor); ground forward/side rolls trace floor support cleanly.
	if roll > 0.0 and air < 1.0 and not is_backflip:
		_ground_roll(0.55 if is_side_roll else 1.0)
	_publish(dt)

# Support the body on the shoulder, then back and feet. This is a visual
# offset only. The movement controller still owns collision and speed.
func _ground_roll(ground_weight: float = 1.0) -> void:
	var lowest := INF
	const PADDING := [0.131,0.143,0.127,0.105,0.087,0.09,0.101,0.123,0.072]
	for i in _bones.size():
		lowest = minf(lowest,_bones[i].origin.y-PADDING[i if i<9 else i-6])
	for foot in range(5,12,6):
		var sole := _bones[foot]
		lowest = minf(lowest,(sole*Vector3(0,-0.073,-0.18)).y)
	if grip!="blade":
		var muzzle: Vector3 = WeaponSpecs.get_gun_spec(grip).muzzle_offset
		var butt := Vector3(0,0.074,0.192 if WeaponSpecs.is_pistol(grip) else 0.350)
		lowest = minf(lowest,minf((weapon.transform*muzzle).y-0.052,(weapon.transform*butt).y-0.09))
	var amount := smoothstep(0.04,0.22,roll)*(1.0-smoothstep(0.78,0.96,roll))*ground_weight
	# The curved back bears part of the load between shoulder and hip.
	# Transfer support over a finite patch instead of snapping the root
	# down when the last contact point lifts.
	var contact := _bones[0].origin.y-0.46
	lowest = minf(lowest,contact)-0.06*pow(maxf(0.0,1.-absf(contact-lowest)/0.24),2)
	var offset := Vector3.DOWN*lowest*amount*(1-air)
	for i in _bones.size():
		_bones[i].origin += offset
	weapon.position += offset

# The stored plane is relative to the capsule origin, not the rotated hips.
func _on_wall(point: Vector3,clearance: float) -> Vector3:
	var n := _motion.wall_local_n
	return point+n*(clearance-_motion.wall_distance-n.dot(point))

# Invert the costume's retargeting around the ankle. Working in rig
# metres alone leaves short characters hanging a palm width off the wall.
func _wall_contact(anchor: Vector3,point: Vector3,index: int) -> Vector3:
	var hand := index==6
	if not costume:
		return _on_wall(point,.036 if hand else Plan.ANKLE)
	var profile := costume.profile
	var pelvis := _bones[0].origin
	var ratio := (profile.lengths.x+profile.lengths.y)/(Plan.THIGH+Plan.CALF)
	var origin := (pelvis-Vector3.UP*Plan.ANKLE)*ratio+Vector3.UP*profile.lengths.z
	var joint := 0
	if hand:
		origin += (_bones[1].origin-pelvis)*(profile.pivots[1].y-profile.pivots[0].y)*profile.scale/Plan.SPINE
		joint = 1
		ratio = profile.arm_scale
	var socket := origin+_bones[joint].basis*profile.rest_axis[joint]*(profile.pivots[index]-profile.pivots[joint])*profile.scale
	var at := socket+(point-anchor)*ratio
	var projected := _on_wall(at,.032 if hand else profile.lengths.z)
	return point+(projected-at)/ratio

func _publish(dt: float) -> void:
	var ground := (1.0-_motion.action.x)*(1.0-_motion.recovery)*(1.-smoothstep(0.,.045,dive))
	_poses.publish(_bones,skeleton,_cycle,_sampled,ground,dt)
	if _cycle:
		if air<0.85 or _motion.anticipation>0.22 or _motion.recovery>0.0:
			LowerBody._support_sole(self,0)
			LowerBody._support_sole(self,1)
		_last_gun = _current_gun if _sampled else weapon.transform
		var in_chest := _bones[1].inverse()*weapon.transform
		if _sampled:
			_target_gun = _target_gun.interpolate_with(in_chest,1.0-exp(-lerpf(96.0,67.0,_motion.relaxed.x)*dt))
		else:
			_target_gun = in_chest
		_current_gun = _poses.current[0]*_poses.current[1]*_target_gun
		# Suppress residual chest filter lag while tracking a target in air.
		_current_gun.basis = _current_gun.basis.slerp(weapon.basis,maxf(lift,_motion.wall_latch))
		var palm := _poses.current[0]*_poses.current[1]*_poses.current[12]*_poses.current[13]*_poses.current[14]
		_current_gun.origin = palm.origin-_current_gun.basis*_grip_anchor
		if _offhand>0.: WeaponPose._support_hand(self)
		_sampled = true
