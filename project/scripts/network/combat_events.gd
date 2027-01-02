extends RefCounted

# Channel zero is reliable and ordered. The reserved slot 0 distinguishes
# these server-only events from joins, profiles, and disconnects.
const SHOT := 1
const HIT := 2
const WIN := 3
const SWING := 4
const CONTACT := 5
const HEAD := 1
const KILL := 2
const BREAK := 4
const GOAL := 15
const PROTECTION := 1.6
const SIZES := [0, 49, 28, 10, 23, 22]
const SWINGS := ["MELEE_1","MELEE_2","MELEE_3","MELEE_SPIN","MELEE_AIR","MELEE_AIR_2","MELEE_WALL","MELEE_SLAM_DIVE"]

static func _event(kind: int, tick: int, actor) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(SIZES[kind])
	data.encode_u32(2,tick)
	data[6] = kind
	data.encode_u16(7,actor.slot)
	data[9] = actor.life
	return data

static func _write(b: PackedByteArray, offset: int, point: Vector3) -> void:
	b.encode_float(offset,point.x)
	b.encode_float(offset+4,point.y)
	b.encode_float(offset+8,point.z)

static func _read(b: PackedByteArray, offset: int) -> Vector3:
	return Vector3(b.decode_float(offset),b.decode_float(offset+4),b.decode_float(offset+8))

static func shot(tick: int, actor, gun: String, phase: float, report: bool, pos: Vector3, result: Dictionary) -> PackedByteArray:
	var b := _event(SHOT,tick,actor)
	b[10] = WeaponSpecs.GUN_ORDER.find(gun)
	b[11] = 0 if phase < 0.0 else 1 + clampi(roundi(phase * 100.0),0,100)
	b[12] = int(report)
	_write(b,13,pos)
	_write(b,25,result.origin)
	_write(b,37,result.end)
	return b

static func contact(tick: int, actor, pos: Vector3) -> PackedByteArray:
	var b := _event(CONTACT,tick,actor)
	_write(b,10,pos)
	return b

static func hit(tick: int, actor, victim, point: Vector3, damage: float, flags: int) -> PackedByteArray:
	var b := _event(HIT,tick,actor)
	b.encode_u16(10,victim.slot)
	b[12] = victim.life
	b[13] = flags
	_write(b,14,point)
	b.encode_u16(26,clampi(ceili(damage),1,65535))
	return b

static func swing(tick: int, actor, kind: String) -> PackedByteArray:
	var b := _event(SWING,tick,actor)
	b[10] = maxi(0, SWINGS.find(kind))
	_write(b,11,actor.position)
	return b

static func win(tick: int, actor) -> PackedByteArray:
	return _event(WIN,tick,actor)

static func decode(b: PackedByteArray) -> Dictionary:
	if b.size() < 10 or b.decode_u16(0) != 0: return {}
	var kind := int(b[6])
	if kind <= 0 or kind >= SIZES.size() or b.size() != SIZES[kind]: return {}
	var event := {"type":kind, "tick":b.decode_u32(2), "slot":b.decode_u16(7), "life":b[9]}
	if not event.slot or event.life > 15: return {}
	match kind:
		SHOT:
			if b[10] >= WeaponSpecs.GUN_ORDER.size() or b[11] > 101 or b[12] > 1: return {}
			event.gun = WeaponSpecs.GUN_ORDER[b[10]]
			event.phase = -1.0 if not b[11] else (b[11]-1)*0.01
			event.report = bool(b[12])
			event.pos = _read(b,13)
			event.origin = _read(b,25)
			event.end = _read(b,37)
		CONTACT: event.pos = _read(b,10)
		HIT:
			event.victim = b.decode_u16(10)
			event.victim_life = b[12]
			event.flags = b[13]
			event.point = _read(b,14)
			event.amount = b.decode_u16(26)
			if not event.victim or event.victim == event.slot or event.victim_life > 15 or event.flags > 7 or not event.amount: return {}
		SWING:
			if b[10] >= SWINGS.size(): return {}
			event.kind = SWINGS[b[10]]
			event.pos = _read(b,11)
	for value in event.values():
		if value is Vector3 and (not value.is_finite() or value.length_squared() > 16000000): return {}
	return event
