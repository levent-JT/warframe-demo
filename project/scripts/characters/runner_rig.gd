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
var _facing_yaw := 0.0
var _prev_facing_yaw := 0.0
var _head_gaze_yaw := 0.0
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
var _was_air_cloth := false
var _prev_vy_cloth := 0.0
var _last_combat_cloth := "NONE"
var _ground_probe := PhysicsRayQueryParameters3D.new()
var grip := ""
var enemy := false
var preview := false
var _bow := 0.0
const Showcase = preload("res://scripts/characters/rig/runner_showcase.gd")
const LowerBody = preload("res://scripts/characters/rig/runner_lower_body.gd")
const WeaponPose = preload("res://scripts/characters/rig/runner_weapon_pose.gd")
const MondstadtAmbient = preload("res://scripts/world/maps/mondstadt_ambient.gd")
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
		for id in WeaponSpecs.GUN_ORDER + WeaponSpecs.MELEE_ORDER:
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
	if grip != "" and (WeaponSpecs.STATS.has(grip) or WeaponSpecs.is_melee(grip)):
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
	_facing_yaw = 0.0
	_prev_facing_yaw = 0.0
	_head_gaze_yaw = 0.0
	_turn = 0.0
	_near_ground = false
	_was_air_cloth = false
	_prev_vy_cloth = 0.0
	_last_combat_cloth = "NONE"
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
	if costume:
		costume.cloth.add_gust(Vector3(0.0, -3.5, 13.5), 0.48, 0.38)

func on_wall_push(_pos: Vector3, _normal: Vector3) -> void:
	_motion.pushed()
	if costume:
		costume.cloth.add_gust(Vector3(0.0, -3.0, 5.5), 0.28, 0.22)

func on_double_jump(_pos: Vector3) -> void:
	_motion.double_jumped()
	if costume:
		costume.cloth.add_gust(Vector3(0.0, -6.2, 4.5), 0.40, 0.28)

func sample_player(p: PlayerController, dt: float) -> void:
	# Warframe 3P Free-Run Body Facing:
	# During non-aiming / non-firing locomotion, smoothly rotate avatar root yaw into the travel vector
	# (with dynamic turn banking); snap seamlessly to camera aim yaw the instant ADS/fire/melee/latch activates!
	var flat_vel := Vector3(p.velocity.x, 0.0, p.velocity.z)
	var flat_spd := flat_vel.length()
	var combat_locked := (
		p.input_buf.is_aim_held()
		or p.cam_rig.wants_ads(p.input_buf.is_aim_held())
		or p.ads_blend > 0.05
		or _motion.firing > 0.0
		or p.input_buf.is_fire_held()
		or p.recoil_kick > 0.025
		or p.reload_timer > 0.0
		or p.combat != "NONE"
		or p.locomotion in ["AIM_GLIDE", "WALL_LATCH", "WALL_HOP", "BULLET_JUMP", "MANTLE", "HARD_LAND"]
		or (p.locomotion == "ROLL" and p.roll_kind in ["BACKFLIP", "SIDE_L", "SIDE_R"])
	)
	var target_yaw := p.yaw
	var free_facing := (not combat_locked) and flat_spd > 0.55 and p.locomotion in ["RUN", "SPRINT", "CROUCH", "SLIDE", "AIR_SLIDE", "ROLL", "DOUBLE_JUMP", "AIR"]
	if free_facing:
		target_yaw = atan2(-flat_vel.x, -flat_vel.z)
	if not _sampled:
		_facing_yaw = target_yaw
		_prev_facing_yaw = target_yaw
	else:
		_prev_facing_yaw = _facing_yaw
		var diff := angle_difference(_facing_yaw, target_yaw)
		if (not free_facing) and absf(diff) < 0.015:
			_facing_yaw = target_yaw
		else:
			var yaw_rate_k := 17.5 if p.locomotion in ["SLIDE", "AIR_SLIDE", "ROLL"] else (14.5 if free_facing else (28.0 if combat_locked else 11.0))
			var max_step := (22.0 if combat_locked else 16.0) * dt
			_facing_yaw = wrapf(_facing_yaw + clampf(diff * (1.0 - exp(-yaw_rate_k * dt)), -max_step, max_step), -PI, PI)
	# Subtle natural head glance toward camera heading when free-running diagonally (clamped so neck never twists past ~32 deg!)
	var cam_rel := angle_difference(_facing_yaw, p.yaw)
	var glance_goal := clampf(cam_rel * 0.45, -0.56, 0.56) * (1.0 - smoothstep(1.65, 2.35, absf(cam_rel))) if free_facing else 0.0
	_head_gaze_yaw = lerpf(_head_gaze_yaw, glance_goal, 1.0 - exp(-12.0 * dt))

	_motion.advance(p,dt,stride,_facing_yaw)
	if not p.cam_rig.third_person:
		# Preserve action clocks during first person without solving the mesh.
		_sampled = false
		return
	# Keep the world-space plane from the physics tick, then evaluate it at
	# the interpolated body. Air blend is an animation weight, not a height.
	if costume:
		var air_now := not p.is_on_floor()
		if _was_air_cloth and not air_now and _prev_vy_cloth < -4.5:
			var bloom_w := clampf(smoothstep(4.5, 21.0, -_prev_vy_cloth), 0.24, 0.85)
			costume.cloth.add_gust(Vector3(0.0, 3.2 * bloom_w, 2.5 * bloom_w), bloom_w, 0.32)
		if p.combat != _last_combat_cloth:
			if p.combat == "MELEE_WALL":
				costume.cloth.add_gust(Vector3(0.0, -2.5, 11.5), 0.36, 0.30)
			elif p.combat == "MELEE_SPIN":
				costume.cloth.add_gust(Vector3(0.0, 0.6, 4.2), 0.52, 0.30)
			elif p.combat == "MELEE_SLAM_RECOVERY":
				costume.cloth.add_gust(Vector3(0.0, 4.8, 3.2), 0.88, 0.36)
		_last_combat_cloth = p.combat
		_was_air_cloth = air_now
		_prev_vy_cloth = p.velocity.y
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
	# Rapid velocity-aligned Bullet Jump entry (48 ms) so corkscrew never spins upright before tilting!
	_launch = minf(_motion.launch,smoothstep(0.,.048,_motion.launch_time))
	reload = sin(PI*clampf(p.reload_timer/maxf(0.01,p.reload_duration),0,1))
	var t := clampf(p.combat_timer/maxf(p.combat_duration,0.01),0,1)
	var slash := sin(PI*pow(t,0.62)) if p.combat.begins_with("MELEE_") else 0.0
	var blend := 1.0-exp(-22.0*dt)
	var dir_s := -1.0 if p.combat in ["MELEE_2", "MELEE_AIR_2"] else 1.0
	swing = lerpf(swing, slash * dir_s, blend)
	spin = _motion.spin_angle
	slam = lerpf(slam, float(p.combat == "MELEE_SLAM_DIVE"), blend)
	compression = clampf(_motion.landing.x,0.0,0.157)*(1.0-dive)*(1.0-air)
	ads = p.ads_blend
	var displayed := weapon.transform
	var active_id := p.selected_melee if (p.active_weapon == "blade" and WeaponSpecs.is_melee_weapon(p.selected_melee)) else p.selected_gun
	pose(dt,_facing_yaw,p.pitch,p.velocity,active_id,p.recoil_kick)
	weapon.transform = displayed
	if _stride.landed>=0 and p.is_on_floor() and p.locomotion in ["RUN","SPRINT"]:
		var sprint := p.locomotion=="SPRINT"
		p.audio.play("footstep",-10.5 if sprint else -15.5,1.08 if sprint else 0.95,0.09)
	_cycle = false

func update_player(p: PlayerController, dt: float) -> void:
	var gun := p.selected_melee if (p.active_weapon == "blade" and WeaponSpecs.is_melee_weapon(p.selected_melee)) else p.selected_gun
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
		basis = Basis(Vector3.UP,lerp_angle(_prev_facing_yaw,_facing_yaw,alpha))
		_poses.interpolate(skeleton,alpha)
		weapon.transform = _last_gun.interpolate_with(_current_gun,alpha)
		# Interpolating two world-space positions cuts across a rotating
		# wrist arc. Reattach the grip to the interpolated local chain.
		var palm := skeleton.get_bone_global_pose(14)
		weapon.position = palm.origin-weapon.basis*_grip_anchor
	else:
		pose(dt,p.yaw,0.0 if preview else p.pitch,p.velocity,gun,p.recoil_kick)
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
		# Feed live Mondstadt outdoor wind (or gentle studio breath / Aim Glide zero-G updraft!) into cloth solver
		if preview:
			var st_gust := 0.55 + 0.45 * sin(clock * 0.95)
			costume.cloth.world_wind = Vector3(0.65 * st_gust, 0.0, 0.85 * st_gust)
		else:
			var w := MondstadtAmbient.ambient_wind
			if p.locomotion == "AIM_GLIDE":
				w += Vector3(0.0, 2.6, 0.0)
			costume.cloth.world_wind = w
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
	_backflip = Pose.pulse(roll, 0.14, 0.80, 1.0) if is_backflip else 0.0
	_side_roll = Pose.pulse(roll, 0.16, 0.78, 1.0) if is_side_roll else 0.0
	# Strictly separate Forward/Glide Roll diagonal tuck from Backflip arch and Side Roll lateral barrel!
	_tuck = Pose.pulse(roll, 0.24, 0.68, 1.0) if (roll > 0.0 and not is_backflip and not is_side_roll) else 0.0
	var dodge_w := maxf(_tuck, maxf(_backflip, _side_roll))
	var vault_w := _motion.mantle.x
	var slam_rec_w := _motion.slam_recover.x * (1.0 - air) * (1.0 - dodge_w)
	var slam_dive_w := _motion.slam_dive.x * (1.0 - dodge_w)
	var wall_atk_w := _motion.wall_attack.x * (1.0 - dodge_w)
	var hl_w := _motion.hard_land.x * (1.0 - air) * (1.0 - dive) * (1.0 - dodge_w) * (1.0 - slam_rec_w)
	var support := (1.0 - air) * (1.0 - dive) * (1.0 - dodge_w) * (1.0 - vault_w) * (1.0 - hl_w) * (1.0 - slam_rec_w)
	_stride.phase = stride
	# Crouch and slide share a key. Do not lower the pelvis twice.
	_stride.advance(dt,local,support,maxf(duck-dive,slam))
	if _cycle and _sampled:
		_stride._pivot(dt,clampf(yaw_rate*dt,-.06,.06),support,duck)
	gait = _stride.gait
	stride = _stride.phase
	_running = _stride.running
	var speed_bank := smoothstep(2.0, 7.8, Vector2(local.x, local.z).length())
	lean = lerpf(lean, clampf(_motion.bank.x - _turn * (0.022 + 0.036 * speed_bank), -0.32, 0.32), follow)
	_breath = sin(clock*2.38)*(1.0-ads*0.72)
	if roll > 0.0 and _cycle:
		if is_backflip:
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
	var response := lerpf(54.,72.,smoothstep(Pose.MIN_SHORT_SECONDS,.38,_motion.launch_duration))
	_coil_angle = Pose.follow(_coil_angle,goal,response,dt)
	if wind==0. and absf(_coil_angle.y)<.001:
		_coil_angle.x = wrapf(_coil_angle.x,-PI,PI)
	var pitch_down := (PI*.5-_motion.launch_pitch)*_launch
	var axis := Vector3.UP.cross(_motion.launch_local_dir).normalized()
	if axis.is_zero_approx(): axis = Vector3.LEFT
	var tumble := Basis(_roll_axis, _motion.roll_angle) if absf(_motion.roll_angle) > 0.0001 else Basis.IDENTITY
	# 45-deg diagonal right-shoulder dive for forward/glide rolls; axis-pure for backflips & sidesprings.
	if roll>0.0 and (_motion.roll_kind=="FORWARD" or _motion.roll_kind=="GLIDE_ROLL"):
		var entry := Pose.pulse(roll,0.22,0.34,0.56)
		var shoulder := Pose.pulse(roll,0.34,0.62,0.88)
		tumble = tumble*Basis(Vector3.UP,-0.32*entry)*Basis(Vector3.BACK,-0.46*shoulder)
	var front_flip := Basis(_motion.flip_axis,_motion.flip_angle) if absf(_motion.flip_angle)>0.0001 else Basis.IDENTITY
	var coil := Basis(axis,pitch_down)*Basis(Vector3.UP,_coil_angle.x)
	var root := Basis(Vector3.UP,spin)*tumble*front_flip*coil
	var pivot := _stride.hips
	pivot.y -= compression
	pivot.z += _motion.brake.x*0.24*support
	pivot.x -= lean*0.073+compression*0.19*_motion.landing_side
	# Warframe Ninja Knee-Baseball Slide: athletic pelvis height (0.36m, never dragging tailbone flat on floor!)
	var sink := dive*(0.78+0.22*dive)
	sink -= .55*dive*(1.-dive)*smoothstep(0.,3.,_motion.slide.y)*(1.-air)
	pivot = pivot.lerp(Vector3(0.045,0.36,0.03),sink)
	# Weightless subtle hover breath during Aim Glide
	var hover_float := sin(clock * 3.1) * 0.028 * lift * (1.0 - dodge_w)
	pivot = pivot.lerp(Vector3(0,0.91+0.06*_motion.ascent+hover_float,0),air)
	# Guarantee clearance off ground during Bullet Jump corkscrew takeoff (prevents feet clipping y<0!)
	if _launch > 0.001:
		pivot.y = lerpf(pivot.y, maxf(0.68, pivot.y), _launch)
	pivot = pivot.lerp(Vector3(0,0.64+air*0.24,0),_tuck)
	if _side_roll > 0.001:
		pivot = pivot.lerp(Vector3(0.0, 0.72 + 0.16 * sin(PI * roll) + air * 0.14, 0.0), _side_roll)
	if _backflip > 0.001:
		# Iconic 3-phase Warframe Backspring: high arched aerial trajectory!
		pivot = pivot.lerp(Vector3(0.0, 0.96 + 0.26 * sin(PI * roll), 0.04), _backflip)
	if vault_w > 0.001:
		var mp := _motion.mantle_progress
		pivot = pivot.lerp(Vector3(0.0, 0.78 + 0.14 * sin(PI * mp), -0.10 * sin(PI * mp)), vault_w)
	if hl_w > 0.001:
		# Iconic 3-point Warframe Hard Landing: deep staggered impact crouch so palm reaches floor cleanly!
		var hl_depth := 1.0 - smoothstep(0.62, 1.0, _motion.hard_land_prog) * 0.45
		pivot = pivot.lerp(Vector3(0.04, lerpf(0.72, 0.37, hl_depth), 0.04), hl_w)
	if slam_rec_w > 0.001:
		# Heroic Warframe Ground Slam Impact Kneel: deep single-knee floor stab -> smooth rise pull-out!
		var rec_depth := 1.0 - smoothstep(0.52, 1.0, _motion.slam_recover_prog) * 0.72
		pivot = pivot.lerp(Vector3(0.04, lerpf(0.76, 0.38, rec_depth), -0.04), slam_rec_w)
	var mk := _motion.melee_kind
	var mw := _motion.melee_weight.x * (1.0 - dodge_w) * (1.0 - _launch)
	var mp_m := _motion.melee_phase
	var m_arc := sin(PI * clampf(mp_m * 1.18, 0.0, 1.0))
	if mw > 0.01 and mk == "MELEE_3" and not (air > 0.5):
		pivot += Vector3(0.0, -0.08 * m_arc, -0.14 * m_arc) * mw
	var centre := Vector3(0,0.08,-0.14)*_tuck + Vector3(0,0.12,0.04)*_backflip + Vector3(0,0.08,0.0)*_side_roll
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
	var tangent := Vector3.UP.cross(n).normalized()
	var away := Basis.IDENTITY
	if not tangent.is_zero_approx():
		away = Basis(tangent,deg_to_rad(36.+8.*_motion.hop)*dash-.24*climb)
	var cross_reach := .048 if costume and costume.profile.small else .012
	var sit := .022+cross_reach*maxf(0.,-n.x)
	pivot += n*(.05*dash-sit*latch)*brace
	var idle := (1.0-gait)*(1.0-dive)*(1.0-air)*(1.0-dodge_w)*(1.0-ads)*(1.0-duck)*(1.0-vault_w)*(1.0-hl_w)
	var shift := sin(clock*1.13)*idle
	var stance: Dictionary = STANCES[hero] if preview and STANCES.has(hero) else Showcase.NO_STANCE
	var hip_roll := -lean * 0.42 * gait * support * (1.0 - ads * 0.70)
	if stance:
		pivot += stance.hip
		pivot.x += .009*shift
		hip_roll = stance.roll+.011*shift
	var sprint_free := _motion.relaxed.x * (1.0 - ads) * (1.0 - air) * (1.0 - dive) * (1.0 - dodge_w) * (1.0 - vault_w) * (1.0 - hl_w)
	var jog_free := _motion.jog.x * (1.0 - sprint_free) * (1.0 - ads) * (1.0 - air) * (1.0 - dive) * (1.0 - dodge_w) * (1.0 - vault_w) * (1.0 - hl_w)
	var pelvis_run_lean := (-0.068 * jog_free - 0.148 * sprint_free - 0.048 * _running * (1.0 - sprint_free) * (1.0 - jog_free)) * gait * support
	var bf_arch := sin(PI * clampf(roll, 0.0, 1.0)) * _backflip
	var hip_yaw := 0.025*shift+_motion.drift+_stride.twist+0.58*dive+0.28*_motion.kick.x*air+leap*0.43+reach*0.26+0.28*hl_w+0.30*slam_rec_w
	if mw > 0.01:
		if mk == "MELEE_1" or mk == "MELEE_AIR":
			hip_yaw += lerpf(-0.24, 0.34, smoothstep(0.0, 0.65, mp_m)) * mw
		elif mk == "MELEE_2" or mk == "MELEE_AIR_2":
			hip_yaw += lerpf(0.32, -0.28, smoothstep(0.0, 0.65, mp_m)) * mw
		elif mk == "MELEE_3":
			hip_yaw += lerpf(-0.48, 0.42, smoothstep(0.0, 0.68, mp_m)) * mw
	var hip_pitch := -0.13*duck-0.28*_tuck+0.34*bf_arch-0.38*_motion.flip_tuck-0.26*hl_w-0.28*slam_rec_w+pelvis_run_lean+_stride.stride_pitch*support
	if slam_dive_w > 0.001:
		hip_pitch = lerpf(hip_pitch, lerpf(-0.34, 0.18, _motion.slam_windup), slam_dive_w)
	if wall_atk_w > 0.001:
		hip_pitch = lerpf(hip_pitch, -0.44 + _motion.wall_attack_pitch * 0.55, wall_atk_w)
	var hips := root*Basis.from_euler(Vector3(hip_pitch,hip_yaw,hip_roll+_stride.bank-0.18*dive-0.14*_motion.kick.x*air+0.15*leap))
	hips = hips.slerp(root,_launch)
	if lift>.01:
		# Corrected Aim Glide lateral bank sign: gliding right (+X) tilts hips cleanly right (-Z roll) while legs trail left!
		var incline := signf(travel.y)*smoothstep(0.,.8,absf(travel.y))*deg_to_rad(32. if travel.y>0. else 26.)
		var lateral := -deg_to_rad(30.)*signf(travel.x)*smoothstep(.10,.75,absf(travel.x))
		hips = hips.slerp(root*Basis.from_euler(Vector3(incline,-.13*travel.x,lateral)),lift*brace)
	hips = away*hips*Basis(Vector3.UP,climb*_motion.wall_step*.24+latch*n.x*.46)
	# Full-body cohesive running lean + start/brake inertia + double-frequency sagittal impact absorption
	var stride_nod := -(0.030 + 0.028 * _running) * _stride.pulse * support * (1.0 - ads * 0.65)
	var accel_lean := clampf(_motion.brake.x * 0.78, -0.16, 0.15) * support * (1.0 - ads * 0.72)
	var nod := -0.045 - _running * gait * 0.160 - sprint_free * gait * 0.130 - jog_free * gait * 0.062 + stride_nod + accel_lean - 0.40 * compression
	nod -= maxf(duck,slam)*0.56*(1.0-dive)*(1.0-air)*(1.0-hl_w)
	# Warframe Ninja Slide keeps torso alert & forward-balanced over trailing knee (never laid flat backward!)
	nod = lerpf(nod,-0.08,dive)
	nod = lerpf(nod,-0.22-0.20*_motion.extend+0.08*_motion.descent-0.18*lift,air)
	nod = lerpf(nod,0.22,_motion.kick.x*air*(1.0-_launch))
	nod = lerpf(nod,-0.10,_launch)-0.22*_motion.scissor
	# Compact Double Jump forward somersault spine curl!
	nod -= 0.82 * _motion.flip_tuck * (1.0 - dodge_w) * (1.0 - _launch)
	nod = lerpf(nod,-0.84,_tuck)-0.6*slam
	if _side_roll > 0.001:
		nod = lerpf(nod, -0.18, _side_roll)
	if _backflip > 0.001:
		# Athletic Warframe Backspring arches spine cleanly backward at apex!
		nod = lerpf(nod, 0.52 * bf_arch + 0.10, _backflip)
	if vault_w > 0.001:
		nod = lerpf(nod, -0.68 * sin(PI * _motion.mantle_progress) - 0.14, vault_w)
	if hl_w > 0.001:
		var hl_depth := 1.0 - smoothstep(0.55, 1.0, _motion.hard_land_prog) * 0.65
		nod = lerpf(nod, -0.74 * hl_depth, hl_w)
	if slam_dive_w > 0.001:
		nod = lerpf(nod, lerpf(-0.72, 0.32, _motion.slam_windup), slam_dive_w)
	if slam_rec_w > 0.001:
		var sr_d := 1.0 - smoothstep(0.50, 1.0, _motion.slam_recover_prog) * 0.72
		nod = lerpf(nod, -0.76 * sr_d, slam_rec_w)
	if wall_atk_w > 0.001:
		nod = lerpf(nod, -0.58 + _motion.wall_attack_pitch * 0.45, wall_atk_w)
	var loose := (1.0-dodge_w)*(1.0-dive)*(1.0-_launch)*(1.0-hl_w)*(1.0-slam_rec_w)
	nod -= _motion.heave.x*loose
	# Elastic pelvis-to-thorax counter-rotation: shoulders wind opposite hips every step!
	var base_twist := lerpf(lerpf(-0.43, -0.18, jog_free), 0.0, sprint_free)
	var counter_rot := lerpf(lerpf(0.84, 0.78, jog_free), 0.96, sprint_free)
	var melee_twist := 0.0
	if mw > 0.01:
		if mk == "MELEE_1" or mk == "MELEE_AIR":
			melee_twist = lerpf(-0.72, 0.86, smoothstep(0.05, 0.62, mp_m)) * (1.0 - smoothstep(0.75, 1.0, mp_m) * 0.45)
			nod -= 0.14 * m_arc * mw
		elif mk == "MELEE_2" or mk == "MELEE_AIR_2":
			melee_twist = lerpf(0.78, -0.74, smoothstep(0.05, 0.62, mp_m)) * (1.0 - smoothstep(0.75, 1.0, mp_m) * 0.45)
			nod += 0.08 * m_arc * mw
		elif mk == "MELEE_3":
			melee_twist = lerpf(-0.98, 1.08, smoothstep(0.04, 0.58, mp_m)) * (1.0 - smoothstep(0.78, 1.0, mp_m) * 0.40)
			nod -= 0.24 * m_arc * mw
		elif mk == "MELEE_WALL":
			melee_twist = -0.44
	var twist := base_twist - counter_rot * _stride.drive + melee_twist * mw + 0.14 * gait * (1.0 - sprint_free) * (1.0 - jog_free) * (1.0 - ads)
	twist += _motion.shoulder_turn.x*(1.0-0.75*ads)*loose
	twist -= leap*0.49+reach*0.34+0.42*dive+0.18*_motion.kick.x*air+0.24*_motion.wall.x*_motion.wall_sign
	if hl_w > 0.001:
		twist = lerpf(twist, -0.32, hl_w)
	if slam_rec_w > 0.001:
		twist = lerpf(twist, 0.28 * (1.0 - smoothstep(0.55, 1.0, _motion.slam_recover_prog)), slam_rec_w)
	nod -= .20*_bow
	twist += .22*_bow
	# True 180-deg anti-phase shoulder counter-tilt against Trendelenburg pelvis bank + rhythmic arm-drive roll
	var shoulder_sway := (-1.25 * _stride.bank - (0.024 + 0.022 * sprint_free) * _stride.arm_pump) * support
	var bank := -hip_roll*.55-lean+0.016*shift+lift*0.18+shoulder_sway+0.18*dive+0.14*_motion.kick.x*air-0.28*reach

	# Let the hips drive the gait while a shouldered weapon limits chest swing.
	var sighted := ads*(1.0-air)*(1.0-dive)*(1.0-dodge_w)
	twist = lerpf(twist,-.50,.65*sighted)
	bank *= 1.-.58*sighted
	var look := pitch*(1.0-_launch)*(1.0-dodge_w)*(1.0-_motion.relaxed.x*0.57)
	var torso := root*Basis.from_euler(Vector3(nod+look*0.34+_breath*0.011,twist,bank))
	# Bullet Jump kinetic chest twist lag behind pelvis corkscrew spin!
	torso = torso.slerp(root*Basis(Vector3.UP,-0.10+_motion.launch_twist_lag),_launch)
	# Aim Glide poised upper torso with responsive vertical aim tracking
	torso = torso.slerp(root*Basis.from_euler(Vector3(-.06-.12*travel.y+pitch*.56,-.42,0)),lift*brace)
	torso = away*torso.slerp(root*Basis(Vector3.UP,-.26+.18*reach),maxf(dash,climb)*brace)
	# Lead with the free shoulder, including when facing away from a wall.
	var cross_turn := 1.32 if costume and costume.profile.small else .92
	var open_angle := -.69*n.z-cross_turn*maxf(0.,-n.x)
	torso = torso.slerp(root*Basis.from_euler(Vector3(pitch*.30,open_angle,.18*n.x)),latch*brace)
	var unwind := Basis(Vector3.UP,_motion.chest_spin-_motion.spin_angle)
	torso = unwind*torso
	var waist := hips.slerp(torso,0.44+0.26*_tuck+0.16*_motion.flip_tuck)
	_bones[0] = Transform3D(hips,pivot)
	var chest := pivot+waist.y*Plan.SPINE
	_bones[1] = Transform3D(torso,chest)
	var neck := chest+torso*Vector3(0,0.408,-0.017)
	# Natural head stabilization + compact Double Jump chin tuck + Hard Land impact nod!
	var head_bob := -(0.024 + 0.022 * _running) * _stride.pulse * support * (1.0 - ads * 0.72)
	var head_level := -nod * 0.18 * gait * support * (1.0 - ads)
	var hl_head := lerpf(-0.28, 0.10, smoothstep(0.18, 0.65, _motion.hard_land_prog)) * hl_w
	var head_pitch := look * 0.82 + nod * (0.20 * (1.0 - gait * (1.0 - air))) + head_level + head_bob - 1.10 * _tuck - 0.58 * _motion.flip_tuck + 0.48 * bf_arch + hl_head - 0.13 * reload + 0.44 * _launch
	head_pitch += (0.15*_motion.heave.x-0.3*_motion.wrist_load.x)*loose*(1.0-ads)
	var heading := -0.04 + _head_gaze_yaw * (1.0 - dodge_w) * (1.0 - _launch) - 0.16 * _stride.drive * support * (1.0 - ads * 0.80) + _motion.gaze.x*loose*(1.0-ads)-0.18*_tuck
	var tilt := -lean*0.36 + 0.52 * _stride.bank * support * (1.0 - ads * 0.75) - ads*0.12 - 0.24*_tuck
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

# Support the body on the shoulder, then back and feet (NEVER let a long sniper barrel levitate the body!).
func _ground_roll(ground_weight: float = 1.0) -> void:
	var lowest := INF
	const PADDING := [0.131,0.143,0.127,0.105,0.087,0.09,0.101,0.123,0.072]
	for i in _bones.size():
		lowest = minf(lowest,_bones[i].origin.y-PADDING[i if i<9 else i-6])
	for foot in range(5,12,6):
		var sole := _bones[foot]
		lowest = minf(lowest,(sole*Vector3(0,-0.073,-0.18)).y)
	var amount := smoothstep(0.04,0.22,roll)*(1.0-smoothstep(0.78,0.96,roll))*ground_weight
	var contact := _bones[0].origin.y-0.46
	lowest = minf(lowest,contact)-0.05*pow(maxf(0.0,1.-absf(contact-lowest)/0.24),2)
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
