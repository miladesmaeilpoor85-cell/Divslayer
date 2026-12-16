class_name SaveSchemaMigrator
extends RefCounted
## Explicit schema_version migration pipeline for Divslayer hero saves across releases.

const CURRENT_SCHEMA_VERSION: int = 2


static func migrate(save_dict: Dictionary) -> Dictionary:
	var data: Dictionary = save_dict.duplicate(true)
	var ver: int = int(data.get("schema_version", 1))
	if ver < 2:
		# v1 -> v2: normalize integer fields coerced to float by JSON.parse_string()
		for int_key: String in ["chapter", "level", "xp", "gold", "hp", "max_hp", "potions"]:
			if data.has(int_key) and typeof(data[int_key]) == TYPE_FLOAT:
				data[int_key] = int(round(float(data[int_key])))
		if not data.has("alborz_flags"):
			data["alborz_flags"] = {}
		ver = 2
	data["schema_version"] = CURRENT_SCHEMA_VERSION
	return data
