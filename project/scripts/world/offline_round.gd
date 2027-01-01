extends Node3D

# Offline 1v5 Free-For-All Match Session Coordinator.
# Owns scoreboard, win condition, player vitals/shield regen, death & loadout-respawn handshake;
# delegates rival navigation & combat AI cleanly to RivalAiController.

const WindScene = preload("res://scripts/world/wind_scene.gd")
const Rival = preload("res://scripts/characters/arena_rival.gd")
const RivalAi = preload("res://scripts/world/rival_ai_controller.gd")
const Maps = preload("res://scripts/world/circuit_maps.gd")
const HealthShield = preload("res://scripts/core/health_shield_component.gd")

const NAMES := ["你", "RIFT", "MICA", "ONYX", "LUX", "EMBER"]
const GOAL := 15

signal finished
signal player_died(killer_name: String)
signal player_respawned()

var scores: Array[int] = []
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
var active := false:
	set(value):
		active = value
		if weather: weather.running = value

var _ai := RivalAi.new()
var _spawns: Array[Vector3] = []

func setup(arena: WorldBuilder, user: PlayerController, nav: AStarGrid2D, font: Font) -> void:
	world = arena
	player = user
	if arena and Maps.get_spec(arena.map_id).get("wind_chant", false):
		weather = WindScene.new()
		add_child(weather)
		weather.setup(player, WindScene.Chant.new(), false)
		weather.running = active
	var map_arena = world.arena if world != null else null
	_ai.setup(nav, map_arena)
	_spawns.clear()
	if map_arena != null and not map_arena.spawns.is_empty():
		_spawns = map_arena.spawns
	else:
		for s: Vector3 in Maps.SPAWNS:
			_spawns.append(s)
	player_vitals.reset(
		player.config.get_max_health() if (player and player.config) else ParkourConfig.BASE_HEALTH,
		ParkourConfig.BASE_SHIELD
	)
	scores.clear()
	scores.resize(NAMES.size())
	scores.fill(0)
	fighters.append(player)
	var has_elev: bool = map_arena != null and bool(map_arena.has_elevation)
	for i: int in range(1, NAMES.size()):
		var rival := Rival.new()
		add_child(rival)
		rival.deploy(i, NAMES[i], font, _spawns[i % _spawns.size()])
		rival.eliminated.connect(_on_rival_eliminated)
		if has_elev and rival.badge:
			rival.badge.visibility_range_end = 75.0
		fighters.append(rival)

func _on_rival_eliminated(victim_slot: int, killer_slot: int, death_pos: Vector3, scatter_dir: Vector3) -> void:
	if world != null:
		world.spawn_sparks(death_pos, scatter_dir, 18, Color(1.0, 0.48, 0.18), CombatVfxPool.Surface.ARMOR)
	record(killer_slot, victim_slot)

func record(source: int, victim: int) -> void:
	if winner >= 0:
		return
	scores[source] += 1
	message = "%s   ›   %s" % [NAMES[source], NAMES[victim]]
	feed_time = 2.0
	# Kill restores Health to full (shield regenerates independently after 5s out of combat at 30/s).
	if source == 0 and victim != 0 and respawn <= 0.0 and not awaiting_respawn_confirm and player_vitals.alive:
		sync_player_max_hp()
		player_vitals.heal_full_hp()
		heal_flash = 0.45
	elif source > 0 and source < fighters.size():
		(fighters[source] as Rival).on_kill_heal()
	if victim == 0:
		world.spawn_sparks(player.position + Vector3.UP, Vector3.UP, 14, Color.ORANGE_RED, CombatVfxPool.Surface.ARMOR)
	if scores[source] >= GOAL:
		winner = source
		active = false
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
		respawn = 3.0
		awaiting_respawn_confirm = true
		killed_by = NAMES[attacker_slot]
		player.set_combat_enabled(false)
		player.mouse_captured = false
		record(attacker_slot, 0)
		if winner < 0:
			player_died.emit(killed_by)

func confirm_respawn() -> bool:
	if not awaiting_respawn_confirm or respawn > 0.0 or winner >= 0:
		return false
	awaiting_respawn_confirm = false
	player.spawn_pos = _free_spawn()
	player.reset_position()
	player.yaw = atan2(player.position.x, player.position.z)
	player.mouse_captured = true
	player_vitals.reset(player.config.get_max_health(), ParkourConfig.BASE_SHIELD)
	protection = 1.6
	player_respawned.emit()
	return true

func _physics_process(dt: float) -> void:
	if not active or winner >= 0:
		return
	seconds += dt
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

	var space := get_world_3d().direct_space_state
	for i: int in range(1, fighters.size()):
		var bot := fighters[i] as Rival
		if not bot.alive:
			bot.corpse_time -= dt
			if bot.corpse_time <= 0.0:
				bot.return_to(_free_spawn())
			continue
		bot.tick_shield(dt)
		_ai.step_bot(bot, dt, seconds, fighters, player, world, player.audio, space, _alive, apply_player_damage, weather.wind if weather else null)
		bot.sample_pose(dt)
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

func _free_spawn() -> Vector3:
	var best: Vector3 = _spawns[0]
	var separation := -1.0
	for at: Vector3 in _spawns:
		var nearest := INF
		for i: int in fighters.size():
			if (i == 0 and hp > 0.0 and not awaiting_respawn_confirm) or (i > 0 and (fighters[i] as Rival).alive):
				nearest = minf(nearest, at.distance_squared_to(fighters[i].position))
		if nearest > separation:
			separation = nearest
			best = at
	return best
