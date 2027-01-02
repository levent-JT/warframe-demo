extends Node3D

# Offline match coordinator for free-for-all and one-on-one arenas.
# Owns scoreboard, win condition, player vitals/shield regen, death & loadout-respawn handshake;
# delegates rival navigation & combat AI cleanly to RivalAiController.

const WindScene = preload("res://scripts/world/wind_scene.gd")
const Zone = preload("res://scripts/world/safe_zone.gd")
const Rival = preload("res://scripts/characters/arena_rival.gd")
const RivalAi = preload("res://scripts/world/rival_ai_controller.gd")
const DuelAi = preload("res://scripts/world/duel_rival_controller.gd")
const DuelLayout = preload("res://scripts/world/maps/duel_layout.gd")
const Maps = preload("res://scripts/world/circuit_maps.gd")
const HealthShield = preload("res://scripts/core/health_shield_component.gd")
const Radar = preload("res://scripts/world/radar_contacts.gd")

const NAMES := ["你", "RIFT", "MICA", "ONYX", "LUX", "EMBER"]
const GOAL := 15

signal finished
signal player_died(killer_name: String)
signal player_respawned()

var scores: Array[int] = []
var contacts := Radar.new()
var player_vitals := HealthShield.new()
var max_hp: float:
	get: return player_vitals.max_hp
	set(v): player_vitals.max_hp = v
var hp: float:
	get: return player_vitals.hp
	set(v): player_vitals.hp = v
var max_shield: float:
	get: return player_vitals.max_shield
	set(v): player_vitals.max_shield = v
var shield: float:
	get: return player_vitals.shield
	set(v): player_vitals.shield = v
var shield_delay: float:
	get: return player_vitals.shield_delay
	set(v): player_vitals.shield_delay = v
var shield_broken_flash := 0.0
var heal_flash := 0.0
var respawn := 0.0
var awaiting_respawn_confirm := false
var killed_by := ""
var protection := 1.6
var hurt := 0.0
var winner := -1
var seconds := 0.0
var message := ""
var feed_time := 0.0
var fighters: Array[Node3D] = []
var player: PlayerController
var world: WorldBuilder
var weather: WindScene
var zone: Zone
var initial_spawn: Vector3
var active := false:
	set(value):
		active = value
		if weather: weather.running = value

var _ai: RivalAi
var _spawns: Array[Vector3] = []

func setup(arena: WorldBuilder, user: PlayerController, nav: AStarGrid2D, font: Font) -> void:
	world = arena
	player = user
	var rules := Maps.get_spec(arena.map_id) if arena else {}
	if rules.get("safe_zone", false):
		zone = Zone.new(nav)
	if rules.get("wind_chant", false):
		weather = WindScene.new()
		add_child(weather)
		weather.zone = zone
		weather.setup(player, WindScene.Chant.new(), false)
		weather.running = active
	var map_arena = world.arena if world != null else null
	_spawns.clear()
	if map_arena != null and not map_arena.spawns.is_empty():
		_spawns = map_arena.spawns
	else:
		for s: Vector3 in Maps.SPAWNS:
			_spawns.append(s)
	if rules.get("tag") == "DUEL":
		_ai = DuelAi.new(_spawns[0], _spawns[1])
	else:
		_ai = RivalAi.new()
	_ai.setup(nav, map_arena, zone)
	_ai.fired.connect(contacts.reveal)
	player.combat_sys.shot_committed.connect(_on_player_fire)
	player_vitals.reset(
		player.config.get_max_health() if (player and player.config) else ParkourConfig.BASE_HEALTH,
		ParkourConfig.BASE_SHIELD
	)
	scores.clear()
	scores.resize(1 + clampi(rules.get("rival_count", NAMES.size() - 1), 1, NAMES.size() - 1))
	scores.fill(0)
	fighters.append(player)
	# The player still occupies the old map's coordinates during setup.
	var occupied: Array[Vector3] = []
	var space := get_world_3d().direct_space_state if zone else null
	initial_spawn = zone.spawn(space, occupied) if zone else _spawns[0]
	occupied.append(initial_spawn)
	var has_elev: bool = map_arena != null and bool(map_arena.has_elevation)
	for i: int in range(1, scores.size()):
		var rival := Rival.new()
		add_child(rival)
		var point := zone.spawn(space, occupied) if zone else _spawns[i % _spawns.size()]
		occupied.append(point)
		rival.deploy(i, NAMES[i], font, point, _prepare_rival(point))
		rival.eliminated.connect(_on_rival_eliminated)
		if has_elev and rival.badge:
			rival.badge.visibility_range_end = 75.0
		fighters.append(rival)

func _on_player_fire() -> void:
	# Spawn protection affects incoming damage only.
	if active and player_vitals.alive:
		contacts.reveal(0, player.global_position)
		if _ai is DuelAi and _alive(1):
			_ai.investigate(player.global_position)

func _exit_tree() -> void:
	contacts.clear()

func _on_rival_eliminated(victim_slot: int, killer_slot: int, death_pos: Vector3, scatter_dir: Vector3) -> void:
	if world != null:
		world.spawn_sparks(death_pos, scatter_dir, 18, Color(1.0, 0.48, 0.18), CombatVfxPool.Surface.ARMOR)
	record(killer_slot, victim_slot)

func _source_name(source: int) -> String:
	return "毒圈" if source == Rival.ZONE_SOURCE else NAMES[source]

func record(source: int, victim: int) -> void:
	if winner >= 0:
		return
	contacts.forget(victim)
	if _ai is DuelAi:
		_ai.forget_contact()
	message = "%s   ›   %s" % [_source_name(source), NAMES[victim]]
	feed_time = 2.0
	if victim == 0:
		world.spawn_sparks(player.position + Vector3.UP, Vector3.UP, 14, Color.ORANGE_RED, CombatVfxPool.Surface.ARMOR)
	# Environmental deaths appear in the feed but award no points or healing.
	if source == Rival.ZONE_SOURCE:
		return
	scores[source] += 1
	# Kill restores Health to full (shield regenerates independently after 5s out of combat at 30/s).
	if source == 0 and victim != 0 and respawn <= 0.0 and not awaiting_respawn_confirm and player_vitals.alive:
		sync_player_max_hp()
		player_vitals.heal_full_hp()
		heal_flash = 0.45
	elif source > 0 and source < fighters.size():
		(fighters[source] as Rival).on_kill_heal()
	if scores[source] >= GOAL:
		winner = source
		active = false
		contacts.clear()
		for fi: int in range(1, fighters.size()):
			(fighters[fi] as Rival).match_locked = true
		player.mouse_captured = false
		finished.emit()

func sync_player_max_hp() -> void:
	if player == null or player.config == null:
		return
	player_vitals.sync_max_hp(player.config.get_max_health(), respawn <= 0.0 and not awaiting_respawn_confirm)

func apply_player_damage(amount: float, attacker_slot: int) -> void:
	if not _alive(0):
		return
	# Warframe Roll 75% Damage Reduction during active roll frames.
	var res := player_vitals.apply_damage(amount, 0.25 if player.roll_timer > 0.0 else 1.0)
	if bool(res.shield_broken):
		shield_broken_flash = 0.45
	hurt = 0.38
	if bool(res.killed):
		_player_down(attacker_slot)

func _player_down(source: int) -> void:
	respawn = 3.0
	awaiting_respawn_confirm = true
	killed_by = _source_name(source)
	player.set_combat_enabled(false)
	player.mouse_captured = false
	record(source, 0)
	if winner < 0:
		player_died.emit(killed_by)

func confirm_respawn() -> bool:
	if not awaiting_respawn_confirm or respawn > 0.0 or winner >= 0:
		return false
	awaiting_respawn_confirm = false
	player.spawn_pos = _free_spawn()
	player.reset_position()
	player.yaw = spawn_yaw(player.position)
	player.snap_camera()
	player.mouse_captured = true
	player_vitals.reset(player.config.get_max_health(), ParkourConfig.BASE_SHIELD)
	protection = 1.6
	player_respawned.emit()
	return true

func _physics_process(dt: float) -> void:
	if not active or winner >= 0:
		return
	seconds += dt
	contacts.advance(dt)
	if zone:
		zone.advance(dt)
	protection = maxf(0.0, protection - dt)
	feed_time = maxf(0.0, feed_time - dt)
	hurt = maxf(0.0, hurt - dt)
	shield_broken_flash = maxf(0.0, shield_broken_flash - dt)
	heal_flash = maxf(0.0, heal_flash - dt)
	sync_player_max_hp()
	if respawn > 0.0:
		respawn = maxf(0.0, respawn - dt)
	elif not awaiting_respawn_confirm:
		player_vitals.tick_regen(dt)
		if zone and zone.damage(player_vitals, player.position, dt):
			_player_down(Rival.ZONE_SOURCE)

	var space := get_world_3d().direct_space_state
	for i: int in range(1, fighters.size()):
		var bot := fighters[i] as Rival
		if not bot.alive:
			bot.corpse_time -= dt
			if bot.corpse_time <= 0.0:
				var point := _free_spawn()
				bot.return_to(point, _prepare_rival(point))
			continue
		bot.tick_vitals(dt, zone)
		if not bot.alive:
			continue
		_ai.step_bot(bot, dt, seconds, fighters, player, world, player.audio, space, _alive, apply_player_damage, weather.wind if weather else null)
		bot.sample_pose(dt)
		if not bot.hop:
			bot.rig.play_step(player.audio, bot.global_position, bot.motion)
		if winner >= 0:
			break

func _process(_dt: float) -> void:
	if not active:
		return
	_ai.update_visuals(fighters, player)

func _alive(i: int) -> bool:
	if i <= 0:
		return i == 0 and respawn <= 0.0 and not awaiting_respawn_confirm and protection <= 0.0
	return (fighters[i] as Rival).alive

func spawn_yaw(pos: Vector3) -> float:
	if zone:
		return zone.facing_from(pos)
	return DuelLayout.spawn_yaw(pos) if _ai is DuelAi else atan2(pos.x, pos.z)

func _prepare_rival(pos: Vector3) -> float:
	if _ai is DuelAi:
		_ai.begin_patrol(pos)
		return DuelLayout.spawn_yaw(pos)
	return atan2(pos.x, pos.z)

func _free_spawn() -> Vector3:
	var occupied: Array[Vector3] = []
	if player_vitals.alive:
		occupied.append(player.position)
	for i: int in range(1, fighters.size()):
		if _alive(i):
			occupied.append(fighters[i].position)
	if zone:
		return zone.spawn(get_world_3d().direct_space_state, occupied)
	if _ai is DuelAi:
		return DuelLayout.spawn(get_world_3d().direct_space_state, occupied)
	var best: Vector3 = _spawns[0]
	var separation := -1.0
	for at: Vector3 in _spawns:
		var nearest := INF
		for pos in occupied:
			nearest = minf(nearest, at.distance_squared_to(pos))
		if nearest > separation:
			separation = nearest
			best = at
	return best
