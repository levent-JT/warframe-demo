extends RefCounted

# All contacts are calculated in weapon space and transformed together with
# recoil, tilt and swap motion. An arm pose never feeds back into the shot ray.
const Handling = preload("res://scripts/weapons/weapon_handling.gd")
const Arms = preload("res://scripts/characters/first_person_arms.gd")
const Bow = preload("res://scripts/weapons/geometry/bow_geometry.gd")
const SUPPORT := Vector3(-0.035, 0.0, 0.073)
const TRIGGER := Vector3(0.038, -0.003, 0.073)

static func draw_fraction(player: PlayerController) -> float:
	return player.combat_sys.bow_ctrl.draw_fraction(player.selected_gun)

static func pose(arms: Arms, player: PlayerController, parts: Dictionary, spec: Dictionary, reload_phase: float, trigger: float) -> void:
	var id := player.selected_gun
	var pistol := WeaponSpecs.is_pistol(id)
	var bow := WeaponSpecs.is_bow(id)
	# The support palm already includes the wrist offset below. Bring the
	# thumb to the side of the grip without moving the world-model hand IK.
	var front: Vector3 = Vector3(-0.005,-0.018,0.108) if pistol else spec.front_grip
	var rear: Vector3 = spec.rear_grip
	var twist := 0.18 if pistol else 1.04
	var relax := 0.0
	var roll := 0.0
	var handling: Handling = parts.get("handling")
	if handling:
		front = handling.front
		rear = handling.rear
		relax = handling.release
	elif bow:
		var draw := draw_fraction(player)
		var mesh := parts.body as MeshInstance3D
		rear.z += Bow.apply_draw(mesh, draw)
		twist = -0.62
		roll = -0.24
		# Release the bowstring, then sweep out to fetch a fresh arrow.
		rear += Vector3(0.055, -0.025, 0.023) * trigger
		rear += Vector3(0.15, -0.28, 0.09) * sin(PI * maxf(0.0, reload_phase))
	else:
		# Rear grip anchors are at palm center. Raise the index to the trigger.
		rear.y += 0.017
		var right_reach: float = parts.get("handle_reach",0.0)
		if reload_phase >= 0.0 and WeaponSpecs.get_gun_stats(id).has("shell_time"):
			var reach := smoothstep(0.0, 0.42, player.reload_duration - player.reload_timer) * smoothstep(0.0, 0.12, player.reload_timer)
			var feed := player.combat_sys.shell_insert_weight()
			var palm := Vector3(-0.053, -0.074, 0.02).lerp(Vector3(-0.018, -0.005, -0.022), feed)
			front = front.lerp(palm, reach)
			twist = lerpf(twist, 0.26, reach)
			relax = reach * 0.35
		elif reload_phase >= 0.0 and parts.has(&"BarrelPair"):
			var reach := smoothstep(0.12, 0.42, reload_phase) - smoothstep(0.64, 0.85, reload_phase)
			var press := smoothstep(0.44, 0.62, reload_phase)
			var breech := Vector3(-0.032, 0.099, 0.03 - 0.051 * press)
			front = (parts.BarrelPair.transform * front as Vector3).lerp(breech, reach)
			front.x -= 0.085 * sin(PI * reach)
			twist = lerpf(twist, -0.38, reach)
			relax = 0.46 * reach
		elif reload_phase >= 0.0:
			var t := reload_phase
			var reach := smoothstep(0.0, 0.12, t) - smoothstep(0.57, 0.68, t)
			var rack := smoothstep(0.60, 0.70, t) - smoothstep(0.91, 1.0, t)
			if parts.get("lever"):
				# The support hand returns to the fore-end. The firing hand cycles the loop.
				rack = 0.0
			elif parts.has("right_tab"):
				right_reach = smoothstep(0.56,0.66,t) - smoothstep(0.93,1.0,t)
				rack = 0.0
			front = front.lerp(_magazine(parts, pistol, t), reach)
			front = front.lerp(_charging_handle(parts, pistol), rack)
			# Let the palm clear the mag well and the receiver while crossing.
			var clear := sin(PI * reach) + sin(PI * rack)
			front.x -= 0.054 * clear
			twist = lerpf(lerpf(twist, 0.08, reach), -0.54, rack)
			relax = minf(1.0, clear + 0.42 * rack)

		if right_reach > 0.0 and parts.has("right_tab"):
			var carrier := parts.bolt as MeshInstance3D
			rear = rear.lerp(carrier.transform * (parts.right_tab as Vector3),right_reach)
			rear.x += 0.035*sin(PI*right_reach)
			roll = right_reach*0.42

	var left_axis := Basis(Vector3.BACK, twist)
	var right_axis := Basis(Vector3.BACK, roll)
	var lever := parts.get("lever") as Node3D
	if lever:
		var contact := Vector3(0, -0.020, 0.105)
		rear += (lever.transform * contact - contact) * 0.65
		right_axis = Basis(Vector3.RIGHT, lever.rotation.x * 0.42)
		trigger *= 1.0 - smoothstep(0.0, 0.4, lever.rotation.x)
	if handling:
		left_axis = handling.axis
		right_axis = Basis(Vector3.RIGHT, handling.rear_pitch)
	if arms:
		var frame: Transform3D = parts.root.transform
		var left := Transform3D(left_axis, front + left_axis * SUPPORT)
		var right := Transform3D(right_axis, rear + right_axis * TRIGGER)
		arms.pose(frame * left, frame * right, trigger, relax, handling.index_fit if handling else Vector2.ZERO)
	else:
		parts.forehand.position = front
		if parts.rearhand:
			parts.rearhand.position = rear if bow or handling else spec.rear_grip

# The GLB root pivots sit at the origin. Track the actual moving part centers.
static func _magazine(parts: Dictionary, pistol: bool, t: float) -> Vector3:
	var mag := parts.magazine as MeshInstance3D
	if mag:
		var bounds := mag.get_aabb()
		var contact := bounds.get_center()
		# A pistol magazine sits inside the firing hand. Approach the exposed
		# floor plate along the grip angle instead of crossing that hand.
		if pistol:
			contact += Vector3(0.0, -1.0, 0.28) * bounds.size.y * 0.38
		return mag.transform * contact
	var socket := Vector3(0, -0.098, 0.17) if pistol else Vector3(0, -0.056, -0.022)
	var out := smoothstep(0.12, 0.32, t) - smoothstep(0.38, 0.58, t)
	return socket + Vector3(-0.024, -0.162, 0.035) * out

static func _charging_handle(parts: Dictionary, pistol: bool) -> Vector3:
	if pistol and parts.bolt is MeshInstance3D:
		var slide := parts.bolt as MeshInstance3D
		var bounds := slide.get_aabb()
		return slide.transform * Vector3(bounds.position.x,bounds.get_center().y,bounds.end.z-0.026)
	var handle := parts.charging_handle as MeshInstance3D
	if handle:
		if parts.has("left_tab"):
			return handle.transform * (parts.left_tab as Vector3)
		var contact := handle.get_aabb().get_center()
		if contact.z > 0.0:
			# A rear T-handle moves with the left ear, including full travel.
			contact.x = handle.get_aabb().position.x + 0.004
		return handle.transform * contact
	return Vector3(-0.022, 0.091, 0.095) if pistol else Vector3(-0.028, 0.092, -0.04)
