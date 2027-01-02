class_name PlayerController
extends CharacterBody3D

# WARGAME // Native Godot 4.4 Player Orchestrator
# Wires PlayerInputBuffer, ParkourMovement (+ WallParkourSolver), WeaponCombat (+ BallisticsSolver & MeleeCombat),
# PlayerCameraRig & ViewmodelRig while preserving 100% of the frozen public contract.

signal cancel_triggered(from_state: String, to_state: String, speed: float)
signal preferences_changed()
signal combat_feedback(kind: int)
signal victim_hit(victim: TargetBot, kind: int, point: Vector3)
var _render_dt := 0.0
var _pose_pending := false
signal hit_confirmed(killed: bool, is_headshot: bool)
signal shot_fired(start_pos: Vector3, end_pos: Vector3, hit_normal: Vector3, hit_world: bool, surface: String)
signal combat_edge(bit: int)
signal wall_hop_fx(point: Vector3, normal: Vector3)
signal bullet_jump_fx(pos: Vector3, dir: Vector3)
signal double_jump_fx(pos: Vector3)
signal roll_fx(pos: Vector3, dir: Vector3, kind: String)
signal slide_fx(pos: Vector3, dir: Vector3)
signal mantle_fx(point: Vector3, normal: Vector3)
signal slam_shockwave_fx(pos: Vector3)
signal slam_preview_updated(visible: bool, world_pos: Vector3)
signal melee_slash_fx(pos: Vector3, basis: Basis, kind: String, color: Color, slash_scale: float, slash_alpha: float)
signal wall_attack_fx(pos: Vector3, dir: Vector3)

const PLAYER_RADIUS := ParkourMovement.PLAYER_RADIUS
const STAND_HEIGHT := ParkourMovement.STAND_HEIGHT
const CROUCH_HEIGHT := ParkourMovement.CROUCH_HEIGHT
const STAND_EYE_HEIGHT := PlayerCameraRig.STAND_EYE_HEIGHT
const CROUCH_EYE_HEIGHT := PlayerCameraRig.CROUCH_EYE_HEIGHT
var config: ParkourConfig
var keybinds: KeybindManager
var audio: TacticalAudio
var viewmodel: ViewmodelRig
var camera: Camera3D

signal perspective_changed(third: bool)
const BeamEffect = preload("res://scripts/weapons/vfx/charge_beam.gd")
const Runner = preload("res://scripts/characters/runner_rig.gd")
const CancelPolicy = preload("res://scripts/player/action_cancel_policy.gd")
var avatar := Runner.new()
var _hits := preload("res://scripts/characters/combat_hit_rig.gd").new()
var input_buf := PlayerInputBuffer.new()
var cam_rig := PlayerCameraRig.new()
var movement := ParkourMovement.new()
var combat_sys := WeaponCombat.new()

var _collider: CollisionShape3D
var _capsule: CapsuleShape3D
var _shot_ray: RayCast3D
var online_match := false
var remote_grounded := false
var remote_pose := false

func pose_grounded() -> bool:
	return remote_grounded if remote_pose else is_on_floor()

var mouse_captured: bool = false:
	set(value):
		mouse_captured = value
		if not value:
			combat_sys.clear_trigger_queue()
			input_buf.clear_pending_actions()
var hitstop_timer: float = 0.0
var spawn_pos: Vector3 = Vector3(0.0, 0.08, 16.0)

# --- Live-forwarded public state contract (Camera Rig) ---
var yaw: float:
	get: return cam_rig.yaw
	set(v): cam_rig.yaw = v
var pitch: float:
	get: return cam_rig.pitch
	set(v): cam_rig.pitch = v
var current_fov: float:
	get: return cam_rig.current_fov
	set(v): cam_rig.current_fov = v
var ads_blend: float:
	get: return cam_rig.ads_blend
	set(v): cam_rig.set_ads_blend_direct(v)
var slide_blend: float:
	get: return cam_rig.slide_blend
	set(v): cam_rig.slide_blend = v
var speed_lines_intensity: float:
	get: return cam_rig.speed_lines_intensity
	set(v): cam_rig.speed_lines_intensity = v

# --- Live-forwarded public state contract (Parkour Movement) ---
var locomotion: String:
	get: return movement.locomotion
	set(v): movement.locomotion = v
var crouching: bool:
	get: return movement.crouching
	set(v): movement.crouching = v
var bullet_jump_available: bool:
	get: return movement.bullet_jump_available
	set(v): movement.bullet_jump_available = v
var double_jump_available: bool:
	get: return movement.double_jump_available
	set(v): movement.double_jump_available = v
var air_roll_available: bool:
	get: return movement.air_roll_available
	set(v): movement.air_roll_available = v
var bullet_jump_cooldown: float:
	get: return movement.bullet_jump_cooldown
	set(v): movement.bullet_jump_cooldown = v
var aim_glide_energy: float:
	get: return movement.aim_glide_energy
	set(v): movement.aim_glide_energy = v
var wall_latch_energy: float:
	get: return movement.wall_latch_energy
	set(v): movement.wall_latch_energy = v
var roll_timer: float:
	get: return movement.roll_timer
	set(v): movement.roll_timer = v
var roll_active_duration: float:
	get: return movement.roll_active_duration
var roll_cooldown: float:
	get: return movement.roll_cooldown
	set(v): movement.roll_cooldown = v
var roll_side_sign: float:
	get: return movement.roll_side_sign
	set(v): movement.roll_side_sign = v
var roll_kind: String:
	get: return movement.roll_kind
	set(v): movement.roll_kind = v
var roll_gliding: bool:
	get: return movement.roll_gliding
	set(v): movement.roll_gliding = v
var mantle_progress: float:
	get: return movement.mantle_progress
var bullet_jump_timer: float:
	get: return movement.bullet_jump_timer
	set(v): movement.bullet_jump_timer = v
var wall_probe_hit: bool:
	get: return movement.wall_probe_hit
	set(v): movement.wall_probe_hit = v
var wall_probe_side: String:
	get: return movement.wall_probe_side
	set(v): movement.wall_probe_side = v
var hard_land_timer: float:
	get: return movement.hard_land_timer
	set(v): movement.hard_land_timer = v

# --- Live-forwarded public state contract (Weapon Combat) ---
var combat: String:
	get: return combat_sys.combat
	set(v): combat_sys.combat = v
var active_weapon: String:
	get: return combat_sys.active_weapon
	set(v): combat_sys.active_weapon = v
var selected_gun: String:
	get: return combat_sys.selected_gun
	set(v): combat_sys.selected_gun = v
var selected_melee: String:
	get: return combat_sys.selected_melee
	set(v): combat_sys.selected_melee = v
var reload_timer: float:
	get: return combat_sys.reload_timer
	set(v): combat_sys.reload_timer = v
var reload_duration: float:
	get: return combat_sys.reload_duration
	set(v): combat_sys.reload_duration = v
var combat_timer: float:
	get: return combat_sys.combat_timer
	set(v): combat_sys.combat_timer = v
var combat_duration: float:
	get: return combat_sys.combat_duration
	set(v): combat_sys.combat_duration = v
var melee_combo_count: int:
	get: return combat_sys.melee_combo_count
	set(v): combat_sys.melee_combo_count = v
var recoil_kick: float:
	get: return combat_sys.recoil_kick
	set(v): combat_sys.recoil_kick = v

func setup(cfg: ParkourConfig, kb: KeybindManager, sfx: TacticalAudio) -> void:
	config = cfg
	keybinds = kb
	audio = sfx
	_collider = ParkourMovement.attach_capsule(self)
	_capsule = _collider.shape as CapsuleShape3D

	camera = Camera3D.new()
	camera.fov = config.base_fov
	camera.near = 0.06
	camera.far = 360.0
	camera.cull_mask = 1
	camera.position = Vector3(0.0, STAND_EYE_HEIGHT, 0.0)
	add_child(camera)

	viewmodel = ViewmodelRig.new()
	viewmodel.setup()
	camera.add_child(viewmodel)

	avatar.setup()
	add_child(avatar)
	_hits.setup(self, true)
	avatar.choose(config.hero, config.character_id)
	_hits.reset(avatar.hero)
	avatar.hero_changed.connect(_hits.reset)
	viewmodel.visible = false
	position = spawn_pos
	_shot_ray = RayCast3D.new()
	add_child(_shot_ray)

	input_buf.setup(config, keybinds)
	cam_rig.setup(config, camera, global_position)
	movement.setup(self, _capsule, _collider, config, audio, input_buf, cam_rig, cancel_active_action_for, emit_cancel)
	combat_sys.setup(self, audio, viewmodel, cam_rig, _shot_ray, cancel_active_action_for, emit_cancel)

	movement.wall_hop_fx.connect(avatar.on_wall_push)
	movement.bullet_jump_fx.connect(avatar.on_launch)
	movement.double_jump_fx.connect(avatar.on_double_jump)
	movement.wall_hop_fx.connect(func(pt: Vector3, n: Vector3):
		combat_sys.melee.reset_air_melee()
		wall_hop_fx.emit(pt, n))
	movement.bullet_jump_fx.connect(_on_bullet_jump_fx)
	movement.double_jump_fx.connect(func(pos: Vector3): double_jump_fx.emit(pos))
	movement.roll_fx.connect(func(pos: Vector3, dir: Vector3, kind: String): roll_fx.emit(pos, dir, kind))
	movement.slide_fx.connect(func(pos: Vector3, dir: Vector3): slide_fx.emit(pos, dir))
	movement.mantle_fx.connect(func(pt: Vector3, n: Vector3):
		combat_sys.melee.reset_air_melee()
		mantle_fx.emit(pt, n))
	var beam_fx := BeamEffect.new()
	add_child(beam_fx)
	combat_sys.ballistics.beam_traced.connect(beam_fx.trace)
	combat_sys.ballistics.beam_cancelled.connect(beam_fx.clear)
	combat_sys.prepare_shot.connect(_present_shot)
	combat_sys.ballistics.feedback.strongest.connect(combat_feedback.emit)
	combat_sys.melee.feedback.strongest.connect(combat_feedback.emit)
	combat_sys.ballistics.feedback.victim_hit.connect(victim_hit.emit)
	combat_sys.melee.feedback.victim_hit.connect(victim_hit.emit)
	combat_sys.hit_confirmed.connect(func(k: bool, hs: bool): hit_confirmed.emit(k, hs))
	combat_sys.shot_fired.connect(func(a: Vector3, b: Vector3, n: Vector3, hw: bool, s: String): shot_fired.emit(a, b, n, hw, s))
	combat_sys.slam_shockwave_fx.connect(func(pos: Vector3): slam_shockwave_fx.emit(pos))
	combat_sys.slam_preview_updated.connect(func(vis: bool, wp: Vector3): slam_preview_updated.emit(vis, wp))
	combat_sys.melee_slash_fx.connect(func(p: Vector3, b: Basis, k: String, c: Color, sc: float, al: float): melee_slash_fx.emit(p, b, k, c, sc, al))
	combat_sys.wall_attack_fx.connect(func(p: Vector3, d: Vector3): wall_attack_fx.emit(p, d))

func set_perspective(third: bool) -> void:
	if cam_rig.third_person != third:
		avatar.reanchor_view()
		viewmodel.reset_visual_state()
	cam_rig.third_person = third
	snap_camera()
	viewmodel.visible = cam_rig.viewmodel_weight > 0.0 and not scoped()
	avatar.visible = not cam_rig.first_person_view and cam_rig.boom_length > 0.72
	perspective_changed.emit(third)

func get_aim_point() -> Vector3:
	return _hits.aim_point()

func set_combat_enabled(enabled: bool) -> void:
	collision_layer = (collision_layer | 4) if enabled else (collision_layer & ~4)
	_hits.set_enabled(enabled)

func reset_position() -> void:
	_hits.reset(avatar.hero)
	set_combat_enabled(true)
	avatar.reset_motion()
	position = spawn_pos
	velocity = Vector3.ZERO
	input_buf.reset()
	movement.reset()
	combat_sys.reset()
	viewmodel.reset_visual_state()
	cam_rig.reset(global_position)
	hitstop_timer = 0.0
	snap_camera()

func snap_camera() -> void:
	cam_rig.snap_to(global_position)

func get_current_ammo() -> int:
	return combat_sys.get_current_ammo()

func get_current_max_ammo() -> int:
	return combat_sys.get_current_max_ammo()

func get_horizontal_speed() -> float:
	return movement.get_horizontal_speed()

func get_camera_forward() -> Vector3:
	return cam_rig.get_camera_forward()

func get_horizontal_forward() -> Vector3:
	return cam_rig.get_horizontal_forward()

func get_horizontal_right() -> Vector3:
	return cam_rig.get_horizontal_right()

func handle_input_event(event: InputEvent) -> void:
	if not mouse_captured:
		return
	var action: String = input_buf.handle_event(event, get_viewport())
	if online_match:
		# Preserve short taps between the 32 Hz network samples. A client
		# may request actions, never a hit, damage value or spawn position.
		match action:
			"reset_pos": return
			"fire_tap": combat_edge.emit(1)
			"reload": combat_edge.emit(2)
			"melee": combat_edge.emit(4)
	match action:
		"mouse_motion":
			var mm := event as InputEventMouseMotion
			cam_rig.apply_mouse_motion(mm.screen_relative, movement.locomotion, combat_sys.selected_gun, combat_sys.absorb_vertical_recoil)
			viewmodel.add_mouse_sway(mm.screen_relative)
		"autosprint": preferences_changed.emit()
		"wheel_next": combat_sys.cycle_gun(1)
		"wheel_prev": combat_sys.cycle_gun(-1)
		"melee":
			# A later melee edge supersedes an earlier buffered shot.
			combat_sys.clear_trigger_queue()
		"fire_tap":
			input_buf.consume_melee()
			combat_sys.queue_fire_tap()
		"perspective": set_perspective(not cam_rig.third_person)
		"shoulder": cam_rig.shoulder *= -1.0
		"reload": combat_sys.try_start_reload()
		"reset_pos": reset_position()
		_:
			if action.begins_with("weapon_"):
				var slot := int(action.get_slice("_", 1)) - 1
				combat_sys.select_slot_index(slot)

func emit_cancel(from_label: String, to_label: String) -> void:
	audio.play("cancel_click", -8.0, 1.0, 0.03)
	cancel_triggered.emit(from_label, to_label, velocity.length())

func cancel_active_action_for(target_label: String) -> bool:
	return CancelPolicy.cancel_for(target_label, combat_sys, movement, cam_rig, input_buf, emit_cancel)

func _clear_move_for_melee() -> void:
	CancelPolicy.clear_move_for_melee(movement, emit_cancel)

func _on_bullet_jump_fx(pos: Vector3, dir: Vector3) -> void:
	# Warframe signature: 3m blast pulse on bullet-jump takeoff knocks back nearby targets!
	combat_sys.melee_hit_check("blast", pos + Vector3(0.0, 0.9, 0.0), dir, 3.1, 18.0)
	bullet_jump_fx.emit(pos, dir)

func _on_jump_kick(origin: Vector3, dir: Vector3) -> int:
	return combat_sys.melee_hit_check("slash", origin, dir, 1.65, 28.0)

func _on_slam_landing() -> void:
	var hs: float = combat_sys.resolve_slam_landing()
	# Warframe Slam Cancel: buffered roll or jump cancels slam recovery immediately without hitstop lock!
	if input_buf.roll_buffer > 0.0 or input_buf.jump_buffer > 0.0:
		return
	if hs > 0.0:
		hitstop_timer = hs

func _physics_process(dt: float) -> void:
	if camera == null:
		return
	cam_rig.save_sample(global_position)
	if not mouse_captured:
		audio.update_continuous(global_position, false, 0.0, false, dt)
		slam_preview_updated.emit(false, Vector3.ZERO)
		return
	if hitstop_timer > 0.0:
		hitstop_timer = maxf(0.0, hitstop_timer - dt)
		# Freeze the attack and personal momentum, but keep the world moving.
		if movement.wind and movement.wind.pulling:
			var held_velocity := velocity
			velocity = Vector3.ZERO
			movement.begin_move_and_slide()
			movement.wind.move(self, dt)
			velocity = held_velocity
		return

	input_buf.tick_buffers(dt)
	movement.tick_cooldowns(dt)
	combat_sys.tick_timers(dt)

	var grounded: bool = is_on_floor()
	if grounded or movement.locomotion == "WALL_LATCH":
		combat_sys.melee.reset_air_melee()
	input_buf.update_coyote(grounded, dt)
	movement.update_grounded_resources(grounded, dt)
	movement.probe_nearby_wall()

	var wish_dir: Vector3 = input_buf.get_wish_dir(cam_rig.get_horizontal_forward(), cam_rig.get_horizontal_right())
	var crouch_held: bool = input_buf.wants_crouch()
	var space_held: bool = input_buf.is_jump_held()
	var aim_held: bool = input_buf.is_aim_held()

	# Warframe Melee 2.99997 Instant Switch: pressing Aim on the ground while holding melee returns to firearm!
	if grounded and aim_held and cam_rig.wants_ads(aim_held) and combat_sys.active_weapon == "blade" and combat_sys.combat == "NONE":
		combat_sys.active_weapon = "rifle"

	movement.update_capsule_stance(crouch_held)
	grounded = movement.process_priority_maneuvers(wish_dir, grounded, crouch_held, space_held, aim_held)
	if input_buf.melee_buffer > 0.0 and not combat_sys.has_queued_tap():
		if combat_sys.try_start_melee(
			wish_dir, grounded, movement.locomotion, movement.crouching,
			movement.wall_action, movement.wall_contact_normal, _clear_move_for_melee
		):
			input_buf.consume_melee()

	movement.execute_locomotion(
		dt, wish_dir, grounded, crouch_held, aim_held, combat_sys.combat,
		combat_sys.slam_dive_dir, _on_jump_kick, combat_sys.melee.is_slam_windup(),
		combat_sys.melee.get_slam_dive_speed(), combat_sys.melee.get_slam_min_vy()
	)

	var melee_hitstop: float = combat_sys.update_combat(dt)
	if melee_hitstop > 0.0:
		hitstop_timer = melee_hitstop

	if movement.move_step(dt, crouch_held, combat_sys.combat, _on_slam_landing):
		reset_position()
		return

	combat_sys.update_slam_preview()
	combat_sys.decay_recoil_kick(dt)
	cam_rig.update_physics_feel(
		dt, aim_held, velocity, movement.locomotion, combat_sys.combat, movement.crouching,
		combat_sys.active_weapon, combat_sys.selected_gun, combat_sys.reload_timer,
		movement.roll_timer, movement.roll_side_sign, movement.last_wall_normal,
		movement.roll_active_duration, movement.roll_kind
	)
	avatar.sample_player(self,dt)
	avatar.sync_hits(_hits)
	if cam_rig.third_person and avatar.costume:
		avatar.costume.obstacles.sample(self)
	audio.update_continuous(global_position, is_on_floor() and movement.locomotion == "SLIDE", movement.get_horizontal_speed(), movement.locomotion == "AIM_GLIDE", dt)

func scoped() -> bool:
	return active_weapon == "rifle" and combat == "NONE" and WeaponSpecs.is_scoped(selected_gun) and cam_rig.render_ads >= 0.95

func _process(dt: float) -> void:
	if camera == null:
		return
	var held: bool = mouse_captured and input_buf.is_fire_held()
	combat_sys.update_recoil_render(dt, held)
	_render_dt = dt
	_pose_pending = true
	# Hitstop freezes the per-weapon and equip clocks together.
	if not mouse_captured or hitstop_timer <= 0.0:
		combat_sys.tick_trigger(dt,held,mouse_captured,input_buf.melee_buffer > 0.0)
	_present_pose()
	combat_sys.clear_melee_started()

func _present_shot() -> void:
	input_buf.consume_melee()
	viewmodel.ready_firearm()
	_present_pose()

func _present_pose() -> void:
	if not _pose_pending: return
	_pose_pending = false
	var dt := _render_dt
	cam_rig.update_render_pose(global_position, combat_sys.recoil_offset, combat_sys.recoil_roll, dt)
	combat_sys.refresh_smart_lock()
	# Keep the full body in motion behind the lens so a reversal can resume
	# its current pose without snapping the cloth or resetting action clocks.
	if cam_rig.third_person:
		avatar.visible = not cam_rig.first_person_view and cam_rig.boom_length > 0.72
		avatar.position = cam_rig.render_body_position - global_position
		avatar.update_player(self,dt)
	if cam_rig.viewmodel_weight > 0.0:
		viewmodel.visible = not scoped()
		viewmodel.update_rig(self, dt)
	elif viewmodel.visible:
		viewmodel.visible = false
		viewmodel.reset_visual_state()
