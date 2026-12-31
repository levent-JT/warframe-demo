extends RefCounted

# One instance per equipped model. The local hand frame and moving geometry
# sample the same combat clock, even when a skin is changed mid-reload.
const Hardware = preload("res://scripts/weapons/geometry/reload_hardware.gd")
const RETURN_TIME := .135
const HINGE := Vector3(0,.066,-.044)
const PORT := Vector3(-.027,.065,-.030)
const SOCKET := Vector3(-.042,.059,-.021)

var rear := Vector3.ZERO
var rear_pitch := 0.0
var index_fit := Vector2.ZERO
var stock_depth := .455
var support_slide := .024
var front := Vector3.ZERO
var axis := Basis.IDENTITY
var release := 0.0
var tilt := Vector3.ZERO
var offset := Vector3.ZERO
var weight := 0.0

var _profile: String
var _rest: Vector3
var _hold := Basis(Vector3.BACK, 1.12)
var _barrels: Node3D
var _round: Node3D
var _second: Node3D
var _chambers: Array[Node3D] = []
var _cell: Node3D
var _recover := 0.0
var _return_arc := 0.0

func setup(profile: String, model: Node3D, finish: Material) -> bool:
	_profile = profile
	match profile:
		"break":
			_barrels = model.get_node_or_null("BarrelPair")
			if not _barrels:
				return false
			_round = Hardware.mount(model, &"UpperShell", finish)
			_second = Hardware.mount(model, &"LowerShell", finish)
			for i in 2:
				var chamber := Hardware.mount(_barrels, &"Bore%d" % i, finish, &"Chamber")
				chamber.position = Vector3(0,.0995-i*.027,.0336)
				_chambers.append(chamber)
			_rest = Vector3(-.006,.061,-.167)
			rear = Vector3(.002,.017,.132)
			rear_pitch = -.26
			index_fit = Vector2(.015,.06)
		"side_feed":
			var port := Hardware.mount(model, &"FeedPort", finish, &"FeedPort")
			port.position = PORT
			port.show()
			_round = Hardware.mount(model, &"LoadingShell", finish)
			_rest = Vector3(-.008,.048,-.232)
			rear = Vector3(.002,.002,.108)
			rear_pitch = -.13
			index_fit = Vector2(.15,.08)
			stock_depth = .574
			support_slide = .076
		"cell":
			_cell = Hardware.mount(model, &"PowerCell", finish, &"PowerCell")
			_rest = Vector3(-.005,.043,-.206)
			rear = Vector3(.000,-.019,.120)
			rear_pitch = -.05
			index_fit = Vector2(.06,.27)
			stock_depth = .529
			support_slide = .041
		_:
			return false
	reset()
	return true

func reset() -> void:
	_recover = 0.0
	_return_arc = 0.0
	weight = 0.0
	offset = Vector3.ZERO
	tilt = Vector3.ZERO
	front = _rest
	axis = _hold
	release = 0.0
	if _round: _round.hide()
	if _second: _second.hide()
	if _barrels: _barrels.transform = Transform3D.IDENTITY
	for chamber in _chambers: chamber.hide()
	if _cell:
		_cell.position = SOCKET
		_cell.show()

func sample(player: PlayerController, dt: float) -> void:
	var left := player.reload_timer
	if left <= 0.0:
		if _recover > 0.0:
			_return_to_grip(dt)
		return
	var elapsed := player.reload_duration - left
	var t := elapsed / player.reload_duration
	_recover = RETURN_TIME
	match _profile:
		"break":
			_break_open(t, player.get_current_max_ammo() - player.get_current_ammo())
		"side_feed":
			var stats := WeaponSpecs.get_gun_stats(player.selected_gun)
			_side_feed(elapsed, left, stats.reload_start, stats.shell_time)
		"cell":
			_exchange(t)
	_return_arc = smoothstep(.05,.19,front.distance_to(_rest))

# The cancel affects only the rig. Conceal loose rounds immediately and
# bring the hand back around the magazine without delaying the next shot.
func _return_to_grip(dt: float) -> void:
	if _round: _round.hide()
	if _second: _second.hide()
	var before := 1.0 - pow(_recover/RETURN_TIME, 2)
	var remain := maxf(0.0, _recover - dt)
	var a := 1.0 - pow(remain / _recover, 2)
	_recover = remain
	weight *= 1.0 - a
	tilt *= 1.0 - a
	offset *= 1.0 - a
	release *= 1.0 - a
	axis = axis.slerp(_hold, a)
	if _barrels:
		_set_angle(_barrels.rotation.x * (1.0 - a))
	if _cell:
		_cell.show()
		_cell.position = _cell.position.lerp(SOCKET, a)
	# Apply the incremental change of an outward arc under the same
	# easing as the hand. Fast cancellation still clears the receiver.
	var lift := .055 * _return_arc
	var progress := 1.0 - pow(remain/RETURN_TIME, 2)
	front = front.lerp(_rest, a)
	front.x -= lift * (sin(PI*progress) - (1.-a)*sin(PI*before))
	if remain == 0.0: reset()

func eject_frame(index: int) -> Transform3D:
	if index < 0 or index >= _chambers.size():
		return Transform3D.IDENTITY
	return _barrels.transform * _chambers[index].transform

func _set_angle(angle: float) -> void:
	var turn := Basis(Vector3.RIGHT, angle)
	_barrels.transform = Transform3D(turn, HINGE - turn * HINGE)

func _break_open(t: float, missing: int) -> void:
	weight = smoothstep(0.,.19,t) - smoothstep(.73,1.,t)
	var open := smoothstep(.055,.24,t) - smoothstep(.745,.91,t)
	_set_angle(-.88 * open)
	for i in _chambers.size():
		_chambers[i].visible = i < missing and t >= .22 and t < .615
	var pull := smoothstep(.16,.365,t)
	var align := smoothstep(.35,.49,t)
	var seat := smoothstep(.49,.615,t)
	var back := smoothstep(.605,.78,t)
	var reach := pull - back
	var barrel := _barrels.transform
	var into := barrel * Vector3(0,.0995,.001 + .093*(1.-seat))
	var pickup := Vector3(-.134,.089,.105)
	var round_pos := pickup.lerp(into,align)
	var round_axis := Basis.IDENTITY.slerp(barrel.basis,align)
	_round.transform = Transform3D(round_axis,round_pos)
	_second.transform = _round.transform.translated_local(Vector3(0,-.027,0))
	_round.visible = t >= .345 and t < .615 and missing > 0
	_second.visible = _round.visible and missing > 1
	var palm := round_pos + round_axis * Vector3(-.008,-.008,.013)
	front = (barrel * _rest).lerp(palm,reach)
	front.x -= .093*sin(PI*reach)
	axis = (barrel.basis*_hold).slerp(Basis.from_euler(Vector3(-.15,-.82,.12)),reach)
	release = .57*sin(PI*reach) + .13*reach + .19*seat*reach
	var click := sin(PI*smoothstep(.79,.94,t))
	tilt = Vector3(.075,.41,-.50)*weight + Vector3(.044*click,0,.05*seat*weight)
	offset = Vector3(.062,.035,-.067)*weight + Vector3(0,.01*click,0)

func _side_feed(elapsed: float, left: float, prep: float, interval: float) -> void:
	var phase := fposmod(maxf(0.,elapsed-prep),interval)/interval
	# Leave time for the palm to clear the port on the last round.
	var last := left <= interval + 1e-6
	if last:
		phase = clampf(1.0-left/interval,0.,1.)
	var seated := .59 if last else .76
	var push := smoothstep(.025,seated-.055,phase)
	var withdraw := 0.0 if last else smoothstep(seated,1.,phase)
	var feed := push - withdraw
	weight = smoothstep(0.,.34,elapsed)*smoothstep(-.046,.15,left)
	var reach := smoothstep(.035,.43,elapsed)*smoothstep(-.092,.123,left)
	var pickup := PORT + Vector3(-.062,-.066,.026)
	var destination := PORT + Vector3(-.005,0,0)
	var shell := pickup.lerp(destination,push)
	shell.y += .018*sin(PI*push)
	_round.position = shell
	_round.rotation.x = -.28*(1.-push)
	_round.visible = elapsed >= prep and phase < seated
	var palm := shell.lerp(pickup,withdraw) + Vector3(-.009,-.009,.015)
	palm.x -= .023*sin(PI*withdraw)
	front = _rest.lerp(palm,reach)
	front.x -= .059*sin(PI*reach)
	axis = _hold.slerp(Basis.from_euler(Vector3(-.02,-.52,.68)),reach)
	release = .52*sin(PI*reach) + reach*(.13+.26*sin(PI*withdraw))
	tilt = Vector3(.105+.018*feed,.37,-.66)*weight
	offset = Vector3(.045,.076+.005*feed,-.067)*weight

func _exchange(t: float) -> void:
	weight = smoothstep(0.,.17,t) - smoothstep(.69,1.,t)
	var reach := smoothstep(.015,.17,t) - smoothstep(.67,.89,t)
	var out := smoothstep(.17,.26,t) - smoothstep(.52,.635,t)
	var drop := smoothstep(.245,.355,t) - smoothstep(.38,.525,t)
	_cell.position = SOCKET + Vector3(-.069*out,-.176*drop,.033*drop)
	_cell.visible = drop < .99
	var palm := _cell.position + Vector3(-.012,-.004,.02)
	front = _rest.lerp(palm,reach)
	front.x -= .078*sin(PI*reach)
	axis = _hold.slerp(Basis.from_euler(Vector3(.08,-.45,.39)),reach)
	release = .60*sin(PI*reach) + reach*.07
	var lock := sin(PI*smoothstep(.61,.69,t))
	tilt = Vector3(.09,.41,-.47)*weight + Vector3(.024,0,.049)*lock
	offset = Vector3(.059,.06,-.079)*weight + Vector3(.009,0,0)*lock
