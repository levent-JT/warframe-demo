extends SceneTree

# godot --headless --audio-driver Dummy --path project --script res://scripts/network/server.gd
const Wire = preload("res://scripts/network/room_protocol.gd")
const Solids = preload("res://scripts/world/maps/city_solids.gd")
const Runner = preload("res://scripts/network/server_runner.gd")
const Wind = preload("res://scripts/world/wind_chant.gd")
var wind: Wind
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

func _spawn() -> Vector3:
	# Three rows on the level road inside the gate, clear of bridge parapets.
	var best := Vector3.ZERO
	var clearance := -1.0
	for i in Wire.CAPACITY:
		var point := Vector3([-1.2, 1.2, -2.7, 2.7][i%4], 0.05, 101.0+floori(i/4.0)*2.0)
		var nearest := INF
		for a in _actors.values():
			nearest = minf(nearest, a.position.distance_squared_to(point))
		if nearest >= 1.44: return point
		if nearest > clearance:
			best = point
			clearance = nearest
	return best

func _drop(peer: ENetPacketPeer) -> void:
	_seen.erase(peer)
	if _actors.has(peer):
		var actor: Runner = _actors[peer]
		_actors.erase(peer)
		if _actors.is_empty(): wind = null
		print("Left ", actor.slot, " | players ", _actors.size())
		actor.queue_free()

func _receive(peer: ENetPacketPeer, channel: int, b: PackedByteArray) -> void:
	if not _seen.has(peer): return
	if _actors.has(peer):
		if channel == 1 and _actors[peer].receive(b):
			_seen[peer] = _tick
	elif channel == 0 and Wire.valid_hello(b) and _actors.size() < Wire.CAPACITY:
		var actor := Runner.new()
		_city.add_child(actor)
		_id = _id%65535+1
		while _actors.values().any(func(a): return a.slot == _id):
			_id = _id%65535+1
		actor.setup(_id, b, _spawn(), _silent)
		if not wind: wind = Wind.new()
		actor.motor.wind = wind
		_actors[peer] = actor
		_seen[peer] = _tick
		print("Joined ", _id, " | players ", _actors.size())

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
	wind.advance(dt, _city.get_world_3d().direct_space_state)
	for actor in _actors.values():
		actor.simulate(dt)
	var packet := Wire.snapshot(_tick, _actors.values(), wind)
	for peer in _actors:
		packet.encode_u16(4, _actors[peer].slot)
		peer.send(1, packet, 0)
	_host.flush()
	return false

func _finalize() -> void:
	if _listening: _host.destroy()
