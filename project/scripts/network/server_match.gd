extends RefCounted

# Resolve requests only after every motor has stepped. A committed shot
# remains valid if its owner dies later in the same server tick.
const Shots = preload("res://scripts/network/server_ballistics.gd")
const Events = preload("res://scripts/network/combat_events.gd")
const Radar = preload("res://scripts/world/radar_contacts.gd")
const Wire = preload("res://scripts/network/room_protocol.gd")
var _rays := Shots.new()
var _pending: Array[Dictionary] = []
var _last_shot := {}
signal broadcast(data: PackedByteArray)

func add(actor) -> void:
	actor.protection = Events.PROTECTION
	actor.arsenal.discharge.connect(_fire.bind(actor))
	actor.arsenal.strike.connect(_swing.bind(actor))

func remove(slot: int) -> void:
	_last_shot.erase(slot)

func restart(actor, pos: Vector3) -> void:
	actor.score = 0
	_respawn(actor, pos, false)

func _respawn(actor, pos: Vector3, poisoned: bool) -> void:
	_last_shot.erase(actor.slot)
	actor.respawn(pos, poisoned)
	actor.protection = Events.PROTECTION

func recent(peer: ENetPacketPeer, tick: int) -> void:
	for mark: Dictionary in _last_shot.values():
		if tick - mark.tick < Radar.DURATION * Wire.RATE:
			peer.send(0, mark.packet, ENetPacketPeer.FLAG_RELIABLE)

func _fire(gun: String, damage: float, phase: float, report: bool, actor) -> void:
	actor.protection = 0.0
	_pending.append({"actor":actor, "gun":gun, "damage":damage, "phase":phase,
		"report":report, "pos":actor.position})

func _swing(kind: String, damage: float, reach: float, hit_dot: float, actor) -> void:
	if kind not in ["BLAST","KICK"]: actor.protection = 0.0
	_pending.append({"actor":actor, "kind":kind, "damage":damage, "reach":reach, "hit_dot":hit_dot})

func _resolve(tick: int, request: Dictionary, actors: Array) -> Array:
	var source = request.actor
	if request.has("kind"):
		var swing := _rays.strike(source, actors, request.kind, request.damage, request.reach, request.hit_dot)
		if request.kind in ["BLAST","KICK"]:
			if not swing.hits.is_empty():
				source.protection = 0.0
				if request.kind == "KICK": source.kick_connected()
		else:
			broadcast.emit(Events.swing(tick,source,request.kind))
		return swing.hits
	# The remote body is presented two snapshots behind the latest frame.
	var rewind := 0
	if source.view_tick > 0 and source.view_tick < tick:
		rewind = clampi(tick - int(source.view_tick) + 1, 0, Shots.MAX_REWIND)
	var result := _rays.shoot(source, actors, request.gun, request.damage, request.phase, rewind)
	broadcast.emit(Events.shot(tick, source, request.gun, request.phase, request.report, request.pos, result))
	if request.report:
		_last_shot[source.slot] = {"tick":tick, "packet":Events.contact(tick,source,request.pos)}
	return result.hits

func _damage(tick: int, source, hit: Dictionary) -> void:
	var victim = hit.target
	if not victim.vitals.alive or victim.protection > 0.0: return
	var amount := minf(hit.damage, victim.vitals.hp + victim.vitals.shield)
	var mult := 0.25 if victim.motor.roll_timer > 0.0 else 1.0
	var res: Dictionary = victim.vitals.apply_damage(hit.damage, mult)
	var flags := Events.HEAD if hit.head else 0
	if res.shield_broken: flags |= Events.BREAK
	if res.killed:
		flags |= Events.KILL
		source.score += 1
		source.vitals.heal_full_hp()
	broadcast.emit(Events.hit(tick,source,victim,hit.point,minf(amount,res.dealt),flags))

func step(tick: int, dt: float, actors: Array, zone, spawn: Callable) -> void:
	var falls := {}
	for actor in actors:
		actor.protection = maxf(0.0, actor.protection - dt)
		if actor.simulate(dt): falls[actor.slot] = true
	_rays.store(tick,actors)
	var winner := 0
	for request in _pending:
		for hit in _resolve(tick,request,actors):
			_damage(tick,request.actor,hit)
			if request.actor.score >= Events.GOAL:
				winner = request.actor.slot
				broadcast.emit(Events.win(tick,request.actor))
				break
		if winner: break
	_pending.clear()
	if winner:
		for index in actors.size():
			restart(actors[index], spawn.call(actors[index], index))
		return
	for actor in actors:
		var poisoned: bool = zone != null and zone.damage(actor.vitals,actor.position,dt)
		if not actor.vitals.alive or falls.has(actor.slot):
			_respawn(actor, spawn.call(actor), poisoned)
