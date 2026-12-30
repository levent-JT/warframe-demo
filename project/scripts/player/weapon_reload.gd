extends RefCounted

const Inventory = preload("res://scripts/player/loadout_inventory.gd")

# Reload and bolt audio use the simulation tick. Only completion refills
# the magazine. Interruptions leave the previous round count untouched.
var timer := 0.0
var duration := 2.0
var bolt_audio_timer := -1.0
var _insert_played := false

func reset() -> void:
	timer = 0.0
	bolt_audio_timer = -1.0
	_insert_played = false

func begin(gun: String, audio: TacticalAudio) -> void:
	reset()
	duration = float(WeaponSpecs.get_gun_stats(gun).reload)
	timer = duration
	audio.play("reload_out", -6.0)

func tick(dt: float, inventory: Inventory, audio: TacticalAudio) -> void:
	if bolt_audio_timer > 0.0:
		bolt_audio_timer -= dt
		if bolt_audio_timer <= 0.0:
			bolt_audio_timer = -1.0
			audio.play("reload_bolt", -6.5, 0.94)
	if timer <= 0.0:
		return
	timer = maxf(0.0, timer - dt)
	if not _insert_played and timer <= duration * 0.48:
		_insert_played = true
		audio.play("reload_in", -6.0)
	if timer == 0.0:
		inventory.ammo[inventory.selected_gun] = inventory.current_max_ammo()
		audio.play("reload_bolt", -6.0)
