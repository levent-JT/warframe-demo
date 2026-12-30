class_name ActionCancelPolicy
extends RefCounted

# Centralized Warframe Parkour 2.0 action-interruption & cancel-priority rules
# (extracted from PlayerController to keep combat/locomotion cancellation rules auditable in one file).

const ROLL_CANCEL_LABELS := ["ROLL", "AIR ROLL", "GLIDE ROLL", "BACKFLIP", "SIDE ROLL"]


static func cancel_for(
	target_label: String,
	combat_sys: WeaponCombat,
	movement: ParkourMovement,
	cam_rig: PlayerCameraRig,
	input_buf: PlayerInputBuffer,
	emit_cancel_cb: Callable
) -> bool:
	var cancelled := false
	if combat_sys.combat != "NONE":
		emit_cancel_cb.call(combat_sys.cancel_combat_state(), target_label)
		cancelled = true
	var is_roll := target_label in ROLL_CANCEL_LABELS
	var is_bj := target_label == "BULLET JUMP"
	# Roll interrupts Reload & ADS; Bullet Jump preserves Reload and interrupts ADS.
	if combat_sys.reload_timer > 0.0 and (is_roll or target_label in ["MELEE", "WALL HOP", "SWAP"]):
		combat_sys.reload_timer = 0.0
		emit_cancel_cb.call("RELOAD", target_label)
		cancelled = true
	if is_roll and combat_sys.bow_drawing:
		combat_sys.bow_ctrl.interrupt()
		emit_cancel_cb.call("BOW DRAW", target_label)
		cancelled = true
	if is_roll or is_bj:
		if cam_rig.interrupt_ads(input_buf.is_aim_held()):
			emit_cancel_cb.call("ADS", target_label)
			cancelled = true
	if movement.locomotion == "HARD_LAND" and movement.hard_land_timer > 0.0:
		movement.hard_land_timer = 0.0
		emit_cancel_cb.call("HARD LAND", target_label)
		cancelled = true
	if movement.locomotion == "ROLL" and movement.roll_timer > 0.0:
		movement.roll_timer = 0.0
		emit_cancel_cb.call("ROLL", target_label)
		cancelled = true
	if movement.locomotion == "WALL_LATCH":
		emit_cancel_cb.call("WALL LATCH", target_label)
		cancelled = true
	return cancelled


static func clear_move_for_melee(movement: ParkourMovement, emit_cancel_cb: Callable) -> void:
	if movement.locomotion == "HARD_LAND":
		movement.hard_land_timer = 0.0
		emit_cancel_cb.call("HARD LAND", "MELEE")
	if movement.locomotion == "WALL_LATCH":
		movement.locomotion = "AIR"
		emit_cancel_cb.call("WALL LATCH", "MELEE")
