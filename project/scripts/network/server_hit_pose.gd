extends RefCounted

# One value sample of a player's hit volumes. No camera, skin, skeleton or
# collision nodes are loaded or moved during a historical query.
const Profiles = preload("res://scripts/characters/body_profiles.gd")
const Roster = preload("res://scripts/characters/roster.gd")
static var _heroes := Roster.NAMES.keys()
var owner_id: int
var life: int
var head: Vector3
var chest: Vector3
var _head_radius: float
var _body_radius: float
var _leg_radius: float
var _upper: Vector3
var _lower: Vector3
var _hip: Vector3
var _knee: Vector3
var _ankle: Vector3
var _stance: Vector3
var _center: Vector3
var headshot := false

# Head and chest trajectories in the reference template's local frame,
# sampled at normalized phases of the three asymmetric shoulder rolls.
const FORWARD_HEAD := [
	Vector3(0,1.52,-.04), Vector3(.07,1.39,-.19), Vector3(.25,.93,-.40), Vector3(.33,.56,-.39),
	Vector3(.34,.43,-.29), Vector3(.32,.37,-.11), Vector3(.29,.30,.12), Vector3(.28,.41,.15),
	Vector3(.26,.61,.03), Vector3(.19,.83,-.02), Vector3(.07,1.21,-.05), Vector3(.01,1.46,-.09), Vector3(0,1.52,-.04)]
const FORWARD_CHEST := [
	Vector3(0,1.09,0), Vector3(.01,.99,-.05), Vector3(.03,.74,-.09), Vector3(.01,.63,-.09),
	Vector3(.01,.66,-.13), Vector3(.02,.68,-.17), Vector3(.03,.46,-.20), Vector3(.03,.28,-.19),
	Vector3(.03,.29,-.15), Vector3(.04,.43,-.07), Vector3(.02,.78,-.03), Vector3(0,1.03,-.03), Vector3(0,1.09,0)]
const SIDE_HEAD := [
	Vector3(0,1.52,-.03), Vector3(.06,1.42,-.05), Vector3(.23,1.22,-.08), Vector3(.43,.97,-.08),
	Vector3(.51,.63,-.08), Vector3(.33,.37,-.08), Vector3(-.06,.31,-.08), Vector3(-.41,.44,-.08),
	Vector3(-.51,.76,-.08), Vector3(-.37,1.08,-.08), Vector3(-.18,1.33,-.08), Vector3(-.04,1.47,-.09), Vector3(0,1.52,-.04)]
const BACK_HEAD := [
	Vector3(0,1.52,-.04), Vector3(-.03,1.57,.1), Vector3(-.07,1.56,.37), Vector3(-.09,1.36,.53),
	Vector3(-.10,1.07,.47), Vector3(-.11,.89,.16), Vector3(-.11,.98,-.20), Vector3(-.11,1.27,-.37),
	Vector3(-.10,1.53,-.31), Vector3(-.09,1.66,-.14), Vector3(-.05,1.62,-.05), Vector3(-.01,1.52,-.09), Vector3(0,1.52,-.04)]

static func _sample(curve: Array, t: float) -> Vector3:
	var key := clampf(t,0.0,1.0) * 11.5
	var i := floori(key)
	return (curve[i] as Vector3).lerp(curve[i+1],key-i)

# Only a chest sample is needed to project a remote HUD bracket.
func chest_offset(state: Dictionary) -> Vector3:
	var shape := Profiles.for_hero(state.hero)
	_torso(shape, state.mode, state.yaw, state.vel, bool(state.flags & 2),
		state.roll, state.timer, state.duration)
	return chest

func _torso(shape: Dictionary, mode: String, yaw: float, velocity: Vector3,
		low: bool, roll_kind: String, roll_time: float, duration: float) -> void:
	var frame := Basis(Vector3.UP,yaw)
	var scale := float(shape.head_y)/float(Profiles.SHAPES[Profiles.YOUTH].head_y)
	var axis := Vector3.UP
	head = Vector3.UP * float(shape.head_y)
	if mode == "ROLL" and roll_time > 0.0:
		var t := clampf(1.0 - roll_time/maxf(duration,0.01),0.0,1.0)
		if roll_kind == "SIDE_L" or roll_kind == "SIDE_R":
			head = _sample(SIDE_HEAD,t)
			if roll_kind == "SIDE_L": head.x = -head.x
			chest = Vector3(head.x*.16, .68 + .405*pow(absf(2.0*t-1.0),3.5),-.02)
		elif roll_kind == "BACKFLIP":
			head = _sample(BACK_HEAD,t)
			chest = Vector3(-.03, 1.085 + .26*sin(PI*t),.065)
		else:
			head = _sample(FORWARD_HEAD,t)
			chest = _sample(FORWARD_CHEST,t)
		axis = frame * chest.direction_to(head)
		head = frame * head * scale
	elif mode == "CROUCH":
		head = frame * Vector3(.08,1.105,-.205) * scale
		axis = frame * Vector3(.13,.9,-.42).normalized()
	elif mode == "SLIDE":
		head = frame * Vector3(0,.95,-.07) * scale
		axis = frame * Vector3(-.08,.99,-.14).normalized()
	elif mode in ["RUN","SPRINT","AIR","BULLET_JUMP","AIM_GLIDE","AIR_SLIDE"]:
		var flat := Vector3(velocity.x,0.0,velocity.z)
		var lean := minf(flat.length()*0.012,0.115)
		if mode == "AIM_GLIDE": lean *= 0.5
		head += (flat.normalized()-Vector3.UP*0.32)*lean*scale
		axis = (head-Vector3.UP*float(shape.hip_y)).normalized()
	elif low:
		head.y = ParkourMovement.CROUCH_HEIGHT - float(shape.head_radius)
	chest = head - axis * (float(shape.head_y)-float(shape.body_y))

func capture(actor) -> void:
	owner_id = actor.get_instance_id()
	life = actor.life
	var shape := Profiles.for_hero(_heroes[actor.profile[3]])
	_build(shape, actor.position, actor.velocity, actor.motor, actor.view)

# Cosmetic ray depth on the client. Never create a client damage target.
func sample_display(actor: PlayerController) -> void:
	_build(Profiles.for_hero(actor.config.hero), actor.global_position, actor.velocity, actor.movement, actor.cam_rig)

func _build(shape: Dictionary, pos: Vector3, velocity: Vector3, motor: ParkourMovement, view: PlayerCameraRig) -> void:
	_head_radius = shape.head_radius
	_body_radius = shape.body_radius
	_leg_radius = shape.leg_radius
	var low := motor.current_height < ParkourMovement.STAND_HEIGHT or motor.crouching
	var forward := view.get_horizontal_forward()
	_torso(shape,motor.locomotion,view.yaw,velocity,low,
		motor.roll_kind,motor.roll_timer,motor.roll_active_duration)
	head += pos
	chest += pos
	var axis := chest.direction_to(head)
	var half_segment := axis * (0.5 * float(shape.body_height) - _body_radius)
	_upper = chest + half_segment
	_lower = chest - half_segment
	_hip = head - axis * (float(shape.head_y)-float(shape.hip_y))
	_stance = view.get_horizontal_right() * float(shape.stance_spread)
	_ankle = pos + Vector3.UP * _leg_radius
	var slide := motor.locomotion == "SLIDE"
	if slide: _ankle += forward * 0.65
	_knee = _hip.lerp(_ankle, 0.5)
	if low:
		_knee += Vector3.UP * 0.11 + forward * (0.08 if slide else 0.32)
	_center = pos + Vector3.UP * (float(shape.height) * 0.5)

# Distance along a unit ray. Compute the shortest vector in 3D first to
# avoid cancellation between two squared distances on long sniper shots.
static func _sphere(origin: Vector3, dir: Vector3, p: Vector3, r: float) -> float:
	var offset := p - origin
	var projected := offset.dot(dir)
	var remaining := r*r - (offset - dir*projected).length_squared()
	if remaining < 0.0: return INF
	var half_chord := sqrt(remaining)
	if projected < -half_chord: return INF
	return maxf(0.0, projected - half_chord)

static func _capsule(origin: Vector3, dir: Vector3, a: Vector3, b: Vector3, r: float) -> float:
	var axis := b - a
	var length := axis.length()
	if length < 0.00001: return _sphere(origin, dir, a, r)
	axis /= length
	var offset := origin - a
	var height := offset.dot(axis)
	var along := dir.dot(axis)
	var radial := offset - axis * height
	var travel := dir - axis * along
	var denominator := travel.length_squared()
	if denominator > 1e-10:
		var mid := -radial.dot(travel) / denominator
		var chord_sq := r*r - (radial + travel*mid).length_squared()
		if chord_sq < 0.0: return INF
		var t := maxf(0.0, mid - sqrt(chord_sq / denominator))
		var y := height + along*t
		if y < 0.0: return _sphere(origin, dir, a, r)
		if y > length: return _sphere(origin, dir, b, r)
		return t if mid >= 0.0 or radial.length_squared() <= r*r else INF
	if radial.length_squared() > r*r: return INF
	if height >= 0.0 and height <= length: return 0.0
	return _sphere(origin, dir, a if height < 0.0 else b, r)

func intersect(origin: Vector3, dir: Vector3, limit: float) -> float:
	# All supported stances and all three templates fit this broad phase.
	if _sphere(origin, dir, _center, 1.15) >= limit: return INF
	var skull := _sphere(origin, dir, head, _head_radius)
	var torso := _capsule(origin, dir, _lower, _upper, _body_radius)
	var leg := INF
	for side in 2:
		var shift := _stance if side else -_stance
		leg = minf(leg, _capsule(origin-shift, dir, _hip, _knee, _leg_radius))
		leg = minf(leg, _capsule(origin-shift, dir, _knee, _ankle, _leg_radius))
	headshot = skull < minf(torso, leg)
	return minf(skull, minf(torso, leg))
