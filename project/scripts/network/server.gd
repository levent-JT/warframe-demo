extends SceneTree

# godot --headless --audio-driver Dummy --path project --script res://scripts/network/server.gd
const Wire = preload("res://scripts/network/room_protocol.gd")
const Solids = preload("res://scripts/world/maps/city_solids.gd")
const Duel = preload("res://scripts/world/maps/duel_layout.gd")
const Runner = preload("res://scripts/network/server_runner.gd")
const Wind = preload("res://scripts/world/wind_chant.gd")
const Zone = preload("res://scripts/world/safe_zone.gd")
const Battle = preload("res://scripts/network/server_match.gd")
var _battle: Battle
var wind: Wind
var zone: Zone
var _host := ENetConnection.new()
var _arena := Node3D.new()
var _map_id := Wire.CITY
var _capacity := Wire.CAPACITY
var _silent := TacticalAudio.new()
var _actors := {}
var _seen := {}
var _tick := 0
var _id := 0
var _listening := false

func _initialize() -> void:
	Engine.physics_ticks_per_second = Wire.RATE
	Engine.max_physics_steps_per_frame = 8
	Engine.max_fps = Wire.RATE
	var port := Wire.PORT
	var address := "0.0.0.0"
	var map_name := "mondstadt"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="): port = arg.trim_prefix("--port=").to_int()
		if arg.begins_with("--bind="): address = arg.trim_prefix("--bind=")
		if arg.begins_with("--map="): map_name = arg.trim_prefix("--map=").to_lower()
	root.add_child(_arena)
	_arena.add_child(_silent)
	if map_name not in ["mondstadt", "duel"]:
		push_error("Expected --map=mondstadt or --map=duel")
		quit(2)
		return
	_map_id = Wire.DUEL if map_name == "duel" else Wire.CITY
	_capacity = Wire.capacity_for(_map_id)
	if port < 1 or port > 65535 or not address.is_valid_ip_address():
		push_error("Expected --bind=IP --port=1..65535")
		quit(2)
		return
	var built := Duel.build_server(_arena) if _map_id == Wire.DUEL else Solids.build_server(_arena)
	if not built:
		push_error("Could not build collision for " + map_name)
		quit(3)
		return
	# Keep one transport slot for immediate "room full" replies.
	if _host.create_host_bound(address, port, _capacity + 1, 2) != OK:
		push_error("Cannot bind UDP %s:%d" % [address,port])
		quit(4)
		return
	_listening = true
	print("WARGAME ready UDP %s:%d | %d Hz | %d players | %s" % [address, port, Wire.RATE, _capacity, map_name])

func _spawn(actor: Runner, opening_slot := -1) -> Vector3:
	var occupied: Array[Vector3] = []
	for other in _actors.values():
		if other != actor: occupied.append(other.position)
	var space := _arena.get_world_3d().direct_space_state
	if _map_id == Wire.DUEL:
		# Pair the two primary starts for a fresh round. Only an individual
		# death should pick a concealed position relative to a live opponent.
		var pos := Duel.SPAWNS[opening_slot] if opening_slot >= 0 else Duel.spawn(space, occupied)
		actor.view.yaw = Duel.spawn_yaw(pos)
		actor.view.pitch = -0.11
		return pos
	return zone.spawn(space, occupied)

# A solo player may practise while waiting. When a duel starts or ends,
# discard that player's warm-up shots, score, ammunition and position.
func _reset_waiting_player() -> void:
	if _map_id == Wire.DUEL and _actors.size() == 1:
		var waiting: Runner = _actors.values()[0]
		_battle.restart(waiting, _spawn(waiting, 0))

func _drop(peer: ENetPacketPeer) -> void:
	_seen.erase(peer)
	if _actors.has(peer):
		var actor: Runner = _actors[peer]
		_battle.remove(actor.slot)
		_actors.erase(peer)
		_reset_waiting_player()
		var left := Wire.appearance(actor.slot)
		for other: ENetPacketPeer in _actors:
			# ENet can disconnect several peers in one poll before all
			# of their disconnect events have been delivered.
			if other.get_state() == ENetPacketPeer.STATE_CONNECTED:
				other.send(0, left, ENetPacketPeer.FLAG_RELIABLE)
		if _actors.is_empty():
			wind = null
			zone = null
			_battle = null
		print("Left ", actor.slot, " | players ", _actors.size())
		actor.queue_free()

func _receive(peer: ENetPacketPeer, channel: int, b: PackedByteArray) -> void:
	if not _seen.has(peer) or peer.get_state() != ENetPacketPeer.STATE_CONNECTED: return
	if _actors.has(peer):
		if channel == 1 and _actors[peer].receive(b):
			_seen[peer] = _tick
	elif channel == 0:
		if not Wire.valid_hello(b) or _actors.size() >= _capacity:
			_seen.erase(peer)
			peer.peer_disconnect_now(Wire.DISCONNECT_FULL if _actors.size() >= _capacity else 0)
			return
		var actor := Runner.new()
		_arena.add_child(actor)
		_id = _id%65535+1
		while _actors.values().any(func(a): return a.slot == _id):
			_id = _id%65535+1
		if _actors.is_empty():
			if _map_id == Wire.CITY:
				wind = Wind.new()
				zone = Zone.new()
			_battle = Battle.new()
			_battle.broadcast.connect(_broadcast)
		_reset_waiting_player()
		actor.setup(_id, b, _spawn(actor, _actors.size()), _silent)
		actor.motor.wind = wind
		_battle.add(actor)
		# Two short messages per existing peer, once per join. No catalog
		# lookup here; the dedicated server doesn't need any client skins.
		var joined := Wire.appearance(actor.slot, actor.profile)
		for other: ENetPacketPeer in _actors:
			if other.get_state() != ENetPacketPeer.STATE_CONNECTED: continue
			var runner: Runner = _actors[other]
			other.send(0, joined, ENetPacketPeer.FLAG_RELIABLE)
			peer.send(0, Wire.appearance(runner.slot, runner.profile), ENetPacketPeer.FLAG_RELIABLE)
		_actors[peer] = actor
		_battle.recent(peer,_tick)
		_seen[peer] = _tick
		print("Joined ", _id, " | players ", _actors.size())

func _broadcast(data: PackedByteArray) -> void:
	for peer: ENetPacketPeer in _actors:
		if peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
			peer.send(0, data, ENetPacketPeer.FLAG_RELIABLE)

func _physics_process(dt: float) -> bool:
	if not _listening: return false
	_tick += 1
	for i in 256:
		var event := _host.service(0)
		if event[0] <= ENetConnection.EVENT_NONE: break
		var peer: ENetPacketPeer = event[1]
		match event[0]:
			ENetConnection.EVENT_CONNECT:
				_seen[peer] = _tick
			ENetConnection.EVENT_DISCONNECT:
				_drop(peer)
			ENetConnection.EVENT_RECEIVE:
				_receive(peer, event[3], peer.get_packet())
	for peer in _seen.keys():
		if _tick - _seen[peer] > Wire.RATE*6:
			_drop(peer)
			peer.peer_disconnect_now(0)
	if _actors.is_empty(): return false
	if zone: zone.advance(dt)
	if wind: wind.advance(dt, _arena.get_world_3d().direct_space_state, zone)
	var actors := _actors.values()
	_battle.step(_tick, dt, actors, zone, _spawn)
	var packet := Wire.snapshot(_tick, actors, wind, zone, _map_id)
	for peer: ENetPacketPeer in _actors:
		if peer.get_state() != ENetPacketPeer.STATE_CONNECTED: continue
		var target: Runner = _actors[peer]
		Wire.set_recipient(packet, target.slot, target.vitals)
		peer.send(1, packet, 0)
	_host.flush()
	return false

func _finalize() -> void:
	if _listening: _host.destroy()
