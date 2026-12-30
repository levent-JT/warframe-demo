class_name PlayerInputFrame
extends RefCounted

# Serializable per-tick UserCmd / Input Command packet.
# Designed as the canonical boundary between 120 Hz local client prediction and
# future 32-tick authoritative cloud server simulation (12-player arena).

const BTN_JUMP := 1 << 0
const BTN_CROUCH := 1 << 1
const BTN_SPRINT := 1 << 2
const BTN_AIM := 1 << 3
const BTN_FIRE := 1 << 4
const BTN_MELEE := 1 << 5
const BTN_ROLL := 1 << 6
const BTN_RELOAD := 1 << 7

var tick: int = 0
var move_axes: Vector2 = Vector2.ZERO
var yaw: float = 0.0
var pitch: float = 0.0
var buttons: int = 0
var weapon_slot: int = -1


func has_button(flag: int) -> bool:
	return (buttons & flag) != 0


func to_dict() -> Dictionary:
	return {
		"t": tick,
		"mx": snappedf(move_axes.x, 0.01),
		"my": snappedf(move_axes.y, 0.01),
		"y": snappedf(yaw, 0.0005),
		"p": snappedf(pitch, 0.0005),
		"b": buttons,
		"w": weapon_slot,
	}


static func from_dict(d: Dictionary):
	var f = new()
	f.tick = int(d.get("t", 0))
	f.move_axes = Vector2(float(d.get("mx", 0.0)), float(d.get("my", 0.0)))
	f.yaw = float(d.get("y", 0.0))
	f.pitch = float(d.get("p", 0.0))
	f.buttons = int(d.get("b", 0))
	f.weapon_slot = int(d.get("w", -1))
	return f
