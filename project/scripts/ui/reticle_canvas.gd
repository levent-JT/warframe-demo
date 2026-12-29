class_name ReticleCanvas
extends Control

var _rng := RandomNumberGenerator.new()

# THE FINALS minimalist 2D center reticle canvas:
# Dark-outlined crisp white dynamic hipfire crosshair + pinpoint ADS dot,
# 3x / 2x optical scopes, Delta Force 1x optics, Bow 5-tier 2.5s charge arc,
# Smart Pistol 50m FOV Titanfall lock-on brackets, hitmarker, speed lines & parkour gauges.

const DIAGONALS: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
const CARDINALS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
const ClassicScope = preload("res://scripts/ui/scopes/classic_scope.gd")
const PhantomScope = preload("res://scripts/ui/scopes/phantom_scope.gd")
const DeltaOptics = preload("res://scripts/ui/scopes/delta_optics.gd")
const SPEED_LINE_THRESHOLD := 0.05

var _player: PlayerController
var _ui_font: Font
var _speed_seeds: Array[Dictionary] = []

var _heavy := false
var _hitmarker_timer: float = 0.0
var _hitmarker_kill: bool = false
var _hitmarker_headshot: bool = false
var _hit_age: float = 1.0
var _kill_time: float = 0.0
var _kill_head: bool = false
var _scope_time: float = 0.0

func setup(p: PlayerController, ui_font: Font) -> void:
	_player = p
	_ui_font = ui_font if ui_font else ThemeDB.fallback_font
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_speed_seeds.clear()
	for i: int in 36:
		_speed_seeds.append({
			"angle": (float(i) / 36.0) * TAU + _rng.randf_range(-0.06, 0.06),
			"speed": _rng.randf_range(1.6, 3.8),
			"offset": _rng.randf(),
			"len": _rng.randf_range(0.09, 0.20),
		})

func trigger_hitmarker(killed: bool, is_headshot: bool, heavy := false) -> void:
	_heavy = heavy
	_hitmarker_timer = 0.24 if (killed or is_headshot) else 0.13
	_hit_age = 0.0
	if killed:
		_kill_time = 0.58
		_kill_head = is_headshot
	_hitmarker_kill = killed
	_hitmarker_headshot = is_headshot

func tick(dt: float) -> void:
	if _player == null:
		return
	_scope_time += dt
	_hit_age += dt
	_kill_time = maxf(0.0, _kill_time - dt)
	_hitmarker_timer -= dt

	if _player.speed_lines_intensity > SPEED_LINE_THRESHOLD and is_visible_in_tree():
		for s: Dictionary in _speed_seeds:
			s["offset"] = fmod(float(s["offset"]) + dt * float(s["speed"]) * (0.8 + _player.speed_lines_intensity), 1.0)

	queue_redraw()

func _draw() -> void:
	if _player == null:
		return
	var c: Vector2 = size * 0.5
	var pulse: float = 5.5 * exp(-20.0 * _hit_age) * cos(_hit_age * 36.0)

	_draw_speed_lines(c)
	_draw_smart_pistol_lock(c)
	_draw_crosshair(c, pulse)
	_draw_bow_charge(c)
	var impact := _player.cam_rig.visual_impact
	if impact.length_squared() > 0.0004:
		var angle := impact.angle()
		var tint := HudStyles.ACCENT_GOLD
		tint.a = minf(0.46, impact.length() * 1.25)
		draw_arc(c, 64.0 + impact.length() * 21.0, angle - 0.46, angle + 0.46, 24, tint, 2.0, true)
	_draw_hitmarker(c + impact * 15.0, pulse)
	_draw_wall_proximity(c)
	_draw_center_ring(c)

func _draw_speed_lines(c: Vector2) -> void:
	var intensity: float = _player.speed_lines_intensity
	if intensity <= SPEED_LINE_THRESHOLD:
		return
	var max_r: float = c.length()
	var is_bj: bool = _player.locomotion == "BULLET_JUMP"
	for s: Dictionary in _speed_seeds:
		var ang: float = float(s["angle"])
		var off: float = float(s["offset"])
		var seg_len: float = float(s["len"])
		var r0: float = max_r * (0.56 + off * 0.30)
		var r1: float = r0 + max_r * seg_len * (0.45 + intensity * 0.60)
		var dir := Vector2(cos(ang), sin(ang))
		var alpha: float = intensity * (1.0 - off) * (0.38 if is_bj else 0.20)
		var col: Color = Color(HudStyles.ACCENT_CYAN.r, HudStyles.ACCENT_CYAN.g, HudStyles.ACCENT_CYAN.b, alpha) if is_bj else Color(0.95, 0.97, 1.0, alpha)
		draw_line(c + dir * r0, c + dir * r1, col, 1.8 if is_bj else 1.2, true)

func _draw_crosshair(c: Vector2, pulse: float) -> void:
	var gun_id := _player.selected_gun
	var uses_1x := _player.active_weapon == "rifle" and WeaponSpecs.uses_optic_1x(gun_id)
	var show_delta_1x := uses_1x and _player.ads_blend > 0.30 and (_player.cam_rig.third_person or not WeaponSpecs.GUN_SPECS.has(gun_id))
	var ch_alpha: float = 0.96 * (1.0 - smoothstep(0.35, 0.90, _player.ads_blend)) if _player.active_weapon == "rifle" else 0.94
	if not show_delta_1x and (_player.cam_rig.third_person or not WeaponSpecs.GUN_SPECS.has(gun_id)):
		ch_alpha = 0.97
	if _player.scoped():
		if gun_id == "awp" and WeaponSpecs.lance_skin == "m200_phantom":
			var flare := clampf(maxf(_hitmarker_timer * 4.6, _kill_time * 1.5), 0.0, 1.0)
			PhantomScope.draw(self, c, pulse, _player, _ui_font, _scope_time, flare)
		else:
			ClassicScope.draw(self, c, _player, _ui_font)
		return
	if show_delta_1x:
		var optic_alpha := smoothstep(0.30, 0.88, _player.ads_blend)
		DeltaOptics.draw(self, c, WeaponSpecs.optic_1x, optic_alpha, _player.recoil_kick, _player.cam_rig.visual_impact)
		return
	if ch_alpha <= 0.02:
		return

	var fg := Color(HudStyles.TEXT_PRIMARY.r, HudStyles.TEXT_PRIMARY.g, HudStyles.TEXT_PRIMARY.b, ch_alpha)
	var bg := Color(0.03, 0.05, 0.08, ch_alpha * 0.82)
	var focal := 0.5 * size.y / tan(deg_to_rad(_player.camera.fov) * 0.5)
	var live_rad := _player.combat_sys.ballistics.get_live_spread(gun_id)

	# Full ADS pinpoint dot (zero spread!) for non-scoped / non-1x weapons
	if _player.active_weapon == "rifle" and live_rad <= 0.0001 and _player.ads_blend > 0.85:
		draw_circle(c, 3.0, bg)
		draw_circle(c, 1.7, HudStyles.ACCENT_CYAN if WeaponSpecs.is_smart_aim(gun_id) else fg)
		return

	# Dynamic hipfire spread crosshair reflecting real angular dispersion cone
	var spread_px := clampf(focal * live_rad, 4.5, 72.0) if _player.active_weapon == "rifle" else 8.0
	var spread: float = maxf(4.5, spread_px + pulse * 0.6 + _player.recoil_kick * 8.0)
	var tick_len: float = 6.5
	if ch_alpha > 0.20:
		var offsets: Array[Vector2] = [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]
		for axis: Vector2 in offsets:
			var p0: Vector2 = c + axis * spread
			var p1: Vector2 = c + axis * (spread + tick_len)
			draw_line(p0 - axis, p1 + axis, bg, 3.6)
			draw_line(p0, p1, fg, 1.6)
	draw_circle(c, 2.5, bg)
	draw_circle(c, 1.4, fg)

func _draw_bow_charge(c: Vector2) -> void:
	if _player.active_weapon != "rifle" or not WeaponSpecs.is_bow(_player.selected_gun):
		return
	var cs := _player.combat_sys
	if not cs.bow_drawing:
		return
	var max_c := 2.5
	var frac := clampf(cs.bow_charge / max_c, 0.0, 1.0)
	var tier := cs.get_bow_tier()
	var dmg := int(roundf(cs.get_bow_damage()))
	var dark := Color(0.02, 0.04, 0.07, 0.78)
	var r := 24.0
	# 5 crisp 0.5s charge segments around center
	for k: int in 5:
		var a0 := -PI * 0.5 + (float(k) / 5.0) * TAU + 0.055
		var a1 := -PI * 0.5 + (float(k + 1) / 5.0) * TAU - 0.055
		draw_arc(c, r, a0, a1, 10, dark, 4.6, true)
		var seg_fill := clampf(frac * 5.0 - float(k), 0.0, 1.0)
		if seg_fill > 0.001:
			var col := HudStyles.ACCENT_CRIMSON if tier >= 5 else (HudStyles.ACCENT_GOLD if k < tier else HudStyles.ACCENT_CYAN)
			draw_arc(c, r, a0, lerpf(a0, a1, seg_fill), 10, col, 2.6, true)
	var label := "%d 伤害 (%.1fs)" % [dmg, cs.bow_charge]
	var lcol := HudStyles.ACCENT_CRIMSON if tier >= 5 else (HudStyles.ACCENT_GOLD if tier >= 2 else HudStyles.ACCENT_CYAN)
	var at := c + Vector2(-72.0, 44.0)
	draw_string_outline(_ui_font, at, label, HORIZONTAL_ALIGNMENT_CENTER, 144, 12, 3, dark)
	draw_string(_ui_font, at, label, HORIZONTAL_ALIGNMENT_CENTER, 144, 12, lcol)

func _draw_smart_pistol_lock(c: Vector2) -> void:
	if _player.active_weapon != "rifle" or not WeaponSpecs.is_smart_aim(_player.selected_gun):
		return
	var cs := _player.combat_sys
	var dark := Color(0.02, 0.05, 0.08, 0.72)
	var cyan := HudStyles.ACCENT_CYAN
	var gold := HudStyles.ACCENT_GOLD
	# Subtle Titanfall-style wide scan frame corners around reticle
	var half := Vector2(minf(size.x * 0.16, 150.0), minf(size.y * 0.16, 95.0))
	var corner := 14.0
	var frame_col := Color(gold.r, gold.g, gold.b, 0.42) if cs.smart_lock_target != null else Color(cyan.r, cyan.g, cyan.b, 0.28)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var p := c + Vector2(half.x * sx, half.y * sy)
			draw_line(p, p + Vector2(-sx * corner, 0.0), frame_col, 1.5, true)
			draw_line(p, p + Vector2(0.0, -sy * corner), frame_col, 1.5, true)

	if cs.smart_lock_target == null or not is_instance_valid(cs.smart_lock_target) or not cs.smart_lock_target.alive:
		return
	var cam := _player.camera
	if cam == null or cam.is_position_behind(cs.smart_lock_point):
		return
	var sp := cam.unproject_position(cs.smart_lock_point)
	var pulse_r := 18.0 + sin(_scope_time * 9.0) * 1.6
	# Tracking lead vector from center reticle to locked enemy
	draw_line(c, sp, Color(cyan.r, cyan.g, cyan.b, 0.26), 1.2, true)
	# Animated lock-on corner brackets + inner target diamond
	var b := 7.0
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var cp := sp + Vector2(pulse_r * sx, pulse_r * sy)
			draw_line(cp, cp + Vector2(-sx * b, 0.0), dark, 3.6, true)
			draw_line(cp, cp + Vector2(0.0, -sy * b), dark, 3.6, true)
			draw_line(cp, cp + Vector2(-sx * b, 0.0), gold, 1.8, true)
			draw_line(cp, cp + Vector2(0.0, -sy * b), gold, 1.8, true)
	var d_pts := PackedVector2Array([
		sp + Vector2(0, -5.0), sp + Vector2(5.0, 0), sp + Vector2(0, 5.0), sp + Vector2(-5.0, 0), sp + Vector2(0, -5.0)
	])
	draw_polyline(d_pts, dark, 3.2, true)
	draw_polyline(d_pts, cyan, 1.6, true)
	var tag := "LOCK %.1fm" % cs.smart_lock_dist
	var tag_pos := sp + Vector2(-52.0, -pulse_r - 7.0)
	draw_string_outline(_ui_font, tag_pos, tag, HORIZONTAL_ALIGNMENT_CENTER, 104, 11, 3, dark)
	draw_string(_ui_font, tag_pos, tag, HORIZONTAL_ALIGNMENT_CENTER, 104, 11, gold)

func _draw_hitmarker(c: Vector2, pulse: float) -> void:
	if _hitmarker_timer > 0.0:
		var fade: float = smoothstep(0.0, 0.07, _hitmarker_timer)
		var base_col: Color = HudStyles.ACCENT_CRIMSON if _hitmarker_kill else (HudStyles.ACCENT_GOLD if _hitmarker_headshot else (HudStyles.ACCENT_CYAN if _heavy else HudStyles.TEXT_PRIMARY))
		var hcol := Color(base_col.r, base_col.g, base_col.b, 0.98 * fade)
		var outline := Color(0.03, 0.05, 0.08, 0.84 * fade)
		var w: float = 2.6 if (_hitmarker_kill or _hitmarker_headshot) else 1.8
		var inner: float = 5.0 + pulse * 0.8
		var outer: float = (14.5 if (_hitmarker_kill or _hitmarker_headshot) else 12.0) + pulse * 0.8
		for diag: Vector2 in DIAGONALS:
			draw_line(c + diag * (inner - 0.8), c + diag * (outer + 0.8), outline, w + 2.0, true)
			draw_line(c + diag * inner, c + diag * outer, hcol, w, true)

	if _kill_time > 0.0:
		var alpha: float = smoothstep(0.0, 0.18, _kill_time)
		var caption: String = "爆头淘汰" if _kill_head else "淘汰确认"
		var tint: Color = HudStyles.ACCENT_GOLD if _kill_head else HudStyles.ACCENT_CRIMSON
		tint.a = alpha
		var at: Vector2 = c + Vector2(-60.0, -44.0 - 10.0 * (0.58 - _kill_time))
		draw_string_outline(_ui_font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, 120, 14, 4, Color(0.03, 0.05, 0.08, alpha * 0.90))
		draw_string(_ui_font, at, caption, HORIZONTAL_ALIGNMENT_CENTER, 120, 14, tint)

func _draw_wall_proximity(c: Vector2) -> void:
	if _player.is_on_floor() or not _player.wall_probe_hit:
		return
	var bg := Color(0.03, 0.05, 0.08, 0.65)
	var wc := Color(HudStyles.ACCENT_GOLD.r, HudStyles.ACCENT_GOLD.g, HudStyles.ACCENT_GOLD.b, 0.94)
	if _player.wall_probe_side == "left":
		draw_arc(c, 48.0, PI * 0.80, PI * 1.20, 16, bg, 4.4, true)
		draw_arc(c, 48.0, PI * 0.80, PI * 1.20, 16, wc, 2.4, true)
	elif _player.wall_probe_side == "right":
		draw_arc(c, 48.0, -PI * 0.20, PI * 0.20, 16, bg, 4.4, true)
		draw_arc(c, 48.0, -PI * 0.20, PI * 0.20, 16, wc, 2.4, true)
	elif _player.wall_probe_side == "front":
		draw_arc(c, 48.0, -PI * 0.70, -PI * 0.30, 16, bg, 4.4, true)
		draw_arc(c, 48.0, -PI * 0.70, -PI * 0.30, 16, wc, 2.4, true)

func _draw_center_ring(c: Vector2) -> void:
	if _player.reload_timer > 0.0:
		var prog: float = 1.0 - (_player.reload_timer / maxf(0.01, _player.reload_duration))
		draw_arc(c, 30.0, 0.0, TAU, 36, Color(0.03, 0.05, 0.08, 0.55), 3.6, true)
		draw_arc(c, 30.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 36, HudStyles.ACCENT_GOLD, 2.2, true)
		return

	var show_arc: bool = _player.locomotion == "AIM_GLIDE" or _player.locomotion == "WALL_LATCH" or _player.aim_glide_energy < 0.98 or _player.wall_latch_energy < 0.98
	if show_arc:
		var e: float = _player.wall_latch_energy if _player.locomotion == "WALL_LATCH" else _player.aim_glide_energy
		var col: Color = HudStyles.ACCENT_GOLD if _player.locomotion == "WALL_LATCH" else HudStyles.ACCENT_CYAN
		draw_arc(c, 36.0, 0.0, TAU, 36, Color(0.03, 0.05, 0.08, 0.48), 3.8, true)
		if e > 0.01:
			draw_arc(c, 36.0, -PI * 0.5, -PI * 0.5 + TAU * e, 36, col, 2.2, true)
