extends RefCounted

# Active prefix of a fixed permutation. Expiration swaps in the last
# active slot. Saturation recycles one live slot without inserting it twice.
var ids := PackedInt32Array()
var life := PackedFloat32Array()
var duration := PackedFloat32Array()
var count := 0
var cursor := 0

func _init(capacity: int) -> void:
	ids.resize(capacity)
	life.resize(capacity)
	duration.resize(capacity)
	for i in capacity: ids[i] = i

func acquire() -> int:
	if count < ids.size():
		count += 1
		return ids[count-1]
	var index := ids[cursor]
	cursor = (cursor+1)%count
	return index

func release(j: int) -> void:
	count -= 1
	var index := ids[j]
	ids[j] = ids[count]
	ids[count] = index

func advance(j: int, dt: float) -> float:
	var index := ids[j]
	life[index] -= dt
	if life[index] <= 0.0: release(j)
	return life[index]
