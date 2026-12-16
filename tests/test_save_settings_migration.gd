extends Node
## Exercises the active Game settings integration in a fresh headless profile.

var failures: Array[String] = []

func _check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures.append(label)

func _write(path: String, contents: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(contents)
	file.close()
	return FileAccess.get_file_as_string(path) == contents

func run(main: Node) -> void:
	var cfg_path := DivslayerSettingsStore.CFG_PATH
	var legacy_path := DivslayerSettingsStore.LEGACY_JSON_PATH
	if OS.get_environment("DIVSLAYER_SPRINT5_TEST_ISOLATED") != "1" or not OS.has_environment("XDG_DATA_HOME"):
		_check("isolated_profile_required", false)
		main.get_tree().quit(1)
		return
	for path: String in [cfg_path, legacy_path, legacy_path + ".bak"]:
		if FileAccess.file_exists(path):
			_check("refuse_to_overwrite_existing_settings", false)
			main.get_tree().quit(1)
			return

	var legacy := {"chapter": 4.0, "level": 12.0, "xp": 340.0, "gold": 250.0,
		"hp": 100.0, "max_hp": 100.0, "potions": 3.0}
	var migrated := SaveSchemaMigrator.migrate(legacy)
	_check("hero_schema_version", migrated.get("schema_version") == SaveSchemaMigrator.CURRENT_SCHEMA_VERSION)
	for key: String in legacy:
		_check("hero_integer_" + key, typeof(migrated.get(key)) == TYPE_INT and migrated[key] == legacy[key])
	_check("original_hero_dictionary_unchanged", not legacy.has("schema_version") and typeof(legacy.chapter) == TYPE_FLOAT)
	_check("alborz_flags_initialized", typeof(migrated.get("alborz_flags")) == TYPE_DICTIONARY)

	_check("legacy_fixture_written", _write(legacy_path, JSON.stringify({"sound": false, "ui": 2, "left_hand": true, "lang": "en"})))
	Game._load_settings()
	_check("primary_legacy_json_preserved", Game.lang == "en" and Game.settings.ui == 2 and Game.settings.left_hand and not Game.settings.sound)
	_check("migration_written_as_cfg", FileAccess.file_exists(cfg_path))
	Game.set_setting("sound", true)
	Game._load_settings()
	_check("cfg_round_trip_uses_actual_game_api", Game.settings.sound and Game.settings.ui == 2 and Game.lang == "en")
	_check("damaged_primary_fixtures_written", _write(cfg_path, "[broken section\nxxxxxxxx") and _write(legacy_path, "{invalid") and
		_write(legacy_path + ".bak", JSON.stringify({"sound": true, "ui": 0, "left_hand": false, "lang": "fa"})))
	Game._load_settings()
	_check("bad_cfg_and_bad_json_recover_backup", Game.lang == "fa" and typeof(Game.settings.ui) == TYPE_INT and
		Game.settings.ui == 0 and not Game.settings.left_hand and Game.settings.sound)
	var reread_cfg := ConfigFile.new()
	_check("recovered_settings_rewrite_valid_cfg", reread_cfg.load(cfg_path) == OK and reread_cfg.get_value("settings", "lang") == "fa")
	print("SAVE_SETTINGS_MIGRATION_JSON=" + JSON.stringify({"failure_count": failures.size(), "failures": failures}))
	main.get_tree().quit(0 if failures.is_empty() else 1)
