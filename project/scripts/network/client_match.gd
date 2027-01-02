extends RefCounted

const Wire = preload("res://scripts/network/room_protocol.gd")
const Events = preload("res://scripts/network/combat_events.gd")
const Radar = preload("res://scripts/world/radar_contacts.gd")
const Feedback = preload("res://scripts/player/combat_feedback.gd")
const Remote = preload("res://scripts/network/remote_runner.gd")
const Surface = CombatVfxPool.Surface

var contacts := Radar.new()
var slot := 0
var scores := {}
var lead := 0
var protection := 0.0
var hurt := 0.0
var shield_flash := 0.0
var heal_flash := 0.0
var feed := ""
var feed_left := 0.0
var winner := ""
var win_left := 0.0
var last_damage := 0
var damage_left := 0.0
var world: WorldBuilder
var _lives := {}
var _pending: Array[Dictionary] = []
var _player: PlayerController
var _grace := 0.0
var _clock := 0.0

func setup(player: PlayerController, local_slot: int) -> void:
	_player = player
	slot = local_slot
	_player.cam_rig.set_player_depth(_player.combat_sys.smart_scanner.remote_depth)
	_player.combat_sys.shot_committed.connect(_predicted)
	_player.combat_edge.connect(_input_edge)

func stop() -> void:
	if is_instance_valid(_player):
		_player.cam_rig.set_player_depth(Callable())
		_player.combat_sys.smart_scanner.sync_opponents({})
		_player.combat_sys.shot_committed.disconnect(_predicted)
		_player.combat_edge.disconnect(_input_edge)
	_player = null
	world = null
	contacts.clear()
	_pending.clear()

func _predicted() -> void:
	_grace = 0.18

func _input_edge(_edge: int) -> void:
	_grace = 0.18

func advance(dt: float) -> void:
	_clock += dt
	contacts.advance(dt)
	hurt = maxf(0.0,hurt-dt)
	shield_flash = maxf(0.0,shield_flash-dt)
	heal_flash = maxf(0.0,heal_flash-dt)
	feed_left = maxf(0.0,feed_left-dt)
	win_left = maxf(0.0,win_left-dt)
	damage_left = maxf(0.0,damage_left-dt)
	_grace = maxf(0.0,_grace-dt)

func forget(id: int) -> void:
	contacts.forget(id)
	scores.erase(id)
	_lives.erase(id)

func snapshot(local: Dictionary, others: Dictionary, tick: int, remotes: Dictionary) -> void:
	# A slow graphics frame can exceed the client's physics catch-up limit.
	# Catch radar and feedback up to server time without counting a step twice.
	var server_time := tick / float(Wire.RATE)
	if server_time > _clock: advance(server_time - _clock)
	_player.combat_sys.smart_scanner.sync_opponents(others, remotes)
	lead = local.score
	protection = local.protection
	scores[slot] = local.score
	if _lives.get(slot,-1) != local.life:
		_grace = 0.0
		hurt = 0.0
		shield_flash = 0.0
		_player.selected_gun = local.gun
	_lives[slot] = local.life
	for id in others:
		var state: Dictionary = others[id]
		scores[id] = state.score
		lead = maxi(lead,state.score)
		if _lives.get(id,-1) != state.life: contacts.forget(id)
		_lives[id] = state.life
	# Let the immediate local shot finish before correcting a late ammo count.
	# A server-started reload or an exhausted magazine takes priority.
	var gun: String = local.secondary if local.secondary_active and WeaponSpecs.STATS.has(local.secondary) else local.gun
	if _grace <= 0.0 or local.ammo == 0 or local.ammo < _player.get_current_ammo():
		_player.combat_sys.sync_network_magazine(gun, local.ammo, local.reload_left, local.reload_duration)
	while not _pending.is_empty() and _pending[0].tick <= tick:
		_display(_pending.pop_front(),tick,remotes)

func receive(packet: PackedByteArray, tick: int, remotes: Dictionary) -> void:
	var event := Events.decode(packet)
	if event.is_empty(): return
	# The reliable channel can arrive before the first snapshot or before
	# the matching spawn. Never attach fire from an old life to a new body.
	if slot == 0 or event.tick > tick:
		if _pending.size() < 256: _pending.append(event)
		return
	_display(event,tick,remotes)

func label(id: int) -> String:
	return "你" if slot == id else "P%02d" % id

func _display(event: Dictionary, tick: int, remotes: Dictionary) -> void:
	var age := maxf(_clock, tick / float(Wire.RATE)) - int(event.tick) / float(Wire.RATE)
	if age >= Radar.DURATION: return
	var id: int = event.slot
	if event.type == Events.WIN:
		winner = label(id)
		win_left = 3.0 - age
		contacts.clear()
		return
	if event.type == Events.HIT:
		_hit(event)
		return
	if id == slot or _lives.get(id,-1) != event.life: return
	var other := remotes.get(id) as Remote
	if not other: return
	if event.type == Events.CONTACT or (event.type == Events.SHOT and event.report):
		contacts.reveal(id,event.pos,age)
	if event.type == Events.CONTACT or age > 0.45: return
	if event.type == Events.SWING:
		_swing(other,event)
		return
	var tip: Vector3 = event.origin
	if other.avatar.grip == event.gun:
		var muzzle := other.avatar.weapon.to_global(WeaponSpecs.get_gun_spec(event.gun).muzzle_offset)
		if muzzle.distance_squared_to(tip) < 6.25: tip = muzzle
	if event.report or event.phase >= 1.0:
		var stats := WeaponSpecs.get_gun_stats(event.gun)
		other.avatar.fired(event.gun)
		other.recoil_kick = 1.0
		if event.phase < 0.0 or event.phase >= 1.0:
			_player.audio.play_report_at(stats.report,tip,float(stats.get("pitch",1.0)))
	if event.phase >= 0.0:
		other.beam_trace(tip,event.end,event.phase)
	elif world:
		var color := WeaponSpecs.get_skin_fx_color(event.gun,"tracer_color",Color.TRANSPARENT,other.avatar.weapon_skin_override)
		world.spawn_tracer(tip,event.end,color)

func _hit(event: Dictionary) -> void:
	var head := bool(event.flags & Events.HEAD)
	var kill := bool(event.flags & Events.KILL)
	if event.slot == slot:
		_player.combat_feedback.emit((Feedback.Kind.HEADSHOT_KILL if head else Feedback.Kind.KILL) if kill else (Feedback.Kind.HEADSHOT if head else Feedback.Kind.HIT))
		_player.hit_confirmed.emit(kill,head)
		if head: _player.audio.play("headshot_dink",-2.0)
		_player.audio.play("kill_hitmarker" if kill else "hitmarker",-4.0)
		last_damage = event.amount
		damage_left = 0.52
		if kill: heal_flash = 0.45
	if event.victim == slot and _lives.get(slot) == event.victim_life:
		hurt = 0.38
		if event.flags & Events.BREAK: shield_flash = 0.45
	if kill:
		contacts.forget(event.victim)
		feed = "%s  %s  %s" % [label(event.slot), "爆头" if head else "击败",label(event.victim)]
		feed_left = 2.0
	if world: world.spawn_sparks(event.point,Vector3.UP,12 if kill else 5,Color.GOLD if head else Color.WHITE,Surface.ARMOR)

func _swing(other: Remote, event: Dictionary) -> void:
	if not world: return
	if event.kind == "MELEE_SLAM_DIVE":
		world.spawn_slam_shockwave(event.pos)
		return
	var direction := other.get_horizontal_forward()
	var ms := WeaponSpecs.get_melee_stats(other.selected_melee)
	var color: Color = ms.get("slash_color", Color.CYAN)
	var point: Vector3 = event.pos + Vector3.UP + direction*0.45
	world.spawn_melee_slash(point,Basis.looking_at(direction),event.kind,color)
	_player.audio.play_at("melee_swing",point,-9.0)
