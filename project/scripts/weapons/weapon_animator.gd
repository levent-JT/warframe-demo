class_name WeaponAnimator
extends RefCounted

# Drives physical articulated Gen-2 weapon mechanics & poses every frame:
# - BoltCarrier reciprocating blowback + physical bolt lock-open at ammo == 0
# - Physical Magazine detach/drop & fresh insertion during reload_timer
# - ChargingHandle T-handle / left-side MP5 slap rack on reload completion
# - Flat-face Trigger pull snap around its real pivot pin
# - Shotgun forend + chrome breech bolt 1:1 pump sync + shell eject trigger
# - Firearm ADS optical-axis pinning & Katana combo poses + glowing cutting edge

var _parts: Dictionary = {}
var _blade_root: Node3D
var _katana_edge_mat: StandardMaterial3D

var _bolt_kick: float = 0.0
var _trigger_pull: float = 0.0
var _pump_age: float = 1.0


func setup(parts: Dictionary, blade_root: Node3D, katana_edge_mat: StandardMaterial3D) -> void:
	_parts = parts
	_blade_root = blade_root
	_katana_edge_mat = katana_edge_mat


func reset_visual_state() -> void:
	on_swap()
	_blade_root.visible = false

func on_swap() -> void:
	_pump_age = 1.0
	_bolt_kick = 0.0
	_trigger_pull = 0.0


func on_shot(gun_id: String) -> void:
	_trigger_pull = 1.0
	if gun_id == "shotgun":
		_pump_age = 0.0
	else:
		_bolt_kick = 1.0


func step_firearm(
	player: PlayerController, spring: ViewmodelRecoilSpring, vfx: ViewmodelVfx, dt: float, show_guns: bool
) -> Node3D:
	var gun_id: String = player.selected_gun
	var spec: Dictionary = WeaponSpecs.get_gun_spec(gun_id)
	var gun_parts: Dictionary = _parts[gun_id]
	var active_gun: Node3D = gun_parts["root"] as Node3D

	_bolt_kick = maxf(0.0, _bolt_kick - dt * 15.5)
	_trigger_pull = maxf(0.0, _trigger_pull - dt * 13.0)

	var pump: float = _step_shotgun_pump(player, vfx, dt)
	var rp: float = -1.0 if player.reload_timer <= 0.0 else clampf(1.0 - player.reload_timer / maxf(0.01, player.reload_duration), 0.0, 1.0)

	_animate_articulated_parts(player, gun_id, spec, gun_parts, pump, rp)
	_apply_firearm_pose(player, spring, spec, active_gun, pump, rp, show_guns)
	return active_gun


func step_katana(player: PlayerController, spring: ViewmodelRecoilSpring, vfx: ViewmodelVfx) -> void:
	_blade_root.visible = spring.swap_blend > 0.04
	var idle_pos: Vector3 = WeaponSpecs.KATANA_SPEC["idle_pos"]
	var idle_rot: Vector3 = WeaponSpecs.KATANA_SPEC["idle_rot"]
	var bx: float = idle_pos.x + spring.sway.x * 1.1 + spring.bob_x
	var by: float = idle_pos.y + spring.sway.y * 1.1 - spring.bob_y + spring.air_y_lag + (1.0 - spring.swap_blend) * -0.50
	var bz: float = idle_pos.z
	var brot: Vector3 = idle_rot

	vfx.hide_slash()
	var edge_glow: float = 0.0
	var glow_col := Color(0.14, 0.88, 1.0)

	if player.combat != "NONE":
		var t: float = clampf(player.combat_timer / maxf(0.01, player.combat_duration), 0.0, 1.0)
		var swing: float = sin(minf(1.0, t * 1.55) * PI * 0.5)
		var arc_alpha: float = sin(((t - 0.08) / 0.50) * PI) * 0.88 if (t > 0.08 and t < 0.58) else 0.0
		var slash_prog: float = clampf((t - 0.06) / 0.52, 0.0, 1.0)
		edge_glow = maxf(arc_alpha, 0.22)

		match player.combat:
			"MELEE_1":
				bx = lerpf(0.45, -0.38, swing); by = lerpf(-0.06, -0.22, swing); bz = -0.36 - sin(swing * PI) * 0.19
				brot = Vector3(-0.20, lerpf(-0.98, 1.50, swing), 1.40)
				vfx.show_slash(glow_col, arc_alpha, slash_prog, Vector3(0.32, 0.0, -0.24), 1.0)
			"MELEE_2":
				bx = lerpf(-0.44, 0.42, swing); by = lerpf(-0.22, -0.06, swing); bz = -0.36 - sin(swing * PI) * 0.19
				brot = Vector3(-0.15, lerpf(1.44, -1.04, swing), -1.34)
				vfx.show_slash(glow_col, arc_alpha, slash_prog, Vector3(0.28, 0.0, 0.28), -1.0)
			"MELEE_3":
				bx = lerpf(0.28, -0.24, swing); by = lerpf(0.26, -0.38, swing); bz = -0.32 - sin(swing * PI) * 0.25
				brot = Vector3(lerpf(1.14, -1.30, swing), lerpf(-0.35, 0.65, swing), 0.55)
				glow_col = Color(0.98, 0.76, 0.12)
				vfx.show_slash(glow_col, arc_alpha * 1.15, slash_prog, Vector3(0.20, 0.0, 1.15), 1.0)
			"MELEE_SPIN":
				bx = lerpf(0.52, -0.52, swing); by = -0.14; bz = -0.45 - sin(swing * PI) * 0.16
				brot = Vector3(-0.05, lerpf(-1.48, 1.98, swing), 1.55)
				glow_col = Color(0.98, 0.76, 0.12)
				vfx.show_slash(glow_col, arc_alpha * 1.25, slash_prog, Vector3(0.38, 0.0, 0.0), 1.0)
			"MELEE_AIR":
				bx = lerpf(0.32, -0.30, swing); by = lerpf(0.08, -0.18, swing); bz = -0.49
				brot = Vector3(-0.35, lerpf(-0.85, 1.25, swing), 0.95)
				vfx.show_slash(glow_col, arc_alpha, slash_prog, Vector3(0.26, 0.0, 0.58), 1.0)
			"MELEE_SLAM_DIVE":
				bx = 0.04; by = -0.12; bz = -0.47; brot = Vector3(-1.46, 0.0, 0.0)
				edge_glow = 0.85; glow_col = Color(0.98, 0.76, 0.12)
			"MELEE_SLAM_RECOVERY":
				bx = lerpf(0.02, idle_pos.x, t); by = lerpf(-0.38, idle_pos.y, t); bz = -0.36
				brot = Vector3(lerpf(-1.25, idle_rot.x, t), lerpf(0.0, idle_rot.y, t), lerpf(0.0, idle_rot.z, t))

	if _katana_edge_mat != null:
		var glow_active := edge_glow > 0.02
		_katana_edge_mat.emission_enabled = glow_active
		if glow_active:
			_katana_edge_mat.emission = glow_col
			_katana_edge_mat.emission_energy_multiplier = edge_glow * 2.4

	_blade_root.position = Vector3(bx, by, bz)
	_blade_root.rotation = brot


func _step_shotgun_pump(player: PlayerController, vfx: ViewmodelVfx, dt: float) -> float:
	if _pump_age < WeaponSpecs.PUMP_CYCLE_DURATION:
		var prev: float = _pump_age
		_pump_age += dt
		if prev < WeaponSpecs.PUMP_RACK_AUDIO_TIME and _pump_age >= WeaponSpecs.PUMP_RACK_AUDIO_TIME:
			player.audio.play("pump_rack", -5.0, 1.0, 0.01)
		if prev < WeaponSpecs.PUMP_EJECT_TIME and _pump_age >= WeaponSpecs.PUMP_EJECT_TIME:
			vfx.eject_shell((_parts["shotgun"]["root"] as Node3D).transform, "shotgun")
	return smoothstep(0.16, 0.28, _pump_age) - smoothstep(0.29, 0.405, _pump_age)


func _animate_articulated_parts(
	player: PlayerController, gun_id: String, spec: Dictionary, gp: Dictionary, pump: float, rp: float
) -> void:
	var bolt: Node3D = gp["bolt"] as Node3D
	var ch: Node3D = gp["charging_handle"] as Node3D
	var mag: Node3D = gp["magazine"] as Node3D
	var trig: Node3D = gp["trigger"] as Node3D
	var forehand: Node3D = gp["forehand"] as Node3D
	var pump_node: Node3D = gp["pump"] as Node3D

	var bolt_travel: float = float(spec["bolt_travel"])
	var ch_travel: float = float(spec["ch_travel"])
	var ch_is_side: bool = bool(spec["ch_is_side"])
	var reloading := rp >= 0.0
	var rack: float = (smoothstep(0.68, 0.80, rp) - smoothstep(0.83, 0.94, rp)) if reloading else 0.0

	# 1. Flat-face Trigger rotation around real top trigger pin
	if trig != null:
		var t_rest: Vector3 = gp["trig_rest_rot"]
		trig.rotation = Vector3(t_rest.x + sin(minf(1.0, _trigger_pull) * PI * 0.5) * 0.36, t_rest.y, t_rest.z)

	# 2. BoltCarrier blowback + physical bolt lock-open at ammo == 0 + shotgun pump sync
	if bolt != null:
		var b_rest: Vector3 = gp["bolt_rest"]
		var bolt_frac: float = 0.0
		if gun_id == "shotgun":
			var sg_reload_rack: float = (smoothstep(0.76, 0.86, rp) - smoothstep(0.87, 0.96, rp)) if reloading else 0.0
			bolt_frac = maxf(pump, sg_reload_rack)
		else:
			var empty_lock: float = 0.92 if (player.get_current_ammo() <= 0 and (not reloading or rp < 0.84)) else 0.0
			bolt_frac = maxf(maxf(sin(clampf(_bolt_kick, 0.0, 1.0) * PI), empty_lock), rack)
		bolt.position = Vector3(b_rest.x, b_rest.y, b_rest.z + bolt_frac * bolt_travel)

	# 3. ChargingHandle rack (Rear T-handle on Carbine / Left-side MP5 slap on SMG)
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
		mag.position = m_rest + drop_vec * out_blend
		mag.rotation = Vector3(m_rest_rot.x - out_blend * 0.24, m_rest_rot.y, m_rest_rot.z + out_blend * 0.14)
		mag.visible = not (reloading and rp > 0.31 and rp < 0.39)

	# 5. Support Left Hand + Shotgun Pump Forend tracking
	var f_rest: Vector3 = gp["forehand_rest"]
	var hand_pos: Vector3 = f_rest
	if gun_id == "shotgun":
		var sg_rack: float = (smoothstep(0.76, 0.86, rp) - smoothstep(0.87, 0.96, rp)) if reloading else 0.0
		var pz: float = f_rest.z + maxf(pump, sg_rack) * WeaponSpecs.PUMP_TRAVEL
		if pump_node != null:
			pump_node.position = Vector3(f_rest.x, f_rest.y, pz)
		hand_pos.z = pz
		if reloading:
			var feed: float = smoothstep(0.08, 0.24, rp) - smoothstep(0.62, 0.74, rp)
			hand_pos.y = f_rest.y - 0.14 * feed + sin(rp * PI * 6.0) * 0.012 * feed
			hand_pos.z = lerpf(pz, f_rest.z + 0.16, feed)
	elif reloading:
		var mag_reach: float = smoothstep(0.04, 0.28, rp) - smoothstep(0.40, 0.58, rp)
		var ch_reach: float = smoothstep(0.64, 0.76, rp) - smoothstep(0.86, 0.96, rp)
		hand_pos.y = f_rest.y - 0.20 * mag_reach + (0.025 if ch_is_side else 0.045) * ch_reach
		hand_pos.z = f_rest.z + (0.04 * ch_reach if ch_is_side else 0.18 * ch_reach) + 0.06 * rack
	forehand.position = hand_pos


func _apply_firearm_pose(
	player: PlayerController, spring: ViewmodelRecoilSpring, spec: Dictionary,
	active_gun: Node3D, pump: float, rp: float, show_guns: bool
) -> void:
	var gun_id: String = player.selected_gun
	var ads: float = player.ads_blend
	var sight: Vector3 = spec["sight"]
	var depth: float = float(spec["ads_depth"])
	var hip_pos: Vector3 = spec["hip_pos"]

	var ads_pos := Vector3(0.0, -sight.y, -depth)
	var motion := Vector3(spring.sway.x + spring.bob_x, spring.sway.y - spring.bob_y + spring.air_y_lag, 0.0) + spring.lag
	var pos: Vector3 = hip_pos.lerp(ads_pos, ads) + motion * (1.0 - ads)
	pos.y += spring.breath_y - spring.gun_draw_kick * 0.24
	var rot := Vector3(-spring.gun_draw_kick * 0.48 - pump * 0.042, -spring.sway.x * 0.85, -spring.lag.x * 1.4) + spring.rec_rot

	if rp >= 0.0:
		var tilt: float = smoothstep(0.0, 0.25, rp) - smoothstep(0.62, 1.0, rp)
		var insert_bump: float = sin(PI * smoothstep(0.48, 0.62, rp))
		var bolt_bump: float = sin(PI * smoothstep(0.72, 0.92, rp))
		rot += Vector3(0.16 * tilt + 0.07 * insert_bump, -0.22 * tilt, 0.56 * tilt - 0.12 * bolt_bump)
		pos += Vector3(-0.060 * tilt, -0.048 * tilt + 0.022 * insert_bump, bolt_bump * 0.036)

	if player.slide_blend > 0.0:
		var s: float = player.slide_blend * (1.0 - ads)
		pos.x -= 0.075 * s; pos.y -= 0.025 * s
		rot.z += 0.56 * s; rot.y += 0.14 * s

	if player.bullet_jump_timer > 0.0:
		var bp: float = sin((player.bullet_jump_timer / 0.24) * PI)
		pos.y -= bp * 0.11; pos.z += bp * 0.09; rot.x -= bp * 0.34; rot.z += bp * 0.42

	if player.roll_timer > 0.0:
		var rlp: float = sin((player.roll_timer / maxf(0.01, player.config.roll_duration)) * PI)
		pos.y -= rlp * 0.16; rot.z += rlp * 0.65 * player.roll_side_sign

	var run: float = spring.sprint_blend * (1.0 - ads)
	rot += Vector3(-0.105, 0.17, 0.065) * run
	pos += Vector3(-0.04, -0.03, 0.0) * run
	pos.y -= spring.swap_blend * 0.46
	rot.x -= spring.swap_blend * 0.85

	for gid: String in WeaponSpecs.GUN_ORDER:
		(_parts[gid]["root"] as Node3D).visible = show_guns and gid == gun_id

	var pivot := Vector3(0.0, sight.y - 0.083, depth - 0.025)
	var frame := Basis.from_euler(rot)
	pos += spring.rec_pos + pivot - frame * pivot

	# Pin optical axis dead-center at full ADS with sub-pixel breathing and firing impulse.
	var offset: Vector3 = pos + frame * sight
	var lock: float = ads * (1.0 - spring.swap_blend) * (1.0 - spring.gun_draw_kick)
	pos.x = lerpf(pos.x, pos.x - offset.x, lock)
	pos.y = lerpf(pos.y, pos.y - offset.y + spring.breath_y * 0.36 + spring.rec_rot.x * 0.012, lock)
	active_gun.transform = Transform3D(frame, pos)
