class_name PlayerController
extends CharacterBody3D

# ==============================================================================
# WARGAME // Native Godot 4.4 Warframe Parkour 2.0 + CS Standard Aim + Custom Keybinds
# ==============================================================================

signal cancel_triggered(from_state: String, to_state: String, speed: float)
signal hit_confirmed(killed: bool, is_headshot: bool)
signal shot_fired(start_pos: Vector3, end_pos: Vector3, hit_normal: Vector3, hit_world: bool, surface: String)
signal wall_hop_fx(point: Vector3, normal: Vector3)
signal bullet_jump_fx(pos: Vector3, dir: Vector3)
signal slam_shockwave_fx(pos: Vector3)
signal slam_preview_updated(visible: bool, world_pos: Vector3)

const PLAYER_RADIUS := 0.42
const STAND_HEIGHT := 1.82
const CROUCH_HEIGHT := 1.06
const STAND_EYE_HEIGHT := 1.62
const CROUCH_EYE_HEIGHT := 0.86

const CARBINE_MAX_AMMO := 30
const SHOTGUN_MAX_AMMO := 8
const SMG_MAX_AMMO := 36

var config: ParkourConfig
var keybinds: KeybindManager
var audio: TacticalAudio
var viewmodel: ViewmodelRig

var camera: Camera3D
var _collider: CollisionShape3D
var _capsule: CapsuleShape3D

var yaw: float = 0.0
var pitch: float = 0.0
var mouse_captured: bool = false

var locomotion: String = "IDLE"
var combat: String = "NONE"
var active_weapon: String = "rifle"   # "rifle" (selected_gun) or "blade"
var selected_gun: String = "carbine"  # "carbine", "shotgun", "smg"

# Weapon ammo, reload & CS/COD spray recoil state
var ammo_carbine: int = CARBINE_MAX_AMMO
var ammo_shotgun: int = SHOTGUN_MAX_AMMO
var ammo_smg: int = SMG_MAX_AMMO
var reload_timer: float = 0.0
var reload_duration: float = 1.35
var _reload_mid_sfx_played: bool = false
# At most nine distinct targets per discharge. Resolve the entire pattern before
# disabling a defeated target, so pellets cannot punch through a dying bot.
var _victims: Array[TargetBot] = []
var _damage := PackedFloat32Array()
var _critical := PackedByteArray()
var _points := PackedVector3Array()
var _shot_ray := RayCast3D.new()
var _previous_eye := Vector3.ZERO
var _previous_tilt := Vector2.ZERO
var _previous_fov := 74.0
var _melee_started := false
var _was_firing := false
var _tap_life := 0.0
var _spray_count: int = 0
var _spray_decay_timer: float = 0.0
var _recoil_offset := Vector2.ZERO      # Smooth CS2/Valorant decoupled recoil (pitch, yaw)
var _recoil_target := Vector2.ZERO
var _recoil_roll: float = 0.0

var crouching: bool = false
var crouch_toggled: bool = false
var current_height: float = STAND_HEIGHT
var eye_height: float = STAND_EYE_HEIGHT

# Warframe Parkour 2.0 air resources
var bullet_jump_available: bool = true
var double_jump_available: bool = true
var aim_glide_energy: float = 1.0
var wall_latch_energy: float = 1.0

# Timers & Input Buffers
var coyote_timer: float = 0.0
var jump_buffer: float = 0.0
var crouch_tap_timer: float = 0.0
var roll_buffer: float = 0.0
var melee_buffer: float = 0.0

var slide_boost_cooldown: float = 0.0
var roll_timer: float = 0.0
var roll_cooldown: float = 0.0
var roll_side_sign: float = 1.0

var bullet_jump_timer: float = 0.0
var wall_hop_cooldown: float = 0.0
var wall_hold_hop_timer: float = 0.0
var last_wall_normal: Vector3 = Vector3.ZERO
var wall_probe_hit: bool = false
var wall_probe_normal: Vector3 = Vector3.ZERO
var wall_probe_point: Vector3 = Vector3.ZERO
var wall_probe_side: String = "front"

var hard_land_timer: float = 0.0
var _jump_kick_cooldown: float = 0.0

# Combat state
var combat_timer: float = 0.0
var combat_duration: float = 0.0
var combat_hit_fired: bool = false
var melee_combo_step: int = 0
var melee_combo_reset_timer: float = 0.0
var melee_combo_count: int = 0
var shoot_cooldown: float = 0.0
var slam_dive_dir: Vector3 = Vector3.DOWN

# Damped-spring camera feel & anti-motion-sickness decoupling
var cam_roll: float = 0.0
var cam_pitch_offset: float = 0.0
var cam_dip: float = 0.0
var _cam_dip_vel: float = 0.0
var fov_kick: float = 0.0
var current_fov: float = 74.0
var ads_blend: float = 0.0
var slide_blend: float = 0.0
var speed_lines_intensity: float = 0.0
var screen_shake: float = 0.0
var hitstop_timer: float = 0.0
var recoil_kick: float = 0.0
var _ads_progress := 0.0

var _step_accum: float = 0.0
var _was_grounded: bool = false
var _pre_land_vy: float = 0.0
var spawn_pos: Vector3 = Vector3(0.0, 0.08, 16.0)

func setup(cfg: ParkourConfig, kb: KeybindManager, sfx: TacticalAudio) -> void:
	config = cfg
	keybinds = kb
	audio = sfx
	current_fov = config.base_fov

	collision_layer = 4
	collision_mask = 1

	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.35
	floor_stop_on_slope = false
	wall_min_slide_angle = 0.0
	max_slides = 6

	_capsule = CapsuleShape3D.new()
	_capsule.radius = PLAYER_RADIUS
	_capsule.height = STAND_HEIGHT
	_collider = CollisionShape3D.new()
	_collider.shape = _capsule
	_collider.position = Vector3(0.0, STAND_HEIGHT * 0.5, 0.0)
	add_child(_collider)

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

	position = spawn_pos
	_victims.resize(9)
	_damage.resize(9)
	_critical.resize(9)
	_points.resize(9)
	_shot_ray.enabled = false
	_shot_ray.collision_mask = 3
	add_child(_shot_ray)
	_save_camera_sample()

func _save_camera_sample() -> void:
	_previous_eye = global_position + Vector3.UP * (eye_height + cam_dip)
	_previous_tilt = Vector2(cam_pitch_offset, cam_roll)
	_previous_fov = current_fov

func reset_position() -> void:
	position = spawn_pos
	velocity = Vector3.ZERO
	yaw = 0.0
	pitch = 0.0
	locomotion = "IDLE"
	combat = "NONE"
	reload_timer = 0.0
	ammo_carbine = CARBINE_MAX_AMMO
	ammo_shotgun = SHOTGUN_MAX_AMMO
	ammo_smg = SMG_MAX_AMMO
	bullet_jump_available = true
	double_jump_available = true
	aim_glide_energy = 1.0
	wall_latch_energy = 1.0
	crouching = false
	crouch_toggled = false
	hard_land_timer = 0.0
	roll_timer = 0.0
	_set_capsule_height(STAND_HEIGHT)
	_tap_life = 0.0
	shoot_cooldown = 0.0
	_spray_count = 0
	_recoil_offset = Vector2.ZERO
	_recoil_target = Vector2.ZERO
	_save_camera_sample()

func get_current_ammo() -> int:
	if selected_gun == "shotgun": return ammo_shotgun
	if selected_gun == "smg": return ammo_smg
	return ammo_carbine

func get_current_max_ammo() -> int:
	if selected_gun == "shotgun": return SHOTGUN_MAX_AMMO
	if selected_gun == "smg": return SMG_MAX_AMMO
	return CARBINE_MAX_AMMO

func handle_input_event(event: InputEvent) -> void:
	if not mouse_captured:
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		# Exact CS:GO / CS2 Sensitivity Formula (m_yaw = 0.022 deg/count, hipfire 100% invariant to speed-FOV!)
		var ads_zoom_deg := 11.0 if locomotion == "AIM_GLIDE" else (14.0 if selected_gun == "carbine" else 9.0)
		var ads_vfov_ratio := maxf(25.0, config.base_fov - ads_zoom_deg) / maxf(30.0, config.base_fov)
		var rad_per_count := config.get_cs_rad_per_count(ads_blend, ads_vfov_ratio)
		var dyaw := -mm.relative.x * rad_per_count
		var dpitch := -mm.relative.y * rad_per_count
		yaw += dyaw
		# CS2 / Valorant Spray-Control Compensation:
		# Pulling mouse DOWN eats active recoil climb first, so releasing trigger NEVER snaps crosshair into floor!
		if dpitch < 0.0:
			var absorb := minf(-dpitch, _recoil_offset.x)
			_recoil_offset.x -= absorb
			_recoil_target.x = maxf(0.0, _recoil_target.x - absorb)
			dpitch += absorb
		pitch = clampf(pitch + dpitch, -1.51, 1.51)
		viewmodel.add_mouse_sway(mm.relative)
		return

	# Mouse wheel weapon cycling (Carbine -> Shotgun -> SMG)
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var order := ["carbine", "shotgun", "smg"]
			var idx := order.find(selected_gun)
			var delta_i := 1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			_switch_gun(order[(idx + delta_i + order.size()) % order.size()])
			return

	# Handle discrete press events through Custom KeybindManager (keys AND mouse buttons!)
	var is_press := false
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.echo:
			return
		is_press = ke.pressed
		if ke.physical_keycode == KEY_ALT or ke.physical_keycode == KEY_CTRL or ke.physical_keycode == KEY_SPACE:
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb2 := event as InputEventMouseButton
		is_press = mb2.pressed
	else:
		return

	if not is_press:
		return

	if keybinds.matches_event("jump", event):
		jump_buffer = config.input_buffer_time
	elif keybinds.matches_event("fire", event):
		_tap_life = 0.105 if reload_timer <= 0.0 else 0.0
	elif keybinds.matches_event("crouch_slide", event):
		crouch_tap_timer = config.crouch_jump_grace
		crouch_toggled = false
	elif keybinds.matches_event("crouch_toggle", event):
		crouch_toggled = not crouch_toggled
		if crouch_toggled:
			crouch_tap_timer = config.crouch_jump_grace
	elif keybinds.matches_event("roll", event):
		roll_buffer = 0.14
	elif keybinds.matches_event("melee", event):
		melee_buffer = 0.18
	elif keybinds.matches_event("reload", event):
		_try_start_reload()
	elif keybinds.matches_event("weapon_1", event):
		_switch_gun("carbine")
	elif keybinds.matches_event("weapon_2", event):
		_switch_gun("shotgun")
	elif keybinds.matches_event("weapon_3", event):
		_switch_gun("smg")
	elif keybinds.matches_event("toggle_autosprint", event):
		config.auto_sprint = not config.auto_sprint
	elif keybinds.matches_event("reset_pos", event):
		reset_position()

func _switch_gun(target_gun: String) -> void:
	if combat != "NONE":
		_cancel_active_action_for("WEAPON SWAP")
	if reload_timer > 0.0:
		reload_timer = 0.0
		_emit_cancel("RELOAD", "SWAP")
	active_weapon = "rifle"
	if selected_gun != target_gun:
		selected_gun = target_gun
		_tap_life = 0.0
		_spray_count = 0
		_was_firing = false
		shoot_cooldown = 0.18
		viewmodel.trigger_gun_swap()
		audio.play("weapon_swap", -7.0)

func _try_start_reload() -> void:
	if reload_timer > 0.0:
		return
	if get_current_ammo() >= get_current_max_ammo():
		return
	if combat != "NONE":
		_cancel_active_action_for("RELOAD")
	active_weapon = "rifle"
	reload_duration = 1.10 if selected_gun == "smg" else (1.45 if selected_gun == "shotgun" else 1.32)
	reload_timer = reload_duration
	_tap_life = 0.0
	_reload_mid_sfx_played = false
	audio.play("reload_out", -6.0)

func get_horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()

func get_camera_forward() -> Vector3:
	var cp := cos(pitch)
	return Vector3(-sin(yaw) * cp, sin(pitch), -cos(yaw) * cp).normalized()

func get_horizontal_forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()

func get_horizontal_right() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw)).normalized()

func _get_wish_dir() -> Vector3:
	var f := 0.0
	var r := 0.0
	if keybinds.is_action_pressed("move_forward"):
		f += 1.0
	if keybinds.is_action_pressed("move_back"):
		f -= 1.0
	if keybinds.is_action_pressed("move_right"):
		r += 1.0
	if keybinds.is_action_pressed("move_left"):
		r -= 1.0
	var d := get_horizontal_forward() * f + get_horizontal_right() * r
	return d.normalized() if d.length_squared() > 0.0001 else Vector3.ZERO

func _wants_crouch() -> bool:
	return keybinds.is_action_pressed("crouch_slide") or crouch_toggled

func _wants_sprint() -> bool:
	return config.auto_sprint or keybinds.is_action_pressed("sprint")

func _set_capsule_height(h: float) -> void:
	if absf(current_height - h) < 0.005:
		return
	current_height = h
	_capsule.height = h
	_collider.position.y = h * 0.5

func _can_stand_up() -> bool:
	var space := get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = PLAYER_RADIUS * 0.92
	shape.height = STAND_HEIGHT - 0.04
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0.0, STAND_HEIGHT * 0.5 + 0.02, 0.0))
	q.collision_mask = 1
	q.exclude = [get_rid()]
	return space.intersect_shape(q, 1).is_empty()

func _probe_nearby_wall() -> void:
	wall_probe_hit = false
	var space := get_world_3d().direct_space_state
	var origin := global_position + Vector3(0.0, current_height * 0.56, 0.0)
	var reach := PLAYER_RADIUS + 0.64
	var fwd := get_horizontal_forward()
	var right := get_horizontal_right()

	var dirs := [
		[fwd, "front"],
		[right, "right"],
		[-right, "left"],
		[(fwd + right).normalized(), "right"],
		[(fwd - right).normalized(), "left"],
		[(-fwd + right).normalized(), "right"],
		[(-fwd - right).normalized(), "left"],
		[-fwd, "back"],
	]

	var best_dist := INF
	for item in dirs:
		var d: Vector3 = item[0]
		var side: String = item[1]
		var q := PhysicsRayQueryParameters3D.create(origin, origin + d * reach, 1, [get_rid()])
		var res := space.intersect_ray(q)
		if res.is_empty():
			continue
		var n: Vector3 = res["normal"]
		if absf(n.y) > 0.30:
			continue
		var dist := origin.distance_to(res["position"])
		if dist < best_dist:
			best_dist = dist
			wall_probe_hit = true
			wall_probe_normal = Vector3(n.x, 0.0, n.z).normalized()
			wall_probe_point = res["position"]
			wall_probe_side = side

func _emit_cancel(from_label: String, to_label: String) -> void:
	audio.play("cancel_click", -8.0, 1.0, 0.03)
	cancel_triggered.emit(from_label, to_label, velocity.length())

func _cancel_active_action_for(target_label: String) -> bool:
	if combat != "NONE":
		const NAMES := {
			"MELEE_1": "MELEE 1",
			"MELEE_2": "MELEE 2",
			"MELEE_3": "MELEE 3",
			"MELEE_SPIN": "SPIN ATTACK",
			"MELEE_AIR": "AIR SLASH",
			"MELEE_SLAM_DIVE": "SLAM DIVE",
			"MELEE_SLAM_RECOVERY": "SLAM RECOVERY",
		}
		var prev: String = NAMES.get(combat, combat)
		combat = "NONE"
		combat_timer = 0.0
		combat_duration = 0.0
		_emit_cancel(prev, target_label)
		return true
	if reload_timer > 0.0 and target_label in ["MELEE", "ROLL", "AIR ROLL", "BULLET JUMP", "WALL HOP", "SWAP"]:
		reload_timer = 0.0
		_emit_cancel("RELOAD", target_label)
		return true
	if locomotion == "HARD_LAND" and hard_land_timer > 0.0:
		hard_land_timer = 0.0
		_emit_cancel("HARD LAND", target_label)
		return true
	if locomotion == "ROLL" and roll_timer > 0.0:
		roll_timer = 0.0
		_emit_cancel("ROLL", target_label)
		return true
	if locomotion == "WALL_LATCH":
		_emit_cancel("WALL LATCH", target_label)
		return true
	return false

# ==============================================================================
# 120HZ DETERMINISTIC PARKOUR 2.0 PHYSICS TICK
# ==============================================================================

func _physics_process(dt: float) -> void:
	_save_camera_sample()
	if not mouse_captured:
		audio.update_continuous(false, 0.0, false, dt)
		slam_preview_updated.emit(false, Vector3.ZERO)
		return

	if hitstop_timer > 0.0:
		hitstop_timer = maxf(0.0, hitstop_timer - dt)
		return

	jump_buffer = maxf(0.0, jump_buffer - dt)
	crouch_tap_timer = maxf(0.0, crouch_tap_timer - dt)
	roll_buffer = maxf(0.0, roll_buffer - dt)
	melee_buffer = maxf(0.0, melee_buffer - dt)
	slide_boost_cooldown = maxf(0.0, slide_boost_cooldown - dt)
	roll_cooldown = maxf(0.0, roll_cooldown - dt)
	wall_hop_cooldown = maxf(0.0, wall_hop_cooldown - dt)
	wall_hold_hop_timer = maxf(0.0, wall_hold_hop_timer - dt)
	bullet_jump_timer = maxf(0.0, bullet_jump_timer - dt)
	_jump_kick_cooldown = maxf(0.0, _jump_kick_cooldown - dt)
	melee_combo_reset_timer = maxf(0.0, melee_combo_reset_timer - dt)
	if melee_combo_reset_timer <= 0.0:
		melee_combo_step = 0
		melee_combo_count = 0

	if reload_timer > 0.0:
		reload_timer -= dt
		if not _reload_mid_sfx_played and reload_timer <= reload_duration * 0.48:
			_reload_mid_sfx_played = true
			audio.play("reload_in", -6.0)
		if reload_timer <= 0.0:
			reload_timer = 0.0
			if selected_gun == "carbine":
				ammo_carbine = CARBINE_MAX_AMMO
			elif selected_gun == "shotgun":
				ammo_shotgun = SHOTGUN_MAX_AMMO
			else:
				ammo_smg = SMG_MAX_AMMO
			audio.play("reload_bolt", -6.0)

	var grounded := is_on_floor()
	if grounded:
		coyote_timer = config.coyote_time
		bullet_jump_available = true
		double_jump_available = true
		aim_glide_energy = minf(1.0, aim_glide_energy + dt * 3.5)
		wall_latch_energy = minf(1.0, wall_latch_energy + dt * 3.5)
	else:
		coyote_timer = maxf(0.0, coyote_timer - dt)

	_probe_nearby_wall()

	var wish_dir := _get_wish_dir()
	var crouch_held := _wants_crouch()
	var space_held := keybinds.is_action_pressed("jump")
	var aim_held := keybinds.is_action_pressed("aim")

	# Capsule height & headroom check
	var wants_low := crouch_held or locomotion == "SLIDE" or locomotion == "ROLL"
	if wants_low:
		crouching = true
		_set_capsule_height(CROUCH_HEIGHT)
	elif crouching:
		if _can_stand_up():
			crouching = false
			_set_capsule_height(STAND_HEIGHT)
		else:
			_set_capsule_height(CROUCH_HEIGHT)

	# ==========================================================================
	# 1. ANYTIME CANCEL PRIORITY ACTIONS
	# ==========================================================================
	var can_ground_jump := grounded or coyote_timer > 0.0
	var is_crouch_jumping := crouch_held or crouch_tap_timer > 0.0 or locomotion == "SLIDE"

	if jump_buffer > 0.0 and is_crouch_jumping and bullet_jump_available:
		_perform_bullet_jump(can_ground_jump)
		grounded = false
	elif not grounded and wall_probe_hit and wall_hop_cooldown <= 0.0 and (jump_buffer > 0.0 or (space_held and wall_hold_hop_timer <= 0.0 and locomotion != "BULLET_JUMP")):
		_perform_wall_hop(wish_dir, space_held)
	elif jump_buffer > 0.0 and can_ground_jump:
		_perform_ground_jump()
		grounded = false
	elif jump_buffer > 0.0 and not grounded and double_jump_available:
		_perform_double_jump(wish_dir)

	if roll_buffer > 0.0 and roll_cooldown <= 0.0:
		_perform_roll(wish_dir, grounded)

	if melee_buffer > 0.0:
		_try_start_melee(wish_dir, grounded)

	# ==========================================================================
	# 2. LOCOMOTION STATE EXECUTION
	# ==========================================================================
	if combat == "MELEE_SLAM_DIVE":
		velocity = slam_dive_dir * 34.0
		velocity.y = minf(velocity.y, -24.0)
		locomotion = "AIR"
	elif roll_timer > 0.0:
		roll_timer = maxf(0.0, roll_timer - dt)
		locomotion = "ROLL"
		if not grounded:
			velocity.y -= config.gravity * 0.55 * dt
		if wish_dir.length_squared() > 0.0:
			velocity.x += wish_dir.x * 12.5 * dt
			velocity.z += wish_dir.z * 12.5 * dt
		if roll_timer <= 0.0:
			locomotion = ("SLIDE" if crouching else "SPRINT") if grounded else "AIR"
	elif hard_land_timer > 0.0:
		hard_land_timer = maxf(0.0, hard_land_timer - dt)
		locomotion = "HARD_LAND"
		velocity.x *= maxf(0.0, 1.0 - 14.0 * dt)
		velocity.z *= maxf(0.0, 1.0 - 14.0 * dt)
		if crouch_held:
			hard_land_timer = 0.0
			_emit_cancel("HARD LAND", "SLIDE")
	elif not grounded and aim_held and wall_probe_hit and wall_latch_energy > 0.0 and wall_hop_cooldown <= 0.0 and bullet_jump_timer <= 0.0:
		if locomotion != "WALL_LATCH":
			audio.play("wall_latch", -6.0)
			bullet_jump_available = true
			double_jump_available = true
			aim_glide_energy = 1.0
			last_wall_normal = wall_probe_normal
		locomotion = "WALL_LATCH"
		velocity = Vector3.ZERO
		wall_latch_energy = maxf(0.0, wall_latch_energy - dt / config.wall_latch_duration)
	elif grounded:
		var h_speed := get_horizontal_speed()
		var sprinting := _wants_sprint() and wish_dir.length_squared() > 0.0 and not aim_held
		var melee_slide_cancel := crouch_held and crouch_tap_timer > 0.0 and combat != "NONE" and combat != "MELEE_SPIN"

		if crouch_held and (melee_slide_cancel or (h_speed > config.slide_min_speed * 0.65 if locomotion == "SLIDE" else (h_speed > config.slide_min_speed or (sprinting and wish_dir.length_squared() > 0.0)))):
			if locomotion != "SLIDE":
				_enter_slide(wish_dir)
			locomotion = "SLIDE"

			var fn := get_floor_normal()
			if fn.y < 0.995:
				var slope_down := Vector3(fn.x, 0.0, fn.z)
				if slope_down.length_squared() > 0.0001:
					slope_down = slope_down.normalized()
					var steep := sqrt(maxf(0.0, 1.0 - fn.y * fn.y))
					velocity.x += slope_down.x * config.slide_slope_accel * steep * dt
					velocity.z += slope_down.z * config.slide_slope_accel * steep * dt

			var drop := maxf(0.0, 1.0 - config.slide_friction * dt)
			velocity.x *= drop
			velocity.z *= drop
			if wish_dir.length_squared() > 0.0:
				velocity.x += wish_dir.x * 10.5 * dt
				velocity.z += wish_dir.z * 10.5 * dt
		else:
			var target_speed := 0.0
			if crouching:
				target_speed = config.crouch_speed
				locomotion = "CROUCH"
			elif sprinting:
				target_speed = config.sprint_speed
				locomotion = "SPRINT"
			elif wish_dir.length_squared() > 0.0:
				target_speed = config.walk_speed * (0.72 if aim_held else 1.0)
				locomotion = "RUN"
			else:
				locomotion = "IDLE"

			var desired := wish_dir * target_speed
			var accel := config.ground_accel if wish_dir.length_squared() > 0.0 else config.ground_friction * 6.0
			if h_speed > target_speed + 1.5 and wish_dir.length_squared() > 0.0:
				var blend := minf(1.0, 5.5 * dt)
				velocity.x = lerpf(velocity.x, desired.x, blend)
				velocity.z = lerpf(velocity.z, desired.z, blend)
			else:
				var t := minf(1.0, accel * dt)
				velocity.x = lerpf(velocity.x, desired.x, t)
				velocity.z = lerpf(velocity.z, desired.z, t)

			if h_speed > 2.0 and not crouching:
				_step_accum += h_speed * dt
				var stride := 2.75 if sprinting else 2.25
				if _step_accum >= stride:
					_step_accum = 0.0
					audio.play("footstep", -10.5 if sprinting else -15.5, 1.08 if sprinting else 0.95, 0.09)
			else:
				_step_accum = 1.6
	else:
		# Airborne Movement
		var aim_gliding := aim_held and aim_glide_energy > 0.0
		if aim_gliding:
			if combat != "NONE":
				_cancel_active_action_for("AIM GLIDE")
			locomotion = "AIM_GLIDE"
			aim_glide_energy = maxf(0.0, aim_glide_energy - dt / config.aim_glide_duration)
			velocity.y -= config.gravity * config.aim_glide_gravity_scale * dt
			if velocity.y < -config.aim_glide_max_fall_speed:
				velocity.y = lerpf(velocity.y, -config.aim_glide_max_fall_speed, minf(1.0, 14.0 * dt))
		else:
			velocity.y -= config.gravity * dt
			if locomotion == "AIM_GLIDE" or locomotion == "WALL_LATCH":
				locomotion = "AIR"
			if locomotion not in ["BULLET_JUMP", "DOUBLE_JUMP", "WALL_HOP"]:
				locomotion = "AIR"

		# Warframe Air Jump-Kick check (holding Crouch while flying at high speed knocks bots!)
		if crouch_held and get_horizontal_speed() > 10.0 and _jump_kick_cooldown <= 0.0:
			if _melee_hit_check("slash", global_position + Vector3(0, 0.7, 0), get_horizontal_forward(), 1.65, 28.0) > 0:
				_jump_kick_cooldown = 0.45

		var drag := config.air_drag * (0.35 if aim_gliding else 1.0)
		var df := maxf(0.0, 1.0 - drag * dt)
		velocity.x *= df
		velocity.z *= df

		if wish_dir.length_squared() > 0.0:
			var cur_h := get_horizontal_speed()
			var steer := config.air_control_accel * (1.15 if aim_gliding else 1.0)
			var nx := velocity.x + wish_dir.x * steer * dt
			var nz := velocity.z + wish_dir.z * steer * dt
			var nh := Vector2(nx, nz).length()
			var cap := maxf(cur_h, config.sprint_speed * 0.94)
			if nh > cap and nh > 0.0001:
				var s := cap / nh
				velocity.x = nx * s
				velocity.z = nz * s
			else:
				velocity.x = nx
				velocity.z = nz

	# 3. Combat timers & Slam target landing preview
	_update_combat(dt)
	_update_slam_preview()

	# 4. Native move_and_slide
	_was_grounded = is_on_floor()
	_pre_land_vy = velocity.y
	floor_snap_length = 0.35 if (_was_grounded and velocity.y <= 0.15) else 0.0
	move_and_slide()

	if global_position.y < -28.0:
		reset_position()
		return

	if not _was_grounded and is_on_floor():
		_handle_landing(_pre_land_vy, crouch_held, wish_dir)

	# 5. Spring-damped camera feel & continuous SFX
	_update_camera_feel(dt, aim_held)
	audio.update_continuous(is_on_floor() and locomotion == "SLIDE", get_horizontal_speed(), locomotion == "AIM_GLIDE", dt)

func _update_slam_preview() -> void:
	if not is_on_floor() and pitch <= -0.35 and global_position.y > 1.2:
		var origin := camera.global_position
		var dir := get_camera_forward()
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 48.0, 1, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.55:
			slam_preview_updated.emit(true, hit["position"])
			return
	slam_preview_updated.emit(false, Vector3.ZERO)

func _process(dt: float) -> void:
	# Interpolate the completed physics samples only. Never interpolate yaw or mouse pitch.
	var alpha := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	var eye := global_position + Vector3.UP * (eye_height + cam_dip)
	var tilt := _previous_tilt.lerp(Vector2(cam_pitch_offset, cam_roll), alpha)
	camera.global_position = _previous_eye.lerp(eye, alpha)
	camera.fov = lerpf(_previous_fov, current_fov, alpha)

	var held := mouse_captured and keybinds.is_action_pressed("fire")
	if not held:
		_spray_decay_timer = minf(_spray_decay_timer, 0.105)
	_spray_decay_timer = maxf(0.0, _spray_decay_timer - dt)
	if _spray_decay_timer <= 0.0:
		_spray_count = 0
	var recovery := 1.25 if held and _spray_count > 0 else 13.0
	var follow := 42.0 if selected_gun == "shotgun" else 59.0
	# Closed-form response to an exponentially decaying target.
	var f := exp(-follow * dt)
	var d := exp(-recovery * dt)
	_recoil_offset = _recoil_offset * f + _recoil_target * (follow * (d - f) / (follow - recovery))
	_recoil_target *= d
	_recoil_roll *= exp(-22.0 * dt)
	camera.rotation = Vector3(clampf(pitch + tilt.x + _recoil_offset.x, -1.53, 1.53),
		yaw + _recoil_offset.y, tilt.y + _recoil_roll)

	# Pose first so the flash, casing and projected muzzle use this frame's transform.
	viewmodel.update_rig(self, dt)
	if mouse_captured and hitstop_timer <= 0.0:
		_tick_trigger(dt, held)
	else:
		_tap_life = 0.0
		_was_firing = false
	_melee_started = false

func _tick_trigger(dt: float, held: bool) -> void:
	var requested := (held or _tap_life > 0.0) and reload_timer <= 0.0 and not _melee_started and melee_buffer <= 0.0
	var remaining := shoot_cooldown - dt
	if not requested:
		shoot_cooldown = maxf(0.0, remaining)
		_was_firing = false
		_tap_life = maxf(0.0, _tap_life - dt)
		return

	# Carry fractional overshoot across a burst, never bank time while idle or in menus.
	shoot_cooldown = maxf(-0.10, remaining) if _was_firing else maxf(0.0, remaining)
	_was_firing = true
	while shoot_cooldown <= 0.0:
		_tap_life = 0.0
		_perform_shoot()
		if reload_timer > 0.0 or not held:
			shoot_cooldown = maxf(0.0, shoot_cooldown)
			break
	_tap_life = maxf(0.0, _tap_life - dt)

# ==============================================================================
# WARFRAME MANEUVERS
# ==============================================================================

func _enter_slide(wish_dir: Vector3) -> void:
	if combat != "NONE" and combat != "MELEE_SPIN":
		_cancel_active_action_for("SLIDE")
	audio.play("slide_start", -7.0)
	var d := wish_dir if wish_dir.length_squared() > 0.0 else get_horizontal_forward()
	var cur := get_horizontal_speed()
	if slide_boost_cooldown <= 0.0:
		var target := maxf(cur + 2.4, config.slide_boost_speed)
		velocity.x = d.x * target
		velocity.z = d.z * target
		slide_boost_cooldown = config.slide_boost_cooldown
		fov_kick = maxf(fov_kick, 4.8)

func _perform_bullet_jump(was_on_ground: bool) -> void:
	_cancel_active_action_for("BULLET JUMP")
	jump_buffer = 0.0
	crouch_tap_timer = 0.0
	bullet_jump_available = false
	coyote_timer = 0.0
	locomotion = "BULLET_JUMP"
	bullet_jump_timer = 0.24
	wall_hop_cooldown = 0.14

	var dir := get_camera_forward()
	if pitch < -0.78 and was_on_ground:
		var h := get_horizontal_forward()
		dir = Vector3(h.x * 0.24, 0.97, h.z * 0.24).normalized()
	elif dir.y > -0.28 and dir.y < 0.45:
		dir.y += config.bullet_jump_loft
		dir = dir.normalized()

	var cur_h := get_horizontal_speed()
	var bonus := maxf(0.0, cur_h - config.walk_speed) * config.bullet_jump_momentum_inherit
	var launch_speed := minf(config.bullet_jump_max_speed, config.bullet_jump_speed + bonus)
	velocity = dir * launch_speed

	fov_kick = maxf(fov_kick, config.bullet_jump_fov_kick)
	_cam_dip_vel -= 3.6
	cam_pitch_offset = -0.048
	screen_shake = maxf(screen_shake, 0.22)
	audio.play("bullet_jump", -3.0)
	bullet_jump_fx.emit(global_position, dir)

func _perform_ground_jump() -> void:
	_cancel_active_action_for("JUMP")
	jump_buffer = 0.0
	coyote_timer = 0.0
	velocity.y = config.jump_speed
	locomotion = "AIR"
	_cam_dip_vel -= 1.4
	audio.play("jump", -6.0)

func _perform_double_jump(wish_dir: Vector3) -> void:
	_cancel_active_action_for("DOUBLE JUMP")
	jump_buffer = 0.0
	double_jump_available = false
	locomotion = "DOUBLE_JUMP"

	velocity.y = maxf(config.double_jump_up_speed, velocity.y * 0.25 + config.double_jump_up_speed)
	if wish_dir.length_squared() > 0.0:
		var preserved := maxf(get_horizontal_speed() * config.double_jump_preserve_ratio, config.sprint_speed * 1.05)
		velocity.x = wish_dir.x * preserved
		velocity.z = wish_dir.z * preserved

	fov_kick = maxf(fov_kick, 5.2)
	_cam_dip_vel -= 1.8
	audio.play("double_jump", -5.0)

func _perform_wall_hop(wish_dir: Vector3, space_held: bool) -> void:
	_cancel_active_action_for("WALL HOP")
	jump_buffer = 0.0
	wall_hop_cooldown = 0.14
	wall_hold_hop_timer = config.wall_hop_interval
	locomotion = "WALL_HOP"

	# Warframe signature: wall hop refreshes Bullet Jump, Double Jump & Aim Glide!
	bullet_jump_available = true
	double_jump_available = true
	aim_glide_energy = 1.0
	wall_latch_energy = 1.0

	var wn := wall_probe_normal
	last_wall_normal = wn
	var cam_h := get_horizontal_forward()
	var into_wall := cam_h.dot(-wn)

	if into_wall > 0.58:
		var tangent := Vector3(-wn.z, 0.0, wn.x)
		var lat := wish_dir.dot(tangent)
		velocity.y = config.wall_hop_climb_up_speed
		velocity.x = tangent.x * lat * 4.5 - wn.x * 1.3
		velocity.z = tangent.z * lat * 4.5 - wn.z * 1.3
	else:
		var tangent := Vector3(-wn.z, 0.0, wn.x)
		var pref := wish_dir if wish_dir.length_squared() > 0.0 else cam_h
		if tangent.dot(pref) < 0.0:
			tangent = -tangent
		var hop_spd := maxf(config.wall_hop_forward_speed, get_horizontal_speed() * 0.96)
		# Gentle magnetic hug while continuously holding Space so chaining 5 hops feels silky!
		var push_out := config.wall_hop_push_out * (0.28 if space_held else 1.0)
		velocity.x = tangent.x * hop_spd + wn.x * push_out
		velocity.z = tangent.z * hop_spd + wn.z * push_out
		velocity.y = config.wall_hop_up_speed

	fov_kick = maxf(fov_kick, 5.8)
	_cam_dip_vel -= 1.6
	screen_shake = maxf(screen_shake, 0.14)
	audio.play("wall_hop", -5.0)
	wall_hop_fx.emit(wall_probe_point, wn)

func _perform_roll(wish_dir: Vector3, grounded: bool) -> void:
	_cancel_active_action_for("ROLL" if grounded else "AIR ROLL")
	roll_buffer = 0.0
	roll_timer = config.roll_duration
	roll_cooldown = config.roll_cooldown
	locomotion = "ROLL"

	var d := wish_dir if wish_dir.length_squared() > 0.0 else get_horizontal_forward()
	var r_dot := d.dot(get_horizontal_right())
	roll_side_sign = signf(r_dot) if absf(r_dot) > 0.25 else 1.0

	var cur_h := get_horizontal_speed()
	if grounded:
		var target := maxf(cur_h, config.roll_speed)
		velocity.x = d.x * target
		velocity.z = d.z * target
	else:
		var target := minf(config.bullet_jump_max_speed + 2.5, maxf(config.roll_speed * 0.94, cur_h + config.roll_air_boost))
		velocity.x = d.x * target
		velocity.z = d.z * target
		if velocity.y < 1.5 and velocity.y > -9.5:
			velocity.y = maxf(velocity.y + 1.8, 1.5)

	fov_kick = maxf(fov_kick, 6.8)
	_cam_dip_vel -= 4.4
	audio.play("roll", -5.0, 1.15 if not grounded else 0.95)

func _handle_landing(pre_vy: float, crouch_held: bool, wish_dir: Vector3) -> void:
	if combat == "MELEE_SLAM_DIVE":
		combat = "MELEE_SLAM_RECOVERY"
		combat_timer = 0.0
		combat_duration = 0.40
		velocity.x *= 0.25
		velocity.z *= 0.25
		_cam_dip_vel -= 6.0
		screen_shake = 0.58
		audio.play("slam_impact", -1.5)
		var hits := _melee_hit_check("slam", global_position + Vector3(0.0, 0.8, 0.0), get_horizontal_forward(), 6.5, 110.0)
		if hits > 0:
			hitstop_timer = 0.046
		slam_shockwave_fx.emit(global_position)
		return

	if pre_vy < -config.hard_landing_velocity:
		if crouch_held:
			locomotion = "SLIDE"
			_enter_slide(wish_dir)
			_cam_dip_vel -= 3.2
			audio.play("land_soft", -6.0)
			_emit_cancel("HARD LAND", "SLIDE CANCEL")
			return
		if roll_timer > 0.0:
			_cam_dip_vel -= 2.8
			audio.play("land_soft", -6.0)
			_emit_cancel("HARD LAND", "ROLL CANCEL")
			return
		hard_land_timer = config.hard_landing_duration
		locomotion = "HARD_LAND"
		_cam_dip_vel -= 5.8
		screen_shake = 0.32
		audio.play("land_hard", -3.0)
		return

	_cam_dip_vel += maxf(-3.6, pre_vy * 0.24)
	audio.play("land_soft", -8.0)
	if crouch_held and get_horizontal_speed() > config.slide_min_speed * 0.8:
		locomotion = "SLIDE"
		_enter_slide(wish_dir)

# ==============================================================================
# COMBAT: MK-18 CARBINE, M870 BREACHER SHOTGUN & HF-KATANA MELEE
# ==============================================================================

func _perform_shoot() -> void:
	if combat != "NONE":
		_cancel_active_action_for("SHOOT")
	active_weapon = "rifle"

	if get_current_ammo() <= 0:
		_try_start_reload()
		return

	var is_sg := selected_gun == "shotgun"
	var is_smg := selected_gun == "smg"
	_spray_count = _spray_count + 1
	_spray_decay_timer = 0.17 if not is_sg else 0.26

	var ads_mult := lerpf(1.0, 0.65, ads_blend)
	var weave := sin(float(_spray_count) * 0.65)

	# Silky CS2/COD Decoupled Recoil (ZERO muddy random camera shake, ZERO rifle FOV thrashing!)
	if is_sg:
		ammo_shotgun -= 1
		shoot_cooldown += 0.66
		recoil_kick = minf(1.0, recoil_kick + 0.90)
		_recoil_target.x = minf(0.18, _recoil_target.x + 0.033 * ads_mult)
		_recoil_target.y += 0.0025 * ads_mult
		_recoil_roll = -0.005 * ads_mult
		fov_kick = maxf(fov_kick, 0.75 * ads_mult)
		audio.play("shotgun_shot", -2.2)
	elif is_smg:
		ammo_smg -= 1
		shoot_cooldown += 60.0 / 920.0
		recoil_kick = minf(1.0, recoil_kick + 0.24)
		_recoil_target.x = minf(0.14, _recoil_target.x + 0.0036 * ads_mult)
		_recoil_target.y = clampf(_recoil_target.y + weave * 0.00095 * ads_mult, -0.05, 0.05)
		_recoil_roll = weave * 0.001 * ads_mult
		audio.play("smg_shot", -4.2)
	else:
		ammo_carbine -= 1
		shoot_cooldown += 60.0 / 650.0
		recoil_kick = minf(1.0, recoil_kick + 0.36)
		var climb := lerpf(0.006, 0.012, smoothstep(1.0, 8.0, float(_spray_count)))
		_recoil_target.x = minf(0.18, _recoil_target.x + climb * ads_mult)
		if _spray_count > 3:
			_recoil_target.y = clampf(_recoil_target.y + weave * 0.0026 * ads_mult, -0.06, 0.06)
		_recoil_roll = weave * 0.002 * ads_mult
		audio.play("rifle_shot", -3.2)

	viewmodel.trigger_shot_fx(selected_gun, ads_blend)

	var origin := camera.global_position
	var aim_basis := camera.global_basis
	var fwd := -aim_basis.z
	var right := aim_basis.x
	var up := aim_basis.y
	var muzzle := viewmodel.world_muzzle(selected_gun, camera)
	_shot_ray.global_transform = Transform3D(Basis.IDENTITY, origin)

	var pellets := 9 if is_sg else 1
	var bloom := smoothstep(1.0, 13.0, float(_spray_count))
	var spread_angle := lerpf(0.0048, 0.0011, ads_blend) * (0.65 if is_smg else 1.0)
	spread_angle += bloom * (0.004 if is_smg else 0.011) * ads_mult
	if is_sg:
		spread_angle = lerpf(0.034, 0.021, ads_blend)
	var phase := randf() * TAU
	var victim_count := 0
	var any_kill := false
	var any_headshot := false

	for i in pellets:
		var dir := fwd
		# One centered pellet, eight stratified around it. Single rifle taps are dead center.
		if (is_sg and i > 0) or (not is_sg and _spray_count > 1):
			var a := phase + float(i) * 2.399963
			var r := sqrt((float(i) - 0.15) / 8.0 if is_sg else randf()) * spread_angle
			dir = (fwd + right * (cos(a) * r) + up * (sin(a) * r)).normalized()

		_shot_ray.target_position = dir * 145.0
		_shot_ray.force_raycast_update()
		if _shot_ray.is_colliding():
			var col_obj := _shot_ray.get_collider()
			var pt := _shot_ray.get_collision_point()
			var nrm := _shot_ray.get_collision_normal()
			if col_obj.has_meta("bot"):
				var bot := col_obj.get_meta("bot") as TargetBot
				var is_head := bool(col_obj.get_meta("is_head"))
				var base_dmg := 20.0 if is_sg else (24.0 if is_smg else 36.0)
				var final_dmg := base_dmg * (2.0 if is_head else 1.0)
				var idx := 0
				while idx < victim_count and _victims[idx] != bot:
					idx += 1
				if idx == victim_count:
					victim_count += 1
					_victims[idx] = bot
					_damage[idx] = 0.0
					_critical[idx] = 0
					_points[idx] = pt
				_damage[idx] += final_dmg
				if is_head:
					_critical[idx] = 1
					_points[idx] = pt
					any_headshot = true
				shot_fired.emit(muzzle, pt, nrm, false, "armor")
			else:
				var surf: String = col_obj.get_meta("surface", "concrete")
				shot_fired.emit(muzzle, pt, nrm, true, surf)
		else:
			shot_fired.emit(muzzle, origin + dir * 80.0, Vector3.UP, false, "")

	for i in victim_count:
		if _victims[i].take_damage(_damage[i], fwd, 7.5 if is_sg else 4.8, _critical[i] != 0, _points[i]):
			any_kill = true
	if victim_count > 0:
		if any_headshot:
			audio.play("headshot_dink", -2.0)
		audio.play("kill_hitmarker" if any_kill else "hitmarker", -4.0)
		hit_confirmed.emit(any_kill, any_headshot)

	if get_current_ammo() <= 0:
		_try_start_reload()

func _try_start_melee(wish_dir: Vector3, grounded: bool) -> void:
	if combat != "NONE":
		if combat == "MELEE_SLAM_DIVE":
			return
		if combat_timer < combat_duration * 0.46:
			return

	melee_buffer = 0.0
	if reload_timer > 0.0:
		reload_timer = 0.0
		_emit_cancel("RELOAD", "MELEE")
	_melee_started = true
	_tap_life = 0.0
	active_weapon = "blade"
	combat_hit_fired = false
	combat_timer = 0.0
	melee_combo_reset_timer = 0.90

	if locomotion == "HARD_LAND":
		hard_land_timer = 0.0
		_emit_cancel("HARD LAND", "MELEE")
	if locomotion == "WALL_LATCH":
		locomotion = "AIR"
		_emit_cancel("WALL LATCH", "MELEE")

	var fwd := get_horizontal_forward()
	var lunge_dir := wish_dir if wish_dir.length_squared() > 0.0 else fwd

	if grounded and (locomotion == "SLIDE" or crouching):
		combat = "MELEE_SPIN"
		combat_duration = 0.36
		var spd := maxf(get_horizontal_speed() + 3.0, 17.0)
		velocity.x = lunge_dir.x * spd
		velocity.z = lunge_dir.z * spd
		fov_kick = maxf(fov_kick, 6.5)
		audio.play("melee_spin", -4.0)
		return

	if not grounded:
		if pitch <= -0.35:
			combat = "MELEE_SLAM_DIVE"
			combat_duration = 2.0
			slam_dive_dir = get_camera_forward()
			if slam_dive_dir.y > -0.45:
				slam_dive_dir.y = -0.65
				slam_dive_dir = slam_dive_dir.normalized()
			fov_kick = maxf(fov_kick, 9.0)
			audio.play("melee_swing", -4.0, 0.82)
			return

		combat = "MELEE_AIR"
		combat_duration = 0.30
		velocity.x += fwd.x * 6.8
		velocity.z += fwd.z * 6.8
		velocity.y = maxf(velocity.y, 2.9)
		audio.play("melee_swing", -5.0, 1.12)
		return

	var step := melee_combo_step % 3
	melee_combo_step = (step + 1) % 3
	if step == 0:
		combat = "MELEE_1"; combat_duration = 0.26
	elif step == 1:
		combat = "MELEE_2"; combat_duration = 0.26
	else:
		combat = "MELEE_3"; combat_duration = 0.33

	var lunge := 6.4 if step == 2 else 4.4
	velocity.x += lunge_dir.x * lunge
	velocity.z += lunge_dir.z * lunge
	audio.play("melee_swing", -5.0, 0.94 + step * 0.12)

func _update_combat(dt: float) -> void:
	if combat == "NONE":
		return
	combat_timer += dt
	if combat == "MELEE_SLAM_DIVE":
		return

	if not combat_hit_fired and combat != "MELEE_SLAM_RECOVERY" and combat_timer >= combat_duration * 0.23:
		combat_hit_fired = true
		var origin := camera.global_position
		var dir := get_camera_forward()
		var hits := 0
		if combat == "MELEE_SPIN":
			hits = _melee_hit_check("spin", origin, dir, 4.6, 75.0)
		elif combat == "MELEE_AIR":
			hits = _melee_hit_check("air", origin, dir, 3.9, 52.0)
		else:
			var dmg := 72.0 if combat == "MELEE_3" else (48.0 if combat == "MELEE_2" else 42.0)
			hits = _melee_hit_check("slash", origin, dir, 3.9, dmg)

		if hits > 0:
			melee_combo_count += hits
			hitstop_timer = 0.036 if (combat == "MELEE_SPIN" or combat == "MELEE_3") else 0.024
			screen_shake = maxf(screen_shake, 0.16)

	if combat_timer >= combat_duration:
		combat = "NONE"
		combat_timer = 0.0
		combat_duration = 0.0

func _melee_hit_check(kind: String, origin: Vector3, dir: Vector3, reach: float, damage: float) -> int:
	var hits := 0
	var any_kill := false
	var is_heavy := kind == "slam" or kind == "spin" or combat == "MELEE_3"
	for node in get_tree().get_nodes_in_group("target_bots"):
		if not (node is TargetBot):
			continue
		var bot := node as TargetBot
		if not bot.alive:
			continue
		var center := bot.global_position + Vector3(0.0, 1.05, 0.0)
		var to_bot := center - origin
		var dist := to_bot.length()
		if dist > reach:
			continue
		if kind == "slam" or kind == "spin":
			if bot.take_damage(damage, to_bot.normalized(), 12.0 if kind == "slam" else 8.0, is_heavy, center):
				any_kill = true
			hits += 1
		else:
			if to_bot.normalized().dot(dir) > 0.22 or dist < 1.45:
				if bot.take_damage(damage, dir, 6.8, is_heavy, center):
					any_kill = true
				hits += 1
	if hits > 0:
		audio.play("kill_hitmarker" if any_kill else "hitmarker", -4.0)
		hit_confirmed.emit(any_kill, is_heavy)
	return hits

func _update_camera_feel(dt: float, aim_held: bool) -> void:
	var target_eye := CROUCH_EYE_HEIGHT if (crouching or locomotion == "SLIDE") else STAND_EYE_HEIGHT
	eye_height = lerpf(eye_height, target_eye, minf(1.0, 18.0 * dt))

	# Physically based damped harmonic spring for landing & jump compression
	var spring_k := 180.0
	var spring_d := 22.0
	_cam_dip_vel += (-spring_k * cam_dip - spring_d * _cam_dip_vel) * dt
	cam_dip = clampf(cam_dip + _cam_dip_vel * dt, -0.38, 0.16)

	cam_pitch_offset = lerpf(cam_pitch_offset, 0.0, minf(1.0, 16.0 * dt))
	recoil_kick = lerpf(recoil_kick, 0.0, minf(1.0, 18.0 * dt))
	screen_shake = maxf(0.0, screen_shake - dt * 2.5)

	# Controlled anti-nausea camera banking
	var target_roll := 0.0
	var right := get_horizontal_right()
	var strafe := velocity.x * right.x + velocity.z * right.z
	if locomotion == "ROLL":
		var p := roll_timer / maxf(0.01, config.roll_duration)
		target_roll = sin(p * PI) * 0.155 * roll_side_sign
	elif locomotion == "SLIDE":
		target_roll = -0.072 - clampf(strafe / 14.0, -1.0, 1.0) * 0.038
	elif locomotion == "WALL_HOP" or locomotion == "WALL_LATCH":
		target_roll = last_wall_normal.dot(right) * 0.11
	else:
		target_roll = -clampf(strafe / 15.0, -1.0, 1.0) * 0.022

	if combat == "MELEE_1":
		target_roll += 0.055
	elif combat == "MELEE_2":
		target_roll -= 0.055
	elif combat == "MELEE_SPIN":
		target_roll += 0.092

	cam_roll = lerpf(cam_roll, target_roll, minf(1.0, 15.0 * dt))

	var target_ads := 1.0 if (aim_held and active_weapon == "rifle" and reload_timer <= 0.0) else 0.0
	var duration := 0.135 if selected_gun == "smg" else (0.205 if selected_gun == "shotgun" else 0.165)
	_ads_progress = move_toward(_ads_progress, target_ads, dt / duration)
	ads_blend = smoothstep(0.0, 1.0, _ads_progress)

	var target_slide := 1.0 if locomotion == "SLIDE" else 0.0
	slide_blend = lerpf(slide_blend, target_slide, minf(1.0, 15.0 * dt))

	fov_kick = lerpf(fov_kick, 0.0, minf(1.0, 7.5 * dt))
	var spd := velocity.length()
	var spd_ratio := clampf((spd - config.walk_speed) / 17.5, 0.0, 1.0)
	var ads_zoom := ads_blend * (11.0 if locomotion == "AIM_GLIDE" else (14.0 if selected_gun == "carbine" else 9.0))
	var target_fov := config.base_fov + spd_ratio * config.max_speed_fov_bonus + fov_kick - ads_zoom
	current_fov = lerpf(current_fov, target_fov, minf(1.0, 12.0 * dt))

	var target_lines := clampf((spd - 12.5) / 11.0 + (0.35 if locomotion == "BULLET_JUMP" else 0.0), 0.0, 1.0)
	speed_lines_intensity = lerpf(speed_lines_intensity, target_lines, minf(1.0, 10.0 * dt))
