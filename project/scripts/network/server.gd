extends SceneTree

# godot --headless --audio-driver Dummy --path project --script res://scripts/network/server.gd
const Wire = preload("res://scripts/network/room_protocol.gd")
const Solids = preload("res://scripts/world/maps/city_solids.gd")
const Runner = preload("res://scripts/network/server_runner.gd")
const Wind = preload("res://scripts/world/wind_chant.gd")
const Zone = preload("res://scripts/world/safe_zone.gd")
const Battle = preload("res://scripts/network/server_match.gd")
var _battle: Battle
var wind: Wind
var zone: Zone
var _host := ENetConnection.new()
var _city := Node3D.new()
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
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="): port = arg.trim_prefix("--port=").to_int()
		if arg.begins_with("--bind="): address = arg.trim_prefix("--bind=")
	root.add_child(_city)
	_city.add_child(_silent)
	if port < 1 or port > 65535 or not address.is_valid_ip_address():
		push_error("Expected --bind=IP --port=1..65535")
		quit(2)
		return
	if not Solids.build_server(_city):
		push_error("Missing city collision mesh")
		quit(3)
		return
	if _host.create_host_bound(address, port, Wire.CAPACITY, 2) != OK:
		push_error("Cannot bind UDP %s:%d" % [address,port])
		quit(4)
		return
	_listening = true
	print("WARGAME ready UDP %s:%d | %d Hz | %d players" % [address, port, Wire.RATE, Wire.CAPACITY])

func _spawn(actor: Runner) -> Vector3:
	var occupied: Array[Vector3] = []
	for other in _actors.values():
		if other != actor: occupied.append(other.position)
	return zone.spawn(_city.get_world_3d().direct_space_state, occupied)

func _drop(peer: ENetPacketPeer) -> void:
	_seen.erase(peer)
	if _actors.has(peer):
		var actor: Runner = _actors[peer]
		_battle.remove(actor.slot)
		_actors.erase(peer)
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
		if not Wire.valid_hello(b) or _actors.size() >= Wire.CAPACITY:
			_seen.erase(peer)
			peer.peer_disconnect_now(0)
			return
		var actor := Runner.new()
		_city.add_child(actor)
		_id = _id%65535+1
		while _actors.values().any(func(a): return a.slot == _id):
			_id = _id%65535+1
		if _actors.is_empty():
			wind = Wind.new()
			zone = Zone.new()
			_battle = Battle.new()
			_battle.broadcast.connect(_broadcast)
		actor.setup(_id, b, _spawn(actor), _silent)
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
	zone.advance(dt)
	wind.advance(dt, _city.get_world_3d().direct_space_state, zone)
	var actors := _actors.values()
	_battle.step(_tick, dt, actors, zone, _spawn)
	var packet := Wire.snapshot(_tick, actors, wind, zone)
	for peer: ENetPacketPeer in _actors:
		if peer.get_state() != ENetPacketPeer.STATE_CONNECTED: continue
		var target: Runner = _actors[peer]
		Wire.set_recipient(packet, target.slot, target.vitals)
		peer.send(1, packet, 0)
	_host.flush()
	return false

func _finalize() -> void:
	if _listening: _host.destroy()
