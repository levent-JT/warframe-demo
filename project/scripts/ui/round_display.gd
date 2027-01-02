extends Control

const WindIndicator = preload("res://scripts/ui/wind_indicator.gd")
const ZoneIndicator = preload("res://scripts/ui/zone_indicator.gd")
const OnlineRoom = preload("res://scripts/network/online_room.gd")
const HealthShield = preload("res://scripts/core/health_shield_component.gd")

var room: OnlineRoom
var session
var player: PlayerController
var font: Font
var overlay := true
var hide_respawn_banner := false

func setup(face: Font, p: PlayerController = null) -> void:
	font = face
	player = p
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _text(caption: String, x: float, y: float, pixels: int, tint: Color, width := 240.0, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	draw_string(font,Vector2(x,y),caption,align,width,pixels,tint)

func _draw() -> void:
	var has_session := is_instance_valid(session)
	if not has_session and not is_instance_valid(player):
		return
	var mid := size.x/2
	var ink := Color(0.025,0.055,0.096,0.88)
	var cyan := Color("4be3ff")
	var mint := Color("59f2a8")
	var pink := Color("ff5d6c")
	var gold := Color("ffd45c")
	if overlay:
		if not has_session or session.seconds<=0:
			return
		var count: int = session.scores.size()
		var order: Array[int] = []
		order.resize(count)
		for idx: int in count:
			order[idx] = idx
		order.sort_custom(func(a: int, b: int) -> bool: return session.scores[a] > session.scores[b])
		var x := size.x-390
		draw_rect(Rect2(x, 92, 348, 95 + count * 45), ink)
		_text("本局得分", x, 138, 21, cyan, 348)
		for i: int in count:
			var slot: int = order[i]
			var tint := Color.WHITE if slot else cyan
			_text("%02d     %s" % [i + 1, session.NAMES[slot]], x, 190 + i * 45, 18, tint, 186)
			_text(str(session.scores[slot]), x + 210, 190 + i * 45, 19, tint, 112)
		return

	if has_session:
		draw_rect(Rect2(mid-175,18,350,42),ink)
		var lead: int = session.scores.max()
		_text("你    %02d" % session.scores[0],mid-175,45,17,cyan,105)
		_text("目标   %d" % session.GOAL,mid-65,45,15,Color.WHITE,130)
		_text("领先   %02d" % lead,mid+65,45,16,pink,105)
		if session.feed_time>0:
			draw_rect(Rect2(mid-100,65,200,32),ink)
			_text(session.message,mid-100,87,15,Color.WHITE,200)

	if is_instance_valid(player):
		WindIndicator.draw(self, font, player, 102.0 if has_session else 18.0)

	var online := is_instance_valid(room) and room.active
	var zone: ZoneIndicator.Zone = room.zone if online else (session.zone if has_session else null)
	var vitals: HealthShield = room.vitals if online else (session.player_vitals if has_session else null)
	var exposed := false
	if zone and vitals.alive and not hide_respawn_banner:
		exposed = zone.outside(player.global_position)
		ZoneIndicator.draw(self, font, player, zone, room.respawn_flash if online else 0.0)

	# Unified Warframe-style Dual Shield (100) + Mobility-Scaled Health (25..175) Vitals Panel
	var cur_max_hp: float = vitals.max_hp if vitals else (player.config.get_max_health() if player and player.config else ParkourConfig.BASE_HEALTH)
	var cur_hp: float = vitals.hp if vitals else cur_max_hp
	var cur_max_sh: float = vitals.max_shield if vitals else ParkourConfig.BASE_SHIELD
	var cur_sh: float = vitals.shield if vitals else cur_max_sh
	var sh_delay: float = vitals.shield_delay if vitals else 0.0
	var mob: float = player.config.mobility if (is_instance_valid(player) and player.config) else ParkourConfig.DEFAULT_MOBILITY

	var hp_ratio := clampf(cur_hp / maxf(1.0, cur_max_hp), 0.0, 1.0)
	var sh_ratio := clampf(cur_sh / maxf(1.0, cur_max_sh), 0.0, 1.0)

	var px := 22.0
	var py := size.y - 102.0
	var pw := 292.0
	var ph := 80.0
	draw_rect(Rect2(px, py, pw, ph), ink)
	draw_rect(Rect2(px, py, 3.0, ph), cyan if sh_ratio > 0.01 else pink)

	# Shield row
	var sh_col := cyan if sh_ratio > 0.01 else Color(0.55, 0.65, 0.74, 0.75)
	_text("护盾  %03d / %03d" % [ceili(cur_sh), roundi(cur_max_sh)], px + 14.0, py + 23.0, 14, sh_col, 150.0, HORIZONTAL_ALIGNMENT_LEFT)
	var sh_tag := ""
	var sh_tag_col := Color(0.70, 0.80, 0.88)
	if has_session and session.protection > 0.0:
		sh_tag = "保护 %.1fs" % session.protection
		sh_tag_col = Color.WHITE
	elif cur_sh < cur_max_sh - 0.1:
		if sh_delay > 0.0:
			sh_tag = "回盾 %.1fs" % sh_delay
			sh_tag_col = gold
		else:
			sh_tag = "+30/s"
			sh_tag_col = cyan
	else:
		sh_tag = "机动 %.1f×" % mob
	_text(sh_tag, px + 168.0, py + 23.0, 12, sh_tag_col, 110.0, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(px + 14.0, py + 30.0, pw - 28.0, 7.0), Color("24364a"))
	draw_rect(Rect2(px + 14.0, py + 30.0, (pw - 28.0) * sh_ratio, 7.0), cyan)

	# Health row
	var hp_col := mint if (has_session and session.heal_flash > 0.05) else (Color.WHITE if hp_ratio > 0.35 else pink)
	var hp_bar_col := mint if (has_session and session.heal_flash > 0.05) else (Color("e8f2ff") if hp_ratio > 0.35 else pink)
	if exposed:
		hp_col = pink
		hp_bar_col = pink
	var hp_display := maxi(1, ceili(cur_hp - 0.000001)) if cur_hp > 0.0 else 0
	_text("生命  %03d / %03d" % [hp_display, roundi(cur_max_hp)], px + 14.0, py + 58.0, 15, hp_col, 150.0, HORIZONTAL_ALIGNMENT_LEFT)
	if has_session and session.heal_flash > 0.05:
		_text("击杀回满", px + 168.0, py + 58.0, 12, mint, 110.0, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_text("总计 %d" % [hp_display + ceili(cur_sh)], px + 168.0, py + 58.0, 12, Color(0.68, 0.78, 0.86), 110.0, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(px + 14.0, py + 65.0, pw - 28.0, 7.0), Color("3a2530"))
	draw_rect(Rect2(px + 14.0, py + 65.0, (pw - 28.0) * hp_ratio, 7.0), hp_bar_col)

	if has_session:
		if session.hurt > 0.0:
			draw_rect(Rect2(Vector2.ZERO,size),Color(1,0.18,0.09,session.hurt*0.42))
		if session.shield_broken_flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO,size),Color(0.20,0.82,1.0,session.shield_broken_flash*0.26))
		if session.heal_flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO,size),Color(0.24,0.96,0.62,session.heal_flash*0.14))
		if session.respawn>0 and not hide_respawn_banner:
			draw_rect(Rect2(mid-170,size.y*0.54,340,58),ink)
			_text("重新部署    %.1f s" % session.respawn,mid-170,size.y*0.54+37,20,Color.WHITE,340)
