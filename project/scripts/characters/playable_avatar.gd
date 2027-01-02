extends Node3D

const Layout = preload("res://scripts/characters/avatar_layout.gd")
const Fabric = preload("res://scripts/characters/fabric_motion.gd")
const Stride = preload("res://scripts/characters/ground_stride.gd")
const GripFit = preload("res://scripts/characters/rig/avatar_grip_fit.gd")
const Plan = preload("res://scripts/characters/body_plan.gd")
const Roster = preload("res://scripts/characters/roster.gd")
const Materials = preload("res://scripts/characters/avatar_material_library.gd")
const Skins = preload("res://scripts/characters/character_skins.gd")
const ShaderDriver = preload("res://scripts/characters/avatar_shader_driver.gd")
const IDS := Roster.NAMES
var profile: Layout
var cloth := Fabric.new()
var obstacles := preload("res://scripts/characters/garment_obstacles.gd").new()
var _shader_driver := ShaderDriver.new()
var skin_rig := Skeleton3D.new()
var model := MeshInstance3D.new()
var body: Array[Transform3D] = []
var skin_pose: Array[Transform3D] = []
var _source: Array[Transform3D] = []
var _face: Array[ShaderMaterial] = []
var _acting: Array[ShaderMaterial] = []
var listen := 0.0
var focus_target := 0.0
var _id := ""
var _character: Dictionary = Skins.DEFAULT
var _fine := false
var _leg_scale := 1.0
var _roll_balance := 0.0
var _hand_scale := 1.0
var _grip_fit := GripFit.new()
var _flex := 1.0
var grip_release := -1.0
var reload_weight := 0.
var wall_brace := 0.
var free_arm := 0.
var slam_plant := -1.
var sprint_curl := 0.0
var _fired_weapon := ""
var _trigger_age := 1.
var _trigger_pressure := 0.
var ground := 0.0
var turn_load := Vector2.ZERO
var slide_load := 0.
var floor_up := Vector3.UP
var _soles: Array[PackedVector3Array] = []
var _crown := PackedVector3Array()
var _support := 0.0
var blink: float:
	get: return _shader_driver.blink
	set(v): _shader_driver.blink = v

func build(id: String,detail: bool,character_id: String = "default") -> void:
	_id = id
	_character = Skins.get_skin(id, character_id)
	profile = Layout.new(id)
	cloth.setup(profile)
	_leg_scale = (profile.lengths.x+profile.lengths.y)/(Plan.THIGH+Plan.CALF)
	_hand_scale = profile.arm_scale
	# The driver pivots around the feet when standing. During inversion,
	# balance the rotation around the trunk so long legs and raised heels
	# do not carry the whole silhouette off the shoulder arc.
	var hip := (Stride.REST_HIPS.y - Plan.ANKLE) * _leg_scale + profile.lengths.z
	var torso := (profile.pivots[2].y-profile.pivots[0].y)*profile.scale + 0.11
	var share := 0.59 if profile.small else 0.61
	_roll_balance = clampf(hip - share * (hip + torso), -0.032, 0.044)
	add_child(skin_rig)
	var bindings := Skin.new()
	for i in profile.names.size():
		skin_rig.add_bone(profile.names[i])
		# A palette of independent model-to-pose matrices, all in the
		# runner's local frame. No inherited scale on the weapon or camera.
		bindings.add_bind(i,Transform3D.IDENTITY)
		skin_pose.append(Transform3D.IDENTITY)
		if i<15:
			body.append(Transform3D.IDENTITY)
			_source.append(Transform3D.IDENTITY)
	set_detail(detail)
	model.layers |= 4
	model.skin = bindings
	model.custom_aabb = AABB(Vector3(-1.7,-0.6,-1.7),Vector3(3.4,3.5,3.4))
	skin_rig.add_child(model)
	model.skeleton = NodePath("..")
	if _character.id == "default":
		Materials.apply(model,id,profile.small,_acting,_face,obstacles)

func set_detail(detail: bool) -> void:
	if model.mesh and detail==_fine: return
	_fine = detail
	# Contact correction always reads the hero's own authored support points.
	var base := load(Skins.model_path(_id, _fine, Skins.DEFAULT)) as ArrayMesh
	if _character.has("meshes"):
		model.mesh = _character.meshes["detail" if _fine else "play"]
	elif _character.has("models"):
		model.mesh = load(Skins.model_path(_id, _fine, _character))
	else:
		model.mesh = base
	_soles.clear()
	if base:
		for side in 2: _soles.append(base.get_meta("boot_support_%d"%side,PackedVector3Array()))
		_crown = base.get_meta("head_support",PackedVector3Array())
	else:
		_crown = PackedVector3Array()

func _joint(i: int,point: Vector3) -> void:
	var axis := _source[i].basis
	body[i] = Transform3D(axis,point)
	var scale_factor := profile.scale*profile.head_scale if i==2 else profile.scale
	var basis_map := (axis*profile.rest_axis[i]).scaled(Vector3.ONE*scale_factor)
	skin_pose[i] = Transform3D(basis_map,point-basis_map*profile.pivots[i])

func _shoe_lift(side: int,axis: Basis,foot: Vector3) -> Vector3:
	if side >= _soles.size(): return Vector3.ZERO
	var trailing := side == 1 and slide_load > 0.
	# A pointed boot can still reach the floor with a high ankle during a slide.
	if floor_up.dot(foot)>ground+.235 and not trailing: return Vector3.ZERO
	var i := 5+side*6
	var up := (axis*profile.rest_axis[i]).transposed()*floor_up*profile.scale
	var offset := ground+.0013-floor_up.dot(foot)+up.dot(profile.pivots[i])
	var depth := -INF
	for point in _soles[side]:
		depth = maxf(depth,offset-up.dot(point))
	# A slide pivots on the trailing toe. Fit its own boot profile before
	# the leg solve, leaving the leading heel free to lift through the turn.
	if depth < 0.0:
		if trailing and depth > -.16:
			var contact := slide_load*(1.-smoothstep(.104,.16,-depth))
			return floor_up*depth*contact
		if turn_load[side] <= 0.0 or depth <= -0.035:
			return Vector3.ZERO
		depth = maxf(depth, -0.012) * turn_load[side] * (1.0 - smoothstep(0.014, 0.035, -depth))
	# On a steep turn the outside edge of the sole can reach the plane
	# before the ankle. Retain the flat-ground limit on level surfaces.
	var lift_limit := minf(0.046, 0.031 + 0.08 * (1.0 - floor_up.y))
	return floor_up * minf(depth, lift_limit)

# The motion rig's stock anchor sits inside the grip. The skinned wrist
# rests behind and to the right of it, with room for the palm and thumb.
func grip_point(handle: Vector3,gun_id: String) -> Vector3:
	if WeaponSpecs.is_melee(gun_id): return handle
	if WeaponSpecs.is_bow(gun_id): return handle-Vector3(.009,0,.072)+GripFit.BOW_PALM/_hand_scale
	var socket := Vector3(.025,-.002,.047) if profile.small else Vector3(.038,-.003,.063)
	if gun_id not in WeaponSpecs.GUN_SPECS:
		socket.z += .007
		socket.y -= .006
	return handle-Vector3(.009,0,.072)+socket/_hand_scale

func trigger(id: String) -> void:
	_trigger_age = 0.
	_fired_weapon = id

func follow(driver: Skeleton3D,gun: MeshInstance3D,handle: Vector3,dt: float,velocity: Vector3,yaw: float,gun_id: String,flex = null) -> void:
	for i in 15:
		_source[i] = driver.get_bone_global_pose(i)
	var pelvis := _source[0].origin
	pelvis = (pelvis-Vector3.UP*Plan.ANKLE)*_leg_scale+Vector3.UP*profile.lengths.z
	var up := _source[1].basis.y
	var inverted := smoothstep(-0.42,0.70,-up.y)
	pelvis += (up - Vector3.UP) * (_roll_balance * inverted)
	_joint(0,pelvis)
	var spine_factor := (profile.pivots[1].y-profile.pivots[0].y)*profile.scale/Plan.SPINE
	_joint(1,pelvis+(_source[1].origin-_source[0].origin)*spine_factor)
	_joint(2,skin_pose[1]*profile.pivots[2])
	# A lowered rifle needs clearance around the wider skirt, especially
	# on the shorter build. Move the two grip points together, prior to IK.
	var local_grip := _source[1].basis.inverse()*(_source[14].origin-_source[12].origin)
	var low := smoothstep(0.135,0.346,-local_grip.y)
	var offset := Vector3(0.108,0.092,-0.060) if profile.small else Vector3(0.071,0.059,-0.042)
	var carry := body[1].basis*offset*low
	var socket := grip_point(handle,gun_id)
	var gun_axis := gun.basis.orthonormalized()
	var wrist_offset := _grip_fit.wrist_offset((socket-handle)*_hand_scale,gun_axis,dt)
	# During a handoff the bow moves past the released palm. Its origin
	# no longer indicates which hand is holding the riser.
	var bow := WeaponSpecs.is_bow(gun_id)
	var shared := Vector3.ZERO
	var grip_z := 0.
	if WeaponSpecs.is_melee_weapon(gun_id):
		var spec := WeaponSpecs.get_melee_stats(gun_id)
		grip_z = float(spec.get("support_z",0.))
	var support := 1.0 if bow else 1.0-smoothstep(0.23,0.53,_source[8].origin.distance_to(gun.position + gun_axis.z*grip_z))
	var anchor := skin_pose[1]*profile.pivots[12]
	var right := anchor + (_source[14].origin-_source[12].origin)*_hand_scale + carry + wrist_offset
	# A zero weight releases downward pressure while keeping the tip
	# above the floor. Negative means the landing has ended or was cancelled.
	if slam_plant>=0. and not flex and WeaponSpecs.is_melee_weapon(gun_id):
		var tip := WeaponSpecs.get_melee_tip_offset(gun_id)-socket
		var adjusted := GripFit.plant(gun_axis,right,tip*_hand_scale,Plane(floor_up,ground+.035),slam_plant)
		var delta := adjusted*gun_axis.inverse()
		if grip_z!=0.: _source[8].basis = delta*_source[8].basis
		_source[14].basis = delta*_source[14].basis
		gun_axis = adjusted
		gun.basis = adjusted
	if grip_z!=0.:
		var front := skin_pose[1]*profile.pivots[6]
		var reach := profile.arm_lengths.x+profile.arm_lengths.y-.03
		var off := _source[8].basis*Vector3(-.009,0,.072)
		var span := (gun_axis*(Vector3(0,0,grip_z)-socket)+off)*_hand_scale
		var held := support*(1.-wall_brace)*(1.-free_arm)
		right = right.lerp(GripFit.shared_grip(right,span,front,anchor,reach),held)
		shared = right+span
	for side in 2:
		var i := 3+side*6
		var leg := skin_pose[0]*profile.pivots[i]
		var knee := leg-_source[i].basis.y*profile.lengths.x
		var foot := knee-_source[i+1].basis.y*profile.lengths.y
		# Different femur/tibia ratios must not push a planted foot underground.
		var height := (_source[i+2].origin.y-Plan.ANKLE)*_leg_scale+profile.lengths.z
		var delta := clampf(height-foot.y,-0.045,0.045)*(1.0-smoothstep(0.12,0.32,height))
		delta += (0.006 if profile.small else 0.003)*(1.0-smoothstep(0.12,0.26,height))
		foot.y += delta
		# Keep the horizontal distance travelled by the planted boot in
		# world metres. Simply scaling the stride causes skating on short legs.
		var target := _source[i+2].origin
		var stretch := Vector3(target.x-foot.x,0,target.z-foot.z)
		# The ankle can pass below the capsule during a launch. Measure
		# proximity to the actual support plane before locking the stride.
		var sole_gap := floor_up.dot(target) - ground
		# On inclines the trailing foot can stay at full reach as the
		# pelvis descends. Start releasing long offsets after toe-off.
		var extension := smoothstep(0.028, 0.092, stretch.length())
		var plant := 1.0 - smoothstep(0.108, 0.259, sole_gap)
		plant *= smoothstep(0.42,0.74,_source[0].origin.y)
		var release := smoothstep(0.102, 0.196, sole_gap) * smoothstep(0.0, 0.055, 1.0 - floor_up.y)
		foot += stretch.limit_length(0.116) * plant * (1.0 - 0.38 * extension * release)
		foot += _shoe_lift(side,_source[i+2].basis,foot)
		# Analytical 2-bone leg IK re-solve preserves exact femur & tibia lengths
		# across floor lifts and stride anchoring (zero knee shear or bone stretch!).
		var leg_a := profile.lengths.x
		var leg_b := profile.lengths.y
		var leg_dir := leg.direction_to(foot)
		if leg_dir.is_zero_approx(): leg_dir = Vector3.DOWN
		var leg_limit := leg_a + leg_b - 0.001
		# Matching a full-size planted step on shorter legs can straighten
		# the knee abruptly. Start easing earlier as the stride is extended.
		var leg_soften := 0.014 * _leg_scale + 0.038 * plant * extension
		var leg_len := maxf(absf(leg_a - leg_b) + 0.02, leg.distance_to(foot))
		if leg_len > leg_limit - leg_soften:
			leg_len = leg_limit - leg_soften * exp((leg_limit - leg_soften - leg_len) / leg_soften)
		var drv_in := _source[i].origin.direction_to(_source[i+2].origin)
		if drv_in.is_zero_approx(): drv_in = Vector3.DOWN
		var drv_knee_dir := (_source[i+1].origin - _source[i].origin).slide(drv_in)
		if drv_knee_dir.length_squared() < 0.00001:
			drv_knee_dir = (-_source[i].basis.z).slide(drv_in)
		var knee_plane := (Quaternion(drv_in, leg_dir) * drv_knee_dir.normalized()).slide(leg_dir).normalized()
		if knee_plane.is_zero_approx():
			knee_plane = (-_source[i].basis.z).slide(leg_dir).normalized()
		var leg_along := (leg_len * leg_len + leg_a * leg_a - leg_b * leg_b) / (2.0 * leg_len)
		knee = leg + leg_dir * leg_along + knee_plane * sqrt(maxf(0.0, leg_a * leg_a - leg_along * leg_along))
		foot = leg + leg_dir * leg_len
		_align(i,leg,knee)
		_align(i+1,knee,foot)
		_joint(i,leg)
		_joint(i+1,knee)
		_joint(i+2,foot)
		var arm := skin_pose[1]*profile.pivots[i+3]
		# Translate both grip targets relative to the dominant shoulder.
		var wrist := anchor+(_source[i+5].origin-_source[12].origin)*_hand_scale
		# Only the total reach sets the weapon scale. Keep the actual elbow
		# split even for a released hand so the two skin segments meet.
		var a := profile.arm_lengths.x
		var b := profile.arm_lengths.y
		var elbow := arm - _source[i+3].basis.y * a
		var hold := 1.0 if side==1 else support*(1.0-wall_brace)*(1.0-free_arm)
		var relaxed := elbow - _source[i+4].basis.y * b
		wrist = relaxed.lerp(wrist+carry,hold)
		if side==1:
			wrist = right
		elif grip_z!=0.:
			wrist = relaxed.lerp(shared,hold)
		else:
			var origin := right - gun_axis * (socket * _hand_scale)
			wrist += _grip_fit.support_offset(gun_id,gun_axis,wrist,_source[8].basis,origin,_hand_scale,hold,dt)
		if side==0 and listen>0.:
			# Touch the earpiece in head space. The palm arcs outside the
			# rifle as the forearm folds and the wrist turns in.
			var target_hand := skin_pose[2]*Vector3(.173,1.272,.073)
			wrist = wrist.lerp(target_hand,listen)
			wrist += Vector3(-.117,.031,-.075)*sin(PI*listen)
			var facing := Basis.looking_at(Vector3(.164,.85,.49),Vector3.BACK)
			_source[8].basis = _source[8].basis.slerp(body[2].basis*facing,listen)
		if hold>0.0 or (side==0 and listen>0.):
			var reach := arm.distance_to(wrist)
			var dir := arm.direction_to(wrist)
			if dir.is_zero_approx():
				dir = -_source[i+3].basis.y
			var limit := a+b-0.001
			var soften := 0.029*maxf(hold,listen)
			var length := maxf(maxf(0.05,absf(a-b)+0.005),reach)
			if length>limit-soften:
				length = limit-soften*exp((limit-soften-length)/soften)
			# Parallel-transport the driver's elbow plane to the new target.
			var incoming := _source[i+3].origin.direction_to(_source[i+5].origin)
			var axis := (_source[i+4].origin-_source[i+3].origin).slide(incoming).normalized()
			if axis.is_zero_approx(): axis = _source[i+3].basis.z.slide(incoming).normalized()
			# Very small direction changes can round to the identity rotation.
			# The elbow offset must stay perpendicular to the new reach axis.
			axis = (Quaternion(incoming,dir) * axis).slide(dir).normalized()
			if side==0:
				var weight := 0.0 if bow or WeaponSpecs.is_melee(gun_id) else hold*(1.0-listen)*(1.0-reload_weight)
				axis = _grip_fit.elbow_plane(axis,dir,gun_axis,weight,dt)
			if side==0 and listen>0.:
				var hint := Vector3(-.47,-.75,-.38).slide(dir).normalized()
				axis = axis.slerp(hint,listen).normalized()
			var along := (length*length+a*a-b*b)/(2.0*length)
			elbow = arm+dir*along+axis*sqrt(maxf(0.0,a*a-along*along))
			wrist = arm+dir*length
			_align(i+3,arm,elbow)
			_align(i+4,elbow,wrist)
		else:
			_grip_fit.release_elbow()
		_joint(i+3,arm)
		_joint(i+4,elbow)
		_joint(i+5,wrist)
	gun.basis = gun.basis.orthonormalized().scaled(Vector3.ONE*_hand_scale)
	gun.position = body[14].origin-gun.basis*socket
	var contact := gun.position + gun.basis.z*grip_z
	var release := free_arm if bow else smoothstep(0.15,0.36,body[8].origin.distance_to(contact))
	# The support hand opens while leaving the foregrip, then closes
	# around the magazine. Repeated shots hold the trigger under load.
	var transfer := 4.*reload_weight*(1.-reload_weight)
	# Unwrap from the foregrip before curling into a loose running hand.
	var open_reload := grip_release if grip_release >= 0.0 else .53 * transfer
	var opening := maxf(lerpf(0.69, 0.30, sprint_curl) * release, open_reload)
	opening = maxf(opening,wall_brace*.94)
	_flex = lerpf(_flex,1.-opening,1.0-exp(-23*dt))
	if gun_id!=_fired_weapon: _trigger_age = 1.
	var load := 1.-smoothstep(.048,.135,_trigger_age)
	_trigger_pressure = lerpf(_trigger_pressure,load,1.-exp(-82.*dt))
	_trigger_age = minf(1.,_trigger_age+dt)
	_curl(0,lerpf(_flex,.112,listen),.82)
	var finger := .27+.09*focus_target+.155*_trigger_pressure-.12*reload_weight
	if gun_id not in WeaponSpecs.GUN_SPECS: finger += .11
	_curl(1,.987+.022*_trigger_pressure,.9 if WeaponSpecs.is_melee(gun_id) else finger)
	_clear_floor(dt,gun)
	if flex:
		flex.fit_handle(gun,Plane(floor_up,ground+.022) if ground>-.84 else Plane())
	cloth.update(dt, velocity, yaw, body, skin_pose, floor_up, ground)
	obstacles.set_flutter(_shader_driver.update_flutter(dt, velocity, yaw, cloth))
	for i in skin_pose.size():
		skin_rig.set_bone_pose(i, skin_pose[i])
	_shader_driver.push_surface_state(
		_id, dt, global_transform, model, profile, body, obstacles, cloth,
		gun, gun_id, _hand_scale, floor_up, ground, focus_target, _acting, _face
	)

func _curl(side: int,amount: float,index_flex: float) -> void:
	var hand := 8+side*6
	for digit in 2:
		var parent := skin_pose[hand]
		for j in 2:
			var i := profile.names.size()-8+side*4+digit*2+j
			var pin := profile.pivots[i]
			var angle := (1.08+0.97*j)*amount*(side*2.0-1.0)
			if digit==1: angle *= index_flex
			var axis := body[hand].basis*Basis(Vector3.UP,angle)*profile.rest_axis[hand]
			axis = axis.scaled(Vector3.ONE*profile.scale)
			skin_pose[i] = Transform3D(axis,parent*pin-axis*pin)
			parent = skin_pose[i]

func _align(i: int,a: Vector3,b: Vector3) -> void:
	var axis := _source[i].basis
	if not a.is_equal_approx(b):
		_source[i].basis = Basis(Quaternion(-axis.y,a.direction_to(b)))*axis

func reset_motion() -> void:
	cloth.reset()
	slide_load = 0.
	obstacles.reset()
	_shader_driver.reset()
	focus_target = 0.
	listen = 0.
	grip_release = -1.0
	reload_weight = 0.
	wall_brace = 0.
	free_arm = 0.
	sprint_curl = 0.0
	_fired_weapon = ""
	_trigger_age = 1.
	_trigger_pressure = 0.
	_support = 0.0
	_flex = 1.0
	_grip_fit.reset()

# The motion driver's head pivot sits inside its helmet, while a skinned
# head pivots at the neck. Resolve the crown after retargeting a ground roll.
func _clear_floor(dt: float,gun: MeshInstance3D) -> void:
	var crown := body[2]*(Vector3(0,0.143,-0.002)*profile.head_scale)
	var depth := ground + (0.155 if profile.small else 0.178*profile.head_scale) - floor_up.dot(crown)
	if not _crown.is_empty():
		var direction := skin_pose[2].basis.transposed()*floor_up
		var offset := ground+.005-floor_up.dot(skin_pose[2].origin)
		for point in _crown:
			depth = maxf(depth,offset-direction.dot(point))
	elif profile.small:
		depth = maxf(depth,ground+0.10-floor_up.dot(skin_pose[2]*Vector3(0,1.306,-0.05)))
	elif _id=="keqing":
		depth += 0.008
		for side in [-1.0,1.0]:
			var pin := skin_pose[2]*Vector3(0.114*side,1.514,-0.073)
			depth = maxf(depth,ground+0.011-floor_up.dot(pin))
	var needed := clampf(depth,0.0,0.28)
	_support = maxf(needed,_support*exp(-29.0*dt))
	if _support<0.0001: return
	var lift := floor_up*_support
	for i in body.size(): body[i].origin += lift
	for i in skin_pose.size(): skin_pose[i].origin += lift
	gun.position += lift
