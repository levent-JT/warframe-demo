extends RefCounted

# Each slot owns one snapshot of its last discharge, never an actor reference.
const DURATION := 3.0
var marks: Dictionary = {}
var _expired: Array[int] = []

func reveal(slot: int, pos: Vector3, age := 0.0) -> void:
	if slot < 0 or not pos.is_finite(): return
	if age >= DURATION or age < 0.0 or not is_finite(age): return
	if marks.has(slot):
		var mark: Dictionary = marks[slot]
		mark.position = pos
		mark.remaining = DURATION - age
	else:
		marks[slot] = {"position": pos, "remaining": DURATION - age}

func forget(slot: int) -> void:
	marks.erase(slot)

func advance(dt: float) -> void:
	if marks.is_empty() or dt <= 0.0 or not is_finite(dt): return
	for slot: int in marks:
		var mark: Dictionary = marks[slot]
		mark.remaining -= dt
		# Drop sub-nanosecond roundoff at the exact three-second boundary.
		if mark.remaining <= 1e-9: _expired.append(slot)
	for slot in _expired:
		marks.erase(slot)
	_expired.clear()

func clear() -> void:
	marks.clear()
