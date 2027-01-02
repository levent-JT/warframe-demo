extends Node3D

signal hero_changed(id: String)

const HitRig = preload("res://scripts/characters/combat_hit_rig.gd")
const Wardrobe = preload("res://scripts/characters/playable_avatar.gd")
const CharacterSkins = preload("res://scripts/characters/character_skins.gd")
var costume: Wardrobe
var detail := true
var hero := "runner"
var character_id := "default"
var weapon_skin_override := ""
var optic_override := ""
const Plan = preload("res://scripts/characters/body_plan.gd")
const Foundry = preload("res://scripts/characters/armor_foundry.gd")
const WeaponDisplay = preload("res://scripts/characters/rig/runner_weapon_display.gd")
const CLOSE = preload("res://assets/models/runner.res")
const FAR = preload("res://assets/models/runner_far.res")
const Pose = preload("res://scripts/characters/parkour_pose.gd")
const MeleeBlend = preload("res://scripts/characters/rig/melee_blend.gd")
var melee_blend := MeleeBlend.new()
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
# x = support hand release, y = uninhibited ground swing.
var arm_release := Vector2.ZERO
var _previous_release := Vector2.ZERO

var _weapon_display := WeaponDisplay.new()
var skeleton := Skeleton3D.new()
var suit := MeshInstance3D.new()
var weapon := MeshInstance3D.new()
var _gun_material: ShaderMaterial
var _flash_mat: StandardMaterial3D
var flash := MeshInstance3D.new()
var _flash_time := 0.0
var _bones: Array[Transform3D] = []
var _last_gun := Transform3D.IDENTITY
var _distant := false
const GroundContact = preload("res://scripts/characters/rig/ground_contact.gd")
var ground_contact := GroundContact.new()
var _roll_axis := Vector3.LEFT
var _last_yaw := 0.0
var _facing := preload("res://scripts/characters/rig/runner_facing.gd").new()
var _turn := 0.0
var _running := 0.0
var _breath := 0.0
var _launch := 0.0
var _coil_angle := Vector2.ZERO
var _tuck := 0.0
var _backflip := 0.0
var _side_roll := 0.0
var _was_air_cloth := false
var _prev_vy_cloth := 0.0
var _last_combat_cloth := "NONE"
var grip := ""
const Bow = preload("res://scripts/weapons/geometry/bow_geometry.gd")
var bow_draw := 0.0
var bow_hold := 0.0
var bow_transfer := 0.0
var render_grip := Vector3.ZERO
var _previous_draw := 0.0
var _previous_anchor := Vector3.ZERO
var enemy := false
var preview := false
var _bow := 0.0
const Showcase = preload("res://scripts/characters/rig/runner_showcase.gd")
const LowerBody = preload("res://scripts/characters/rig/runner_lower_body.gd")
const WeaponPose = preload("res://scripts/characters/rig/runner_weapon_pose.gd")
const PoseSolver = preload("res://scripts/characters/rig/runner_pose_solver.gd")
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
var shell_push := 0.0
var swing := 0.0
var spin := 0.0
var slam := 0.0
var ads := 0.0
var stock_contact := 0.0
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
	_gun_material = Foundry.finish(enemy)
	weapon.material_override = _gun_material
	add_child(weapon)
	var burst := SphereMesh.new()
	burst.radius = 0.052
	burst.height = 0.28
	burst.radial_segments = 10
	burst.rings = 5
	flash.mesh = burst
	flash.rotation.x = PI/2
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.albedo_color = Color(2.6,1.7,0.57)
	flash.material_override = _flash_mat
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.visible = false
	weapon.add_child(flash)
	if not enemy:
		suit.layers |= 4
		weapon.layers |= 4
		_key = Showcase.fill(self,Vector3(-1.4,2.65,1.38),Color("fff0d8"))
		_rim = Showcase.fill(self,Vector3(1.35,2.17,-1.2),Color("b7dcff"))
		_weapon_display.warm_meshes()

func choose(id: String, selected_id: String = "default") -> void:
	if enemy or id not in Wardrobe.IDS: return
	var next_id := CharacterSkins.validate(id, selected_id)
	if id == hero and next_id == character_id: return
	character_id = next_id
	if id != hero:
		hero = id
		_stride.select_body(id)
		hero_changed.emit(id)
	var coating := 3 if hero=="aha" else 0
	_gun_material.set_shader_parameter("livery",coating)
	if costume:
		costume.free()
		costume = null
	suit.visible = false
	costume = Wardrobe.new()
	add_child(costume)
	costume.build(id,detail,character_id)
	weapon.basis = weapon.basis.orthonormalized()

func _apply_weapon_mesh() -> void:
	_weapon_display.apply(grip, _distant, enemy, weapon, _gun_material, _flash_mat, weapon_skin_override, optic_override)

func refresh_weapon_skin() -> void:
	if grip != "" and (WeaponSpecs.STATS.has(grip) or WeaponSpecs.is_melee(grip)):
		_apply_weapon_mesh()

func set_detail(value: bool) -> void:
	detail = value
	if costume: costume.set_detail(value)

func reanchor_view() -> void:
	# A camera switch must not reset the physics pose used by combat.
	_flash_time = 0.0
	flash.visible = false
	if costume:
		var age := costume.cloth.age
		costume.cloth.reset()
		costume.cloth.age = age
		costume.obstacles.reset()

func reset_motion() -> void:
	melee_blend.reset()
	if _weapon_display.handling:
		_weapon_display.handling.reset()
	_flash_time = 0.0
	flash.visible = false
	swap = 0.0
	grip = ""
	bow_draw = 0.0
	bow_hold = 0.0
	bow_transfer = 0.0
	_previous_draw = 0.0
	if costume: costume.reset_motion()
	_motion = Pose.new()
	_stride = Stride.new(hero)
	_last_yaw = 0.0
	_facing.reset()
	_turn = 0.0
	ground_contact.reset()
	_was_air_cloth = false
	_prev_vy_cloth = 0.0
	_last_combat_cloth = "NONE"
	_sampled = false
	arm_release = Vector2.ZERO
	_previous_release = Vector2.ZERO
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
	shell_push = 0.0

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
	ground_contact.sample_root(p, p.PLAYER_RADIUS)
	_facing.sample_player(p, _motion.firing, _sampled, dt)
	_motion.advance(p, dt, stride, _facing.facing_yaw, _stride.landing_scale())
	_previous_draw = bow_draw
	if WeaponSpecs.is_bow(p.selected_gun):
		# Returning the string is faster than folding both arms for a flip.
		var draw := p.combat_sys.bow_ctrl.draw_fraction(p.selected_gun)
		bow_draw = move_toward(bow_draw, draw, dt * 20.0)
		bow_hold = move_toward(bow_hold, float(p.combat_sys.bow_drawing), dt * 10.0)
	else:
		bow_draw = 0.0
		bow_hold = 0.0
	melee_blend.sample(p.combat, p.active_weapon == "blade", dt)
	if costume:
		var air_now := not p.pose_grounded()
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
	_cycle = true
	duck = _motion.crouch.x
	dive = _motion.slide.x
	air = _motion.flight.x
	lift = _motion.glide.x
	roll = _motion.roll
	_launch = _motion.launch
	shell_push = p.combat_sys.shell_insert_weight()
	reload = sin(PI*clampf(p.reload_timer/maxf(0.01,p.reload_duration),0,1))
	var handling := _weapon_display.handling
	if handling and grip == p.selected_gun and not preview:
		handling.sample(p,dt)
	var t := clampf(p.combat_timer/maxf(p.combat_duration,0.01),0,1)
	var slash := sin(PI*pow(t,0.62)) if p.combat.begins_with("MELEE_") else 0.0
	var blend := 1.0-exp(-22.0*dt)
	var dir_s := -1.0 if p.combat in ["MELEE_2", "MELEE_AIR_2"] else 1.0
	swing = lerpf(swing, slash * dir_s, blend)
	spin = _motion.sweep.yaw
	slam = lerpf(slam, float(p.combat == "MELEE_SLAM_DIVE"), blend)
	compression = clampf(_motion.landing.x,0.0,0.157)*(1.0-dive)*(1.0-air)
	# Sample the same visual clock as the camera, before either interpolates.
	ads = _raise_weight(p.cam_rig.pose_ads)
	var displayed := weapon.transform
	var active_id := p.selected_melee if (p.active_weapon == "blade" and WeaponSpecs.is_melee_weapon(p.selected_melee)) else p.selected_gun
	_previous_release = arm_release
	_previous_anchor = _grip_anchor if _sampled and grip == active_id else Vector3.ZERO
	pose(dt, _facing.facing_yaw, p.pitch, p.velocity, active_id, p.recoil_kick)
	weapon.transform = displayed
	if p.pose_grounded() and p.locomotion in ["RUN", "SPRINT"]:
		play_step(p.audio, p.global_position, p.velocity, p.locomotion == "SPRINT")
	_cycle = false

# The physics pose is sampled in both views. Ignore the render-only camera offset.
func play_step(audio: TacticalAudio, origin: Vector3, velocity: Vector3, sprint := false) -> void:
	if _stride.landed < 0 or not audio:
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed < 0.5:
		return
	var point := origin + basis * _stride.ankles[_stride.landed]
	var cue := "step_sprint" if sprint else ("step_light" if speed < 3.5 else "step_run")
	audio.play_motion(cue, point, 1.08 if sprint else 0.95)

func sync_hits(hits: HitRig) -> void:
	hits.sync(basis, _bones if enemy else _poses.current, not enemy)

static func _raise_weight(progress: float) -> float:
	# Finish mounting the weapon before the first-person arms take over.
	return smoothstep(0.0, 0.60, progress)

func update_player(p: PlayerController, dt: float) -> void:
	ads = 0.0 if preview else _raise_weight(p.cam_rig.render_ads)
	var gun := p.selected_melee if (p.active_weapon == "blade" and WeaponSpecs.is_melee_weapon(p.selected_melee)) else p.selected_gun
	if grip != gun and not preview and _sampled:
		# A render-clock swap should not resample the whole body at camera
		# yaw or advance the stride twice. Keep the interpolated palm until
		# the next physics tick solves the new weapon pose.
		grip = gun
		swap = 0.0
		_previous_anchor = Vector3.ZERO
		_apply_weapon_mesh()
		var action := _weapon_display.handling
		_grip_anchor = (action.rear if action else WeaponPose.rear_grip(grip)) + WeaponPose.PALM_OFFSET
	if preview and _weapon_display.handling:
		_weapon_display.handling.reset()
	render_grip = _grip_anchor
	var turn_load := Vector2.ZERO
	var release := Vector2.ZERO
	if _sampled and not preview:
		var alpha := clampf(Engine.get_physics_interpolation_fraction(),0.0,1.0)
		if not p.mouse_captured or p.hitstop_timer>0.0:
			alpha = 1.0
		basis = Basis(Vector3.UP, _facing.interpolated_yaw(alpha))
		_poses.interpolate(skeleton,alpha)
		turn_load = _stride.capture.support_load(alpha)
		release = _previous_release.lerp(arm_release, alpha)
		weapon.transform = _last_gun.interpolate_with(_current_gun,alpha)
		# Interpolating two world-space positions cuts across a rotating
		# wrist arc. Reattach the grip to the interpolated local chain.
		var palm := skeleton.get_bone_global_pose(14)
		if WeaponSpecs.is_bow(grip):
			Bow.apply_draw(weapon,lerpf(_previous_draw,bow_draw,alpha))
			if not _previous_anchor.is_zero_approx():
				render_grip = _previous_anchor.lerp(_grip_anchor,alpha)
		weapon.position = palm.origin-weapon.basis*render_grip
	else:
		pose(dt,p.yaw,0.0 if preview else p.pitch,p.velocity,gun,p.recoil_kick)
		render_grip = _grip_anchor
		if WeaponSpecs.is_bow(grip): Bow.apply_draw(weapon,0.0 if preview else bow_draw)
	_key.visible = preview
	_rim.visible = preview
	if preview:
		_view_yaw = wrapf(lerp_angle(_view_yaw,display_angle,1.0-exp(-26.0*dt)),-PI,PI)
		rotation.y = PI-0.092+sin(clock*0.48)*0.076+_view_yaw
		Showcase.light_pose(self,_key,_rim)
	if costume:
		var supported := ground_contact.supported and not preview
		costume.turn_load = turn_load if supported else Vector2.ZERO
		costume.slide_load = smoothstep(.55,.96,dive)*(1.-maxf(_launch,roll)) if supported else 0.
		costume.floor_up = basis.inverse()*ground_contact.floor_plane.normal if supported else Vector3.UP
		costume.ground = clampf(-ground_contact.floor_plane.distance_to(global_position),-0.84,0.1) if supported else (0.0 if preview else -0.84)
		# Feed live Mondstadt outdoor wind (or gentle studio breath / Aim Glide zero-G updraft!) into cloth solver
		if preview:
			var st_gust := 0.55 + 0.45 * sin(clock * 0.95)
			costume.cloth.world_wind = Vector3(0.65 * st_gust, 0.0, 0.85 * st_gust)
		else:
			var w := MondstadtAmbient.ambient_wind
			var storm := p.movement.wind
			if storm and storm.pulling and not costume.profile.wide_drape:
				w += Wardrobe.Fabric.vortex_flow(storm.center-global_position, storm.age-storm.WARNING, storm.DURATION)
			if p.locomotion == "AIM_GLIDE":
				w += Vector3(0.0, 2.6, 0.0)
			costume.cloth.world_wind = w
		var impact := maxf(maxf(_tuck, _backflip), maxf(compression * 7., _motion.firing * 4.2))
		var handling := _weapon_display.handling
		costume.reload_weight = 0. if preview else (handling.weight if handling else reload)
		costume.grip_release = handling.release if handling else -1.0
		costume.wall_brace = 0. if preview else _motion.wall_support
		costume.free_arm = bow_transfer if WeaponSpecs.is_bow(grip) and not preview else release.x
		costume.sprint_curl = smoothstep(0.48, 0.95, release.y)
		costume.focus_target = 0. if preview else minf(1.,maxf(ads,impact))
		costume.slam_plant = -1.
		if supported and p.combat=="MELEE_SLAM_RECOVERY":
			costume.slam_plant = _motion.slam_recover.x*(1.-smoothstep(.33,.72,_motion.slam_recover_prog))
		var flex = _weapon_display.flex
		if flex: flex.advance(p,dt,preview)
		costume.follow(skeleton,weapon,render_grip,dt,p.velocity if not preview else Vector3.ZERO,basis.get_euler().y,grip,flex)
	elif _weapon_display.flex:
		_weapon_display.flex.update_motion(p,dt,preview)
		weapon.set_meta(&"flex_tip",_weapon_display.flex.tip_position())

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
	# The stock follows the shoulder, then the cheek settles against it.
	# A camera shoulder swap never changes the character's dominant hand.
	stock_contact = 0.0
	if ads > 0.0 and not preview and not WeaponSpecs.is_melee(gun) and not WeaponSpecs.is_pistol(gun) and not WeaponSpecs.is_bow(gun):
		stock_contact = smoothstep(0.24, 1.0, ads) * (1.0 - reload) * (1.0 - swap)
		stock_contact *= (1.0 - _launch) * (1.0 - _motion.melee_weight.x) * (1.0 - _motion.mantle.x)
	clock += dt
	_bow = Showcase.gesture(costume, preview, hero)
	basis = Basis(Vector3.UP, yaw)
	var core := PoseSolver.solve_core_bones(self, dt, yaw, pitch, velocity)
	var root: Basis = core["root"] as Basis
	var unwind: Basis = core["unwind"] as Basis
	LowerBody._legs(self, dt, root)
	WeaponPose._hold(self, unwind * root, float(core["look"]), kick, _stride.step, dt)
	var ground_roll_w: float = float(core["ground_roll_weight"])
	if ground_roll_w > 0.0:
		var offset := PoseSolver.ground_roll(_bones,roll,_side_roll,air,ground_roll_w)
		for i in _bones.size():
			_bones[i].origin += offset
		weapon.position += offset
	_publish(dt)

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
