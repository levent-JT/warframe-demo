extends RefCounted

# Movement datagrams stay fixed-width. Reliable appearance messages contain
# short ASCII catalog keys only. No Variant/object decoding or asset paths.
const Frame = preload("res://scripts/player/player_input_frame.gd")
const Roster = preload("res://scripts/characters/roster.gd")
const Wind = preload("res://scripts/world/wind_chant.gd")
const Zone = preload("res://scripts/world/safe_zone.gd")
const HealthShield = preload("res://scripts/core/health_shield_component.gd")
const Files = preload("res://scripts/core/cosmetic_files.gd")
const WIND_SIZE := 16
const WIND_FLAG := 0x80
# Snapshot byte 7 packs wind, a three-bit arena ID and a four-bit player count.
# Keep IDs in sync with CircuitMaps without preloading client-side layouts.
const VERSION := 7
const CITY := 1
const DUEL := 2
const MAP_SHIFT := 4
const COUNT_MASK := 0x0f
const DISCONNECT_FULL := 1
const MAX_HELLO := 7 + 4 * (1 + 48)
const PORT := 24570
const RATE := 32
const CAPACITY := 12
const HISTORY := 8
const INPUT_SIZE := 54
const RECORD := 80
const HEADER := 26
const MOVE_EDGES := 16
const COMBAT_INPUT := MOVE_EDGES + HISTORY
const VIEW_TICK := COMBAT_INPUT + HISTORY
const AIM_ORIGIN := VIEW_TICK + 4
const AIM_DIRECTION := AIM_ORIGIN + 12
const PRESS_MASK := 7 # Tap, reload, melee.
const HOLD_FIRE := 8
const SECONDARY := 16
# The high nibble of movement flags travels in both directions. Three
# bits count spawns, the last bit distinguishes poison from a fall reset.
const POISON_RESPAWN := 8
const VITAL_SCALE := 16.0 # 10 HP/s at 32 Hz is exactly 5 units per tick.
const MODES := ["IDLE", "RUN", "SPRINT", "CROUCH", "SLIDE", "AIR", "AIR_SLIDE",
	"AIM_GLIDE", "ROLL", "BULLET_JUMP", "DOUBLE_JUMP", "WALL_HOP", "WALL_LATCH", "MANTLE", "HARD_LAND"]
const ROLLS := ["FORWARD", "SIDE_L", "SIDE_R", "BACKFLIP", "GLIDE_ROLL"]
const WALLS := ["NONE", "CLIMB", "DASH", "LATCH"]
const COMBAT := ["NONE", "MELEE_1", "MELEE_2", "MELEE_3", "MELEE_SPIN", "MELEE_AIR",
	"MELEE_AIR_2", "MELEE_WALL", "MELEE_SLAM_DIVE", "MELEE_SLAM_RECOVERY"]
static var _heroes := Roster.NAMES.keys()
static var _secondaries := LoadoutManager.secondary_weapons()

static func capacity_for(map_id: int) -> int:
	match map_id:
		CITY: return CAPACITY
		DUEL: return 2
	return 0

static func snapshot_map(b: PackedByteArray) -> int:
	return (b[7] & ~WIND_FLAG) >> MAP_SHIFT if b.size() >= HEADER else 0

static func hello(hero: String, gun: String, mobility: float, loadout: Dictionary = {}) -> PackedByteArray:
	# The shared template index is authoritative for collision and movement.
	# A custom character ID only changes which local model a client presents.
	var secondary: Variant = loadout.get("secondary", WeaponSpecs.DEFAULT_SECONDARY)
	if not _heroes.has(hero) or not WeaponSpecs.GUN_ORDER.has(gun) or WeaponSpecs.is_secondary(gun):
		return PackedByteArray()
	if not secondary is String or not _secondaries.has(secondary) or not is_finite(mobility):
		return PackedByteArray()
	var tier := roundi(mobility * 10)
	if not _valid_mobility(tier): return PackedByteArray()
	var b := PackedByteArray([87, 71, VERSION, _heroes.find(hero),
		WeaponSpecs.GUN_ORDER.find(gun), tier, _secondaries.find(secondary)])
	var optic: Variant = WeaponSpecs.Skins.DEFAULT_OPTIC_1X
	if WeaponSpecs.is_scoped(gun):
		optic = loadout.get("optic_scope", "auto")
	elif WeaponSpecs.uses_optic_1x(gun):
		optic = loadout.get("optic_1x", optic)
	var skin: Variant = loadout.get("primary_skin", WeaponSpecs.Skins.default_skin_for_weapon(gun))
	var side_skin: Variant = loadout.get("secondary_skin", WeaponSpecs.Skins.default_skin_for_weapon(secondary))
	for key in [loadout.get("character_id", "default"), skin, optic, side_skin]:
		if not Files.valid_id(key): return PackedByteArray()
		b.append(key.length())
		b.append_array(key.to_ascii_buffer())
	return b

static func _valid_mobility(code: int) -> bool:
	return code >= roundi(ParkourConfig.MOBILITY_MIN * 10) and code <= roundi(ParkourConfig.MOBILITY_MAX * 10)

static func valid_hello(b: PackedByteArray) -> bool:
	return not _identity(b).is_empty()

static func secondary_for(b: PackedByteArray) -> String:
	return _secondaries[b[6]]

static func _valid_loadout(primary: int, secondary: int) -> bool:
	return primary < WeaponSpecs.GUN_ORDER.size() and not WeaponSpecs.is_secondary(WeaponSpecs.GUN_ORDER[primary]) \
			and secondary < _secondaries.size()

static func _identity(b: PackedByteArray) -> Dictionary:
	if b.size() < 15 or b.size() > MAX_HELLO or b[0] != 87 or b[1] != 71 or b[2] != VERSION:
		return {}
	if b[3] >= _heroes.size() or not _valid_loadout(b[4], b[6]) or not _valid_mobility(b[5]):
		return {}
	var profile := {"hero": _heroes[b[3]], "gun": WeaponSpecs.GUN_ORDER[b[4]], "secondary": secondary_for(b)}
	var at := 7
	for field in ["character_id", "primary_skin", "optic", "secondary_skin"]:
		if at >= b.size(): return {}
		var length := b[at]
		at += 1
		if at + length > b.size(): return {}
		var key := b.slice(at, at+length).get_string_from_ascii()
		if key.length() != length or not Files.valid_id(key): return {}
		profile[field] = key
		at += length
	return profile if at == b.size() else {}

# Server assigns the slot, then forwards the validated hello unchanged.
# Reliable ordering keeps a leave (slot only) behind its corresponding join.
static func appearance(slot: int, profile := PackedByteArray()) -> PackedByteArray:
	var b := PackedByteArray([0, 0])
	b.encode_u16(0, slot)
	b.append_array(profile)
	return b

static func read_appearance(b: PackedByteArray) -> Dictionary:
	if b.size() < 2 or b.size() > MAX_HELLO + 2: return {}
	var slot := b.decode_u16(0)
	if slot == 0: return {}
	if b.size() == 2: return {"slot": slot, "left": true}
	var profile := _identity(b.slice(2))
	if profile.is_empty(): return {}
	profile.slot = slot
	return profile

static func encode(f: Frame, history: PackedByteArray, life := 0, combat_history := PackedByteArray(),
		view_tick := 0, aim_origin := Vector3.ZERO, aim_direction := Vector3.FORWARD) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(INPUT_SIZE)
	b.encode_u32(0, f.tick)
	b.encode_float(4, wrapf(f.yaw, -PI, PI))
	b.encode_float(8, f.pitch)
	b.encode_s8(12, int(f.move_axes.x))
	b.encode_s8(13, int(f.move_axes.y))
	b[14] = (f.buttons & 15) | (life << 4)
	b[15] = VERSION
	for i in mini(HISTORY, history.size()):
		b[MOVE_EDGES+i] = history[i]
	for i in mini(HISTORY, combat_history.size()):
		b[COMBAT_INPUT+i] = combat_history[i]
	if f.has_button(Frame.BTN_FIRE): b[COMBAT_INPUT] |= HOLD_FIRE
	if f.weapon_slot == 1: b[COMBAT_INPUT] |= SECONDARY
	b.encode_u32(VIEW_TICK, view_tick)
	b.encode_float(AIM_ORIGIN, aim_origin.x)
	b.encode_float(AIM_ORIGIN+4, aim_origin.y)
	b.encode_float(AIM_ORIGIN+8, aim_origin.z)
	_vector(b, AIM_DIRECTION, aim_direction)
	return b

static func aim_point(b: PackedByteArray) -> Vector3:
	return Vector3(b.decode_float(AIM_ORIGIN), b.decode_float(AIM_ORIGIN+4), b.decode_float(AIM_ORIGIN+8))

static func aim_ray(b: PackedByteArray) -> Vector3:
	return _read(b, AIM_DIRECTION)

static func decode(b: PackedByteArray, life := 0) -> Frame:
	if b.size() != INPUT_SIZE or b[15] != VERSION or (b[14] >> 4) != life:
		return null
	for i in HISTORY:
		if b[COMBAT_INPUT+i] > (PRESS_MASK | HOLD_FIRE | SECONDARY): return null
	var origin := aim_point(b)
	var ray := aim_ray(b)
	if not origin.is_finite() or origin.length_squared() > 1000000 or not ray.is_finite() or absf(ray.length_squared()-1.0) > 0.003:
		return null
	var f := Frame.new()
	f.tick = b.decode_u32(0)
	f.yaw = b.decode_float(4)
	f.pitch = b.decode_float(8)
	f.move_axes = Vector2(b.decode_s8(12), b.decode_s8(13))
	f.buttons = b[14] & 15
	if b[COMBAT_INPUT] & HOLD_FIRE: f.buttons |= Frame.BTN_FIRE
	f.weapon_slot = int((b[COMBAT_INPUT] & SECONDARY) != 0)
	if not is_finite(f.yaw) or not is_finite(f.pitch) or absf(f.yaw) > 3.15 or absf(f.pitch) > 1.58:
		return null
	if maxf(absf(f.move_axes.x), absf(f.move_axes.y)) > 1:
		return null
	return f

static func _vector(b: PackedByteArray, at: int, v: Vector3) -> void:
	b.encode_half(at, v.x)
	b.encode_half(at+2, v.y)
	b.encode_half(at+4, v.z)

static func _read(b: PackedByteArray, at: int) -> Vector3:
	return Vector3(b.decode_half(at), b.decode_half(at+2), b.decode_half(at+4))

static func snapshot(tick: int, actors: Array, wind: Wind, zone: Zone, map_id := CITY) -> PackedByteArray:
	var b := PackedByteArray()
	if actors.is_empty() or actors.size() > capacity_for(map_id): return b
	if map_id == CITY and not zone: return b
	var end := HEADER + RECORD * actors.size()
	var event := map_id == CITY and wind != null and wind.active
	b.resize(end + (WIND_SIZE if event else 0))
	if event:
		b.encode_u16(end, wind.serial)
		b.encode_u16(end+2, mini(roundi(wind.age * RATE), int(Wind.TOTAL * RATE) - 1))
		b.encode_float(end+4, wind.center.x)
		b.encode_float(end+8, wind.center.y)
		b.encode_float(end+12, wind.center.z)
	b.encode_u32(0, tick)
	b[6] = VERSION
	b[7] = actors.size() | (map_id << MAP_SHIFT) | (WIND_FLAG if event else 0)
	var center := zone.center if map_id == CITY else Vector3.ZERO
	b.encode_float(8, center.x)
	b.encode_float(12, center.y)
	b.encode_float(16, center.z)
	var o := HEADER
	for a in actors:
		var m: ParkourMovement = a.motor
		var pos: Vector3 = a.position
		b.encode_u16(o, a.slot)
		b.encode_u32(o+2, a.ack)
		b[o+6] = a.profile[3]
		b[o+7] = a.profile[4]
		b[o+8] = a.profile[5]
		b[o+9] = maxi(0, MODES.find(m.locomotion))
		b[o+10] = maxi(0, ROLLS.find(m.roll_kind))
		b[o+11] = maxi(0, WALLS.find(m.wall_action))
		b[o+12] = int(a.is_on_floor()) | (int(m.crouching)<<1) | (int(m.wall_hop_parity>0)<<2) | (int(a.aim)<<3) | (a.life<<4)
		b[o+13] = a.launch
		b.encode_float(o+14, pos.x)
		b.encode_float(o+18, pos.y)
		b.encode_float(o+22, pos.z)
		_vector(b, o+26, a.velocity)
		b.encode_half(o+32, a.view.yaw)
		b.encode_half(o+34, a.view.pitch)
		b.encode_half(o+36, m.roll_timer)
		b.encode_half(o+38, m.roll_active_duration)
		b.encode_half(o+40, m.bullet_jump_timer)
		b.encode_half(o+42, m.mantle_progress)
		_vector(b, o+44, m.wall_contact_normal)
		_vector(b, o+50, m.mantle.ledge_point-pos if m.mantle.active else m.wall_contact_point-pos)
		_vector(b, o+56, m.maneuvers.roll_direction)
		b.encode_half(o+62, m.hard_land_timer)
		var weapon = a.arsenal
		b[o+64] = a.profile[6] | (int(weapon.secondary_active)<<4) | (int(weapon.bow_drawing)<<5)
		b[o+65] = clampi(a.score,0,15) | (maxi(0,COMBAT.find(weapon.combat))<<4)
		b.encode_half(o+66, maxf(a.protection,0.0))
		b.encode_half(o+68, weapon.reload_left)
		b.encode_half(o+70, weapon.reload_duration)
		b[o+72] = roundi(clampf(weapon.ads,0.0,1.0)*255.0)
		b[o+73] = weapon.ammo
		b.encode_half(o+74, weapon.combat_timer)
		b.encode_half(o+76, weapon.combat_duration)
		b.encode_half(o+78, weapon.bow_charge)
		o += RECORD
	return b

# The roster is shared. Only the recipient sees their health and shield.
static func set_recipient(b: PackedByteArray, id: int, vitals: HealthShield) -> void:
	b.encode_u16(4, id)
	b.encode_u16(20, maxi(1 if vitals.alive else 0, roundi(vitals.hp * VITAL_SCALE)))
	b.encode_u16(22, roundi(vitals.shield * VITAL_SCALE))
	b.encode_half(24, vitals.shield_delay)

static func sync_world(b: PackedByteArray, zone: Zone, wind: Wind, vitals: HealthShield, mobility: float) -> bool:
	if b.size() < HEADER: return false
	var point := Vector3(b.decode_float(8), b.decode_float(12), b.decode_float(16))
	if not point.is_finite() or point.length_squared() > 90000: return false
	var hp := b.decode_u16(20) / VITAL_SCALE
	var shield := b.decode_u16(22) / VITAL_SCALE
	var delay := b.decode_half(24)
	var max_hp := ParkourConfig.health_for_mobility(mobility)
	if hp <= 0.0 or hp > max_hp or shield > ParkourConfig.BASE_SHIELD: return false
	if not is_finite(delay) or delay < 0.0 or delay > ParkourConfig.SHIELD_REGEN_DELAY: return false
	if snapshot_map(b) == DUEL:
		if _records_end(b) < 0 or point != Vector3.ZERO: return false
	else:
		if not zone or not wind or not sync_wind(b, wind): return false
		zone.sync(point)
	vitals.max_hp = max_hp
	vitals.hp = hp
	vitals.shield = shield
	vitals.shield_delay = delay
	return true

static func _records_end(b: PackedByteArray) -> int:
	if b.size() < HEADER or b[6] != VERSION: return -1
	var map_id := snapshot_map(b)
	var count := b[7] & COUNT_MASK
	if not count or count > capacity_for(map_id): return -1
	if map_id == DUEL and b[7] & WIND_FLAG: return -1
	var end := HEADER + count * RECORD
	if b.size() != end + (WIND_SIZE if b[7] & WIND_FLAG else 0):
		return -1
	return end

# Each active snapshot is self-contained for packet loss and late joins.
static func sync_wind(b: PackedByteArray, wind: Wind) -> bool:
	var o := _records_end(b)
	if o < 0: return false
	if o == b.size():
		wind.sync(0, Wind.TOTAL, Vector3.ZERO)
		return true
	var id := b.decode_u16(o)
	var age := b.decode_u16(o+2) / float(RATE)
	var pos := Vector3(b.decode_float(o+4), b.decode_float(o+8), b.decode_float(o+12))
	if not id or age >= Wind.TOTAL or not pos.is_finite() or pos.length_squared() > 90000:
		return false
	wind.sync(id, age, pos)
	return true

static func states(b: PackedByteArray) -> Dictionary:
	var result := {}
	var end := _records_end(b)
	if end < 0: return {}
	for o in range(HEADER, end, RECORD):
		var id := b.decode_u16(o)
		var side := b[o+64] & 15
		var action := b[o+65] >> 4
		if id == 0 or result.has(id) or b[o+6] >= Roster.NAMES.size() or not _valid_loadout(b[o+7], side):
			return {}
		if b[o+64] >= 64 or action >= COMBAT.size():
			return {}
		if not _valid_mobility(b[o+8]) or b[o+9] >= MODES.size() or b[o+10] >= ROLLS.size() or b[o+11] >= WALLS.size():
			return {}
		var s := {
			"ack": b.decode_u32(o+2), "hero": _heroes[b[o+6]], "gun": WeaponSpecs.GUN_ORDER[b[o+7]],
			"mobility": b[o+8]*0.1, "mode": MODES[b[o+9]], "roll": ROLLS[b[o+10]], "wall": WALLS[b[o+11]],
			"flags": b[o+12] & 15, "life": b[o+12] >> 4, "launch": b[o+13],
			"pos": Vector3(b.decode_float(o+14), b.decode_float(o+18), b.decode_float(o+22)),
			"vel": _read(b,o+26), "yaw": b.decode_half(o+32), "pitch": b.decode_half(o+34),
			"timer": b.decode_half(o+36), "duration": b.decode_half(o+38),
			"jump": b.decode_half(o+40), "mantle": b.decode_half(o+42),
			"normal": _read(b,o+44), "contact": _read(b,o+50), "direction": _read(b,o+56),
			"landing": b.decode_half(o+62),
			"secondary": _secondaries[side], "secondary_active": bool(b[o+64]&16), "bow_drawing": bool(b[o+64]&32),
			"score": b[o+65]&15, "combat": COMBAT[action], "protection": b.decode_half(o+66),
			"reload_left": b.decode_half(o+68), "reload_duration": b.decode_half(o+70),
			"ads": b[o+72]/255.0, "ammo": b[o+73], "combat_timer": b.decode_half(o+74),
			"combat_duration": b.decode_half(o+76), "bow_charge": b.decode_half(o+78)
		}
		for value in s.values():
			if (value is Vector3 and not value.is_finite()) or (value is float and not is_finite(value)):
				return {}
		if s.pos.length_squared() > 1000000 or s.vel.length_squared() > 1000000:
			return {}
		if absf(s.yaw) > 3.16 or absf(s.pitch) > 1.59 or s.normal.length_squared() > 1.01 or s.direction.length_squared() > 1.01:
			return {}
		var gun: String = s.secondary if s.secondary_active and WeaponSpecs.STATS.has(s.secondary) else s.gun
		if s.ammo > int(WeaponSpecs.STATS[gun].mag) or s.reload_left < 0 or s.reload_left > s.reload_duration or s.reload_duration > 30:
			return {}
		if s.combat_timer < 0 or s.combat_timer > 60 or s.combat_duration < 0 or s.combat_duration > 10:
			return {}
		if s.protection < 0 or s.protection > 60 or s.bow_charge < 0 or s.bow_charge > 2.5:
			return {}
		result[id] = s
	return result
