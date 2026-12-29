class_name ArenaLayout
extends RefCounted

# Gen-2 Clean Stylized Modern Arena Layout (THE FINALS Practice Range / Skyway Stadium).
# Preserves 100% EXACT gameplay collision dimensions & parkour clearances across all 5 sectors
# and all 10 Keqing & Nahida spawn positions, with zero rusty military clutter.

func build(parent: Node3D, batcher: MeshBatcher, prefabs: ArenaPrefabs, signs: SignageKit, sign_font: Font) -> Array[Dictionary]:
	var zones: Array[Dictionary] = []

	_build_sectors(batcher, prefabs, signs, zones)
	_build_plaza_architectural_accents(batcher)
	batcher.flush()
	_spawn_target_bots(parent, sign_font)

	return zones

func _build_sectors(b: MeshBatcher, p: ArenaPrefabs, signs: SignageKit, zones: Array[Dictionary]) -> void:
	# Clean pale-slate plaza deck (top at y = 0.0) + stadium perimeter + Skyway horizon skyline
	b.add_box(Vector3(0.0, -1.0, 0.0), Vector3(130.0, 2.0, 130.0), "floor", true, false)
	p.add_stadium_perimeter_and_skyline(65.0, 20.0, 2.0)
	p.add_athletic_court_markings()

	# =========================================================================
	# SECTOR 01 (CENTER): SPAWN PLAZA & MELEE COMBAT / ANYTIME CANCEL PIT
	# =========================================================================
	zones.append({
		"name": "SECTOR 01 // 中央广场 & 近战打断训练区",
		"min_x": -16.0, "max_x": 16.0, "min_z": -6.0, "max_z": 34.0,
	})
	signs.add_sector_sign(Vector3(-11.0, 4.2, -3.5), 18.0, "01", "COMBAT PIT", "E 近战/下砸 · Alt滑铲 · Ctrl翻滚打断", "accent_red", 0.0)
	signs.add_floor_range_marker(Vector3(-7.4, 0.0, 5.0), "10M")
	signs.add_floor_range_marker(Vector3(-7.4, 0.0, -2.5), "20M")

	# Exact-collision chamfered alabaster cover barriers + center podium dais
	p.add_clean_cover(Vector3(-6.2, 0.72, 4.0), Vector3(4.2, 1.44, 0.9))
	p.add_clean_cover(Vector3(6.2, 0.72, 4.0), Vector3(4.2, 1.44, 0.9))
	p.add_center_dais(Vector3(0.0, 0.52, 0.0), Vector3(3.6, 1.04, 3.6))

	# =========================================================================
	# SECTOR 02 (WEST): DOWNHILL RAMP & LOW-CLEARANCE SLIDE TRACK (Alt)
	# =========================================================================
	zones.append({
		"name": "SECTOR 02 // Alt 滑铲通道 & 斜坡动量赛道",
		"min_x": -58.0, "max_x": -16.0, "min_z": -28.0, "max_z": 32.0,
	})
	signs.add_sector_sign(Vector3(-24.0, 4.8, 17.0), 26.0, "02", "SLIDE TRACK", "Alt 高速滑铲穿梁 · Alt+Space 子弹跳", "accent_gold", 0.0)

	p.add_clean_building(Vector3(-34.0, 2.5, 24.0), Vector3(10.0, 5.0, 10.0), "concrete", "accent_gold", {
		"rail_sides": ["+z", "-x"],
		"rail_gap": 0.0,
		"add_sky_crown": true,
		"crown_corner": Vector2(-1.0, 1.0),
	})
	b.add_ramp(Vector3(-34.0, 0.0, 11.0), Vector3(8.0, 5.0, 16.0), "+z", "ramp", "accent_gold")
	b.add_ramp(Vector3(-23.0, 0.0, 24.0), Vector3(12.0, 5.0, 6.0), "-x", "ramp", "accent_gold")

	# 3 Modern Stadium Slide Arches (100% exact 1.32m Alt-slide clearance!)
	for gz: float in [-2.0, -9.0, -16.0]:
		p.add_slide_arch(-34.0, gz)

	# Sleek longitudinal architectural tie rails uniting the 3 slide portals
	for sx: float in [-39.2, -28.8]:
		b.add_box(Vector3(sx, 4.52, -9.0), Vector3(0.32, 0.24, 16.2), "dark_steel", false, true)
		b.add_box(Vector3(sx, 4.68, -9.0), Vector3(0.14, 0.08, 16.0), "accent_gold", false, false)

	# Launch kicker ramp after slide track
	b.add_ramp(Vector3(-34.0, 0.0, -24.5), Vector3(8.0, 2.5, 7.5), "-z", "ramp", "accent_red")

	# =========================================================================
	# SECTOR 03 (NORTH): 36m PARALLEL WALL-HOP & WALL-LATCH CANYON
	# =========================================================================
	zones.append({
		"name": "SECTOR 03 // 蹬墙跳 & 贴墙吸附长廊",
		"min_x": -18.0, "max_x": 18.0, "min_z": -60.0, "max_z": -10.0,
	})
	signs.add_sector_sign(Vector3(0.0, 6.2, -13.5), 0.0, "03", "WALL-HOP CANYON", "贴墙按住 Space 连蹬 · 右键贴墙悬停", "accent_red", 3.0, 8.6, true)

	p.add_clean_building(Vector3(0.0, 1.5, -13.0), Vector3(12.0, 3.0, 5.0), "concrete", "accent_red", {
		"rail_sides": ["-x", "+x"],
		"rail_gap": 0.0,
	})
	b.add_ramp(Vector3(0.0, 0.0, -8.0), Vector3(6.0, 3.0, 5.0), "-z", "ramp", "accent_red")

	# Parallel grooved matte-charcoal wall-run walls framed in alabaster ribs + crimson chevrons
	p.add_wall_run_panel(Vector3(-7.6, 6.8, -33.0), Vector3(1.6, 13.6, 35.0), 1.0, "accent_red", "chevron_red", false)
	p.add_wall_run_panel(Vector3(7.6, 6.8, -33.0), Vector3(1.6, 13.6, 35.0), -1.0, "accent_red", "chevron_red", false)

	# 4 Light & Airy White Stadium Sky-Arches overhead (bright open azure daylight!)
	for az: float in [-19.5, -28.5, -37.5, -46.5]:
		p.add_sky_truss_arch(0.0, az, 16.8, 13.55, "accent_red" if az > -33.0 else "accent_gold")

	# Mid-canyon suspended landing deck + slim architectural tension cables
	p.add_floating_platform(Vector3(0.0, 4.6, -33.0), Vector3(4.4, 0.7, 4.4), "accent_gold", [])
	for sx: float in [-2.05, 2.05]:
		for sz: float in [-35.05, -30.95]:
			b.add_cylinder_between(Vector3(sx, 4.95, sz), Vector3(sx * 1.12, 13.55, sz), 0.04, "trim_metal", false)

	# Terminal elevated stadium vantage deck
	p.add_clean_building(Vector3(0.0, 5.5, -54.0), Vector3(15.0, 11.0, 7.5), "concrete", "accent_red", {
		"rail_sides": ["-z", "-x", "+x"],
		"rail_gap": 0.0,
		"add_sky_crown": true,
		"crown_corner": Vector2(1.0, -1.0),
	})

	# =========================================================================
	# SECTOR 04 (EAST): BULLET JUMP VERTICAL TOWER & 24m VERTICAL CLIMB WALL
	# =========================================================================
	zones.append({
		"name": "SECTOR 04 // 子弹跳垂直塔 & 爬墙竖井",
		"min_x": 18.0, "max_x": 60.0, "min_z": -30.0, "max_z": 30.0,
	})
	signs.add_sector_sign(Vector3(24.0, 5.2, 16.0), -36.0, "04", "VERTICAL TOWER", "低头 Alt+Space 冲天跳 · 垂直连蹬登顶", "accent_red", 0.0)

	p.add_clean_building(Vector3(28.0, 2.5, 8.0), Vector3(9.5, 5.0, 9.5), "concrete", "accent_red", {
		"rail_sides": ["+z", "-x"],
		"rail_gap": 4.2,
	})
	p.add_clean_building(Vector3(38.0, 5.0, -4.0), Vector3(9.5, 10.0, 9.5), "concrete", "accent_gold", {
		"rail_sides": ["+x", "+z"],
		"rail_gap": 4.2,
	})
	p.add_clean_building(Vector3(27.0, 7.5, -16.0), Vector3(10.0, 15.0, 10.0), "concrete", "accent_red", {
		"rail_sides": ["-x", "-z"],
		"rail_gap": 4.4,
		"add_sky_crown": true,
		"crown_corner": Vector2(-1.0, -1.0),
	})
	p.add_clean_building(Vector3(44.0, 10.5, -20.0), Vector3(12.0, 21.0, 10.0), "white_panel", "accent_gold", {
		"rail_sides": ["-z", "+x"],
		"rail_gap": 4.8,
		"add_sky_crown": true,
		"crown_corner": Vector2(1.0, -1.0),
	})

	# Sheer 24m Vertical Wall-Hop Climb Wall + Rebound Chimney with upward chevrons
	p.add_wall_run_panel(Vector3(51.5, 12.0, -2.0), Vector3(2.0, 24.0, 16.0), -1.0, "accent_gold", "chevron_gold", true)
	p.add_wall_run_panel(Vector3(45.5, 11.5, 4.0), Vector3(1.5, 23.0, 6.0), 1.0, "accent_red", "chevron_red", true)

	# =========================================================================
	# SECTOR 05 (SOUTH): LONG-GAP MOMENTUM CHAINING SKY ISLANDS
	# =========================================================================
	zones.append({
		"name": "SECTOR 05 // 空中动量接力跳台",
		"min_x": -58.0, "max_x": 58.0, "min_z": 32.0, "max_z": 62.0,
	})
	signs.add_sector_sign(Vector3(14.0, 4.6, 35.0), 180.0, "05", "SKY ISLANDS", "滑铲 → 子弹跳 → 二段跳 → 空滚 → 滑翔", "accent_gold", 0.0)

	p.add_floating_platform(Vector3(36.0, 5.5, 39.0), Vector3(10.0, 1.2, 10.0), "accent_gold", ["+z", "+x"])
	p.add_floating_platform(Vector3(12.0, 8.0, 47.0), Vector3(10.0, 1.2, 10.0), "accent_red", ["+z", "-z"])
	p.add_floating_platform(Vector3(-14.0, 10.5, 45.0), Vector3(11.0, 1.2, 11.0), "accent_gold", ["+z", "-z"])
	p.add_floating_platform(Vector3(-38.0, 8.0, 43.0), Vector3(10.0, 1.2, 10.0), "accent_red", ["+z", "-x"])

	# Tapered architectural charcoal support piers with diagonal V-struts
	p.add_architectural_pier(Vector3(36.0, 2.5, 39.0), Vector3(2.4, 5.0, 2.4), "dark_steel")
	p.add_architectural_pier(Vector3(12.0, 3.7, 47.0), Vector3(2.4, 7.4, 2.4), "dark_steel")
	p.add_architectural_pier(Vector3(-14.0, 5.0, 45.0), Vector3(2.4, 10.0, 2.4), "dark_steel")
	p.add_architectural_pier(Vector3(-38.0, 3.7, 43.0), Vector3(2.4, 7.4, 2.4), "dark_steel")

func _build_plaza_architectural_accents(b: MeshBatcher) -> void:
	# Minimalist THE FINALS stadium plaza monoliths & clean flanking range fins (zero clutter!)
	for sx: float in [-1.0, 1.0]:
		var accent := "accent_red" if sx < 0.0 else "accent_gold"
		# Sculpted white-and-charcoal architectural range wing pylons flanking Sector 01 outer edge
		var px := sx * 14.8
		b.add_chamfered_box(Vector3(px, 3.4, 7.2), Vector3(0.90, 6.8, 1.80), 0.10, "white_panel", true, true)
		b.add_box(Vector3(px, 0.22, 7.2), Vector3(1.16, 0.44, 2.10), "dark_steel", false, true)
		b.add_box(Vector3(px - sx * 0.46, 3.6, 7.2), Vector3(0.08, 5.4, 0.24), accent, false, false)

		# Clean minimalist low architectural seating/staging blocks flanking Spawn outer sides
		b.add_chamfered_box(Vector3(sx * 11.4, 0.46, 15.8), Vector3(1.15, 0.92, 4.4), 0.09, "white_panel", true, true)
		b.add_box(Vector3(sx * 11.4, 0.12, 15.8), Vector3(1.26, 0.24, 4.55), "dark_steel", false, true)
		b.add_box(Vector3(sx * 11.4 - sx * 0.58, 0.78, 15.8), Vector3(0.06, 0.09, 3.8), accent, false, false)

func _spawn_target_bots(parent: Node3D, sign_font: Font) -> void:
	# Authentic HD Genshin Impact Character Models: Keqing (刻晴) & Nahida (纳西妲)
	var keqing_scene := load("res://assets/genshin/keqing/keqing.glb") as PackedScene
	var nahida_scene := load("res://scenes/nahida.tscn") as PackedScene

	# 10 crisp HD characters (5 Keqing + 5 Nahida) — 100% EXACT gameplay positions & patrols
	var specs := [
		["keqing", Vector3(-3.2, 0.0, 9.5), Vector3.ZERO, 0.0, 0.0],
		["nahida", Vector3(3.2, 0.0, 9.5), Vector3.ZERO, 0.0, 0.0],
		["keqing", Vector3(0.0, 0.0, 5.0), Vector3(1, 0, 0), 4.2, 2.8],
		["nahida", Vector3(0.0, 0.0, -2.5), Vector3(1, 0, 0), 6.2, 3.4],
		["keqing", Vector3(-34.0, 0.0, -5.5), Vector3.ZERO, 0.0, 0.0],
		["nahida", Vector3(-34.0, 0.0, -14.0), Vector3(1, 0, 0), 2.8, 2.4],
		["keqing", Vector3(0.0, 11.0, -54.0), Vector3(1, 0, 0), 4.2, 2.3],
		["nahida", Vector3(28.0, 5.0, 8.0), Vector3.ZERO, 0.0, 0.0],
		["keqing", Vector3(44.0, 21.0, -20.0), Vector3.ZERO, 0.0, 0.0],
		["nahida", Vector3(12.0, 8.6, 47.0), Vector3.ZERO, 0.0, 0.0],
	]
	for item in specs:
		var sp: Array = item
		var kind: String = sp[0]
		var bot := TargetBot.new()
		bot.position = sp[1] as Vector3
		bot.setup(kind, nahida_scene if kind == "nahida" else keqing_scene, sign_font, sp[2] as Vector3, float(sp[3]), float(sp[4]))
		bot.add_to_group("target_bots")
		parent.add_child(bot)
