extends PlayerController

# Use the same procedural rig and cloth as the local player, without a camera,
# hitboxes, gameplay input, weapon simulation or a second movement solver.
const Frame = preload("res://scripts/player/player_input_frame.gd")
const Optics = preload("res://scripts/weapons/optic_registry.gd")
var _launch := -1
var _samples: Array[Dictionary] = []

func configure(state: Dictionary, local: PlayerController, profile: Dictionary = {}) -> void:
	remote_pose = true
	collision_layer = 0
	collision_mask = 0
	config = ParkourConfig.new()
	config.hero = state.hero
	config.mobility = state.mobility
	audio = local.audio
	cam_rig.config = config
	input_buf.setup(config, null)
	input_buf.command = Frame.new()
	avatar.detail = local.avatar.detail
	avatar.setup()
	add_child(avatar)
	selected_gun = state.gun
	apply_appearance(profile)
	position = state.pos
	set_physics_process(false)

func apply_appearance(profile: Dictionary) -> void:
	# The snapshot decides who and what is equipped. Catalog keys only
	# select local cosmetics for that pair; never change the viewer's loadout.
	if profile.get("hero") != config.hero or profile.get("gun") != selected_gun:
		profile = {}
	avatar.weapon_skin_override = WeaponSpecs.Skins.validate_weapon_skin(selected_gun, profile.get("primary_skin"))
	var kind := "scope" if WeaponSpecs.is_scoped(selected_gun) else "1x"
	avatar.optic_override = Optics.validate(kind, profile.get("optic"))
	avatar.choose(config.hero, profile.get("character_id", "default"))
	config.character_id = avatar.character_id
	if kind == "1x": config.optic_1x = avatar.optic_override
	avatar.refresh_weapon_skin()

func push(tick: int, state: Dictionary) -> void:
	if not _samples.is_empty() and _samples.back().life != state.life:
		# Never interpolate a new spawn through buildings, even at short range.
		_samples.clear()
		_launch = -1
		avatar.reset_motion()
	state.tick = tick
	_samples.append(state)
	if _samples.size() > 10:
		_samples.pop_front()

func present(cursor: float, dt: float) -> void:
	while _samples.size() > 1 and _samples[1].tick <= cursor:
		_samples.pop_front()
	var a := _samples[0]
	var b := _samples[1] if _samples.size() > 1 else a
	var t := clampf((cursor - a.tick) / maxf(1.0, b.tick - a.tick), 0.0, 1.0)
	if a.pos.distance_squared_to(b.pos) > 25.0:
		t = 0.0
	position = a.pos.lerp(b.pos, t)
	velocity = a.vel.lerp(b.vel, t)
	yaw = lerp_angle(a.yaw, b.yaw, t)
	pitch = lerpf(a.pitch, b.pitch, t)
	remote_grounded = bool(a.flags & 1)
	crouching = bool(a.flags & 2)
	input_buf.command.buttons = Frame.BTN_AIM if a.flags & 8 else 0
	locomotion = a.mode
	roll_kind = a.roll
	roll_timer = lerpf(a.timer, b.timer, t) if b.timer <= a.timer else a.timer
	movement.maneuvers.roll_active_duration = a.duration
	movement.maneuvers.roll_direction = a.direction.normalized()
	roll_gliding = a.roll == "GLIDE_ROLL"
	bullet_jump_timer = a.jump
	hard_land_timer = a.landing
	movement.mantle.active = a.mode == "MANTLE"
	movement.mantle.progress = a.mantle
	movement.mantle.ledge_point = a.pos + a.contact
	movement.wall.wall_action = a.wall
	movement.wall.wall_contact_normal = a.normal.normalized()
	movement.wall.wall_contact_point = a.pos + a.contact
	movement.wall.wall_hop_parity = 1.0 if a.flags & 4 else -1.0
	if _launch != -1 and a.launch != _launch:
		match int(a.launch) & 3:
			1: avatar.on_launch(position, velocity.normalized())
			2: avatar.on_double_jump(position)
			3: avatar.on_wall_push(position, a.normal)
	_launch = a.launch
	avatar.sample_player(self, dt)
	if avatar.costume:
		avatar.costume.obstacles.sample(self)

func _process(dt: float) -> void:
	if _launch >= 0:
		avatar.update_player(self, dt)
