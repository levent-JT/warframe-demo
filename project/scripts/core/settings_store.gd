class_name SettingsStore
extends RefCounted

# Dedicated JSON persistence boundary for client settings, keybindings, and custom loadouts.
# Keeps KeybindManager, ParkourConfig, and LoadoutManager decoupled from disk I/O.

const SAVE_PATH := "user://wargame_settings.json"


static func save_all(keybinds: KeybindManager, config: ParkourConfig, loadouts: LoadoutManager = null) -> void:
	var data := {
		"bindings": keybinds.bindings,
		"config": config.to_dict(),
	}
	if loadouts != null:
		data["loadouts"] = loadouts.to_dict()
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()


static func load_all(keybinds: KeybindManager, config: ParkourConfig, loadouts: LoadoutManager = null) -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return
	var d := parsed as Dictionary
	if d.has("bindings") and d["bindings"] is Dictionary:
		keybinds.from_dict(d["bindings"])
	if d.has("config") and d["config"] is Dictionary:
		config.from_dict(d["config"])
	if loadouts != null and d.has("loadouts") and d["loadouts"] is Dictionary:
		loadouts.from_dict(d["loadouts"])
