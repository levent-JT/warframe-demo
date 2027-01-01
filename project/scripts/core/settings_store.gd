class_name SettingsStore
extends RefCounted

# Dedicated JSON persistence boundary for client settings, keybindings, and custom loadouts.
# Keeps KeybindManager, ParkourConfig, and LoadoutManager decoupled from disk I/O.

const SAVE_PATH := "user://wargame_settings.json"
const MOBILITY_SCHEMA := 1


static func save_all(keybinds: KeybindManager, config: ParkourConfig, loadouts: LoadoutManager = null) -> void:
	var data := {
		"mobility_schema": MOBILITY_SCHEMA,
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
	migrate_mobility(d)
	if d.has("bindings") and d["bindings"] is Dictionary:
		keybinds.from_dict(d["bindings"])
	if d.has("config") and d["config"] is Dictionary:
		config.from_dict(d["config"])
	if loadouts != null and d.has("loadouts") and d["loadouts"] is Dictionary:
		loadouts.from_dict(d["loadouts"])


# Old saves store both live tuning and independently saved loadout tiers.
# Move existing numeric values once. Missing fields use the new defaults.
static func migrate_mobility(data: Dictionary) -> void:
	if data.has("mobility_schema"):
		return
	_shift_mobility(data.get("config"))
	var loadouts: Variant = data.get("loadouts")
	if loadouts is Dictionary and loadouts.get("slots") is Array:
		for slot in loadouts.slots:
			_shift_mobility(slot)
	data["mobility_schema"] = MOBILITY_SCHEMA


static func _shift_mobility(record: Variant) -> void:
	if not record is Dictionary:
		return
	var value: Variant = record.get("mobility")
	if (value is float or value is int) and is_finite(float(value)):
		record.mobility = ParkourConfig.snap_mobility(float(value) - 0.1)
