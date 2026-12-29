extends Node3D

const Rival = preload("res://scripts/characters/arena_rival.gd")
const Maps = preload("res://scripts/world/circuit_maps.gd")
const NAMES := ["你","RIFT","MICA","ONYX","LUX","EMBER"]
const GOAL := 15
var scores: Array[int] = [0,0,0,0,0,0]
var max_hp := ParkourConfig.BASE_HEALTH
var hp := ParkourConfig.BASE_HEALTH
var max_shield := ParkourConfig.BASE_SHIELD
var shield := ParkourConfig.BASE_SHIELD
var shield_delay := 0.0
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
var grid: AStarGrid2D
var player: PlayerController
var world: WorldBuilder
var active := false
var _los := PhysicsRayQueryParameters3D.new()
var _ground_q := PhysicsRayQueryParameters3D.new()
var _spawns: Array[Vector3] = []
var _nav_origin := Vector2.ZERO
var _nav_cell_size := 1.0
var _nav_bounds := Rect2(-32.0, -32.0, 64.0, 64.0)
var _has_elevation := false
var _engage_range := 31.0
var _shot_range := 68.0
signal finished
signal player_died(killer_name: String)
signal player_respawned()

func setup(arena: WorldBuilder, user: PlayerController, nav: AStarGrid2D, font: Font) -> void:
	_los.collision_mask = 1
	_ground_q.collision_mask = 1
	world = arena
	player = user
	grid = nav
	_spawns.clear()
	if world and world.arena and not world.arena.spawns.is_empty():
		_spawns = world.arena.spawns
		_nav_origin = world.arena.nav_origin
		_nav_cell_size = world.arena.nav_cell_size
		_nav_bounds = world.arena.nav_bounds
		_has_elevation = world.arena.has_elevation
		_engage_range = world.arena.engage_range
		_shot_range = world.arena.shot_range
	else:
		for s: Vector3 in Maps.SPAWNS:
			_spawns.append(s)
	max_hp = player.config.get_max_health() if (player and player.config) else ParkourConfig.BASE_HEALTH
	hp = max_hp
	max_shield = ParkourConfig.BASE_SHIELD
	shield = max_shield
	shield_delay = 0.0
	fighters.append(player)
	for i in range(1,6):
		var rival := Rival.new()
		add_child(rival)
		rival.deploy(i,NAMES[i],font,_spawns[i % _spawns.size()])
		if _has_elevation and rival.badge:
			rival.badge.visibility_range_end = 75.0
		fighters.append(rival)

func record(source: int, victim: int) -> void:
	if winner>=0:
		return
	scores[source] += 1
	message = "%s   ›   %s" % [NAMES[source], NAMES[victim]]
	feed_time = 2.0
	# Kill restores Health to full (shield regenerates independently after 5s out of combat at 30/s).
	if source == 0 and victim != 0 and respawn <= 0.0 and hp > 0.0:
		_sync_player_max_hp()
		hp = max_hp
		heal_flash = 0.45
	elif source > 0 and source < fighters.size():
		(fighters[source] as Rival).on_kill_heal()
	if victim == 0:
		world.spawn_sparks(player.position+Vector3.UP,Vector3.UP,14,Color.ORANGE_RED,CombatVfxPool.Surface.ARMOR)
	if scores[source]>=GOAL:
		winner = source
		active = false
		player.mouse_captured = false
		finished.emit()

func _sync_player_max_hp() -> void:
	if player == null or player.config == null:
		return
	var target_max := player.config.get_max_health()
	if absf(target_max - max_hp) > 0.1:
		var ratio := hp / maxf(1.0, max_hp)
		max_hp = target_max
		if respawn <= 0.0 and hp > 0.0:
			hp = clampf(roundf(ratio * max_hp), 1.0, max_hp)

func apply_player_damage(amount: float, attacker_slot: int) -> void:
	if not _alive(0):
		return
	var dmg := amount
	# Warframe Roll 75% Damage Reduction during active roll frames!
	if player.roll_timer > 0.0:
		dmg *= 0.25
	shield_delay = ParkourConfig.SHIELD_REGEN_DELAY
	if shield > 0.0:
		var absorbed := minf(shield, dmg)
		shield -= absorbed
		dmg -= absorbed
		if shield <= 0.0 and absorbed > 0.0:
			shield_broken_flash = 0.45
	if dmg > 0.0:
		hp = maxf(0.0, hp - dmg)
	hurt = 0.38
	if hp <= 0.0:
		respawn = 3.0
		awaiting_respawn_confirm = true
		killed_by = NAMES[attacker_slot]
		player.collision_layer &= ~4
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
	max_hp = player.config.get_max_health()
	hp = max_hp
	shield = max_shield
	shield_delay = 0.0
	protection = 1.6
	player_respawned.emit()
	return true

func _physics_process(dt: float) -> void:
	if not active or winner>=0:
		return
	seconds += dt
	protection = maxf(0,protection-dt)
	feed_time = maxf(0,feed_time-dt)
	hurt = maxf(0,hurt-dt)
	shield_broken_flash = maxf(0.0, shield_broken_flash - dt)
	heal_flash = maxf(0.0, heal_flash - dt)
	_sync_player_max_hp()
	if respawn > 0.0:
		respawn = maxf(0.0, respawn - dt)
	elif not awaiting_respawn_confirm and hp > 0.0:
		if shield_delay > 0.0:
			shield_delay = maxf(0.0, shield_delay - dt)
		elif shield < max_shield:
			shield = minf(max_shield, shield + ParkourConfig.SHIELD_REGEN_RATE * dt)
	for i in range(1,6):
		var bot := fighters[i] as Rival
		if not bot.alive:
			bot.corpse_time -= dt
			if bot.corpse_time<=0:
				bot.return_to(_free_spawn())
			continue
		bot.tick_shield(dt)
		_update_bot(bot,dt)
		if winner>=0:
			break

func _alive(i: int) -> bool:
	if i<=0:
		return i==0 and respawn<=0 and not awaiting_respawn_confirm and protection<=0
	return (fighters[i] as Rival).alive

func _free_spawn() -> Vector3:
	var best: Vector3 = _spawns[0]
	var separation := -1.0
	for at: Vector3 in _spawns:
		var nearest := INF
		for i in 6:
			if (i==0 and hp>0.0 and not awaiting_respawn_confirm) or (i>0 and (fighters[i] as Rival).alive):
				nearest = minf(nearest,at.distance_squared_to(fighters[i].position))
		if nearest>separation:
			separation = nearest
			best = at
	return best

func _chest(i: int) -> Vector3:
	return fighters[i].position + Vector3.UP * (0.63 if i==0 and player.crouching else 1.16)

func _clear(a: Vector3,b: Vector3) -> bool:
	_los.from = a
	_los.to = b
	return get_world_3d().direct_space_state.intersect_ray(_los).is_empty()

func _choose(bot: Rival) -> void:
	var best := INF
	var id := -1
	for i in 6:
		if i==bot.slot or not _alive(i):
			continue
		var d := bot.position.distance_to(fighters[i].position)
		if i==0:
			d *= 0.76
		if not _clear(_chest(bot.slot),_chest(i)):
			d += 27.0
		if i==bot.target:
			d *= 0.76
		if d<best:
			best = d
			id = i
	if id!=bot.target:
		bot.path_time = 0
		bot.cooldown = maxf(bot.cooldown,0.30)
	bot.target = id
	bot.decision = 0.26+0.017*bot.slot

func _cell(pos: Vector3) -> Vector2i:
	var reg := grid.region
	var ix := roundi((pos.x - _nav_origin.x) / _nav_cell_size)
	var iz := roundi((pos.z - _nav_origin.y) / _nav_cell_size)
	return Vector2i(clampi(ix, reg.position.x, reg.end.x - 1), clampi(iz, reg.position.y, reg.end.y - 1))

func _cell_world(tile: Vector2i) -> Vector3:
	return Vector3(_nav_origin.x + float(tile.x) * _nav_cell_size, 0.0, _nav_origin.y + float(tile.y) * _nav_cell_size)

func _update_bot(bot: Rival,dt: float) -> void:
	bot.decision -= dt
	bot.path_time -= dt
	bot.cooldown -= dt
	bot.recoil = maxf(0.0,bot.recoil-dt*4.6)
	if bot.decision<=0 or not _alive(bot.target):
		_choose(bot)
	if bot.target<0:
		return
	var to := _chest(bot.target)-_chest(bot.slot)
	var range_m := to.length()
	var aim := to.normalized()
	bot.facing = lerp_angle(bot.facing,atan2(-aim.x,-aim.z),1-exp(-10*dt))
	bot.pitch = asin(aim.y)
	var engage := range_m<_engage_range and _clear(_chest(bot.slot),_chest(bot.target))
	var velocity := Vector3.ZERO
	if engage and range_m<15:
		var drift := sin(2.4*seconds+bot.slot)
		velocity = Vector3(-aim.z,0,aim.x)*drift*4.3+Vector3(aim.x,0,aim.z)*clampf(range_m-8,-3,3)
		bot.path_time = 0
	else:
		if bot.path_time<=0:
			bot.route = grid.get_id_path(_cell(bot.position),_cell(fighters[bot.target].position),true)
			if bot.route.size()>1:
				bot.route.pop_front()
			bot.path_time = 0.45
		var wp_tol := maxf(0.24, _nav_cell_size * 0.35)
		while not bot.route.is_empty():
			var wp := _cell_world(bot.route[0])
			var to_cell := Vector3(wp.x - bot.position.x, 0.0, wp.z - bot.position.z)
			if to_cell.length()>wp_tol:
				velocity = to_cell.normalized()*5.8
				break
			bot.route.pop_front()
	var next := bot.position+velocity*dt
	var in_bounds := _nav_bounds.has_point(Vector2(next.x, next.z))
	if in_bounds and not grid.is_point_solid(_cell(next)):
		if _has_elevation:
			_ground_q.from = Vector3(next.x, bot.position.y + 1.75, next.z)
			_ground_q.to = Vector3(next.x, bot.position.y - 2.35, next.z)
			var ghit := get_world_3d().direct_space_state.intersect_ray(_ground_q)
			if not ghit.is_empty() and (ghit.normal as Vector3).y > 0.52:
				var gy: float = (ghit.position as Vector3).y
				if absf(gy - bot.position.y) <= 1.65:
					next.y = gy
					bot.position = next
				else:
					velocity = Vector3.ZERO
			else:
				velocity = Vector3.ZERO
		else:
			bot.position = next
	else:
		velocity = Vector3.ZERO
	bot.motion = velocity
	if engage and bot.cooldown<=0 and absf(angle_difference(bot.facing,atan2(-aim.x,-aim.z)))<0.12:
		_fire(bot,aim,range_m)

func _process(dt: float) -> void:
	if not active:
		return
	for i in range(1,6):
		var bot := fighters[i] as Rival
		if bot.alive:
			var distance := player.camera.global_position.distance_to(bot.global_position)
			bot.badge.pixel_size = clampf(distance*0.00091,0.001,0.009)
			bot.rig.set_distance(distance)
			bot.rig.pose(dt,bot.facing,bot.pitch,bot.motion,bot.weapon_id,bot.recoil)

func _fire(bot: Rival, aim: Vector3, range_m: float) -> void:
	var from := _chest(bot.slot)
	var radius := 0.38+range_m*0.018
	var error := Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1))*radius
	var to := from+aim*range_m+error
	var q := bot.shot_query
	q.from = from
	q.to = from.direction_to(to)*_shot_range+from
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = hit.get("position",to)
	var heavy := bot.weapon_id in ["latron", "barrett", "awp"]
	bot.cooldown = randf_range(0.75, 1.12) if heavy else randf_range(0.20, 0.36)
	bot.recoil = 0.65
	bot.rig.fired(bot.weapon_id)
	var tip := bot.rig.weapon.to_global(WeaponSpecs.get_gun_spec(bot.weapon_id).muzzle_offset)
	world.spawn_tracer(tip if _clear(from, tip) else from, end)
	player.audio.play_at("rifle_shot", from, -10.5, 0.82 if heavy else 1.14, 2)
	var amount := WeaponSpecs.damage_at(bot.weapon_id, range_m) * (0.68 if heavy else 0.78)
	if hit.is_empty():
		return
	var obj: Object = hit.collider
	if not obj.has_meta("bot") and obj != player:
		var metal := str(obj.get_meta("surface","")) == "metal"
		player.audio.play_at("impact_metal" if metal else "impact_concrete",end,-14.0)
	if obj==player and _alive(0):
		apply_player_damage(amount, bot.slot)
	elif obj.has_meta("bot"):
		var victim := obj.get_meta("bot") as Rival
		if victim:
			victim.take_damage(amount,aim,4,false,end,bot.slot)
