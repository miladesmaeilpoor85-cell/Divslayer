class_name ShahnamehQuestCatalog
extends RefCounted

## Zero-dependency catalog for Divslayer's opening Shahnameh quests.
## Each quest provides a stable string key for Dialogue Manager mutations
## and a unique integer numeric_id compatible with shomykohai/quest-system (Quest.id).

const QUEST_DEFINITIONS: Array[Dictionary] = [
	{
		"key": "alborz_arzhang",
		"numeric_id": 101,
		"title": "پاک‌سازی تنگه البرز و دیو ارژنگ",
		"description": "سپاه دیوان به سرکردگی ارژنگ دیو، تنگه البرز را بسته‌اند و راه کاروانیان زابل را ناامن کرده‌اند. با فرمان زال به کوهستان بتاز، دژ دیوان را درهم بشکن و سر ارژنگ را به نشانه پیروزی بازآور.",
		"region": "alborz_pass",
		"giver": "zal",
		"objectives": [
			{
				"id": "reach_alborz_pass",
				"title": "رسیدن به تنگه البرز و یافتن ردپای سپاه دیوان",
				"required_count": 1,
			},
			{
				"id": "defeat_arzhang",
				"title": "شکست دادن دیو ارژنگ در دژ کوهستان",
				"required_count": 1,
			},
			{
				"id": "report_to_zal",
				"title": "بازگشت نزد زال در زابل و گزارش پیروزی",
				"required_count": 1,
			},
		],
		"rewards": {
			"gold": 120,
			"xp": 180,
			"essence": 2,
			"potions": 2,
			"relic_id": "arzhang_horn",
		},
	},
	{
		"key": "white_div_well",
		"numeric_id": 102,
		"title": "راز چاه دیو سپید",
		"description": "در دامنه‌های مه‌گرفته، دهانه چاهی کهن سر برآورده که زمزمه‌هایی از بند دیو سپید از آن به گوش می‌رسد. سنگ‌نوشته‌های باستانی پیرامون چاه را رمزگشایی کن و پژواک تاریک آن را خاموش ساز.",
		"region": "mazandaran_foothills",
		"giver": "elder",
		"objectives": [
			{
				"id": "locate_well_mouth",
				"title": "یافتن دهانه چاه تاریک در کوهپایه",
				"required_count": 1,
			},
			{
				"id": "decipher_steles",
				"title": "رمزگشایی از سه سنگ‌نوشته کهن پیرامون چاه",
				"required_count": 3,
			},
			{
				"id": "quell_white_div_echo",
				"title": "مهار پژواک دیو سپید و برداشتن نشان روشنایی",
				"required_count": 1,
			},
		],
		"rewards": {
			"gold": 180,
			"xp": 260,
			"essence": 3,
			"obsidian": 2,
			"mana_potions": 2,
			"relic_id": "white_div_sigil",
		},
	},
	{
		"key": "lost_desert_caravan",
		"numeric_id": 103,
		"title": "کاروان گمشده کویر",
		"description": "کاروان بازرگانان سیندخت در گذر از حاشیه کویر ناپدید شده است. رد چرخ‌ها را در شن‌زار دنبال کن، کاروانیان را از کمین دیوان ریگزار برهان و دفترچه بار را به بازار زابل بازگردان.",
		"region": "kavir_edge",
		"giver": "sindokht",
		"objectives": [
			{
				"id": "track_caravan",
				"title": "یافتن نشانه‌های کاروان گمشده در حاشیه کویر",
				"required_count": 1,
			},
			{
				"id": "rescue_merchants",
				"title": "نجات کاروانیان از کمین دیوان شن‌زار",
				"required_count": 1,
			},
			{
				"id": "return_ledger",
				"title": "تحویل دفترچه کاروان به سیندخت در زابل",
				"required_count": 1,
			},
		],
		"rewards": {
			"gold": 150,
			"xp": 210,
			"herbs": 4,
			"potions": 1,
			"greater": 1,
			"relic_id": "sindokht_seal",
		},
	},
]


static func get_all_quests() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Dictionary in QUEST_DEFINITIONS:
		result.append(entry.duplicate(true))
	return result


static func get_quest(quest_key: String) -> Dictionary:
	for entry: Dictionary in QUEST_DEFINITIONS:
		if str(entry.get("key", "")) == quest_key:
			return entry.duplicate(true)
	return {}


static func get_quest_by_numeric_id(numeric_id: int) -> Dictionary:
	for entry: Dictionary in QUEST_DEFINITIONS:
		if int(entry.get("numeric_id", 0)) == numeric_id:
			return entry.duplicate(true)
	return {}


static func has_quest(quest_key: String) -> bool:
	return not get_quest(quest_key).is_empty()


static func get_quest_keys() -> PackedStringArray:
	var keys: PackedStringArray = PackedStringArray()
	for entry: Dictionary in QUEST_DEFINITIONS:
		keys.append(str(entry.get("key", "")))
	return keys


static func get_numeric_id(quest_key: String) -> int:
	var entry: Dictionary = get_quest(quest_key)
	if entry.is_empty():
		return -1
	return int(entry.get("numeric_id", -1))


static func get_objective_ids(quest_key: String) -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	var entry: Dictionary = get_quest(quest_key)
	if entry.is_empty():
		return ids
	var objectives: Array = entry.get("objectives", [])
	for objective: Variant in objectives:
		if typeof(objective) == TYPE_DICTIONARY:
			var obj_dict: Dictionary = objective
			ids.append(str(obj_dict.get("id", "")))
	return ids


static func get_objective_required_count(quest_key: String, objective_id: String) -> int:
	var entry: Dictionary = get_quest(quest_key)
	if entry.is_empty():
		return 1
	var objectives: Array = entry.get("objectives", [])
	for objective: Variant in objectives:
		if typeof(objective) != TYPE_DICTIONARY:
			continue
		var obj_dict: Dictionary = objective
		if str(obj_dict.get("id", "")) == objective_id:
			return maxi(1, int(obj_dict.get("required_count", 1)))
	return 1


static func get_rewards(quest_key: String) -> Dictionary:
	var entry: Dictionary = get_quest(quest_key)
	if entry.is_empty():
		return {}
	var rewards: Variant = entry.get("rewards", {})
	if typeof(rewards) != TYPE_DICTIONARY:
		return {}
	var rewards_dict: Dictionary = rewards
	return rewards_dict.duplicate(true)
