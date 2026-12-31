class_name WeaponAnimator
extends RefCounted

# Drives physical articulated Gen-2 weapon mechanics & poses every frame:
# - BoltCarrier reciprocating blowback + physical bolt lock-open at ammo == 0
# - Physical Magazine detach/drop & fresh insertion during reload_timer
# - ChargingHandle T-handle / left-side MP5 slap rack on reload completion
# - Flat-face Trigger pull snap around its real pivot pin
# - Shotgun forend + chrome breech bolt 1:1 pump sync + shell eject trigger
# - Firearm ADS optical-axis pinning & Katana combo poses + glowing cutting edge

const Handling = preload("res://scripts/weapons/weapon_handling.gd")
const Motion = preload("res://scripts/weapons/melee_motion.gd")
var _motion := Motion.new()
var melee_hand: Node3D
const Grip = preload("res://scripts/weapons/first_person_grip.gd")
const Arms = preload("res://scripts/characters/first_person_arms.gd")
var _arms: Arms
var _parts: Dictionary = {}
var _factory_parts := {}
var _blade_root: Node3D
var _katana_edge_mat: StandardMaterial3D

var _bolt_kick: float = 0.0
var _trigger_pull: float = 0.0
var _bolt_cycle_age: float = 1.0


func setup(parts: Dictionary, blade_root: Node3D, katana_edge_mat: StandardMaterial3D) -> void:
	_parts = parts
	_blade_root = blade_root
	_katana_edge_mat = katana_edge_mat


# Bind only direct children in weapon coordinates. Rest transforms must not
# be captured from the animated factory model when changing skins mid-reload.
func set_skin_model(gun_id: String, model: Node3D) -> void:
	if _factory_parts.has(gun_id):
		_parts[gun_id] = _factory_parts[gun_id]
		_factory_parts.erase(gun_id)
	_parts[gun_id].erase("handling")
	_parts[gun_id].erase(&"BarrelPair")
	_parts[gun_id].erase(&"LoadingShell")
	if not model or not model.transform.is_equal_approx(Transform3D.IDENTITY):
		return
	if model.has_meta(&"handling"):
		_parts[gun_id].handling = model.get_meta(&"handling")
	for part in [&"BarrelPair", &"LoadingShell"]:
		var node := model.get_node_or_null(NodePath(part)) as Node3D
		if node:
			_parts[gun_id][part] = node
	var pistol := WeaponSpecs.is_pistol(gun_id)
	var manual := WeaponSpecs.is_bolt_action(gun_id)
	var bolt_name := "Slide" if pistol else ("BoltAction" if manual else "BoltCarrier")
	var bolt := model.get_node_or_null(bolt_name) as MeshInstance3D
	var mag := model.get_node_or_null("Magazine") as MeshInstance3D
	if not bolt or not mag or not bolt.mesh or not mag.mesh:
		return
	_factory_parts[gun_id] = _parts[gun_id]
	var gp: Dictionary = _parts[gun_id].duplicate()
	gp.bolt = bolt
	gp.bolt_rest = bolt.position
	gp.bolt_axis = bolt.rotation
	gp.manual = manual
	gp.magazine = mag
	gp.mag_rest = mag.position
	gp.mag_rest_rot = mag.rotation
	gp.charging_handle = model.get_node_or_null("ChargingHandle") as MeshInstance3D
	if gp.charging_handle:
		gp.ch_rest = gp.charging_handle.position
		gp.ch_rest_rot = gp.charging_handle.rotation
	if not pistol:
		if gp.charging_handle and gp.charging_handle.mesh:
			gp.left_tab = _handle_tip(gp.charging_handle,-1.0)
		elif bolt.get_aabb().end.x > 0.025:
			gp.right_tab = _handle_tip(bolt,1.0)
	gp.trigger = model.get_node_or_null("Trigger") as Node3D
	if gp.trigger:
		gp.trig_rest_rot = gp.trigger.rotation
	_parts[gun_id] = gp

# The lever extends beyond the action. Sample its outer cap once on equip,
# rather than aiming the palm at the centre of the entire carrier.
static func _handle_tip(part: MeshInstance3D, side: float) -> Vector3:
	var bounds := part.get_aabb()
	var edge := bounds.end.x if side > 0.0 else -bounds.position.x
	var sum := Vector3.ZERO
	var count := 0
	for surface in part.mesh.get_surface_count():
		var verts: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for point in verts:
			if point.x*side >= edge-0.004:
				sum += point
				count += 1
	return sum/maxi(count,1)

func set_arms(arms: Arms) -> void:
	_arms = arms
	for parts: Dictionary in _parts.values():
		parts.forehand.visible = arms == null
		if parts.rearhand:
			parts.rearhand.visible = arms == null


func reset_visual_state() -> void:
	on_swap()
	_blade_root.visible = false

func on_swap() -> void:
	_motion.reset_view()
	for parts: Dictionary in _parts.values():
		if parts.has("last_reload"):
			parts.last_reload = -1.0
		if parts.has("handling"):
			parts.handling.reset()
	_bolt_cycle_age = 1.0
	_bolt_kick = 0.0
	_trigger_pull = 0.0


func on_shot(gun_id: String) -> void:
	_trigger_pull = 1.0
	_bolt_kick = 1.0
	if WeaponSpecs.is_bolt_action(gun_id):
		_bolt_cycle_age = 0.0


func step_firearm(
	player: PlayerController, spring: ViewmodelRecoilSpring, vfx: ViewmodelVfx, dt: float, show_guns: bool
) -> Node3D:
	var gun_id: String = player.selected_gun
	var spec: Dictionary = WeaponSpecs.get_gun_spec(gun_id)
	var gun_parts: Dictionary = _parts[gun_id]
	var active_gun: Node3D = gun_parts["root"] as Node3D

	_bolt_kick = maxf(0.0, _bolt_kick - dt * 15.5)
	_trigger_pull = maxf(0.0, _trigger_pull - dt * 13.0)

	var bolt_cycle: float = _step_bolt_cycle(dt)
	var rp: float = -1.0 if player.reload_timer <= 0.0 else clampf(1.0 - player.reload_timer / maxf(0.01, player.reload_duration), 0.0, 1.0)

	var handling: Handling = gun_parts.get("handling")
	if handling:
		handling.sample(player,dt)
	_animate_articulated_parts(player, spec, gun_parts, rp, bolt_cycle)
	_apply_firearm_pose(player, spring, spec, active_gun, bolt_cycle, rp, show_guns)
	if gun_parts.has(&"BarrelPair"):
		if show_guns and rp >= 0.22 and float(gun_parts.get("last_reload", -1.0)) < 0.22:
			for i in player.get_current_max_ammo() - player.get_current_ammo():
				var port := handling.eject_frame(i) if handling else Transform3D.IDENTITY
				vfx.eject_shell(active_gun.transform, gun_id, port)
		gun_parts.last_reload = rp
	if _arms:
		_arms.visible = show_guns
	if show_guns:
		Grip.pose(_arms, player, gun_parts, spec, rp, _trigger_pull)
	return active_gun


func step_katana(player: PlayerController, spring: ViewmodelRecoilSpring, vfx: ViewmodelVfx, dt := 1./120.) -> void:
	_blade_root.visible = spring.swap_blend > 0.04
	var mspec: Dictionary = WeaponSpecs.get_melee_stats(player.selected_melee)
	var idle_pos: Vector3 = mspec.get("vm_idle_pos", WeaponSpecs.KATANA_SPEC["idle_pos"]) as Vector3
	var idle_rot: Vector3 = mspec.get("vm_idle_rot", WeaponSpecs.KATANA_SPEC["idle_rot"]) as Vector3
	var bx: float = idle_pos.x + spring.sway.x * 1.1 + spring.bob_x
	var by: float = idle_pos.y + spring.sway.y * 1.1 - spring.bob_y + spring.air_y_lag + (1.0 - spring.swap_blend) * -0.50
	var bz: float = idle_pos.z
	var brot: Vector3 = idle_rot
	var styled := mspec.has("hit_phase")
	var frame := Transform3D(Basis.from_euler(brot),Vector3(bx,by,bz))

	vfx.hide_slash()
	var edge_glow: float = 0.0
	var glow_col: Color = WeaponSpecs.get_skin_fx_color(player.selected_melee, "slash_color", mspec.get("slash_color", Color(0.14, 0.88, 1.0)) as Color)
	var heavy_col: Color = WeaponSpecs.get_skin_fx_color(player.selected_melee, "heavy_color", mspec.get("heavy_color", Color(0.98, 0.76, 0.12)) as Color)

	var spin_phase := -1.
	if player.combat == "MELEE_SPIN" and player.active_weapon == "blade":
		spin_phase = clampf(player.combat_timer/maxf(.01,player.combat_duration),0.,1.)
		var contact := float(mspec.get("hit_phase",.22))
		var progress := smoothstep(.46*contact,1.54*contact,spin_phase)
		frame = _motion.view_spin(mspec,frame,spin_phase,contact)
		vfx.show_slash(heavy_col,sin(PI*progress),progress,Vector3(.32,0.,-.08),1.)
	elif styled and player.combat in Motion.STRIKES:
		var t := clampf(player.combat_timer/maxf(.01,player.combat_duration),0.,1.)
		frame = frame.interpolate_with(Motion.stroke(mspec,player.combat,t,true),Motion.strength(t))
		var progress := clampf((t-mspec.hit_phase+.2)/.4,0.,1.)
		var flip := -1. if player.combat in ["MELEE_2","MELEE_AIR_2"] else 1.
		var heavy := player.combat == "MELEE_3"
		if mspec.anim_style != "thrust":
			var angle := 1.43 if heavy and mspec.anim_style in ["cleave","lash"] else -.39*flip
			vfx.show_slash(heavy_col if heavy else glow_col,sin(PI*progress)*.86,progress,Vector3(.26,0,angle),flip)
	elif player.combat != "NONE":
		var t: float = clampf(player.combat_timer / maxf(0.01, player.combat_duration), 0.0, 1.0)
		var swing: float = sin(minf(1.0, t * 1.55) * PI * 0.5)
		var arc_alpha: float = sin(((t - 0.08) / 0.50) * PI) * 0.88 if (t > 0.08 and t < 0.58) else 0.0
		var slash_prog: float = clampf((t - 0.06) / 0.52, 0.0, 1.0)
		edge_glow = maxf(arc_alpha, 0.22)

		match player.combat:
			"MELEE_1":
				bx = lerpf(0.42, -0.36, swing); by = lerpf(-0.08, -0.22, swing); bz = -0.36 - sin(swing * PI) * 0.22
				brot = Vector3(-0.18, lerpf(-0.92, 1.44, swing), 1.32)
				vfx.show_slash(glow_col, arc_alpha, slash_prog, Vector3(0.30, 0.0, -0.26), 1.0)
			"MELEE_2":
				bx = lerpf(-0.42, 0.40, swing); by = lerpf(-0.22, -0.05, swing); bz = -0.36 - sin(swing * PI) * 0.20
				brot = Vector3(-0.12, lerpf(1.38, -0.98, swing), -1.28)
				vfx.show_slash(glow_col, arc_alpha, slash_prog, Vector3(0.28, 0.0, 0.28), -1.0)
			"MELEE_3":
				bx = lerpf(0.22, -0.10, swing); by = lerpf(0.14, -0.20, swing); bz = -0.30 - sin(swing * PI) * 0.34
				brot = Vector3(lerpf(0.68, -0.45, swing), lerpf(-0.35, 0.42, swing), 0.38)
				glow_col = heavy_col
				vfx.show_slash(glow_col, arc_alpha * 1.15, slash_prog, Vector3(0.22, 0.0, 0.85), 1.0)
			"MELEE_AIR":
				bx = lerpf(0.34, -0.32, swing); by = lerpf(0.10, -0.18, swing); bz = -0.46 - sin(swing * PI) * 0.18
				brot = Vector3(-0.30, lerpf(-0.88, 1.28, swing), 0.96)
				vfx.show_slash(glow_col, arc_alpha, slash_prog, Vector3(0.28, 0.0, 0.56), 1.0)
			"MELEE_AIR_2":
				bx = lerpf(-0.34, 0.32, swing); by = lerpf(-0.16, 0.10, swing); bz = -0.46 - sin(swing * PI) * 0.18
				brot = Vector3(-0.24, lerpf(1.24, -0.88, swing), -0.96)
				vfx.show_slash(glow_col, arc_alpha, slash_prog, Vector3(0.28, 0.0, -0.54), -1.0)
			"MELEE_WALL":
				bx = lerpf(0.18, -0.02, swing); by = -0.10; bz = -0.36 - sin(swing * PI) * 0.36
				brot = Vector3(-0.08, lerpf(-0.22, 0.12, swing), 0.18)
				glow_col = heavy_col
				vfx.show_slash(glow_col, arc_alpha * 1.2, slash_prog, Vector3(0.24, 0.0, 0.12), 1.0)
			"MELEE_SLAM_DIVE":
				var windup := clampf(player.combat_timer / maxf(0.01, float(mspec.get("dur_slam_windup", 0.065))), 0.0, 1.0)
				bx = 0.04
				by = lerpf(0.24, -0.14, windup)
				bz = lerpf(-0.38, -0.50, windup)
				brot = Vector3(lerpf(0.95, -1.48, windup), 0.0, 0.0)
				edge_glow = 0.90; glow_col = heavy_col
			"MELEE_SLAM_RECOVERY":
				bx = lerpf(0.02, idle_pos.x, t); by = lerpf(-0.38, idle_pos.y, t); bz = -0.36
				brot = Vector3(lerpf(-1.25, idle_rot.x, t), lerpf(0.0, idle_rot.y, t), lerpf(0.0, idle_rot.z, t))

	if _katana_edge_mat != null:
		var glow_active := edge_glow > 0.02
		_katana_edge_mat.emission_enabled = glow_active
		if glow_active:
			_katana_edge_mat.emission = glow_col
			_katana_edge_mat.emission_energy_multiplier = edge_glow * 2.4

	if spin_phase < 0. and (not styled or player.combat not in Motion.STRIKES):
		frame = Transform3D(Basis.from_euler(brot),Vector3(bx,by,bz))
	frame = _motion.view_handoff(_blade_root.transform,frame,spin_phase,dt)
	_blade_root.transform = frame
	var use_arms := styled and _arms != null and spring.swap_blend >= .5
	if melee_hand:
		melee_hand.visible = not styled or _arms == null
	if use_arms:
		_arms.visible = true
		Motion.view_hands(_arms,frame,mspec)


func _step_bolt_cycle(dt: float) -> float:
	if _bolt_cycle_age < 0.50:
		_bolt_cycle_age += dt
	return smoothstep(0.10, 0.24, _bolt_cycle_age) - smoothstep(0.28, 0.44, _bolt_cycle_age)


func _animate_articulated_parts(
	player: PlayerController, spec: Dictionary, gp: Dictionary, rp: float, bolt_cycle: float
) -> void:
	var bolt: Node3D = gp["bolt"] as Node3D
	var ch: Node3D = gp["charging_handle"] as Node3D
	var mag: Node3D = gp["magazine"] as Node3D
	var trig: Node3D = gp["trigger"] as Node3D

	var bolt_travel: float = float(spec["bolt_travel"])
	var ch_travel: float = float(spec["ch_travel"])
	var ch_is_side: bool = bool(spec["ch_is_side"])
	var reloading := rp >= 0.0
	var rack: float = (smoothstep(0.68, 0.80, rp) - smoothstep(0.83, 0.94, rp)) if reloading else 0.0

	if gp.has(&"BarrelPair") and not gp.has("handling"):
		var hinge := Vector3(0.0, 0.066, -0.036)
		var open := smoothstep(0.04, 0.24, rp) - smoothstep(0.74, 0.92, rp)
		var turn := Basis(Vector3.RIGHT, -0.52 * open)
		gp.BarrelPair.transform = Transform3D(turn, hinge - turn * hinge)
	if gp.has(&"LoadingShell") and not gp.has("handling"):
		var feed := player.combat_sys.shell_insert_weight()
		gp.LoadingShell.visible = feed > 0.01
		gp.LoadingShell.position = Vector3(-0.036, -0.052, 0.02).lerp(Vector3(0, 0.017, -0.024), feed)

	# 1. Flat-face Trigger rotation around real top trigger pin
	if trig != null:
		var t_rest: Vector3 = gp["trig_rest_rot"]
		trig.rotation = Vector3(t_rest.x - sin(minf(1.0, _trigger_pull) * PI * 0.5) * 0.30, t_rest.y, t_rest.z)

	# 2. BoltCarrier blowback + physical bolt lock-open at ammo == 0
	if bolt != null:
		var b_rest: Vector3 = gp["bolt_rest"]
		var empty_lock: float = 0.92 if (player.get_current_ammo() <= 0 and (not reloading or rp < 0.84)) else 0.0
		var bolt_frac: float = maxf(maxf(sin(clampf(_bolt_kick, 0.0, 1.0) * PI), empty_lock), rack)
		# A manually operated bolt turns before translating. Reloading cancels
		# the shot cycle and the reload phase takes over the same handle.
		if gp.get("manual",false):
			var lift := smoothstep(0.052,0.11,_bolt_cycle_age) - smoothstep(0.416,0.46,_bolt_cycle_age)
			if reloading:
				lift = smoothstep(0.60,0.68,rp) - smoothstep(0.94,1.0,rp)
			bolt_frac = rack if reloading else bolt_cycle
			bolt.rotation = gp.bolt_axis + Vector3(0,0,lift*1.02)
			gp.handle_reach = smoothstep(0.0,0.062,_bolt_cycle_age) - smoothstep(0.45,0.50,_bolt_cycle_age)
		bolt.position = Vector3(b_rest.x, b_rest.y, b_rest.z + bolt_frac * bolt_travel)

	# 3. ChargingHandle rack (Rear T-handle on M4 / Left-side slap on WSP)
	if ch != null:
		var ch_rest: Vector3 = gp["ch_rest"]
		var ch_rest_rot: Vector3 = gp["ch_rest_rot"]
		ch.position = Vector3(ch_rest.x, ch_rest.y, ch_rest.z + rack * ch_travel)
		if ch_is_side:
			ch.rotation = Vector3(ch_rest_rot.x, ch_rest_rot.y, ch_rest_rot.z - rack * 0.28)

	# 4. Physical Magazine drop-out & fresh insertion during reload
	if mag != null:
		var m_rest: Vector3 = gp["mag_rest"]
		var m_rest_rot: Vector3 = gp["mag_rest_rot"]
		var drop_vec: Vector3 = spec["mag_drop"]
		var out_blend: float = (smoothstep(0.08, 0.32, rp) - smoothstep(0.38, 0.58, rp)) if reloading else 0.0
		# Keep magazines aligned inside the grip. Their mesh origins may be
		# far from the palm, so turn about the contact only after withdrawal.
		var align_mag := reloading and WeaponSpecs.get_gun_stats(player.selected_gun).has("vm_mag_pose")
		var swivel := smoothstep(0.65, 1.0, out_blend) if align_mag else out_blend
		mag.rotation = m_rest_rot + Vector3(-0.24, 0.0, 0.14) * swivel
		mag.position = m_rest + drop_vec * out_blend
		if align_mag and swivel > 0.0 and mag is MeshInstance3D:
			var centre := (mag as MeshInstance3D).get_aabb().get_center()
			mag.position += Basis.from_euler(m_rest_rot) * (mag.scale * centre) - mag.basis * centre
		mag.visible = not (reloading and rp > 0.31 and rp < 0.39)


func _apply_firearm_pose(
	player: PlayerController, spring: ViewmodelRecoilSpring, spec: Dictionary,
	active_gun: Node3D, bolt_cycle: float, rp: float, show_guns: bool
) -> void:
	var gun_id: String = player.selected_gun
	var in_gun_butt: bool = player.active_weapon == "rifle" and player.combat != "NONE"
	var ads: float = 0.0 if in_gun_butt else player.cam_rig.render_ads
	var sight: Vector3 = spec["sight"]
	var depth: float = float(spec["ads_depth"])
	var hip_pos: Vector3 = spec["hip_pos"]

	var ads_pos := Vector3(-sight.x, -sight.y, -depth)
	var motion := Vector3(spring.sway.x + spring.bob_x, spring.sway.y - spring.bob_y + spring.air_y_lag, 0.0) + spring.lag
	var pos: Vector3 = hip_pos.lerp(ads_pos, ads) + motion * (1.0 - ads)
	pos.y += spring.breath_y - spring.gun_draw_kick * 0.24
	var rot := Vector3(-spring.gun_draw_kick * 0.48 - bolt_cycle * 0.055, -spring.sway.x * 0.85, -spring.lag.x * 1.4 - bolt_cycle * 0.16) + spring.rec_rot
	# Camera and gun share a reversible ADS curve. Let the stock rise first,
	# then unwind the slight cant as the optic settles on the aim ray.
	var lift := 4.0 * ads * (1.0 - ads)
	var enter := 1.0 - player.cam_rig.viewmodel_weight
	pos += Vector3(0.0, 0.010 * lift - 0.046 * enter, -0.023 * lift)
	rot += Vector3(-0.033 * lift, 0.024 * lift, 0.105 * lift + 0.12 * enter)
	if WeaponSpecs.is_bow(gun_id):
		rot.z -= 0.085 * Grip.draw_fraction(player)

	var handling: Handling = _parts[gun_id].get("handling")
	if handling:
		rot += handling.tilt
		pos += handling.offset
	elif rp >= 0.0 and WeaponSpecs.get_gun_stats(gun_id).has("shell_time"):
		var present := smoothstep(0.0, 0.32, player.reload_duration - player.reload_timer) * smoothstep(0.0, 0.14, player.reload_timer)
		var load_shell := player.combat_sys.shell_insert_weight()
		rot += Vector3(0.10 + load_shell * 0.022, -0.18, 0.52) * present
		pos += Vector3(-0.05, -0.032 + load_shell * 0.008, 0.012) * present
	elif rp >= 0.0:
		var tilt: float = smoothstep(0.0, 0.25, rp) - smoothstep(0.62, 1.0, rp)
		var insert_bump: float = sin(PI * smoothstep(0.48, 0.62, rp))
		var bolt_bump: float = sin(PI * smoothstep(0.72, 0.92, rp))
		rot += Vector3(0.16 * tilt + 0.07 * insert_bump, -0.22 * tilt, 0.56 * tilt - 0.12 * bolt_bump)
		pos += Vector3(-0.060 * tilt, -0.048 * tilt + 0.022 * insert_bump, bolt_bump * 0.036)
		# Lift, extend and turn the mag well into view. Return to the common
		# handle pose before the support hand reaches the charging handle.
		var mag_pose: Vector3 = WeaponSpecs.get_gun_stats(gun_id).get("vm_mag_pose", Vector3.ZERO)
		var present := smoothstep(0.0, 0.17, rp) - smoothstep(0.53, 0.73, rp)
		pos += Vector3(0.0, mag_pose.x, -mag_pose.y) * present
		rot.y += mag_pose.z * present

	if player.slide_blend > 0.0:
		var s: float = player.slide_blend * (1.0 - ads)
		pos.x -= 0.075 * s; pos.y -= 0.025 * s
		rot.z += 0.56 * s; rot.y += 0.14 * s

	if player.bullet_jump_timer > 0.0:
		var bp: float = sin((player.bullet_jump_timer / 0.24) * PI)
		pos.y -= bp * 0.11; pos.z += bp * 0.09; rot.x -= bp * 0.34; rot.z += bp * 0.42

	if player.roll_timer > 0.0:
		var rlp: float = sin((player.roll_timer / maxf(0.01, player.roll_active_duration)) * PI)
		pos.y -= rlp * 0.16; rot.z += rlp * 0.65 * player.roll_side_sign

	var run: float = spring.sprint_blend * (1.0 - ads) * (0.0 if in_gun_butt else 1.0)
	rot += Vector3(-0.105, 0.17, 0.065) * run
	pos += Vector3(-0.04, -0.03, 0.0) * run

	if in_gun_butt:
		var mt: float = clampf(player.combat_timer / maxf(0.01, player.combat_duration), 0.0, 1.0)
		var sw: float = sin(minf(1.0, mt * 1.45) * PI * 0.5)
		var ret: float = smoothstep(0.68, 1.0, mt)
		var w: float = 1.0 - ret * 0.85
		match player.combat:
			"MELEE_1", "MELEE_AIR":
				pos += Vector3(lerpf(0.16, -0.34, sw), lerpf(0.04, -0.08, sw), -0.14 * sin(sw * PI)) * w
				rot += Vector3(lerpf(0.18, -0.22, sw), lerpf(-0.45, 1.15, sw), lerpf(-0.28, 0.72, sw)) * w
			"MELEE_2", "MELEE_AIR_2":
				pos += Vector3(lerpf(-0.28, 0.24, sw), lerpf(-0.08, 0.06, sw), -0.12 * sin(sw * PI)) * w
				rot += Vector3(lerpf(-0.16, 0.20, sw), lerpf(1.08, -0.52, sw), lerpf(0.68, -0.34, sw)) * w
			"MELEE_3", "MELEE_WALL":
				pos += Vector3(-0.08 * sw, -0.04 * sw, lerpf(0.08, -0.26, sw)) * w
				rot += Vector3(0.12, 1.05, 0.48) * w
			"MELEE_SPIN":
				pos += Vector3(lerpf(0.24, -0.36, sw), -0.06, -0.14 * sin(sw * PI)) * w
				rot += Vector3(0.04, lerpf(-0.68, 1.32, sw), lerpf(-0.35, 0.85, sw)) * w
			"MELEE_SLAM_DIVE":
				var mspec: Dictionary = WeaponSpecs.get_melee_stats(player.selected_melee)
				var windup: float = clampf(player.combat_timer / maxf(0.01, float(mspec.get("dur_slam_windup", 0.13))), 0.0, 1.0)
				pos += Vector3(-0.04, lerpf(0.24, -0.18, windup), lerpf(-0.06, -0.18, windup))
				rot += Vector3(lerpf(0.72, -1.08, windup), 0.35, 0.24)
			"MELEE_SLAM_RECOVERY":
				var rec_w: float = 1.0 - smoothstep(0.32, 1.0, mt)
				pos += Vector3(-0.04, -0.24, -0.12) * rec_w
				rot += Vector3(-0.96, 0.30, 0.22) * rec_w

	pos.y -= spring.swap_blend * 0.46
	rot.x -= spring.swap_blend * 0.85

	for gid: String in WeaponSpecs.GUN_ORDER:
		(_parts[gid]["root"] as Node3D).visible = show_guns and gid == gun_id

	var pivot := Vector3(0.0, sight.y - 0.083, depth - 0.025)
	var frame := Basis.from_euler(rot)
	pos += spring.rec_pos + pivot - frame * pivot

	# Keep sight center on the aim ray even under recoil, breathing or hand sway.
	var offset: Vector3 = pos + frame * sight
	var lock := smoothstep(0.62, 1.0, ads) * (1.0 - spring.swap_blend)
	pos.x -= offset.x * lock
	pos.y -= offset.y * lock
	active_gun.transform = Transform3D(frame, pos)
