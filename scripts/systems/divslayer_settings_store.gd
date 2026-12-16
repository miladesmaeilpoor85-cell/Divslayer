class_name DivslayerSettingsStore
extends RefCounted
## Native Godot 4 ConfigFile settings persistence with automatic one-time migration from legacy user://settings.json.

const CFG_PATH: String = "user://settings.cfg"
const LEGACY_JSON_PATH: String = "user://settings.json"
const SECTION: String = "settings"
const SCHEMA_VERSION: int = 1


static func load_settings(defaults: Dictionary) -> Dictionary:
	var out: Dictionary = defaults.duplicate(true)
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(CFG_PATH) == OK:
		for key: String in defaults.keys():
			out[key] = cfg.get_value(SECTION, key, defaults[key])
		return out
	# One-time migration from legacy JSON settings
	if FileAccess.file_exists(LEGACY_JSON_PATH):
		var raw: String = FileAccess.get_file_as_string(LEGACY_JSON_PATH)
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			for key: String in defaults.keys():
				if (parsed as Dictionary).has(key):
					var val: Variant = (parsed as Dictionary)[key]
					if typeof(defaults[key]) == TYPE_INT and typeof(val) == TYPE_FLOAT:
						val = int(round(val))
					out[key] = val
			save_settings(out)
	return out


static func save_settings(values: Dictionary) -> Error:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("meta", "schema_version", SCHEMA_VERSION)
	for key: Variant in values.keys():
		cfg.set_value(SECTION, str(key), values[key])
	return cfg.save(CFG_PATH)
