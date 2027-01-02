extends Node3D

signal joined(spawn: Vector3)
signal closed(reason: String)
signal population(size: int)

const WindScene = preload("res://scripts/world/wind_scene.gd")
const Zone = preload("res://scripts/world/safe_zone.gd")
var wind: WindScene.Chant
var zone: Zone
var map_id := 0
var capacity := 0
var spawn_yaw := 0.0
var vitals := Zone.HealthShield.new()
var respawn_flash := 0.0
var _weather: WindScene
const Wire = preload("res://scripts/network/room_protocol.gd")
const Prediction = preload("res://scripts/network/prediction.gd")
const Remote = preload("res://scripts/network/remote_runner.gd")
var duel := preload("res://scripts/network/client_match.gd").new()
var active := false
var remotes := {}
var _profiles := {}
var _host := ENetConnection.new()
var _peer: ENetPacketPeer
var _hello: PackedByteArray
var _player: PlayerController
var _prediction: Prediction
var _last_receive := 0
var _tick := 0
var _cursor := 0.0
var _slot := 0
var _open := false

func begin(player: PlayerController, address: String, port: int, loadout: Dictionary) -> void:
	process_physics_priority = 10
	_player = player
	_hello = Wire.hello(loadout.hero, loadout.primary, loadout.mobility, loadout)
	if not address.is_valid_ip_address() or port < 1 or port > 65535 or not Wire.valid_hello(_hello):
		close("请检查服务器 IP、端口和当前配装")
		return
	if _host.create_host(1, 2) != OK:
		close("无法创建本地网络连接")
		return
	_open = true
	_peer = _host.connect_to_host(address, port, 2)
	_last_receive = Time.get_ticks_msec()
	if not _peer: close("无法连接这个地址")

func close(reason := "") -> void:
	_shutdown()
	closed.emit(reason)

func _exit_tree() -> void:
	_shutdown()

func _shutdown() -> void:
	duel.stop()
	if _prediction and is_instance_valid(_player):
		_prediction.stop()
		_player.online_match = false
	if is_instance_valid(_weather):
		_weather.detach()
		_weather = null
	_prediction = null
	_profiles.clear()
	active = false
	if _open:
		if _peer and _peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
			_peer.peer_disconnect_now(0)
		_host.destroy()
		_open = false
	set_physics_process(false)

func _appearance(b: PackedByteArray) -> void:
	var profile := Wire.read_appearance(b)
	if profile.is_empty(): return
	var id := int(profile.slot)
	if profile.get("left", false):
		_profiles.erase(id)
		duel.forget(id)
		return
	if id == _slot or _profiles.has(id) or _profiles.size() >= Wire.CAPACITY: return
	# The reliable message may arrive on either side of the first snapshot.
	_profiles[id] = profile
	if remotes.has(id):
		remotes[id].apply_appearance(profile)

func _accept(b: PackedByteArray) -> void:
	var states := Wire.states(b)
	if states.is_empty(): return
	var id := b.decode_u16(4)
	var tick := b.decode_u32(0)
	if tick <= _tick or not states.has(id) or (_slot and _slot != id): return
	var arena := Wire.snapshot_map(b)
	if active and arena != map_id: return
	var local: Dictionary = states[id]
	var init_city := not active and arena == Wire.CITY
	var next_zone := Zone.new() if init_city else zone
	var next_wind := WindScene.Chant.new() if init_city else wind
	if not Wire.sync_world(b, next_zone, next_wind, vitals, local.mobility): return
	_tick = tick
	states.erase(id)
	var changed := not active or remotes.size() != states.size()
	if not active:
		_slot = id
		map_id = arena
		capacity = Wire.capacity_for(map_id)
		zone = next_zone
		wind = next_wind
		spawn_yaw = zone.facing_from(local.pos) if zone else local.yaw
		active = true
		_player.online_match = true
		_cursor = tick - 2.0
		joined.emit(local.pos)
		if not _open: return
		duel.setup(_player,id)
		if wind:
			_weather = WindScene.new()
			add_child(_weather)
			_weather.setup(_player, wind, true)
		_prediction = Prediction.new()
		_prediction.start(_player, local.life)
	elif _prediction.life != local.life:
		_prediction.respawn(local, map_id == Wire.DUEL)
		respawn_flash = 2.0 if local.life & Wire.POISON_RESPAWN else 0.0
	_prediction.reconcile(local)
	for key in remotes.keys():
		if not states.has(key):
			duel.forget(key)
			remotes[key].queue_free()
			remotes.erase(key)
	for key in states:
		if not remotes.has(key):
			var other := Remote.new()
			add_child(other)
			other.configure(states[key], _player, _profiles.get(key, {}))
			# The remote rig only samples the shared storm for cloth motion.
			other.movement.wind = wind
			remotes[key] = other
		remotes[key].push(tick, states[key])
	duel.snapshot(local,states,tick,remotes)
	if changed: population.emit(1 + remotes.size())
	_last_receive = Time.get_ticks_msec()

func _physics_process(dt: float) -> void:
	if not _open: return
	respawn_flash = maxf(0.0, respawn_flash - dt)
	if active: duel.advance(dt)
	for i in 64:
		var event := _host.service(0)
		match event[0]:
			ENetConnection.EVENT_NONE: break
			ENetConnection.EVENT_CONNECT:
				_peer.send(0, _hello, ENetPacketPeer.FLAG_RELIABLE)
				_host.flush()
			ENetConnection.EVENT_RECEIVE:
				var packet := _peer.get_packet()
				if event[3] == 0:
					if packet.size() >= 2 and packet.decode_u16(0) == 0:
						duel.receive(packet,_tick,remotes)
					else:
						_appearance(packet)
				elif event[3] == 1:
					_accept(packet)
			_:
				_peer = null
				if event[0] == ENetConnection.EVENT_DISCONNECT and event[2] == Wire.DISCONNECT_FULL:
					close("房间已满，请稍后再试")
				else:
					close("连接已断开，请检查地址、版本或房间人数")
				return
	if Time.get_ticks_msec()-_last_receive > 6000:
		close("连接超时，请检查服务器是否运行及 UDP 端口是否放行")
		return
	if not active: return
	_prediction.correct(dt)
	var cmd := _prediction.sample(_tick)
	if not cmd.is_empty():
		_peer.send(1, cmd, 0)
		_host.flush()
	if _tick - _cursor > 8.0: _cursor = _tick - 2.0
	var rate := clampf(1.0 + (_tick - _cursor - 2.0)*0.08, 0.85, 1.15)
	_cursor = minf(_tick, _cursor + dt*Wire.RATE*rate)
	for other in remotes.values():
		other.present(_cursor, dt)
