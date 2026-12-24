extends Node

const Toll = preload("res://scripts/toll.gd")
const Gear = preload("res://scripts/gear.gd")
const Ch2 = preload("res://scripts/chapter2.gd")   # (v0.19) chapter 2: The Sleeper Beneath
const Ach = preload("res://scripts/achievements.gd")   # (v0.20) achievements, kept in the profile
const Looks = preload("res://scripts/looks.gd")        # (v0.20) hero looks earned by achievements
const Rush = preload("res://scripts/rush.gd")          # (v0.21) the Boss Rush, hosted by Sorush
const Ch3 = preload("res://scripts/chapter3.gd")       # (v0.23) chapter 3: The Chains of Damavand
const Ch4 = preload("res://scripts/chapter4.gd")   # (v0.44) the Silent Wind: Alborz pass and scout rescue
const Tut = preload("res://scripts/tutorial.gd")       # (v0.24) Rostam's training in Zabol
## Global state: data tables, language, the hero's progress, saving, input setup.

signal lang_changed
signal stats_changed
signal settings_changed
signal phase_changed(p: int)
signal ult_ready
signal item_found(text: String, col: Color)   # (v0.10) an accessory or relic was found
signal achieved(id: String)                    # (v0.20) an achievement was earned (the HUD shows its card)

const Skills = preload("res://scripts/skills.gd")

const VERSION := "0.43.0"      # shown on the title screen; keep with export_presets.cfg version/name
const DATA := "res://data/"
const ART := "res://assets/art/"
const SAVE_PATH := "user://save.json"
const SETTINGS_PATH := "user://settings.json"
## the HTML game moves things "per 16 ms frame"; one such unit is 62.5 px per second
const PXS := 62.5

var tables := {}
var manifest := {}
var obj_sprites := {}
var strings := {}
var lang := "fa"
## player settings (saved apart from the hero): sound, music, screen shake, phone vibration, UI size 0/1/2,
## camera distance 0 far / 1 normal / 2 near, graphics 0 light / 1 full (lighting, weather, particles),
## brightness 0 normal / 1 bright / 2 brightest (how dark nights and caves get)
var settings := {"sound": true, "music": true, "mvol": 1, "svol": 1, "shake": true, "haptics": true, "ui": 1, "cam": 1, "fx": 1, "bright": 0, "compass": 1, "left_hand": false, "diff": "normal"}
const UI_SCALES := [0.88, 1.0, 1.15]
const CAM_ZOOMS := [1.0, 1.15, 1.32]
var cls := "warrior"
var state := {}
var _new_hero_pending_save := false
# Coalesce ordinary combat rewards into one living checkpoint per short burst.
# Timers are invalidated after successful existing saves or a hero replacement.
const ORDINARY_REWARD_SAVE_DELAY := 0.75
var _ordinary_reward_save_pending := false
var _ordinary_reward_save_generation := 0
var hp := 1.0
var mp := 0.0          # mana (saved with the hero, like hp)
var args := PackedStringArray()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	manifest = _json(DATA + "art_manifest.json")
	obj_sprites = _json(DATA + "map_object_sprites.json")
	for p in _json(DATA + "strings_en_fa.json"):
		strings[p["en"]] = p["fa"]
	_setup_font()
	_setup_input()
	args = OS.get_cmdline_user_args()
	_load_settings()
	stats_changed.connect(func(): Ach.check())

func has_arg(a: String) -> bool:
	return a in args

# ---------------------------------------------------------------- data
func _json(path: String):
	if not FileAccess.file_exists(path):
		push_error("missing data file: " + path)
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed == null:
		push_error("bad json: " + path)
		return {}
	return parsed

func table(table_name: String):
	if not tables.has(table_name):
		tables[table_name] = _json(DATA + "Tables/" + table_name + ".json")
	return tables[table_name]

func map_data(key: String) -> Dictionary:
	return _json(DATA + "Maps/" + key + ".json")

func enemy_def(type: String) -> Dictionary:
	return table("ENEMY_TYPES").get(type, {})

# ---------------------------------------------------------------- language
func t(en: String, fa: String = "") -> String:
	if lang != "fa":
		return en
	if fa != "":
		return fa
	return strings.get(en, en)

## numbers in Persian digits when the game is in Persian
## (v0.24, the critic: in this font "·" reads as the Persian zero "۰") the mark between items: " · " in English, "، " in Persian
func sep(wide := false) -> String:
	return t("  ·  " if wide else " · ", "، ")

func num(n) -> String:
	var s := str(n)
	if lang != "fa":
		return s
	var out := ""
	for ch in s:
		var c := ch.unicode_at(0)
		if c >= 48 and c <= 57:
			out += String.chr(0x06F0 + c - 48)
		elif ch == "%":
			out += "٪"          # (v0.23) the Persian percent sign
		else:
			out += ch
	return out

## a decimal number with one digit after the point (Persian digits and the Persian decimal sign in Persian)
func dec(x: float) -> String:
	var s := "%.1f" % x
	return num(s).replace(".", "٫") if lang == "fa" else s

func set_lang(l: String) -> void:
	lang = l
	_save_settings()
	lang_changed.emit()

func map_title(key: String) -> String:
	var names: Dictionary = table("CH_MAPNAME")
	if names.has(key):
		return names[key][1] if lang == "fa" else names[key][0]
	var sd := shrine_def(key)
	if not sd.is_empty() and sd.has("en"):
		return str(sd.get("fa", sd["en"])) if lang == "fa" else str(sd["en"])
	var md := map_data(key)
	var n: String = md.get("data", {}).get("name", key)
	return t(n)

func enemy_name(type: String) -> String:
	var en: String = enemy_def(type).get("name", type)
	if lang == "fa":
		# Boss names are authored as bilingual pairs in BOSS_CFG; do not leave
		# newly added bosses (such as the Gale Warden) untranslated.
		var boss_name: Array = BOSS_CFG.get(type, {}).get("name", [])
		if boss_name.size() > 1:
			return str(boss_name[1])
		return table("V12_ENEMY").get(en, strings.get(en, en))
	return en

## v18: names, titles, phase thresholds, colour and weaknesses of every "bossy" enemy
## a name inside a sentence: "the echo of the White Div", not "of The White Div"
static func no_the(n: String) -> String:
	return "the " + n.substr(4) if n.begins_with("The ") else n

## (v0.25) the foes Rostam once slew walk again as echoes; (v0.26) the game says so wherever it names them
static func is_echo(type: String) -> bool:
	return bool(BOSS_CFG.get(type, {}).get("echo", false))

const BOSS_CFG := {
	"boss": {
		"echo": true,
		"name": ["Arzhang the Div", "ارژنگ دیو"],
		"title": ["Echo of the Sixth Labour", "پژواکِ خوانِ ششم"],
		"phases": [0.66, 0.33],
		"rework": true,
		"rgb": Color8(170, 110, 255),
	},
	"boss2": {
		"echo": true,
		"name": ["The King of Mazandaran", "شاه مازندران"],
		"title": ["Echo of the Stone King", "پژواکِ شاهِ سنگ‌شده"],
		"phases": [0.66, 0.33],
		"rework": true,
		"rgb": Color8(255, 120, 40),
		"weak": {"freeze": 1.6},
	},
	"matriarch": {
		"echo": true,
		"name": ["The Sorceress", "زنِ جادو"],
		"title": ["Echo of the Fourth Labour", "پژواکِ خوانِ چهارم"],
		"phases": [0.66, 0.33],
		"rework": true,
		"rgb": Color8(120, 220, 90),
		"weak": {"burn": 1.4, "stun": 1.4},
	},
	"arbiter": {
		"echo": true,
		"name": ["The White Div", "دیو سپید"],
		"title": ["Echo of the Seventh Labour", "پژواکِ خوانِ هفتم"],
		"phases": [0.66, 0.33],
		"rework": true,
		"rgb": Color8(150, 210, 255),
		"weak": {"burn": 1.8},
	},
	"ignarok": {
		"name": ["Puladvand, the First Flame", "پولادوند، نخستین شعله"],
		"title": ["Lord of the Emberforge", "سالارِ آهنگرخانهٔ اخگر"],
		"rgb": Color8(255, 110, 40),
		"weak": {"freeze": 1.6},
	},
	"ancientwyrm": {
		"name": ["The Dragon of Kashaf", "اژدهای کشف‌رود"],
		"title": ["Sleeper beneath the Sanctum", "خفتهٔ زیر معبد"],
		"phases": [0.66, 0.33],
		"rework": true,
		"rgb": Color8(90, 200, 230),
		"weak": {"burn": 1.5, "stun": 1.2},
	},
	# (v0.19) the Hoarfrost Vale's warden: one shard of the Wyrm Key in its chest
	"glaciertitan": {
		"echo": true,
		"name": ["Akvan the Div", "اکوان دیو"],
		"title": ["Echo in the Hoarfrost Vale", "پژواکِ درهٔ یخ‌بندان"],
		"phases": [0.5],
		"mini": true,
		"rework": true,
		"rgb": Color8(120, 190, 255),
		"weak": {"burn": 1.6},
	},
	"toadking": {
		"name": ["Bid the Div", "دیو بید"],
		"title": ["The toad-shaped Div", "دیوِ وزغ‌پیکر"],
		"mini": true,
		"rgb": Color8(140, 210, 90),
		"weak": {"stun": 1.4},
	},
	"anvilward": {
		"name": ["Pulad of Ghandi", "پولادِ غندی"],
		"title": ["Keeper of the Forge Gate", "دربانِ دروازهٔ آهنگرخانه"],
		"mini": true,
		"rework": true,
		"rgb": Color8(255, 150, 60),
		"weak": {"freeze": 1.4},
	},
	# (v0.23) chapter 3 on Mount Damavand: Zahhak's steward, and Zahhak in his chains
	"kondrow": {
		"name": ["Kondrow", "کُندرو"],
		"title": ["Steward of Zahhak", "پیشکارِ ضحاک"],
		"mini": true,
		"rgb": Color8(170, 110, 220),
		"weak": {"burn": 1.3},
	},
	"zahhak": {
		"name": ["Zahhak", "ضحاک"],
		"title": ["The serpent-shouldered king", "شاهِ ماردوش"],
		"phases": [0.66, 0.33],
		"rework": true,
		"rgb": Color8(130, 220, 110),
		"weak": {"burn": 1.3},
	},
	"alborzwarden": {
		"name": ["The Gale Warden", "دیوِ تندباد"],
		"title": ["Keeper of the High Eyrie", "نگهبانِ آشیانهٔ بلند"],
		"mini": true,
		"rework": true,
		"phases": [0.66, 0.33],
		"rgb": Color8(142, 210, 245),
		"weak": {"freeze": 1.35},
	},
	"captain": {
		"name": ["Ashkbus of Kushan", "اشکبوسِ کشانی"],
		"title": ["Chief of the Turanian Raiders", "سردستهٔ راهزنانِ تورانی"],
		"mini": true,
		"rgb": Color8(230, 80, 60),
	},
}

func boss_cfg(type: String) -> Dictionary:
	return BOSS_CFG.get(type, {})

func boss_name(type: String) -> String:
	var c: Dictionary = boss_cfg(type)
	return t(c["name"][0], c["name"][1]) if not c.is_empty() else enemy_name(type)

func boss_title(type: String) -> String:
	var c: Dictionary = boss_cfg(type)
	return t(c["title"][0], c["title"][1]) if not c.is_empty() else ""

func v18() -> Dictionary:
	if not state.has("v18") or typeof(state["v18"]) != TYPE_DICTIONARY:
		state["v18"] = {"seen": {}, "kills": {}}
	return state["v18"]

## the boss fight in progress (for "Rematch"): type, map, where the hero stood, potions; not saved
var fight := {}
var victory_at := -100000           # (v0.24) ms of the last boss victory: cards wait for its banner

# ---------------------------------------------------------------- time of day (HTML: dawn, day, dusk, night; 3 min each)
const PHASE_SEC := 180.0
const PHASES := ["dawn", "day", "dusk", "night"]
## regions under a roof: no day and night there (V12.LIGHT.INDOOR, plus the puzzle shrines)
const INDOOR := {"dungeon": true, "sanctum": true, "emberforge": true, "trial": true, "wyrmhollow": true, "zahhakcave": true}

static func indoor(map_key: String) -> bool:
	return INDOOR.has(map_key) or map_key.begins_with("shrine_")

func day_t() -> float:
	return float(state.get("day_t", 0.3))

func tick_day(dt: float) -> void:
	var before := phase()
	state["day_t"] = fmod(day_t() + dt / (PHASE_SEC * 4.0), 1.0)
	if phase() != before:
		phase_changed.emit(phase())

## 0 dawn, 1 day, 2 dusk, 3 night
func phase() -> int:
	return int(day_t() * 4.0) % 4

## [phase now, next phase, k]: the last 8 seconds of a phase fade into the next one
func phase_blend() -> Array:
	var x := day_t() * 4.0
	var p := int(x) % 4
	var f: float = x - floor(x)
	var edge: float = 8.0 / PHASE_SEC
	return [p, (p + 1) % 4, clamp((f - (1.0 - edge)) / edge, 0.0, 1.0)]

func phase_name(p := -1) -> String:
	if p < 0:
		p = phase()
	var en := ["Dawn", "Day", "Dusk", "Night"]
	var fa := ["سپیده‌دم", "روز", "غروب", "شب"]
	return t(en[p], fa[p])

## a short vibration on phones (setting "haptics"); ms and strength 0..1
func vibrate(ms: int, strength := 0.6) -> void:
	if not bool(settings.get("haptics", true)) or not OS.has_feature("mobile"):
		return
	Input.vibrate_handheld(ms, strength)

# ---------------------------------------------------------------- the hero
## (v0.24) the hero has no name of his own: he is the Ember-bearer, and the class is his calling — each the way of one of the
## Shahnameh's heroes, who are people of the tale (Rostam trains you, Zal sends you, Siavash keeps the Trial, Gordafarid the
## bounties). "name" is how the tale addresses him; "role" is the calling shown on the HUD and the cards; "path" whose way it is.
const HEROES := {
	"warrior": {"name": ["Ember-bearer", "اخگردار"], "role": ["Pahlavan", "پهلوان"], "path": ["the way of Rostam", "راهِ رستم"]},
	"mage": {"name": ["Ember-bearer", "اخگردار"], "role": ["Sage", "فرزانه"], "path": ["the way of Zal", "راهِ زال"]},
	"rogue": {"name": ["Ember-bearer", "اخگردار"], "role": ["Ayyar", "عیّار"], "path": ["the way of Gordafarid", "راهِ گردآفرید"]},
	"paladin": {"name": ["Ember-bearer", "اخگردار"], "role": ["Oathbearer", "سوگندوَر"], "path": ["the way of Siavash", "راهِ سیاوش"]},
}

func hero_name(c := "") -> String:
	var h: Dictionary = HEROES.get(c if c != "" else cls, HEROES["warrior"])
	return t(h["name"][0], h["name"][1])

func hero_name_en(c := "") -> String:
	var h: Dictionary = HEROES.get(c if c != "" else cls, HEROES["warrior"])
	return str(h["name"][0])

func hero_role(c := "") -> String:
	var h: Dictionary = HEROES.get(c if c != "" else cls, HEROES["warrior"])
	return t(h["role"][0], h["role"][1])

func hero_path(c := "") -> String:
	var h: Dictionary = HEROES.get(c if c != "" else cls, HEROES["warrior"])
	return t(h["path"][0], h["path"][1])

func class_def() -> Dictionary:
	return table("CLASSES").get(cls, {})

const START_PURSE := 40

func new_game(c: String) -> void:
	_cancel_ordinary_reward_checkpoint()
	cls = c
	fight = {}
	_new_hero_pending_save = true
	var cdef := class_def()
	# (v0.23, playtest: "the first visit to the shops is window-shopping") Zabol's purse: 40 gold more to start with
	state = {"level": 1, "xp": 0, "xp_next": 40, "gold": int(cdef.get("startGold", 0)) + START_PURSE,
		"potions": int(cdef.get("startPotions", 1)) + 1, "weapon": 1, "armor": 0,
		"map": "village", "x": 420.0, "y": 490.0, "v18": {"seen": {}, "kills": {}},
		"talents": {}, "slots": ["bolt", "nova"], "ult": 0.0, "mana_potions": 1}
	hp = max_hp()
	mp = max_mp()

func lvl() -> int:
	return int(state.get("level", 1))

## test hooks: the balance bot can give the hero the exact HTML stats (which include talents)
var test_hp := -1.0
var test_atk := -1.0

func max_hp() -> float:
	if test_hp > 0.0:
		return test_hp
	return float(class_def().get("hp", 30)) + 8.0 * (lvl() - 1) + 10.0 * talent("vit1") + 20.0 * talent("vit2") + Gear.sum("hpMax") + sigil_bonus("vit")

func atk() -> float:
	if test_atk > 0.0:
		return test_atk
	var w: Dictionary = table("WEAPON_TIERS").get(str(int(state.get("weapon", 0))), {})
	var a := float(class_def().get("atk", 5)) + 2.0 * (lvl() - 1) + float(w.get("atkBonus", 0)) + talent("str1") + 2.0 * talent("str2") + Gear.sum("atk") + FORGE_ATK * forge_level("w") + sigil_bonus("might")
	if Gear.uniq("vengeance") and hp < 0.4 * max_hp():
		a *= 1.4        # Dragon of Kashaf's relic: +40% ATK below 40% HP
	return a

func defense() -> float:
	var a: Dictionary = table("ARMOR_TIERS").get(str(int(state.get("armor", 0))), {})
	return float(class_def().get("def", 1)) + (lvl() - 1) + float(a.get("def", 0)) + talent("def1") + Gear.sum("def") + FORGE_DEF * forge_level("a") + sigil_bonus("guard")

func speed() -> float:
	return (float(class_def().get("speed", 2.7)) * (1.0 + 0.05 * talent("swift")) + Gear.sum("speed")) * PXS

func crit_chance() -> float:
	return float(class_def().get("critChance", 0.18)) + 0.05 * talent("crit") + Gear.sum("crit")

# ---------------------------------------------------------------- mana, the ultimate meter (v0.6)
func max_mp() -> float:
	return float(class_def().get("mp", 10)) + Skills.MP_PER_LEVEL * (lvl() - 1) + Gear.sum("mpMax") + sigil_bonus("focus")

func mp_regen() -> float:
	return Skills.MP_REGEN + (float(table("V12_BAL").get("MAGE_REGEN_EXTRA", 1)) if cls == "mage" else 0.0) + Gear.sum("mpRegen")

func max_stamina() -> float:
	return 100.0 + Gear.sum("stamMax")

func ult() -> float:
	return float(state.get("ult", 0.0))

## fighting fills the ultimate: blows that land, spells that hit, hits you take, kills
func add_ult(n: float) -> void:
	var before := ult()
	if n > 0.0:
		n *= 1.0 + Gear.sum("ultCharge")
	state["ult"] = clamp(before + n, 0.0, 100.0)
	if before < 100.0 and ult() >= 100.0:
		ult_ready.emit()

func slots() -> Array:
	var s = state.get("slots", null)
	if typeof(s) != TYPE_ARRAY or s.size() < 2:
		s = ["bolt", "nova"]
		state["slots"] = s
	return s

## bind a spell to spell button 0 or 1 (a spell sits on one button only: binding it again swaps)
func bind_slot(i: int, id: String) -> void:
	var s := slots()
	var other := 1 - i
	if s[other] == id:
		s[other] = s[i]
	s[i] = id
	state["slots"] = s
	save_game()
	stats_changed.emit()

# ---------------------------------------------------------------- talents (v0.6): one point per level
func talents() -> Dictionary:
	var t = state.get("talents", null)
	if typeof(t) != TYPE_DICTIONARY:
		t = {}
		state["talents"] = t
	return t

func talent(id: String) -> int:
	return int(talents().get(id, 0))

func talent_spent() -> int:
	var n := 0
	for k in talents():
		n += int(talents()[k])
	return n

## points earned: one per level after the first (plus any bonus points)
func talent_points() -> int:
	return max(0, lvl() - 1 + int(state.get("bonus_talents", 0)) - talent_spent())

## "" when the node can take a point now, else why not
func talent_block(id: String) -> String:
	var n: Dictionary = Skills.node(id)
	if n.is_empty():
		return "?"
	if talent(id) >= int(n.get("max", 1)):
		return t("Maxed", "کامل")
	if n.has("requires") and talent(str(n["requires"])) < int(n.get("reqRank", 1)):
		return t("Needs %s (rank %d)" % [Skills.talent_name(str(n["requires"])), int(n.get("reqRank", 1))],
			"نیاز: %s (رتبهٔ %s)" % [Skills.talent_name(str(n["requires"])), num(int(n.get("reqRank", 1)))])
	if talent_points() <= 0:
		return t("No points", "امتیاز نداری")
	return ""

func learn_talent(id: String) -> bool:
	if talent_block(id) != "":
		return false
	var hp0 := max_hp()
	talents()[id] = talent(id) + 1
	hp += max_hp() - hp0          # more health: the new part comes filled
	save_game()
	stats_changed.emit()
	return true

func reset_talents() -> void:
	state["talents"] = {}
	hp = min(hp, max_hp())
	save_game()
	stats_changed.emit()

func heavy_mul() -> float:
	return 1.25 if talent("power_atk") > 0 else 1.0

func ult_mul() -> float:
	return 1.3 if talent("ult_pwr") > 0 else 1.0

func atk_speed_mul() -> float:
	return 0.9 if talent("haste") > 0 else 1.0

func xp_mul() -> float:
	return (1.0 + 0.2 * talent("scholar")) * diff_mul("reward")

func gold_mul() -> float:
	return (1.25 if talent("treasure") > 0 else 1.0) * diff_mul("reward")

func melee_mul() -> float:
	return float(class_def().get("meleeBonus", 1.0))

## damage the hero takes: region scale and percentage armour, as in the HTML balance pass.
## poison/burn ticks are not region-scaled and count half (V12.BAL.STATUS_MULT)
func incoming(dmg: float, area: String, from_status := false) -> int:
	var area_d: Dictionary = area_scale(area)
	var d := defense()
	var mit: float = min(0.6, d / (d + 60.0))
	var m: float = 0.5 if from_status else float(area_d.get("dmg", 1)) * diff_mul("dmg")
	if not from_status and talent("block_mastery") > 0:
		m *= 0.85
	if not from_status and Gear.uniq("voidward"):
		m *= 0.9        # Arzhang's Bulwark: take 10% less damage
	return max(1, int(round(dmg * m * (1.0 - mit))))

## enemy health and damage after region and boss scaling.
## NOTE: the exported V12_BAL.BOSS table was captured after v18 had already multiplied the four story
## bosses by V18_HP at load time (4.6 x 2.3 = 10.58 for Arzhang), so it must not be applied again.
func enemy_stats(type: String, area: String) -> Dictionary:
	var e := enemy_def(type)
	var bal: Dictionary = table("V12_BAL")
	var area_d: Dictionary = area_scale(area)
	var boss_d = bal.get("BOSS", {}).get(type, null)
	var hpm := float(area_d.get("hp", 1))
	var dmg := float(e.get("dmg", 5))
	if boss_d != null:
		hpm *= float(boss_d.get("hp", 1))
		dmg = round(dmg * float(boss_d.get("dmg", 1)))
	var out := {"hp": round(float(e.get("hp", 10)) * hpm * diff_mul("hp")), "dmg": dmg, "speed": float(e.get("speed", 1)) * PXS, "knock": float(e.get("knockMult", 1.0)),
		"xp": int(e.get("xp", 5)), "gold": int(e.get("gold", 1)), "w": float(e.get("w", 24)), "h": float(e.get("h", 24)),
		"boss": e.get("boss", false) or boss_d != null}
	if not rush.is_empty() and type == str(rush.get("type", "")):
		out["hp"] = round(float(rush.get("hp", out["hp"])) * diff_mul("hp"))
	elif ng() > 0 and rush.is_empty():
		# (v0.21) New Game+: foes are stronger, so they give more: XP by how much tougher the region got, gold half as much again per cycle
		var base_hp := float(bal.get("AREA", {}).get(area, {"hp": 1}).get("hp", 1))
		out["xp"] = int(round(float(out["xp"]) * max(1.0, float(area_d["hp"]) / max(0.1, base_hp))))
		out["gold"] = int(round(float(out["gold"]) * (1.0 + 0.5 * ng())))
	return out

# ---------------------------------------------------------------- New Game+ and the Boss Rush (v0.21)
## the Boss Rush in progress (not saved): {i, type, hp, dmg, elapsed, ...} — see scripts/rush.gd
var rush := {}

## the New Game+ cycle: 0 = the first time through
func ng() -> int:
	return int(state.get("ng", 0))

## in New Game+ every region (but the village and the Trial, which has its own climb) is at least as tough as the Hoarfrost
## Vale, and more so each cycle: health +35% and damage +20% a cycle on top
const NG_FLOOR := {"hp": 6.4, "dmg": 1.9}
const NG_HP := 0.35
const NG_DMG := 0.2

## a region's health and damage scaling: the HTML game's table (V12_BAL.AREA), raised in New Game+; in the Boss Rush the
## damage is the memory's own
func area_scale(area: String) -> Dictionary:
	var a: Dictionary = table("V12_BAL").get("AREA", {}).get(area, {"hp": 1, "dmg": 1})
	if area == "alborz_highland":
		a = {"hp": 4.5, "dmg": 1.15} # Optional late-game patrol; not the main Alborz rescue.
	var hp := float(a.get("hp", 1))
	var dmg := float(a.get("dmg", 1))
	if not rush.is_empty():
		return {"hp": hp, "dmg": float(rush.get("dmg", dmg))}
	var n := ng()
	if n > 0 and area != "village" and area != "trial":
		hp = max(hp, float(NG_FLOOR["hp"])) * (1.0 + NG_HP * n)
		dmg = max(dmg, float(NG_FLOOR["dmg"])) * (1.0 + NG_DMG * n)
	return {"hp": hp, "dmg": dmg}

## the share of ordinary foes that come as elites: more in New Game+
func elite_chance() -> float:
	return elite_rate + min(0.13, 0.04 * ng())

## the story begins again: the hero keeps his level, gear, gold, skills, talents, sigils and forge; the quests, the
## bosses, the Toll, chapter 2 and the things lying about the maps come back. Achievements and looks are the profile's.
const NG_RESET := ["q1", "q2", "q3", "defeated", "brann", "toll", "c2", "c3", "c4", "picked", "peaks_quench"]

func start_ng() -> bool:
	# The irreversible replay must not become live until its new hero
	# checkpoint is durable. Work on a private candidate state so a failed
	# write leaves even nested quest records and finite rewards untouched.
	var previous_state := state
	var previous_hp := hp
	var previous_mp := mp
	state = state.duplicate(true)
	# Preserve previously earned finite stock before the old chapter keys reset.
	var stock_record:=measures_record()
	if state.has("zabol_measures") or not stock_record["milestones"].is_empty():
		state["zabol_measures"]=stock_record
	state["ng"] = ng() + 1
	for k in NG_RESET:
		state.erase(k)
	state["map"] = "village"
	state["x"] = 420.0
	state["y"] = 490.0
	hp = max_hp()
	mp = max_mp()
	# The story gates reset, but completed bounties and reachable progress survive.
	if state.has("contracts"):
		contract_reconcile()
	if not try_save_game():
		state = previous_state
		hp = previous_hp
		mp = previous_mp
		return false
	Ch2.told = "-"
	Ch3.told = "-"
	Ch3.e_told = "-"
	fight = {}
	rush = {}
	Ach.unlock("ng_start")
	stats_changed.emit()
	return true

func add_xp(n: int, restore_vitals := true) -> bool:
	state["xp"] = int(state["xp"]) + n
	var up := false
	while int(state["xp"]) >= int(state["xp_next"]):
		state["xp"] = int(state["xp"]) - int(state["xp_next"])
		state["level"] = lvl() + 1
		state["xp_next"] = int(floor(int(state["xp_next"]) * 1.35))
		up = true
	if up and restore_vitals:
		hp = max_hp()
		mp = max_mp()
	stats_changed.emit()
	return up

# ---------------------------------------------------------------- quests (Zal's main line)
const BOSS_QUEST := {"boss": 1, "boss2": 2, "matriarch": 3}
const STORY_BOUNTY := [0, 30, 60, 80]

func q(n: int) -> String:
	return str(state.get("q%d" % n, "not_started"))

func set_q(n: int, v: String) -> void:
	state["q%d" % n] = v
	stats_changed.emit()

# ---------------------------------------------------------------- reusable quest progress and world points
var _quest_point_db := {}

func quest_point_database() -> Dictionary:
	if _quest_point_db.is_empty():
		_quest_point_db = _json(DATA + "quest_points.json")
	return _quest_point_db

## Start or reset the saved progress record for a quest when it is first accepted.
func begin_quest_progress(quest_id: String, initial_step: String) -> void:
	var all: Dictionary = state.get("quest_progress", {})
	all[quest_id] = {"step": initial_step, "collections": {}}
	state["quest_progress"] = all
	save_game()
	stats_changed.emit()

## A missing q1 record means this is an older save from before staged missions existed.
## Preserve that player's progress by treating the boss as already unlocked.
func quest_progress(quest_id: String) -> Dictionary:
	var all: Dictionary = state.get("quest_progress", {})
	if not all.has(quest_id) or typeof(all[quest_id]) != TYPE_DICTIONARY:
		var initial_step := "boss_ready" if quest_id == "q1" and q(1) == "active" else ""
		all[quest_id] = {"step": initial_step, "collections": {}}
		state["quest_progress"] = all
		if initial_step != "":
			save_game()
			stats_changed.emit()
	else:
		# A legacy active quest may already have acquired an empty progress record
		# before its old save state was loaded or restored. Treat that empty q1
		# record just like a missing record, but never overwrite a real new stage.
		var saved: Dictionary = all[quest_id]
		if quest_id == "q1" and q(1) == "active" and str(saved.get("step", "")) == "":
			saved["step"] = "boss_ready"
			if typeof(saved.get("collections", {})) != TYPE_DICTIONARY:
				saved["collections"] = {}
			all[quest_id] = saved
			state["quest_progress"] = all
			save_game()
			stats_changed.emit()
	return all[quest_id]

func quest_step(quest_id: String) -> String:
	return str(quest_progress(quest_id).get("step", ""))

func set_quest_step(quest_id: String, step: String) -> void:
	var progress := quest_progress(quest_id)
	progress["step"] = step
	save_game()
	stats_changed.emit()

func quest_collection(quest_id: String, collection_id: String) -> Array:
	var progress := quest_progress(quest_id)
	var collections: Dictionary = progress.get("collections", {})
	var found = collections.get(collection_id, [])
	return found.duplicate() if typeof(found) == TYPE_ARRAY else []

func quest_points_for_map(map_key: String) -> Array:
	var points = quest_point_database().get(map_key, [])
	return points if typeof(points) == TYPE_ARRAY else []

func quest_point_definition(map_key: String, point_id: String) -> Dictionary:
	for point in quest_points_for_map(map_key):
		if typeof(point) == TYPE_DICTIONARY and str(point.get("id", "")) == point_id:
			return point
	return {}

func quest_is_active(quest_id: String) -> bool:
	if quest_id.begins_with("q") and quest_id.length() > 1 and quest_id.substr(1).is_valid_int():
		return q(int(quest_id.substr(1))) == "active"
	return bool(state.get("quest_active", {}).get(quest_id, false))

func quest_point_available(map_key: String, point_id: String) -> bool:
	var point := quest_point_definition(map_key, point_id)
	if point.is_empty():
		return false
	if point.get("kind") == "hom_wolf_trail":
		return Ch2.wolf_trail_point_available(map_key, point)
	if map_key=="shadowfen" and point.get("kind")=="shadowfen_brood":
		return shadowfen_brood_open() and not shadowfen_brood_record()["restored"]
	if map_key=="peaks" and point.get("kind")=="peaks_quench":
		return peaks_quench_available(point_id)
	if map_key=="village" and point.get("kind")=="zabol_measures":
		return _measures_point_available(point_id)
	if map_key == "dungeon" and point.get("kind") == "crypt_reliquary":
		return _reliquary_point_available(point_id)
	if map_key == "camp" and point.get("kind") == "roadward":
		return _roadward_point_available(point_id)
	if map_key == "emberforge" and point.get("kind") == "three_bellows":
		return _bellows_point_available(point_id)
	if map_key == "alborz_highland" and point.get("kind") == "highland_patrol":
		return _highland_point_available(point_id)
	if map_key == "shadowfen_reedward" and point_id == "reedward_seal":
		return not reedward_sealed()
	if map_key == "zabol_caravanserai" and point.get("kind") == "caravan_relay":
		return caravan_fund()["claimed"] and caravan_relay_state() != "done"
	if map_key == "zabol_caravanserai" and point.get("kind") == "caravan_fund":
		return _caravan_point_available(point_id)
	if map_key == "forest_glen" and point.get("kind") == "glen_waymark":
		return _glen_point_available(point_id)
	var quest_id := str(point.get("quest_id", ""))
	if quest_id == "" or not quest_is_active(quest_id):
		return false
	if quest_step(quest_id) != str(point.get("step", "")):
		return false
	if str(point.get("kind", "")) == "collect":
		return not quest_collection(quest_id, str(point.get("collection", ""))).has(str(point.get("collect_id", "")))
	return true

## Interact with a data-defined story point. The same mechanism can serve future quests and regions.
func quest_point_interact(map_key: String, point_id: String) -> Dictionary:
	if not quest_point_available(map_key, point_id):
		return {}
	var point := quest_point_definition(map_key, point_id)
	var title := t(str(point.get("title_en", "Story clue")), str(point.get("title_fa", "نشانهٔ داستانی")))
	var message := t(str(point.get("text_en", "")), str(point.get("text_fa", "")))
	if map_key=="shadowfen" and point.get("kind")=="shadowfen_brood":
		return _shadowfen_brood_interact(point_id,title)
	if map_key=="peaks" and point.get("kind")=="peaks_quench":
		return _peaks_quench_interact(point_id,title)
	if map_key=="village" and point.get("kind")=="zabol_measures":
		return _measures_interact(point_id,title,message)
	if map_key == "dungeon" and point.get("kind") == "crypt_reliquary":
		return _reliquary_interact(point_id,title,message)
	if map_key == "camp" and point.get("kind") == "roadward":
		return _roadward_interact(point_id,title,message)
	if map_key == "emberforge" and point.get("kind") == "three_bellows":
		return _bellows_interact(point_id,title,message)
	if map_key == "alborz_highland" and point.get("kind") == "highland_patrol":
		return _highland_interact(point_id,title,message)
	if map_key == "shadowfen_reedward" and point_id == "reedward_seal":
		return _reedward_interact(title, message)
	if map_key == "zabol_caravanserai" and point.get("kind") == "caravan_relay":
		return _caravan_relay_interact(point_id, title, message)
	if map_key == "zabol_caravanserai" and point.get("kind") == "caravan_fund":
		return _caravan_interact(point_id, title, message)
	if map_key == "forest_glen" and point.get("kind") == "glen_waymark":
		return _glen_interact(point_id, title, message)
	if point.get("kind") == "hom_wolf_trail":
		var advanced_trail := Ch2.wolf_trail_interact(point)
		if advanced_trail:
			save_game()
			stats_changed.emit()
		return {"title": title, "text": message, "pages": [message], "advanced": advanced_trail}
	var quest_id := str(point.get("quest_id", ""))
	var progress := quest_progress(quest_id)
	var advanced := false
	if str(point.get("kind", "")) == "collect":
		var collection_id := str(point.get("collection", ""))
		var collections: Dictionary = progress.get("collections", {})
		var found = collections.get(collection_id, [])
		if typeof(found) != TYPE_ARRAY:
			found = []
		var collect_id := str(point.get("collect_id", ""))
		if found.has(collect_id):
			return {}
		found.append(collect_id)
		collections[collection_id] = found
		progress["collections"] = collections
		var required := maxi(1, int(point.get("required_count", 1)))
		var count: int = found.size()
		message += "\n" + t("Signs found: %d/%d" % [count, required], "نشانه‌های پیدا‌شده: %s/%s" % [num(count), num(required)])
		if quest_id == "q1" and collection_id == "forest_clues" and count == 1 and required == 2:
			# Each remaining sign is a real alternative, not a mandatory ordered checklist.
			match collect_id:
				"wagon":
					message += "\n" + t("Choose ONE trail: northwest to the torn banner through the grass, or southeast to the ash-marked stone. Beware the sorcerer near the stone.", "یکی از دو مسیر: شمال‌غرب، بیرق پاره میان علف‌ها؛ یا جنوب‌شرق، سنگ خاکسترنشان. مراقب جادوگر نزدیک سنگ باش.")
				"banner":
					message += "\n" + t("Choose ONE trail: southeast to the broken caravan, or farther southeast to the ash-marked stone. Beware the sorcerer near the stone.", "یکی از دو مسیر: جنوب‌شرق، کاروان شکسته؛ یا دورتر، سنگ خاکسترنشان. مراقب جادوگر نزدیک سنگ باش.")
				"stone":
					message += "\n" + t("Choose ONE trail: northwest to the broken caravan, or farther northwest to the torn banner through the grass.", "یکی از دو مسیر: شمال‌غرب، کاروان شکسته؛ یا دورتر، بیرق پاره میان علف‌ها.")
		if count >= required:
			var next_step := str(point.get("next_step", ""))
			if next_step != "":
				progress["step"] = next_step
			advanced = true
			var completion := t(str(point.get("completion_en", "")), str(point.get("completion_fa", "")))
			if completion != "":
				message += "\n" + completion
	else:
		var next_step := str(point.get("next_step", ""))
		if next_step != "":
			progress["step"] = next_step
		advanced = true
		var completion := t(str(point.get("completion_en", "")), str(point.get("completion_fa", "")))
		if completion != "":
			message += "\n" + completion
	var pages: Array[String] = [message]
	var followup_en := str(point.get("followup_en", ""))
	var followup_fa := str(point.get("followup_fa", ""))
	# Missing optional copy is not a translation key.
	if not followup_en.is_empty() or (lang == "fa" and not followup_fa.is_empty()):
		var followup := t(followup_en, followup_fa)
		if not followup.is_empty():
			pages.append(followup)
	save_game()
	stats_changed.emit()
	return {"title": title, "text": message, "pages": pages, "advanced": advanced}

# Zabol's optional district has no relationship to Q1, the player's own
# purse, or any shrine count. Lazy state keeps existing saves untouched.
func caravan_fund() -> Dictionary:
	var raw: Variant = state.get("caravan_fund", {})
	var stored: Dictionary = raw if raw is Dictionary else {}
	var heard: Array = []
	var raw_heard: Variant = stored.get("heard", [])
	if raw_heard is Array:
		for who in ["merchant", "porter"]:
			if raw_heard.has(who):
				heard.append(who)
	var choice := str(stored.get("choice", ""))
	if choice not in ["provisions", "contract"]:
		choice = ""
	return {"heard": heard, "choice": choice, "claimed": choice != "" and bool(stored.get("claimed", false))}

func caravan_choice() -> String:
	return caravan_fund()["choice"]

func _caravan_point_available(id: String) -> bool:
	var fund := caravan_fund()
	if fund["choice"] != "":
		return not fund["claimed"] and id == "caravan_" + str(fund["choice"])
	match id:
		"caravan_merchant": return not fund["heard"].has("merchant")
		"caravan_porter": return not fund["heard"].has("porter")
		"caravan_steward": return fund["heard"].size() == 2
	return false

func _caravan_hero_near(id: String) -> bool:
	if str(state.get("map", "")) != "zabol_caravanserai" or not rush.is_empty():
		return false
	var h = get_tree().get_first_node_in_group("player")
	var point := quest_point_definition("zabol_caravanserai", id)
	return is_instance_valid(h) and not h.dead and is_instance_valid(h.world) and h.world.key == "zabol_caravanserai" and not point.is_empty() and h.global_position.distance_to(Vector2(float(point["x"]), float(point["y"]))) < 52.0

## Transaction: both the decision and the later reward are stable before
## a visible marker/prop changes. A failed checkpoint cannot mint anything.
func _caravan_save(fund: Dictionary, gold_delta := 0, potion_delta := 0) -> bool:
	var existed := state.has("caravan_fund")
	var previous: Variant = state.get("caravan_fund")
	var gold := int(state.get("gold", 0))
	var potions := int(state.get("potions", 0))
	var feet := Vector2(float(state.get("x", 740)), float(state.get("y", 95)))
	state["caravan_fund"] = fund
	state["gold"] = gold + gold_delta
	state["potions"] = potions + potion_delta
	var h = get_tree().get_first_node_in_group("player")
	if is_instance_valid(h) and is_instance_valid(h.world) and h.world.key == "zabol_caravanserai":
		state["x"] = h.global_position.x
		state["y"] = h.global_position.y
	if not try_save_game():
		if existed: state["caravan_fund"] = previous
		else: state.erase("caravan_fund")
		state["gold"] = gold
		state["potions"] = potions
		state["x"] = feet.x
		state["y"] = feet.y
		return false
	stats_changed.emit()
	return true

func _caravan_interact(id: String, title: String, message: String) -> Dictionary:
	if not _caravan_point_available(id) or not _caravan_hero_near(id):
		return {}
	var fund := caravan_fund()
	if id == "caravan_steward":
		# This is an actual dialogue choice. Merely opening or leaving it does nothing.
		return {"title": title, "text": message, "pages": [message], "advanced": false, "caravan_choice": true}
	var gold_delta := 0
	var potion_delta := 0
	match id:
		"caravan_merchant": fund["heard"].append("merchant")
		"caravan_porter": fund["heard"].append("porter")
		"caravan_provisions":
			fund["claimed"] = true
			potion_delta = 3
		"caravan_contract":
			fund["claimed"] = true
			gold_delta = 20
		_: return {}
	if not _caravan_save(fund, gold_delta, potion_delta):
		message = t("The record could not be saved. Try again.", "ثبت ممکن نشد. دوباره تلاش کن.")
		return {"title": title, "text": message, "pages": [message], "advanced": false}
	return {"title": title, "text": message, "pages": [message], "advanced": true}

func caravan_commit_choice(choice: String) -> bool:
	if choice not in ["provisions", "contract"] or not _caravan_point_available("caravan_steward") or not _caravan_hero_near("caravan_steward"):
		return false
	var fund := caravan_fund()
	fund["choice"] = choice
	return _caravan_save(fund)

# House of Measures: finite genuine chapter stock, not an item/money farm.
const MEASURES_MASSES := {"A":4,"B":5,"C":8}
const MEASURES_PRICES := {"herb":6,"essence":20}
const MEASURES_MILESTONES := ["c1","c2","c3","c4"]

func measures_available() -> bool:
	return rush.is_empty() and not bool(get("rehearsal"))

func measures_record() -> Dictionary:
	# Read-only normalization: a title or a mere look at stock never writes.
	var raw:Variant=state.get("zabol_measures",{})
	if not raw is Dictionary:raw={}
	var measured:Dictionary={}
	var old:Variant=raw.get("measured",{})
	if old is Dictionary:
		for id in MEASURES_MASSES:
			var n:Variant=old.get(id)
			if typeof(n) in [TYPE_INT,TYPE_FLOAT] and float(n)==float(MEASURES_MASSES[id]):
				measured[id]=int(n)
	var spent:Variant=raw.get("bought",{})
	if not spent is Dictionary:spent={}
	var bought:Dictionary={}
	for k in MEASURES_PRICES:
		var n:Variant=spent.get(k,0)
		bought[k]=clampi(int(n),0,10 if k=="herb" else 5) if typeof(n) in [TYPE_INT,TYPE_FLOAT] else 0
	var milestones:Array[String]=[]
	var existing:Variant=raw.get("milestones",[])
	if existing is Array:
		for id:String in MEASURES_MILESTONES:
			if existing.has(id):milestones.append(id)
	var c1:=q(1) in ["done","complete"] and q(2) in ["done","complete"] and q(3) in ["done","complete"]
	if c1 and not milestones.has("c1"):milestones.append("c1")
	for k:String in ["c2","c3","c4"]:
		var data:Variant=state.get(k,{})
		if data is Dictionary and data.get("step","")=="done" and not milestones.has(k):
			milestones.append(k)
	milestones.sort()
	return {"measured":measured,"audited":raw.get("audited",false)==true and measured.size()==3,"bought":bought,"milestones":milestones}

func measures_stock(kind: String) -> int:
	if not MEASURES_PRICES.has(kind):return 0
	var record:=measures_record()
	if not record["audited"]:return 0
	var capacity:int=(1+record["milestones"].size())*(2 if kind=="herb" else 1)
	return maxi(0,capacity-int(record["bought"][kind]))

func _measures_controller() -> Node:
	var hero:=get_tree().get_first_node_in_group("player")
	if not measures_available() or not is_instance_valid(hero) or hero.dead or not is_instance_valid(hero.world) or hero.world.key!="village" or str(state.get("map",""))!="village":
		return null
	return hero.world.measures

func _measures_near(id: String) -> bool:
	var hero:=get_tree().get_first_node_in_group("player")
	var point:=quest_point_definition("village",id)
	return is_instance_valid(_measures_controller()) and not point.is_empty() and hero.global_position.distance_to(Vector2(float(point["x"]),float(point["y"])))<52.0

func _measures_point_available(id: String) -> bool:
	if not measures_available():return false
	if id in ["measure_herb","measure_essence"]:
		return bool(measures_record()["audited"])
	if measures_record()["audited"]:
		return id=="measure_inspector"
	return id in ["measure_parcel_a","measure_parcel_b","measure_parcel_c","measure_weight_1","measure_weight_3","measure_weight_5","measure_inspector"]

func _measures_checkpoint(record:Dictionary,kind: String="") -> bool:
	# One write for measurements, audit or a real paid unit; restore every
	# mutated key (including previously absent inventory/record fields) on fail.
	var old:Dictionary={}
	for key:String in ["zabol_measures","gold","herbs","essence","x","y"]:
		if state.has(key):old[key]=state[key]
	var hero:=get_tree().get_first_node_in_group("player")
	state["zabol_measures"]=record
	if kind!="":
		state["gold"]=int(state.get("gold",0))-int(MEASURES_PRICES[kind])
		var inv_key:="herbs" if kind=="herb" else "essence"
		state[inv_key]=int(state.get(inv_key,0))+1
	state["x"]=hero.global_position.x
	state["y"]=hero.global_position.y
	if not try_save_game():
		for key:String in ["zabol_measures","gold","herbs","essence","x","y"]:
			if old.has(key):state[key]=old[key]
			else:state.erase(key)
		return false
	stats_changed.emit()
	return true

func measures_record_balance(ctl:Node,hero:Node,weight:int) -> bool:
	if not is_instance_valid(ctl) or ctl!=_measures_controller() or not is_instance_valid(hero) or hero!=get_tree().get_first_node_in_group("player") or not _measures_near("measure_weight_"+str(weight)) or not MEASURES_MASSES.has(ctl.selected) or ctl.balance_state()!="balanced" or ctl.weight_sum()!=int(MEASURES_MASSES[ctl.selected]):
		return false
	var record:=measures_record()
	if record["measured"].get(ctl.selected)==MEASURES_MASSES[ctl.selected]:
		return true
	record["measured"][ctl.selected]=ctl.weight_sum()
	return _measures_checkpoint(record)

func measures_inspect(index:int) -> String:
	if not _measures_near("measure_inspector"):return "denied"
	var record:=measures_record()
	if record["audited"]:return "already"
	if record["measured"].size()!=3:return "incomplete"
	if index not in [0,1,2]:return "denied"
	if index!=1:return "wrong"
	record["audited"]=true
	if not _measures_checkpoint(record):return "failed"
	_measures_controller().audit_done()
	return "saved"

func measures_buy(kind: String) -> String:
	if not MEASURES_PRICES.has(kind) or not _measures_near("measure_"+kind) or not measures_record()["audited"]:return "denied"
	if measures_stock(kind)<=0:return "sold_out"
	if int(state.get("gold",0))<int(MEASURES_PRICES[kind]):return "poor"
	var record:=measures_record()
	record["bought"][kind]=int(record["bought"][kind])+1
	return "saved" if _measures_checkpoint(record,kind) else "failed"

func _measures_interact(id: String,title: String,_message: String) -> Dictionary:
	var ctl:=_measures_controller()
	if not is_instance_valid(ctl) or not _measures_point_available(id) or not _measures_near(id):return {}
	var hero:=get_tree().get_first_node_in_group("player")
	if id.begins_with("measure_parcel_"):
		ctl.choose_parcel(id.trim_prefix("measure_parcel_").to_upper(),hero)
		return {"title":title,"text":"","measures_toast":true}
	if id.begins_with("measure_weight_"):
		ctl.toggle_weight(int(id.trim_prefix("measure_weight_")),hero)
		return {"title":title,"text":"","measures_toast":true}
	var record:=measures_record()
	if id=="measure_inspector":
		if record["audited"]:
			var message:=t("Audit complete: A 4, B 5, C 8; B was mislabelled. The two exchange stalls have finite chapter stock.","ممیزی تکمیل شد: الف ۴، ب ۵، پ ۸؛ برچسب ب اشتباه بود. موجودی دو غرفه با پایان فصل‌ها افزوده می‌شود.")
			return {"title":title,"text":message,"pages":[message]}
		if record["measured"].size()<3:
			var message:=t("Measure all three parcels using the weights. Recorded: %d/3." % record["measured"].size(),"هر سه بسته را با وزنه‌ها بسنج. ثبت‌شده: %s/۳." % num(record["measured"].size()))
			return {"title":title,"text":message,"pages":[message]}
		var message:=t("Recorded weights: A 4, B 5, C 8. Labels: A 4, B 6, C 8. Which parcel has the wrong label?","وزن ثبت‌شده: الف ۴، ب ۵، پ ۸. برچسب‌ها: الف ۴، ب ۶، پ ۸. برچسب کدام بسته اشتباه است؟")
		return {"title":title,"text":message,"measures_choice":"inspect"}
	var kind:=id.trim_prefix("measure_")
	var message:=t("%d left • %d gold each. Stock increases when a new chapter is completed." % [measures_stock(kind),MEASURES_PRICES[kind]],"%s باقی مانده • هر واحد %s سکه. با پایان هر فصل تازه موجودی افزوده می‌شود." % [num(measures_stock(kind)),num(MEASURES_PRICES[kind])])
	return {"title":title,"text":message,"measures_choice":kind}

# Restored optional crypt recess; no change to the canonical Q1 state.
func reliquary_open_available() -> bool:
	return q1_crypt_open() and rush.is_empty() and not bool(get("rehearsal"))

func reliquary_state() -> Dictionary:
	var raw: Variant=state.get("crypt_reliquary",{})
	if not raw is Dictionary: raw={}
	var claimed:bool=raw.get("claimed",false)==true
	return {"open":claimed or raw.get("open",false)==true,"claimed":claimed,"guardian_defeated":raw.get("guardian_defeated",false)==true}

func _reliquary_point_available(id: String) -> bool:
	if not reliquary_open_available():
		return false
	var record:=reliquary_state()
	return (id=="reliquary_latch" and not record["open"]) or (id=="reliquary_chest" and record["open"] and not record["claimed"])

func reliquary_checkpoint(action: String) -> bool:
	var hero:=get_tree().get_first_node_in_group("player")
	if not reliquary_open_available() or not is_instance_valid(hero) or hero.dead or not is_instance_valid(hero.world) or hero.world.key!="dungeon" or str(state.get("map",""))!="dungeon" or not is_instance_valid(hero.world.reliquary):
		return false
	var record:=reliquary_state()
	if action=="open" and not record["open"]:
		record["open"]=true
	elif action=="claim" and record["open"] and not record["claimed"] and Rect2(0,0,80,80).encloses(hero.body_rect()):
		record["claimed"]=true
	elif action=="guardian" and not record["guardian_defeated"]:
		if not is_instance_valid(hero.world.reliquary.guardian) or not hero.world.reliquary.guardian.dead:
			return false
		record["guardian_defeated"]=true
	else:
		return false
	var had_record:=state.has("crypt_reliquary")
	var old_record: Variant=state.get("crypt_reliquary")
	var old_gold:=int(state.get("gold",0))
	var old_x: Variant=state.get("x")
	var old_y: Variant=state.get("y")
	state["crypt_reliquary"]=record
	if action=="claim":state["gold"]=old_gold+20
	state["x"]=hero.global_position.x
	state["y"]=hero.global_position.y
	if not try_save_game():
		if had_record:state["crypt_reliquary"]=old_record
		else:state.erase("crypt_reliquary")
		state["gold"]=old_gold
		state["x"]=old_x
		state["y"]=old_y
		return false
	return true

func _reliquary_interact(id: String,title: String,_message: String) -> Dictionary:
	var hero:=get_tree().get_first_node_in_group("player")
	if not is_instance_valid(hero) or hero.dead or not is_instance_valid(hero.world) or hero.world.key!="dungeon" or not is_instance_valid(hero.world.reliquary):
		return {}
	var ctl: Node=hero.world.reliquary
	var point:=quest_point_definition("dungeon",id)
	if point.is_empty() or hero.global_position.distance_to(Vector2(float(point["x"]),float(point["y"])))>=52.0:
		return {}
	var ok: bool=false
	if id=="reliquary_latch":
		ok=ctl.talk_latch(hero)
	elif id=="reliquary_chest":
		if not Rect2(0,0,80,80).encloses(hero.body_rect()):return {}
		ok=ctl.claim_cache(hero)
	return {"title":title,"text":"","advanced":ok,"reliquary_toast":true}

# Optional post-Toll rite. Local attempts reset on departure; only the claimed reward is durable.
func roadward_open() -> bool:
	return toll_st()=="done" and fight.is_empty() and rush.is_empty() and not bool(get("rehearsal"))

func roadward_claimed() -> bool:
	return state.get("roadward_claimed",false)==true

func _roadward_controller() -> Node:
	var hero := get_tree().get_first_node_in_group("player")
	if not roadward_open() or not is_instance_valid(hero) or hero.dead or not is_instance_valid(hero.world) or hero.world.key!="camp" or str(state.get("map",""))!="camp":
		return null
	return hero.world.roadward

func _roadward_point_available(id: String) -> bool:
	if not roadward_open() or roadward_claimed():
		return false
	if id=="roadward_console":
		return true
	var ctl := _roadward_controller()
	return is_instance_valid(ctl) and ctl.stone_available(id)

func _roadward_near(id: String) -> bool:
	var hero := get_tree().get_first_node_in_group("player")
	var point := quest_point_definition("camp",id)
	return is_instance_valid(_roadward_controller()) and not point.is_empty() and hero.global_position.distance_to(Vector2(float(point["x"]),float(point["y"])))<52.0

func roadward_choose(index: int) -> bool:
	var ctl := _roadward_controller()
	return index in [0,1,2] and is_instance_valid(ctl) and _roadward_near("roadward_console") and ctl.begin(index)

func _roadward_claim(ctl: Node) -> bool:
	if roadward_claimed() or ctl.phase!="solved" or not _roadward_near("roadward_console"):
		return false
	var hero := get_tree().get_first_node_in_group("player")
	var old_gold := int(state.get("gold",0))
	var old_x: Variant=state.get("x")
	var old_y: Variant=state.get("y")
	var had_claim := state.has("roadward_claimed")
	var old_claim: Variant=state.get("roadward_claimed")
	state["roadward_claimed"]=true
	state["gold"]=old_gold+15
	state["x"]=hero.global_position.x
	state["y"]=hero.global_position.y
	if not try_save_game():
		if had_claim: state["roadward_claimed"]=old_claim
		else: state.erase("roadward_claimed")
		state["gold"]=old_gold
		state["x"]=old_x
		state["y"]=old_y
		return false
	ctl.mark_done()
	return true

func _roadward_interact(id: String,title: String,message: String) -> Dictionary:
	var ctl := _roadward_controller()
	if not is_instance_valid(ctl) or not _roadward_near(id) or not _roadward_point_available(id):
		return {}
	if id=="roadward_console":
		if ctl.phase=="solved":
			var ok := _roadward_claim(ctl)
			message=t("The road is guarded. +15 gold.","راه ایمن شد؛ ۱۵ سکهٔ زر.") if ok else t("Reward not saved; try again.","پاداش ثبت نشد؛ دوباره تلاش کن.")
			return {"title":title,"text":message,"advanced":ok,"roadward_toast":true}
		var hint := {
			"warrior":t("South: stand at the lower mark and Lasso the effigy into the ring.","جنوب: روی نشان پایین بایست و با کمند پیکر را به حلقه بکش."),
			"mage":t("Southeast: stand on the disc; absorb the bolt with Simorgh's Feather.","جنوب‌شرق: روی دایره بایست و پرتابه را با پر سیمرغ جذب کن."),
			"rogue":t("West: Sneak in grass and hit the sentinel with Khadang Arrow.","غرب: در علف پنهان شو و با تیر خدنگ به نگهبان بزن."),
			"paladin":t("Southwest: start on the west bank; Fire-walk across the frost strip.","جنوب‌غرب: در کنارهٔ غربی آغاز کن و با گذر از آتش از نوار یخ بگذر."),
		}
		message=str(hint.get(cls,""))+"\n"+t("Or ground both stones: same reward. Leaving resets attempts.","یا هر دو سنگ را استوار کن؛ پاداش یکسان است. خروج تلاش را بازنشانی می‌کند.")
		return {"title":title,"text":message,"roadward_choice":true}
	var hero := get_tree().get_first_node_in_group("player")
	var ok: bool=ctl.ground_stone(id,hero)
	# Controller emits contextual feedback.
	return {"title":title,"text":"","advanced":ok,"roadward_toast":true}

# Optional post-forge heat circuit, never a campaign/navigation objective.
const BELLOWS_START := [4,2,0]
const BELLOWS_TARGET := [2,2,2]

func shadowfen_brood_open()->bool:
	return rush.is_empty() and not bool(get("rehearsal")) and (q(3) in ["active","complete","done"] or is_defeated("matriarch"))

func shadowfen_brood_record()->Dictionary:
	var raw:Variant=state.get("shadowfen_brood",{})
	if not raw is Dictionary: raw={}
	return {"west":raw.get("west",false)==true,"east":raw.get("east",false)==true,"restored":raw.get("restored",false)==true}

func _shadowfen_brood_interact(id:String,title:String)->Dictionary:
	var hero:=get_tree().get_first_node_in_group("player")
	var point:=quest_point_definition("shadowfen",id)
	if not shadowfen_brood_open() or not is_instance_valid(hero) or hero.dead or not is_instance_valid(hero.world) or hero.world.key!="shadowfen" or state.get("map","")!="shadowfen" or not is_instance_valid(hero.world.shadowfen_brood) or point.is_empty() or hero.global_position.distance_to(Vector2(float(point["x"]),float(point["y"])))>=52.0:
		return {}
	var ctl:Node=hero.world.shadowfen_brood
	var record:=shadowfen_brood_record()
	var result:Dictionary={"title":title,"shadowfen_brood_toast":true,"advanced":false}
	if record["restored"]:return {}
	var kind:=id.trim_prefix("shadowfen_brood_")
	var claim:=kind=="altar"
	if claim:
		if not (record["west"] and record["east"]):
			result["text"]=t("Recover both nursery offerings first.","ابتدا هر دو نذر آشیانه‌ها را بازیاب.")
			return result
		record["restored"]=true
	elif kind in ["west","east"]:
		if record[kind]:
			result["text"]=t("This offering is already recovered.","این نذر پیش‌تر بازیابی شده است.")
			return result
		if not ctl.site_cleared(kind):
			result["text"]=t("Break the eggs or defeat their brood first.","ابتدا تخم‌ها را بشکن یا زادگانشان را شکست بده.")
			return result
		record[kind]=true
	else:return {}
	var backup:Dictionary={}
	for k:String in ["shadowfen_brood","herbs","essence","x","y"]:
		if state.has(k):backup[k]=state[k]
	state["shadowfen_brood"]=record
	if claim:
		state["herbs"]=herbs()+2
		state["essence"]=essence()+1
	state["x"]=hero.global_position.x
	state["y"]=hero.global_position.y
	if not try_save_game():
		for k:String in ["shadowfen_brood","herbs","essence","x","y"]:
			if backup.has(k):state[k]=backup[k]
			else:state.erase(k)
		result["text"]=t("Could not save. Try again.","ذخیره نشد؛ دوباره تلاش کن.")
		return result
	ctl.sync_record()
	stats_changed.emit()
	result["advanced"]=true
	result["text"]=t("Boardwalk restored! +2 herbs, +1 essence.","گذرگاه بازسازی شد! ۲ گیاه، ۱ عصاره.") if claim else t("Offering recovered. Visit the ruined feast altar after both nests.","نذر بازیابی شد؛ پس از هر دو آشیانه به خوانِ ویران برو.")
	return result

func peaks_quench_open() -> bool:
	return rush.is_empty() and not bool(get("rehearsal")) and q(2)=="active" and not is_defeated("boss2")

func peaks_quench_charged() -> bool:
	return state.get("peaks_quench", false) == true

func peaks_quench_available(id: String) -> bool:
	if not peaks_quench_open():
		return false
	return id=="peaks_quench_spring" or (id=="peaks_quench_valve" and peaks_quench_charged())

func _peaks_quench_interact(id: String, title: String) -> Dictionary:
	var hero := get_tree().get_first_node_in_group("player")
	var point := quest_point_definition("peaks",id)
	if not peaks_quench_available(id) or not is_instance_valid(hero) or hero.dead or not is_instance_valid(hero.world) or hero.world.key!="peaks" or state.get("map","")!="peaks" or not is_instance_valid(hero.world.peaks_quench) or point.is_empty() or hero.global_position.distance_to(Vector2(float(point["x"]),float(point["y"])))>=52.0:
		return {}
	var result: Dictionary={"title":title,"peaks_quench_toast":true,"advanced":false}
	if id=="peaks_quench_valve":
		result.merge(hero.world.peaks_quench.release_water(hero),true)
		return result
	if peaks_quench_charged():
		result["text"]=t("The channel is flowing. Return to the arena valve.","آب در جوی روان است؛ به شیر میدان نبرد بازگرد.")
		return result
	var previous: Dictionary={}
	for k: String in ["peaks_quench","x","y"]:
		if state.has(k): previous[k]=state[k]
	state["peaks_quench"]=true
	state["x"]=hero.global_position.x
	state["y"]=hero.global_position.y
	if not try_save_game():
		for k: String in ["peaks_quench","x","y"]:
			if previous.has(k): state[k]=previous[k]
			else: state.erase(k)
		result["text"]=t("Could not save. Try the spring again.","ذخیره نشد؛ دوباره چشمه را فعال کن.")
		return result
	stats_changed.emit()
	result["advanced"]=true
	result["text"]=t("Channel opened! The arena valve can cool the King.","جوی گشوده شد! شیر میدان می‌تواند شاه را خنک کند.")
	return result

func bellows_open() -> bool:
	return brann()=="done" and is_defeated("anvilward") and is_defeated("ignarok") and fight.is_empty() and rush.is_empty() and not bool(get("rehearsal"))

func bellows_claimed() -> bool:
	return state.get("bellows_claimed",false) == true

static func bellows_valid_heat(raw: Variant) -> bool:
	if not raw is Array or raw.size()!=3:
		return false
	var total := 0
	for n in raw:
		if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or float(n)<0.0 or float(n)>4.0 or float(n)!=float(int(n)):
			return false
		total += int(n)
	return total==6

func bellows_heat() -> Array:
	if bellows_claimed():
		return BELLOWS_TARGET.duplicate()
	var raw: Variant=state.get("bellows_heat")
	if not bellows_valid_heat(raw):
		return BELLOWS_START.duplicate()
	return [int(raw[0]),int(raw[1]),int(raw[2])]

func bellows_solved() -> bool:
	return bellows_heat()==BELLOWS_TARGET

## Pure, bounded transfer. Copy the input so the saved state is never
## accidentally mutated on a blocked operation or failed checkpoint.
static func bellows_step(raw: Array, source: int) -> Array:
	var result := raw.duplicate()
	if not bellows_valid_heat(raw) or source<0 or source>=3:
		return result
	var dest := (source+1)%3
	if int(raw[source])<=0 or int(raw[dest])>=4:
		return result
	result[source]=int(raw[source])-1
	result[dest]=int(raw[dest])+1
	return result

func _bellows_point_available(id: String) -> bool:
	if not bellows_open() or bellows_claimed():
		return false
	return id=="bellows_console" or (id in ["bellows_a","bellows_b","bellows_c"] and not bellows_solved())

func _bellows_hero_near(id: String) -> bool:
	var hero := get_tree().get_first_node_in_group("player")
	var point := quest_point_definition("emberforge",id)
	return bellows_open() and is_instance_valid(hero) and not hero.dead and is_instance_valid(hero.world) and hero.world.key=="emberforge" and str(state.get("map",""))=="emberforge" and not point.is_empty() and hero.global_position.distance_to(Vector2(float(point["x"]),float(point["y"])))<52.0

func _bellows_checkpoint(next: Array, claim := false) -> bool:
	var had_heat := state.has("bellows_heat")
	var old_heat: Variant=state.get("bellows_heat")
	var had_claim := state.has("bellows_claimed")
	var old_claim: Variant=state.get("bellows_claimed")
	var had_obsidian := state.has("obsidian")
	var obsidian := int(state.get("obsidian",0))
	var feet := Vector2(float(state.get("x",660)),float(state.get("y",690)))
	var hero := get_tree().get_first_node_in_group("player")
	state["bellows_heat"]=next.duplicate()
	if claim:
		state["bellows_claimed"]=true
		state["obsidian"]=obsidian+2
	state["x"]=hero.global_position.x
	state["y"]=hero.global_position.y
	if not try_save_game():
		if had_heat: state["bellows_heat"]=old_heat
		else: state.erase("bellows_heat")
		if had_claim: state["bellows_claimed"]=old_claim
		else: state.erase("bellows_claimed")
		if had_obsidian: state["obsidian"]=obsidian
		else: state.erase("obsidian")
		state["x"]=feet.x
		state["y"]=feet.y
		return false
	stats_changed.emit()
	return true

func bellows_reset() -> bool:
	# Only called by the explicit console Reset choice, with proximity and
	# current state checked again after the conversation.
	if not _bellows_hero_near("bellows_console") or bellows_solved() or bellows_claimed():
		return false
	if bellows_heat()==BELLOWS_START:
		return true
	return _bellows_checkpoint(BELLOWS_START)

func _bellows_readout(heat: Array) -> String:
	return t("A %d, B %d, C %d — aim for 2 each." % [heat[0],heat[1],heat[2]], "الف %s، ب %s، پ %s؛ هدف هر مخزن ۲." % [num(heat[0]),num(heat[1]),num(heat[2])])

func _bellows_interact(id: String, title: String, message: String) -> Dictionary:
	if not _bellows_hero_near(id) or not _bellows_point_available(id):
		return {}
	var heat := bellows_heat()
	if id=="bellows_console":
		if bellows_solved():
			if _bellows_checkpoint(BELLOWS_TARGET,true):
				message=t("The heat is balanced. Two obsidian are yours.","گرما متعادل شد؛ دو سنگ ابسیدین گرفتی.")
				return {"title":title,"text":message,"pages":[message],"advanced":true}
			message=t("Could not save your reward. Try again.","پاداش ثبت نشد؛ دوباره تلاش کن.")
			return {"title":title,"text":message,"pages":[message],"advanced":false}
		message=t("Each valve moves one heat unit to the next chamber; maximum 4, total 6. ","هر شیر یک واحد گرما به مخزن بعدی می‌فرستد؛ ظرفیت ۴ و مجموع ۶ است. ")+_bellows_readout(heat)
		return {"title":title,"text":message,"pages":[message],"advanced":false,"bellows_reset_choice":true}
	var source := ["bellows_a","bellows_b","bellows_c"].find(id)
	if source<0 or bellows_solved():
		return {}
	var dest := (source+1)%3
	var next := bellows_step(heat,source)
	var advanced := false
	if next==heat:
		message=t("No transfer: source is empty.","انتقال ممکن نیست: مخزن مبدأ خالی است.") if heat[source]==0 else t("No transfer: destination is full.","انتقال ممکن نیست: مخزن مقصد پر است.")
	elif _bellows_checkpoint(next):
		advanced=true
		heat=next
		message=t("One heat unit transferred.","یک واحد گرما منتقل شد.")
		if bellows_solved():
			message+=t(" Balanced! Claim at the controller to the north."," متعادل شد! پاداش را از میز کنترل شمالی دریافت کن.")
	else:
		message=t("Transfer was not saved. Try again.","انتقال ثبت نشد؛ دوباره تلاش کن.")
	return {"title":title,"text":message,"pages":[message+"\n"+_bellows_readout(heat)],"advanced":advanced,"bellows_toast":true}

# Optional Highland patrol. Missing state is an untouched older save.
func highland_route() -> String:
	var route := str(state.get("highland_route", ""))
	return route if route in ["west","east"] else ""

func highland_done() -> bool:
	return highland_route() != "" and state.get("highland_done", false) == true

func _highland_controller() -> Node:
	var hero := get_tree().get_first_node_in_group("player")
	if not is_instance_valid(hero) or hero.dead or not is_instance_valid(hero.world) or hero.world.key != "alborz_highland" or not rush.is_empty() or str(state.get("map", "")) != "alborz_highland":
		return null
	return hero.world.highland

func _highland_point_available(id: String) -> bool:
	if highland_done() or not rush.is_empty():
		return false
	var route := highland_route()
	var ctl := _highland_controller()
	var phase := str(ctl.phase) if is_instance_valid(ctl) else "ready"
	if id == "highland_fork":
		return route == ""
	if id == "highland_beacon":
		return route != "" and phase == "cleared"
	if id in ["highland_west","highland_east"]:
		return phase == "ready" and (route == "" or id == "highland_" + route)
	return false

func _highland_checkpoint(route: String, complete: bool) -> bool:
	var had_route := state.has("highland_route")
	var had_done := state.has("highland_done")
	var old_route: Variant=state.get("highland_route")
	var old_done: Variant=state.get("highland_done")
	var gold := int(state.get("gold",0))
	var potions := int(state.get("potions",0))
	var feet := Vector2(float(state.get("x",1000)),float(state.get("y",1440)))
	var hero := get_tree().get_first_node_in_group("player")
	state["highland_route"] = route
	if not complete and str(old_route) not in ["west","east"]:
		state.erase("highland_done")
	if complete:
		state["highland_done"] = true
		state["gold"] = gold + 15
		state["potions"] = potions + 1
	state["x"] = hero.global_position.x
	state["y"] = hero.global_position.y
	if not try_save_game():
		if had_route: state["highland_route"] = old_route
		else: state.erase("highland_route")
		if had_done: state["highland_done"] = old_done
		else: state.erase("highland_done")
		state["gold"] = gold
		state["potions"] = potions
		state["x"] = feet.x
		state["y"] = feet.y
		return false
	return true

func _highland_interact(id: String, title: String, message: String) -> Dictionary:
	var ctl := _highland_controller()
	var hero := get_tree().get_first_node_in_group("player")
	var point := quest_point_definition("alborz_highland",id)
	if not is_instance_valid(ctl) or not _highland_point_available(id) or point.is_empty() or hero.global_position.distance_to(Vector2(float(point["x"]),float(point["y"]))) >= 52.0:
		return {}
	if id == "highland_fork":
		return {"title":title,"text":message,"pages":[message],"advanced":false}
	if id == "highland_beacon":
		if ctl.phase != "cleared" or ctl.remaining() != 0:
			return {}
		if _highland_checkpoint(highland_route(),true):
			ctl.mark_done()
			return {"title":title,"text":message,"pages":[message],"advanced":true}
		message = t("Could not save the beacon. Try again.", "فانوس ثبت نشد؛ دوباره تلاش کن.")
		return {"title":title,"text":message,"pages":[message],"advanced":false}
	var route := id.trim_prefix("highland_")
	if not ctl.can_begin(route):
		message = t("The patrol cannot assemble here. Try again.", "گشتی آماده نشد؛ دوباره تلاش کن.")
		return {"title":title,"text":message,"pages":[message],"advanced":false}
	if not _highland_checkpoint(route,false):
		message = t("Could not save the outpost. Try again.", "پایگاه ثبت نشد؛ دوباره تلاش کن.")
		return {"title":title,"text":message,"pages":[message],"advanced":false}
	var began: bool = ctl.begin(route)
	return {"title":title,"text":message,"pages":[message],"advanced":began}

func _highland_target() -> Dictionary:
	const HERE := "alborz_highland"
	if highland_done():
		return {"map":HERE,"pos":Vector2(1000,1485),"kind":"exit"}
	var ctl := _highland_controller()
	var hero := get_tree().get_first_node_in_group("player")
	var route := highland_route()
	if route == "":
		if is_instance_valid(hero) and hero.global_position.y > 1190:
			return {"map":HERE,"pos":Vector2(1000,1120),"kind":"quest_point"}
		return {} # Let the player freely choose at the fork.
	if is_instance_valid(ctl):
		if ctl.phase in ["approach_beacon","cleared"]:
			return {"map":HERE,"pos":Vector2(1000,150),"kind":"quest_point"}
		if ctl.phase in ["active","reinforcement"]:
			var foe: Node=ctl.next_foe(hero.global_position)
			if is_instance_valid(foe):
				return {"map":HERE,"pos":foe.global_position,"kind":"quest_point"}
	return {"map":HERE,"pos":Vector2(520,740) if route=="west" else Vector2(1480,740),"kind":"quest_point"}

func _highland_objective() -> String:
	if highland_done():
		return t("Beacon lit. Return south to Alborz", "فانوس روشن شد؛ از جنوب به البرز بازگرد")
	var ctl := _highland_controller()
	if is_instance_valid(ctl):
		if ctl.phase == "cleared":
			return t("Light the northern beacon", "فانوس شمال را روشن کن")
		if ctl.phase == "approach_beacon":
			return t("Approach the beacon; watch both sides", "به فانوس نزدیک شو؛ مراقب دو سوی راه باش")
		if ctl.phase == "reinforcement":
			return t("Clear the final patrol (%d left)" % ctl.remaining(), "آخرین گشتی را شکست بده (%s مانده)" % num(ctl.remaining()))
		if ctl.phase == "active":
			return t("Clear your chosen patrol (%d left)" % ctl.remaining(), "گشتی انتخابی را شکست بده (%s مانده)" % num(ctl.remaining()))
	if highland_route()=="west":
		return t("Restart the western outpost patrol", "گشتی پایگاه غربی را دوباره آغاز کن")
	if highland_route()=="east":
		return t("Restart the eastern outpost patrol", "گشتی پایگاه شرقی را دوباره آغاز کن")
	return t("Choose western archers or eastern guards", "کمانداران غرب یا نگهبانان شرق را انتخاب کن")

# Optional timed traversal. No migration or campaign dependency.
func reedward_sealed() -> bool:
	return state.get("reedward_sealed", false) == true

func _reedward_controller() -> Node:
	var hero := get_tree().get_first_node_in_group("player")
	if not is_instance_valid(hero) or hero.dead or not is_instance_valid(hero.world) or hero.world.key != "shadowfen_reedward" or not rush.is_empty() or str(state.get("map", "")) != "shadowfen_reedward":
		return null
	return hero.world.reedward

func _reedward_interact(title: String, message: String) -> Dictionary:
	var relay := _reedward_controller()
	var hero := get_tree().get_first_node_in_group("player")
	if not is_instance_valid(relay) or reedward_sealed() or hero.global_position.distance_to(Vector2(1080,500)) >= 52.0:
		return {}
	if not relay.can_seal(hero):
		message = t("Cross both poison channels from west to east first. Wait for CROSS at each bank.", "اول هر دو گذر زهرآگین را از غرب به شرق طی کن؛ کنار هر آبراه منتظر نشانِ عبور بمان.")
		return {"title":title,"text":message,"pages":[message],"advanced":false}
	var had := state.has("reedward_sealed")
	var old: Variant = state.get("reedward_sealed")
	var gold := int(state.get("gold",0))
	var potions := int(state.get("potions",0))
	var feet := Vector2(float(state.get("x",100)),float(state.get("y",500)))
	state["reedward_sealed"] = true
	state["gold"] = gold + 10
	state["potions"] = potions + 1
	state["x"] = hero.global_position.x
	state["y"] = hero.global_position.y
	if not try_save_game():
		if had: state["reedward_sealed"] = old
		else: state.erase("reedward_sealed")
		state["gold"] = gold
		state["potions"] = potions
		state["x"] = feet.x
		state["y"] = feet.y
		message = t("Could not save the seal. Try again.", "مهر ثبت نشد؛ دوباره تلاش کن.")
		return {"title":title,"text":message,"pages":[message],"advanced":false}
	relay.refresh_seal()
	stats_changed.emit()
	return {"title":title,"text":message,"pages":[message],"advanced":true}

func _reedward_target() -> Dictionary:
	if reedward_sealed():
		return {"map":"shadowfen_reedward","pos":Vector2(15,500),"kind":"exit"}
	var relay := _reedward_controller()
	# A save loaded east of a channel must be able to return and witness it.
	if is_instance_valid(relay):
		var hero := get_tree().get_first_node_in_group("player")
		for i in 2:
			if not relay.crossed[i]:
				var r: Rect2 = relay.LANES[i]
				var x := r.position.x - 26.0 if not relay.has_west_approach(i) and hero.global_position.x > r.position.x - 13.0 else r.end.x + 26.0
				return {"map":"shadowfen_reedward","pos":Vector2(x,500),"kind":"quest_point"}
	return {"map":"shadowfen_reedward","pos":Vector2(1080,500),"kind":"quest_point"}

# Optional post-fund work. Missing state is an untouched old save.
func caravan_relay_state() -> String:
	if not caravan_fund()["claimed"]:
		return ""
	var stage := str(state.get("caravan_relay", ""))
	return stage if stage in ["ready", "done"] else ""

func _caravan_relay_controller() -> Node:
	var h := get_tree().get_first_node_in_group("player")
	if not is_instance_valid(h) or h.dead or not is_instance_valid(h.world) or h.world.key != "zabol_caravanserai" or not rush.is_empty():
		return null
	return h.world.caravan_relay

func _caravan_relay_save(stage: String, gold_delta := 0) -> bool:
	var had := state.has("caravan_relay")
	var previous: Variant = state.get("caravan_relay")
	var gold := int(state.get("gold", 0))
	var feet := Vector2(float(state.get("x", 740)), float(state.get("y", 95)))
	state["caravan_relay"] = stage
	state["gold"] = gold + gold_delta
	var h := get_tree().get_first_node_in_group("player")
	state["x"] = h.global_position.x
	state["y"] = h.global_position.y
	if not try_save_game():
		if had: state["caravan_relay"] = previous
		else: state.erase("caravan_relay")
		state["gold"] = gold
		state["x"] = feet.x
		state["y"] = feet.y
		return false
	stats_changed.emit()
	return true

func _caravan_relay_interact(id: String, title: String, message: String) -> Dictionary:
	var relay := _caravan_relay_controller()
	if not is_instance_valid(relay) or not _caravan_hero_near(id) or not caravan_fund()["claimed"] or caravan_relay_state() == "done":
		return {}
	var began := caravan_relay_state() == ""
	if began and not _caravan_relay_save("ready"):
		message = t("Could not save the relay. Try again.", "کار ثبت نشد؛ دوباره تلاش کن.")
		return {"title":title,"text":message,"pages":[message],"advanced":false}
	relay.reset_relay()
	if not began:
		message = t("Cargo returned to its starting pad.", "بار به جای آغاز برگشت.")
	return {"title":title,"text":message,"pages":[message],"advanced":true}

func claim_caravan_relay(relay: Node) -> bool:
	var h := get_tree().get_first_node_in_group("player")
	if not is_instance_valid(relay) or relay != _caravan_relay_controller() or caravan_relay_state() != "ready" or relay.phase != "weighed" or not is_instance_valid(h) or h.global_position.distance_to(relay.destination_feet()) >= 28.0:
		return false
	return _caravan_relay_save("done", 5)

func _caravan_relay_target() -> Dictionary:
	var relay := _caravan_relay_controller()
	if not is_instance_valid(relay) or caravan_relay_state() != "ready":
		return {}
	var pos: Vector2 = relay.source_feet()
	match relay.phase:
		"carrying": pos = relay.weigh_feet()
		"weighed": pos = relay.destination_feet()
	return {"map":"zabol_caravanserai","pos":pos,"kind":"pickup"}

func _caravan_relay_objective() -> String:
	var relay := _caravan_relay_controller()
	if not is_instance_valid(relay):
		return t("Find the cargo relay in the southern yard", "کار حمل بار را در حیاط جنوبی پیدا کن")
	match relay.phase:
		"carrying": return t("Use the center lane to reach the weighing pad", "از مسیر میانی به جایگاه توزین برس")
		"weighed": return t("Return along the center lane to deliver the crate", "از مسیر میانی بازگرد و صندوق را به مقصد ببر")
	return t("Walk over the marked cargo crate", "روی صندوق بارِ نشانه‌گذاری‌شده برو")

func _caravan_target() -> Dictionary:
	var fund := caravan_fund()
	var id := ""
	if fund["claimed"]:
		if caravan_relay_state() == "ready":
			var relay_target := _caravan_relay_target()
			if not relay_target.is_empty(): return relay_target
		return {"map": "zabol_caravanserai", "pos": Vector2(740, 10), "kind": "exit"}
	if fund["choice"] != "":
		id = "caravan_" + str(fund["choice"])
	elif fund["heard"].size() == 2:
		id = "caravan_steward"
	elif fund["heard"].size() == 1:
		id = "caravan_porter" if fund["heard"].has("merchant") else "caravan_merchant"
	else:
		return {} # Both perspectives are equally valid starting points.
	var point := quest_point_definition("zabol_caravanserai", id)
	return {"map": "zabol_caravanserai", "pos": Vector2(float(point.get("x", 740)), float(point.get("y", 95))), "kind": "quest_point"}

# Optional Deep Grove trail. Lazy state preserves every pre-expansion save.
func glen_stage() -> String:
	return str(state.get("glen_stage", ""))

func _glen_point_available(id: String) -> bool:
	match glen_stage():
		"": return id == "glen_fork"
		"choose": return id in ["glen_north", "glen_south"]
		"north", "south": return id == "glen_refuge"
	return false

func _glen_interact(id: String, title: String, message: String) -> Dictionary:
	if not _glen_point_available(id):
		return {}
	var before := glen_stage()
	var old_gold := int(state.get("gold", 0))
	var old_potions := int(state.get("potions", 0))
	match id:
		"glen_fork": state["glen_stage"] = "choose"
		"glen_north":
			var hero = get_tree().get_first_node_in_group("player")
			if hero == null or hero.world == null or hero.world.key != "forest_glen" or hero.dead or not hero.sneaking or not hero.world.in_grass(hero.global_position) or hero.global_position.distance_to(Vector2(1040,260)) >= 60.0:
				message = t("Stand in the tall grass beside the banner and use Sneak, then read the witness again.", "کنار بیرق در علف بلند بایست، پنهان‌روی را فعال کن و دوباره گواه را بخوان.")
				return {"title":title,"text":message,"pages":[message],"advanced":false}
			state["glen_stage"] = "north"
		"glen_south": state["glen_stage"] = "south_search"
		"glen_refuge":
			state["glen_stage"] = "done"
			state["glen_route"] = before
			if before == "north":
				state["potions"] = old_potions + 1
				message = t("Your witness guides travelers through the quiet grove. They left one healing potion in thanks.", "گواه تو مسافران را از بیشهٔ آرام می‌گذراند. به سپاس، یک معجون درمانی گذاشته‌اند.") + "\n" + message
			else:
				state["gold"] = old_gold + 10
				message = t("The waystation supplies will help the travelers. They left ten gold in thanks.", "توشهٔ ایستگاه به رهگذران کمک می‌کند. به سپاس، ده سکهٔ زر گذاشته‌اند.") + "\n" + message
	if not try_save_game():
		if before == "": state.erase("glen_stage")
		else: state["glen_stage"] = before
		if id == "glen_refuge":
			state.erase("glen_route")
			state["gold"] = old_gold
			state["potions"] = old_potions
		message = t("The record could not be saved. Try again.", "ثبت نشانه ممکن نشد. دوباره تلاش کن.")
		stats_changed.emit()
		return {"title":title,"text":message,"pages":[message],"advanced":false}
	stats_changed.emit()
	return {"title":title,"text":message,"pages":[message],"advanced":true}

func _glen_target() -> Dictionary:
	var pos := Vector2(350,725)
	match glen_stage():
		"choose":
			# Both trail markers remain visible. Suppress the forced compass bearing.
			return {}
		"south_search": return {"map":"forest_glen","pos":Vector2(1140,1203),"kind":"pickup"}
		"north", "south": pos = Vector2(1740,725)
		"done": return {"map":"forest_glen","pos":Vector2(10,725),"kind":"exit"}
	return {"map":"forest_glen","pos":pos,"kind":"quest_point"}

func quest_point_target(quest_id: String, step: String) -> Dictionary:
	for map_key in quest_point_database().keys():
		for point in quest_points_for_map(str(map_key)):
			if str(point.get("quest_id", "")) != quest_id or str(point.get("step", "")) != step:
				continue
			var point_id := str(point.get("id", ""))
			if quest_point_available(str(map_key), point_id):
				return {"map": str(map_key), "pos": Vector2(float(point.get("x", 0)), float(point.get("y", 0))), "kind": "quest_point"}
	return {}

## The north passage belongs to Q1. More recent partial saves keep their
## clue stage; the existing pre-staging migration lands at boss_ready.
func q1_crypt_open() -> bool:
	match q(1):
		"complete", "done":
			return true
		"active":
			return quest_step("q1") in ["crypt_entry", "crypt_inscription", "boss_ready"]
	return false

func on_map_entered(map_key: String) -> void:
	if map_key == "dungeon" and q(1) == "active" and quest_step("q1") == "crypt_entry":
		set_quest_step("q1", "crypt_inscription")
	Ch4.on_map_entered(map_key)

func _q1_objective() -> String:
	match quest_step("q1"):
		"forest_clues":
			var count := quest_collection("q1", "forest_clues").size()
			return t("Find two signs of the echo in the Whispering Forest (%d/2)" % count,
				"دو نشانه از پژواک را در جنگل نجواگر پیدا کن (%s/۲)" % num(count))
		"crypt_entry":
			return t("Enter the Sunken Crypt through the northern forest passage", "از گذرگاه شمالی جنگل وارد سرداب فرورفته شو")
		"crypt_inscription":
			return t("Read the ancient inscription in the sealed hall", "سنگ‌نوشتهٔ کهن را در تالار مهرگاه بخوان")
		"boss_ready":
			return t("Defeat the echo of Arzhang the Div in the Sunken Crypt", "پژواک ارژنگ دیو را در سرداب فرورفته شکست بده")
	return t("Return to Zal", "نزد زال برگرد")

## Keep the authored first caravan lead. After any one sign is collected, the
## nearest remaining clue is a suggestion, not a new progression requirement.
func _forest_clue_target() -> Dictionary:
	var fallback := quest_point_target("q1", "forest_clues")
	if quest_collection("q1", "forest_clues").size() != 1:
		return fallback
	var hero = get_tree().get_first_node_in_group("player")
	if not is_instance_valid(hero) or not is_instance_valid(hero.world) or hero.world.key != "forest":
		return fallback
	var nearest := fallback
	var best := INF
	for point in quest_points_for_map("forest"):
		if str(point.get("quest_id", "")) != "q1" or str(point.get("step", "")) != "forest_clues":
			continue
		if not quest_point_available("forest", str(point.get("id", ""))):
			continue
		var pos := Vector2(float(point["x"]), float(point["y"]))
		var distance: float = hero.global_position.distance_squared_to(pos)
		if distance < best:
			best = distance
			nearest = {"map": "forest", "pos": pos, "kind": "quest_point"}
	return nearest

func _q1_target(g: Dictionary) -> Dictionary:
	match quest_step("q1"):
		"forest_clues":
			return _forest_clue_target()
		"crypt_entry":
			for exit_data in g.get("forest", {}).get("exits", []):
				if str(exit_data.get("to", "")) == "dungeon":
					var r: Array = exit_data.get("r", [])
					if r.size() >= 4:
						return {"map": "forest", "pos": Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) * 0.5), "kind": "exit"}
		"crypt_inscription":
			return quest_point_target("q1", "crypt_inscription")
		"boss_ready":
			return {"map": "dungeon", "pos": _v(g.get("dungeon", {}).get("bosses", {}).get("boss", [874, 708])), "kind": "boss"}
	return {}

func is_defeated(type: String) -> bool:
	return state.get("defeated", {}).has(type)

func is_boss_type(type: String) -> bool:
	return bool(enemy_def(type).get("boss", false)) or table("V12_BAL").get("BOSS", {}).has(type)

## lines Zal says now; talking also starts the next quest, exactly as in the HTML game
func elder_lines() -> Array:
	var lines := []
	if q(1) == "not_started":
		# Save and signal only after the stage exists. An active q1 with no
		# stage is reserved for old saves and otherwise migrates to boss_ready.
		state["q1"] = "active"
		begin_quest_progress("q1", "forest_clues")
		# (v0.24) Zal, lord of Zabol, Rostam's father: he knows whom he speaks to
		lines = [t("Welcome to Zabol, ember-bearer. I am Zal, son of Sam.", "به زابل خوش آمدی، اخگردار. من زالم، پسرِ سام."),
			# (v0.29) not a chosen one: the ember fell to a sell-sword, and every echo can smell it on him
			t("That mark on your hand... a spark of Jamshid's farr. The tale said it would seek a hero of royal blood. It found a sell-sword — and now every echo can smell it on you.",
				"آن نشانِ روی دستت... اخگری از فرّهٔ جمشید. افسانه می‌گفت دستِ پهلوانی از تخمهٔ کیان را می‌جوید؛ دستِ یک مزدور را یافت — و حالا هر پژواکی بویش را از تو می‌شنود."),
			# (v0.25, the critic: "the hero does Rostam's own labours while Rostam watches") the foes of chapter 1 are echoes of
			# the ones Rostam slew; his blade passes through them, only the ember unmakes them
			t("Since the day the chains of Damavand cracked, old evils walk again as echoes. The echo of Arzhang the Div — the one my son slew in Mazandaran — weaves shadow in the Sunken Crypt beyond the northern forest.",
				"از آن روز که زنجیرهای دماوند ترک برداشت، بدی‌های کهن چون پژواک بازگشته‌اند. پژواکِ ارژنگ دیو — همان که پسرم در مازندران کشت — آن سوی جنگلِ شمالی در سردابِ فرورفته سایه می‌بافد."),
			t("Rostam's blade passes through an echo like mist; only the ember can return it to dust. Sindokht sells blades and provisions, Kavian forges armour, and Rostam will teach you what he can.",
				"تیغِ رستم از پژواک می‌گذرد، چنان‌که از مه؛ تنها اخگر آن را به خاک برمی‌گرداند. سیندخت تیغ و توشه می‌فروشد، کاویان زره می‌سازد، و رستم هر چه بتواند یادت می‌دهد."),
			t("The road to the Crypt runs through the Whispering Forest. Find two of the three signs left by the echo. Together they open the northern passage.",
				"راهِ سرداب از جنگل نجواگر می‌گذرد. دو نشانه از سه نشانهٔ به‌جامانده از پژواک را پیدا کن. با دو نشانه، گذرگاه شمالی باز می‌شود.")]
	elif q(1) == "active":
		match quest_step("q1"):
			"forest_clues":
				lines = [t("The Crypt lies north, past the Whispering Forest. Find two of the three signs hidden among the trees.", "سرداب در شمال جنگل نجواگر است. دو نشانه از سه نشانهٔ پنهان میان درختان را پیدا کن.")]
			"crypt_entry":
				lines = [t("The signs agree: the echo's trail leads north. Enter the Sunken Crypt.", "نشانه‌ها یک چیز می‌گویند: ردّ پژواک به شمال می‌رود. وارد سرداب فرورفته شو.")]
			"crypt_inscription":
				lines = [t("The sealed hall lies ahead. Read the inscription before you disturb what is bound there.", "تالار مهرگاه پیش روی توست. پیش از برهم‌زدن آنچه در آن بسته شده، سنگ‌نوشته را بخوان.")]
			_:
				lines = [t("The echo waits in the Sunken Crypt. Remember what Rostam taught you about its charge and the grave pillars.", "پژواک در سرداب فرورفته منتظر است. آنچه رستم دربارهٔ یورش و ستون‌های گورستان آموخت به یاد داشته باش.")]
	elif q(1) == "complete":
		# (v0.24, critic: Rostam slew the white elephant as a child — no one in Zabol was "quicker at your age")
		lines = [t("Arzhang's echo is dust! Take this gold, ember-bearer. Sam himself would be glad of this news.", "پژواکِ ارژنگ خاک شد! این سکه‌ها را بگیر، اخگردار. سام هم اگر بود، از این خبر شاد می‌شد."),
			t("Yet... as it fell, an ancient seal cracked with it.", "اما... با افتادنش، مُهری کهن هم ترک برداشت.")]
		# The HUD points to Jamshid immediately after Zal finishes paying the reward.
		if q(2) != "complete" and q(3) != "complete" and brann_sync() == "core":
			lines.append(t("The Warden Core is still warm. Take it to Jamshid here in Zabol; he'll know what to make of it.",
				"هستهٔ نگهبان هنوز گرم است. آن را همین‌جا در زابل به جمشید برسان؛ او می‌داند با آن چه کند."))
		else:
			lines.append(t("Rest well. Come speak with me again soon.", "خوب بیاسا. به‌زودی دوباره نزدم بیا."))
	elif q(2) == "not_started":
		set_q(2, "active")
		lines = [t("The seal east of the forest is broken. Ash chokes the wind.", "مُهرِ شرقِ جنگل شکسته است. خاکستر نفسِ باد را بند آورده."),
			t("The echo of the King of Mazandaran has risen in the Ashen Peaks.", "پژواکِ شاهِ مازندران در قله‌های خاکستر سر برآورده است."),
			t("Before Rostam's eyes that sorcerer-king once turned himself to stone; his echo is stone and fire. Kavian's armour may save your life. Go!",
				"آن شاهِ جادوگر روزی پیشِ چشمِ رستم خود را سنگ کرد؛ پژواکش سنگ و آتش است. شاید زرهِ کاویان جانت را نجات دهد. برو!")]
	elif q(2) == "active":
		lines = [t("The eastern path through the forest leads to the Ashen Peaks.", "راهِ شرقیِ جنگل به قله‌های خاکستر می‌رسد.")]
	elif q(2) == "complete":
		lines = [t("The mountain falls silent... Zabol is truly safe.", "کوه خاموش شد... زابل به‌راستی در امان است."),
			t("Zabol pays its debts, ember-bearer. Take your wage!", "زابل وامش را می‌پردازد، اخگردار. مزدت را بگیر!")]
	elif q(3) == "not_started":
		set_q(3, "active")
		lines = [t("Whispers spread of a deeper darkness — the Shadowfen Bog west of the peaks.", "زمزمهٔ تاریکیِ ژرف‌تری پیچیده — مردابِ سایه، غربِ قله‌ها."),
			t("The Sorceress's echo poisons the land, and Bid the Div haunts the bog in the shape of a toad.", "پژواکِ زنِ جادو زمین را زهرآگین می‌کند، و دیو بید به پیکرِ وزغ در مرداب می‌گردد."),
			t("Hunt the Sorceress. If you'd like to brew potions or scrolls, ask my wife Rudabeh about her herbs. She learned their secrets when a feather of the Simorgh saved her life at Rostam's birth.",
				"زنِ جادو را شکار کن. اگر خواستی معجون یا طوماری بسازی، با همسرم رودابه دربارهٔ گیاهان دارویی سخن بگو. از روزی که پرِ سیمرغ هنگام زاده‌شدنِ رستم جانش را نجات داد، رازِ آن گیاهان را می‌داند.")]
	elif q(3) == "active":
		lines = [t("The Shadowfen lies west through the Ashen Peaks. Beware its poison.", "مردابِ سایه در غرب است، از میانِ قله‌های خاکستر. از زهرش بپرهیز.")]
	elif q(3) == "complete":
		lines = [t("The Sorceress's echo is dust. If you return to the bog, tread carefully: the pools are still poisonous.", "پژواکِ زنِ جادو خاک شد. اگر به مرداب برگشتی، مراقب باش: آبگیرها هنوز زهرآگین‌اند."),
			t("The ember burns hotter on your hand. Whatever you are, it has not let you go. Take this last reward!", "اخگر روی دستت داغ‌تر می‌سوزد. هر که باشی، رهایت نکرده است. این پاداشِ آخر را بگیر!")]
	else:
		# (v0.19) chapter 2 speaks through the Elder once his three quests are done
		var c2: Array = Ch2.elder_lines()
		if not c2.is_empty():
			# Completing the Wyrm's chapter opens the next main chapter, not
			# an obligation to finish the older optional Forge or Toll.
			if Ch2.step()=="slain" and Ch3.step()=="":
				c2.append(t("Before you leave Zabol, speak with Kavian the Smith. News has come from Damavand.",
					"پیش از ترک زابل با کاویانِ آهنگر سخن بگو؛ از دماوند خبری رسیده است."))
			save_game()
			return c2
		var c3: Array = Ch3.elder_lines()        # (v0.23) chapter 3's epilogue is his to tell
		if not c3.is_empty():
			save_game()
			return c3
		var c4: Array = Ch4.elder_lines()
		if not c4.is_empty():
			save_game()
			return c4
		lines = [t("The bards will sing of Rostam, not of you. Zabol will remember all the same, ember-bearer.", "خنیاگران از رستم خواهند خواند، نه از تو. اما زابل فراموشت نمی‌کند، اخگردار.")]
	save_game()
	return lines

## Some older saves recorded a Sorceress victory before the King's turn-in.
## Keep that victory, but don't advertise or pay it until Zal finishes the King.
func _sorceress_reward_ready() -> bool:
	return q(2) == "done" and q(3) == "complete"

## does Zal have something new to say (a quest to give, a reward to pay)? -> the "!" marker
func elder_has_news() -> bool:
	if q(1) == "not_started":
		return true
	if q(1) == "complete" or q(2) == "complete" or _sorceress_reward_ready():
		return true
	return (q(1) == "done" and q(2) == "not_started") or (q(2) == "done" and q(3) == "not_started") or Ch2.has_news("elder") or Ch3.has_news("elder") or Ch4.has_news("elder")

## rewards are paid when the conversation ends; returns a message to show, or ""
func elder_dialog_done() -> String:
	var rewards := {1: 100, 2: 300, 3: 500}
	for n in [1, 2, 3]:
		if q(n) == "complete" and (n != 3 or _sorceress_reward_ready()):
			set_q(n, "done")
			state["gold"] = int(state.get("gold", 0)) + rewards[n]
			save_game()
			return t("+%d Gold Reward!" % rewards[n], "+%s سکه پاداش!" % num(rewards[n]))
	return ""

## a boss falls: remember it, finish its quest, pay the bounty
func boss_defeated(type: String) -> String:
	if not rush.is_empty():
		Ach.on_boss(type)          # (v0.21) a memory: no bounty, no relic, no quest — the Boss Rush goes on
		return ""
	var d: Dictionary = state.get("defeated", {})
	d[type] = true
	state["defeated"] = d
	var late_quest: int = BOSS_QUEST.get(type, 0)
	var report_to_zal := late_quest in [2, 3] and q(late_quest) not in ["complete", "done"]
	# Relic/chapter hooks can save before the final checkpoint. From the
	# first such write, the defeated flag and its quest/bounty must agree.
	if report_to_zal:
		_set_story_boss_return(late_quest)
	var msg := t("%s defeated!" % enemy_def(type).get("name", type), "%s شکست خورد!" % enemy_name(type))
	# (v0.26, the critic: "no card, banner or message says echo") an echo does not lose: it goes back to dust
	if is_echo(type):
		msg = t("The echo of %s is dust again!" % no_the(str(enemy_def(type).get("name", type))), "پژواکِ %s به خاک برگشت!" % enemy_name(type))
	if type == "boss" and brann() == "none":
		brann_set("core")
		if q(1) != "done" or q(2) == "complete" or _sorceress_reward_ready():
			msg += "\n" + t("Warden Core recovered. Report to Zal first.", "هستهٔ نگهبان به دست آمد. اول نزد زال برگرد.")
		else:
			msg += "\n" + Story.line("core_got")
	elif type == "anvilward" and brann() == "anvil":
		brann_set("anvil_done")
		msg += "\n" + Story.line("o_anvil_back")
	elif type == "ignarok" and (brann() == "ignarok" or brann() == "anvil_done"):
		brann_set("ignarok_done" if brann() == "ignarok" else "anvil_done")
		msg += "\n" + Story.line("ign_out")
	var ess := 2 if BOSS_QUEST.has(type) or bool(enemy_def(type).get("boss", false)) else 1
	state["essence"] = essence() + ess
	msg += "\n" + t("+%d Essence" % ess, "+%s عصارهٔ مانا" % num(ess))
	var rel: Dictionary = Gear.relic(type)
	if not rel.is_empty() and not Gear.has_relic(str(rel["uniq"])):
		Gear.grant(rel)
		msg += "\n" + t("Relic obtained: ", "یادگار به دست آمد: ") + Gear.item_name(rel)
	if type == "captain" and toll_st() == "active":
		if str(toll().get("how", "")) in ["", "pay", "fame", "oath", "hand", "ledger", "ghost"]:
			toll()["how"] = "fight"        # a deal that is broken ends the old way
		toll()["fight_started"] = false
	var c2m: String = Ch2.on_boss(type)
	if c2m != "":
		msg += "\n" + c2m
	var c3m: String = Ch3.on_boss(type)
	if c3m != "":
		msg += "\n" + c3m
	Ach.on_boss(type)
	if type == "ancientwyrm" and ng() > 0:
		Ach.unlock("ng_wyrm")
	if type == "boss" and q(1) != "done":
		set_q(1, "complete")
		set_quest_step("q1", "complete")
		state["gold"] = int(state.get("gold", 0)) + STORY_BOUNTY[1]
		report_to_zal = true
	if report_to_zal:
		msg += "\n" + t("Return to Zal.", "نزد زال برگرد.")
	save_game()
	stats_changed.emit()
	return msg

## The active King hunt owns guidance inside the Peaks; the pending core still owns guidance outside.
func _prefer_peaks_king_to_pending_core(jamshid_stage: String) -> bool:
	return jamshid_stage == "core" and str(state.get("map", "")) == "peaks" and q(1) == "done" and q(2) == "active"

## the current objective for the HUD
## Resolve only the newly opened Chapter III on-ramp. Being physically
## inside a live older side region remains a meaningful local choice.
## The quest log's selected card is a detail view, not a tracked objective.
func _chapter3_opening_route()->String:
	if not Ch3.open() or q(1)!="done" or q(2)!="done" or q(3)!="done" or Ch3.step()!="":
		return ""
	var here:=str(state.get("map",""))
	if here=="emberforge" and brann_objective()!="":
		return "brann"
	if here=="camp" and toll_st() in ["active","box"]:
		return "toll"
	return "chapter3"

func objective() -> String:
	var current_map := str(state.get("map", ""))
	if current_map == "alborz_highland" and rush.is_empty():
		return _highland_objective()
	if current_map == "shadowfen_reedward" and rush.is_empty():
		if reedward_sealed():
			return t("Channels sealed. Return west to Shadowfen", "آبراه‌ها مهر شدند؛ از غرب به مرداب بازگرد")
		var relay := _reedward_controller()
		if is_instance_valid(relay) and relay.crossed[0] and relay.crossed[1]:
			return t("Seal the ward on the eastern bank", "مهرِ کرانهٔ شرقی را فعال کن")
		return t("Wait for CROSS, then cross both channels west to east", "منتظر نشان عبور بمان؛ هر دو آبراه را از غرب به شرق طی کن")
	# Canonical side rooms temporarily own guidance, not the campaign state.
	if rush.is_empty() and current_map in SHRINE_ORDER:
		return _canonical_shrine_objective(current_map)
	if str(state.get("map", "")) == "zabol_caravanserai" and rush.is_empty():
		var fund := caravan_fund()
		if fund["claimed"]:
			if caravan_relay_state() == "ready": return _caravan_relay_objective()
			return t("Explore or return north to Zabol", "کاوش کن یا از شمال به زابل بازگرد")
		if fund["choice"] == "provisions":
			return t("Visit the communal supplies in the southwest", "به توشهٔ همگانی در جنوب‌غرب برو")
		if fund["choice"] == "contract":
			return t("Visit the restored contract board in the southeast", "به تابلوی پیمانِ بازسازی‌شده در جنوب‌شرق برو")
		if fund["heard"].size() == 2:
			return t("Meet the steward by the central well", "با کارپرداز کنار چاه مرکزی گفت‌وگو کن")
		return t("Hear the west merchant and east porter (%d/2)" % fund["heard"].size(), "حرفِ بازرگانِ غرب و باربرِ شرق را بشنو (%s/۲)" % num(fund["heard"].size()))
	if current_map=="shrine_sanctum_icearchive" and rush.is_empty():
		if shrine_done(current_map):
			return t("Return via a reachable stair","از پلکانِ در دسترس بازگرد")
		var hero:=get_tree().get_first_node_in_group("player")
		if is_instance_valid(hero) and hero.global_position.y>=1080.0 and bool(shrine(current_map).get("door",false)):
			return t("Collect the archive cache in the east","گنجینهٔ بایگانی در شرق را بردار")
		return t("Strike frost to cross water; melt the ice gate, then step on the plate","برای عبور از آب به بلور یخ ضربه بزن؛ سد یخی را آب کن و روی صفحه برو")
	if str(state.get("map", "")) == "shrine_crypt_lightgallery" and rush.is_empty():
		if shrine_done("shrine_crypt_lightgallery"):
			return t("Return via the southwestern gallery", "از دالان جنوب‌غربی به سرداب بازگرد")
		if bool(shrine("shrine_crypt_lightgallery").get("door", false)):
			return t("Collect the cache in the northeastern vault", "گنجینهٔ اتاق مهرشدهٔ شمال‌شرقی را بردار")
		return t("Follow the light; strike mirrors to reach the crystal", "نور را دنبال کن؛ با ضربه آینه‌ها را به سوی بلور بچرخان")
	if str(state.get("map", "")) == "shrine_glen_storehouse" and rush.is_empty():
		if shrine_done("shrine_glen_storehouse"):
			return t("Return south to the Deep Grove", "از راه جنوب به بیشهٔ ژرف بازگرد")
		if bool(shrine("shrine_glen_storehouse").get("door", false)):
			return t("Open the storehouse cache in the north", "گنجینهٔ انبار در شمال را بردار")
		return t("Push the heavy stone onto the plate; talk to the reset lever if stuck", "سنگ سنگین را روی صفحهٔ فشاری ببر؛ اگر گیر کردی با اهرم بازنشانی تعامل کن")
	if str(state.get("map", "")) == "forest_glen" and rush.is_empty():
		match glen_stage():
			"": return t("Inspect the wayfarer’s cairn east of the entrance", "سنگ‌چین رهگذر را در شرق ورودی بررسی کن")
			"choose": return t("North: sneak in grass and read banner; south: recover supplies", "شمال: پنهانی در علف گواه را بخوان؛ جنوب: توشه را بردار")
			"south_search": return t("Walk over the supply box east of the waystation", "روی توشه‌دان در شرق ایستگاه برو")
			"north", "south": return t("Reach the travelers’ refuge in the east", "به پناهگاه رهگذران در شرق برس")
			"done": return t("Explore, or return west along the middle trail", "کاوش کن یا از مسیر میانی به غرب بازگرد")
	if not rush.is_empty():
		return Rush.objective()
	var tut := Tut.objective()          # (v0.24) Rostam's training, while it is offered or under way
	if tut != "":
		return tut
	# Chapter IV owns the objective as soon as Chapter III is complete, before the old reward fallback.
	var c4o: String = Ch4.objective()
	if c4o != "":
		return c4o
	# (v0.24, playtest: after Arzhang the compass sent the hero to Jamshid first) Zal's reward and the tale lead
	if q(1) == "complete" or q(2) == "complete" or _sorceress_reward_ready():
		return t("Return to Zal", "نزد زال برگرد")
	match _chapter3_opening_route():
		"chapter3": return Ch3.objective()
		"brann": return brann_objective()
		"toll": return Toll.line("obj_camp" if toll_st()=="active" else "obj_back")
	var bo := brann_objective()
	if bo != "" and ["core", "anvil_done", "ignarok_done"].has(brann()) and not _prefer_peaks_king_to_pending_core(brann()):
		return bo
	if q(1) == "not_started":
		return t("Speak with Zal in the village", "با زال در دهکده صحبت کن")
	if q(1) == "active":
		return _q1_objective()
	if q(1) == "complete" or q(2) == "complete" or _sorceress_reward_ready():
		return t("Return to Zal", "نزد زال برگرد")
	if q(2) == "not_started":
		return t("Speak with Zal", "با زال صحبت کن")
	if q(2) == "active":
		return t("Defeat the echo of the King of Mazandaran in the Ashen Peaks (east of the forest)", "پژواکِ شاهِ مازندران را در قله‌های خاکستر شکست بده (شرقِ جنگل)")
	if q(3) == "not_started":
		return t("Speak with Zal", "با زال صحبت کن")
	if q(3) == "active":
		return t("Hunt the Sorceress's echo in the Shadowfen (west of the peaks)", "پژواکِ زنِ جادو را در مردابِ سایه شکار کن (غربِ قله‌ها)")
	var c2o: String = Ch2.objective()
	if c2o != "":
		return c2o
	# (v0.23) chapter 3 under way leads; its first nudge ("speak with Kaveh") waits behind a side quest in progress
	var c3o: String = Ch3.objective()
	if c3o != "" and Ch3.step() != "":
		return c3o
	if bo != "":
		return bo
	if toll_st() == "active":
		return Toll.line("obj_camp")
	if toll_st() == "box":
		return Toll.line("obj_back")
	if c3o != "":
		return c3o
	if shrines_done() < SHRINE_ORDER.size():
		return t("Seek the ancient shrines — a pillar of light marks each one (%d/%d)" % [shrines_done(), SHRINE_ORDER.size()],
			"زیارتگاه‌های کهن را پیدا کن — ستونی از نور هر کدام را نشان می‌دهد (%s/%s)" % [num(shrines_done()), num(SHRINE_ORDER.size())])
	return t("Explore — the Crystal Sanctum and the Forge await", "کاوش کن — معبد بلورین و آهنگرخانه منتظرند")

# ---------------------------------------------------------------- the seven shrines (v0.18)
## the puzzle shrines, one in every region (V16_SHRINE_LIST), in the order the compass suggests them
const SHRINE_ORDER := ["shrine_shadows", "shrine_embers", "shrine_weight", "shrine_fuse", "shrine_tides", "shrine_light", "shrine_echoes"]
## the Shrine Sigil's gifts, one per shrine, for good. Vitality and Focus are the HTML game's; Might and Guard are mine.
const SIGILS := {
	"vit": {"name": ["Vitality", "سرزندگی"], "label": ["+12 Max HP", "+۱۲ حداکثر جان"], "val": 12.0, "icon": "heart"},
	"focus": {"name": ["Focus", "تمرکز"], "label": ["+6 Max MP", "+۶ حداکثر مانا"], "val": 6.0, "icon": "sparkles"},
	"might": {"name": ["Might", "نیرو"], "label": ["+2 ATK", "+۲ حمله"], "val": 2.0, "icon": "sword"},
	"guard": {"name": ["Guard", "پایداری"], "label": ["+1 DEF", "+۱ دفاع"], "val": 1.0, "icon": "shield"},
}

## Optional rooms use the shrine interaction code but never contribute to the seven canonical sigils.
static func optional_shrine(map_key: String) -> bool:
	return map_key in ["shrine_glen_storehouse", "shrine_crypt_lightgallery", "shrine_sanctum_icearchive"]

func shrine_def(map_key: String) -> Dictionary:
	if optional_shrine(map_key):
		return map_data(map_key).get("optionalShrine", {})
	for s in table("V16_SHRINE_LIST"):
		if str(s.get("key", "")) == map_key:
			return s
	return {}

## state.shrines[key] = {door: the inner door stands open, claimed: the altar's gold and treasure taken, gift: the sigil chosen}
func shrine(map_key: String) -> Dictionary:
	if not state.has("shrines") or typeof(state["shrines"]) != TYPE_DICTIONARY:
		state["shrines"] = {}
	var all: Dictionary = state["shrines"]
	if not all.has(map_key) or typeof(all[map_key]) != TYPE_DICTIONARY:
		all[map_key] = {"door": false, "claimed": false, "gift": ""}
	return all[map_key]

func shrine_done(map_key: String) -> bool:
	if optional_shrine(map_key):
		return bool(state.get("shrines", {}).get(map_key, {}).get("claimed", false))
	var all = state.get("shrines", {})
	return typeof(all) == TYPE_DICTIONARY and all.has(map_key) and str(all[map_key].get("gift", "")) != ""

func shrines_done() -> int:
	var n := 0
	for k in SHRINE_ORDER:
		if shrine_done(k):
			n += 1
	return n

## how many times a sigil gift was chosen, and what it adds
func sigil(id: String) -> int:
	var d = state.get("sigils", {})
	return int(d.get(id, 0)) if typeof(d) == TYPE_DICTIONARY else 0

func sigil_bonus(id: String) -> float:
	return float(SIGILS.get(id, {}).get("val", 0.0)) * sigil(id)

## the altar's sigil: the gift is kept for good; the shrine is done
func take_sigil(map_key: String, id: String) -> String:
	if not SIGILS.has(id) or map_key not in SHRINE_ORDER:
		return ""
	var sh := shrine(map_key)
	if str(sh.get("gift", "")) != "":
		return ""
	var before_hp := max_hp()
	if typeof(state.get("sigils", null)) != TYPE_DICTIONARY:
		state["sigils"] = {}
	state["sigils"][id] = sigil(id) + 1
	sh["gift"] = id
	if id == "vit":
		hp = min(max_hp(), hp + (max_hp() - before_hp))
	elif id == "focus":
		mp = min(max_mp(), mp + float(SIGILS["focus"]["val"]))
	stats_changed.emit()
	save_game()
	var g: Dictionary = SIGILS[id]
	return t(g["name"][0], g["name"][1]) + ": " + t(g["label"][0], g["label"][1])

## a region you can walk into now (the seals of the story)
func region_open(map_key: String) -> bool:
	match map_key:
		"peaks", "shadowfen", "sanctum":
			return q(2) != "not_started"
		"emberforge":
			return brann_key()
		"alborz", "alborz_highland":
			return Ch4.path_open()
		"alborz_eyrie":
			return Ch4.eyrie_open()
	return true

## Read-only guidance for the current canonical puzzle. Keep the introductory
## action short and avoid revealing an exact solution or sending the arrow
## through the sealed door. This never changes the quest, puzzle or saved gift.
func _canonical_shrine_objective(map_key: String) -> String:
	if shrine_done(map_key):
		if map_key == "shrine_tides":
			return t("Freeze the water to return south.", "آب را یخ بزن و از جنوب بازگرد.")
		return t("Sigil claimed. Return through the south exit.", "نشان دریافت شد؛ از خروجی جنوب بازگرد.")
	var progress: Dictionary = state.get("shrines", {}).get(map_key, {})
	if bool(progress.get("door", false)):
		if bool(progress.get("claimed", false)):
			return t("Choose your sigil at the altar.", "نشانت را در محراب انتخاب کن.")
		if map_key == "shrine_tides":
			return t("Door open. Reach the altar; freeze water if needed.", "راه باز است؛ به محراب برس و اگر لازم شد آب را یخ بزن.")
		return t("Door open. Use the altar to choose your sigil.", "راه باز است؛ در محراب نشانت را انتخاب کن.")
	match map_key:
		"shrine_embers":
			return t("Strike the eternal flame; light all braziers.", "به شعلهٔ جاودان ضربه بزن؛ همهٔ آتشدان‌ها را روشن کن.")
		"shrine_weight":
			return t("Push stones onto the plates. Strike the lever to reset.", "سنگ‌ها را روی صفحه‌ها ببر؛ با ضربه به اهرم بازنشانی کن.")
		"shrine_fuse":
			return t("Push the barrel to the cracked wall, ignite it, retreat.", "بشکه را کنار دیوار ترک‌خورده ببر، روشنش کن و دور شو.")
		"shrine_tides":
			return t("Freeze water with the frost crystal; clear foes and cross.", "با بلور سرما آب را یخ بزن؛ دشمنان را شکست بده و بگذر.")
		"shrine_light":
			return t("Strike mirrors to guide the light; melt blocking ice.", "با ضربه آینه‌ها را بچرخان؛ یخِ مانع را آب کن.")
		"shrine_echoes":
			return t("Follow the mosaic's rune order; light both timed braziers.", "ترتیب رون‌های موزاییک را دنبال کن؛ هر دو آتشدان را روشن کن.")
		"shrine_shadows":
			return t("Use Sneak in grass; avoid Watchers and reach the far plate.", "در علف پنهان‌روی کن؛ از نگهبانان دور بمان و به صفحهٔ دور برس.")
	return ""

## where the compass points for the shrines: the altar after opening, the
## southern exit after claiming the gift, otherwise the nearest available shrine.
func shrine_target() -> Dictionary:
	var here := str(state.get("map", "village"))
	if here=="shrine_sanctum_icearchive":
		var hero:=get_tree().get_first_node_in_group("player")
		if not is_instance_valid(hero) or not is_instance_valid(hero.world) or hero.world.key!=here:
			return {}
		var feet: Vector2=hero.global_position
		var opened:=bool(shrine(here).get("door",false))
		if shrine_done(here):
			if opened and feet.x>=1440.0 and feet.y>=1080.0:
				for e in map_data(here).get("data",{}).get("exits",[]):
					if float(e.get("y",0))>1240.0:
						return {"map":here,"pos":Vector2(1500,1270),"kind":"exit","to":"sanctum"}
			if feet.y<=278.0:
				return {"map":here,"pos":Vector2(900,10),"kind":"exit","to":"sanctum"}
			return {}
		if opened and feet.y>=1080.0:
			return {"map":here,"pos":Vector2(1540,1156),"kind":"npc"}
		return {} # Local teaching tablets and visible sources guide each crossing.
	if here == "shrine_crypt_lightgallery":
		if shrine_done(here):
			return {"map": here, "pos": Vector2(10, 900), "kind": "exit", "to": "dungeon"}
		if bool(shrine(here).get("door", false)):
			return {"map": here, "pos": Vector2(1340, 155), "kind": "npc"}
		if not bool(shrine(here).get("tablet_read", false)):
			return {"map": here, "pos": Vector2(180, 915), "kind": "npc"}
		# The golden beam itself is the navigation cue. Do not spoil the puzzle
		# or point the compass through the masonry while the door is shut.
		return {}
	if here == "shrine_glen_storehouse":
		var complete := shrine_done(here)
		var opened := bool(shrine(here).get("door", false))
		return {"map": here, "pos": Vector2(340, 500) if complete else (Vector2(340, 80) if opened else Vector2(260, 180)), "kind": "exit" if complete else "npc"}
	if here in SHRINE_ORDER:
		if shrine_done(here):
			return {"map": here, "pos": Vector2(340, 513), "kind": "exit", "to": str(shrine_def(here).get("parent", ""))}
		if bool(state.get("shrines", {}).get(here, {}).get("door", false)):
			return {"map": here, "pos": Vector2(340, 70), "kind": "npc"}
		# The local HUD and tablet teach the mechanism; no misleading bearing
		# to the campaign or the inaccessible altar while the door is shut.
		return {}
	var best := {}
	var best_d := 999
	for k in SHRINE_ORDER:
		if shrine_done(k):
			continue
		var d := shrine_def(k)
		var parent := str(d.get("parent", ""))
		if parent == "" or not region_open(parent):
			continue
		var hops := _hops(here, parent)
		if hops < best_d:
			best_d = hops
			var ex := _shrine_exit(parent, k)
			best = {"map": parent, "pos": ex, "kind": "npc"}
	return best

## the middle of the exit from `parent` into the shrine
func _shrine_exit(parent: String, shrine_key: String) -> Vector2:
	for e in world_graph().get(parent, {}).get("exits", []):
		if str(e["to"]) == shrine_key:
			var r: Array = e["r"]
			return Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) * 0.5)
	return _v(shrine_def(shrine_key).get("at", [0, 0]))

## regions between two maps on the shortest walk (999 if there is no road)
func _hops(from: String, to: String) -> int:
	if from == to:
		return 0
	var g := world_graph()
	var dist := {from: 0}
	var queue := [from]
	while not queue.is_empty():
		var m: String = queue.pop_front()
		for e in g.get(m, {}).get("exits", []):
			var n := str(e["to"])
			if dist.has(n):
				continue
			dist[n] = int(dist[m]) + 1
			if n == to:
				return int(dist[n])
			queue.append(n)
	return 999

# ---------------------------------------------------------------- the Trial and elites (v0.16)
var testing := false           # set by the test runner: no random elites on the maps
var elite_rate := 0.07         # the share of ordinary foes that are elites (from level 3, outside the tests)

## New heroes complete Zal's first chapter before the endless reward arena.
## Never revoke access from a previously recorded Trial run, an existing
## in-arena save, or a hero returning through New Game+.
func trial_entry_open() -> bool:
	if q(1) == "done" or ng() > 0 or str(state.get("map", "")) == "trial":
		return true
	var record = state.get("trial", {})
	return typeof(record) == TYPE_DICTIONARY and (int(record.get("best", 0)) > 0 or int(record.get("runs", 0)) > 0)

## state.trial = {best: most waves cleared in one run, runs: how many runs}
func trial() -> Dictionary:
	var d = state.get("trial", null)
	if typeof(d) != TYPE_DICTIONARY:
		d = {"best": 0, "runs": 0}
		state["trial"] = d
	return d

func elites_slain() -> int:
	return int(state.get("elites", 0))

func elite_def(id: String) -> Dictionary:
	return table("V16_EL").get(id, {})

## Regional elite variants: venom joins the common pool only in poison-themed lands.
func elite_pool(area: String) -> Array[String]:
	var pool: Array[String] = ["fire", "ice", "storm"]
	if area in ["shadowfen", "damavand", "zahhakcave"]:
		pool.append("venom")
	return pool

func elite_name(id: String) -> String:
	var d := elite_def(id)
	return t(str(d.get("en", id)), str(d.get("fa", id)))

# ---------------------------------------------------------------- the Bounty Board (v0.15): three contracts, finish one and another appears
## state.contracts = {list: [{type, need, have, gold, xp}], claimed: n}. The pool of foes is the HTML game's (CH_HUNT_POOL);
## the amounts and the level gates are mine.
const MAP_LEVEL := {"forest": 1, "forest_glen": 1, "dungeon": 1, "peaks": 3, "shadowfen": 5, "sanctum": 7}

func contracts() -> Dictionary:
	var d = state.get("contracts", null)
	if typeof(d) != TYPE_DICTIONARY:
		d = {"list": [], "claimed": 0}
		state["contracts"] = d
	if typeof(d.get("list", null)) != TYPE_ARRAY:
		d["list"] = []
	return d

func contracts_done() -> int:
	return int(contracts().get("claimed", 0))

## foes a contract may ask for at the hero's level
func contract_pool() -> Array:
	var out := []
	for h in table("CH_HUNT_POOL"):
		var gate := 99
		for m in h["maps"]:
			# (v0.27.1, side-quest test: a contract sent the hero to a region the story had not opened yet)
			if region_open(str(m)):
				gate = mini(gate, int(MAP_LEVEL.get(m, 99)))
		if gate <= lvl():
			out.append(str(h["type"]))
	return out

## where the foes of a contract live (the first open region of the pool)
func contract_where(ty: String) -> String:
	for h in table("CH_HUNT_POOL"):
		if str(h["type"]) == ty:
			for m in h["maps"]:
				if region_open(str(m)):
					return map_title(str(m))
	return ""

func contract_new(avoid: Array = []) -> Dictionary:
	var pool := contract_pool()
	var cands := pool.filter(func(x): return not avoid.has(x))
	if cands.is_empty():
		cands = pool
	if cands.is_empty():
		cands = ["slime"]
	var ty: String = cands[randi() % cands.size()]
	var e := enemy_def(ty)
	var need := 5 + randi() % 6
	return {"type": ty, "need": need, "have": 0,
		"gold": need * maxi(2, int(e.get("gold", 2))) * 2 + 15,
		"xp": int(round(need * maxf(4.0, float(e.get("xp", 5))) * 1.5))}

## Replace unfinished bounties that are no longer reachable after a campaign reset.
## Completed rewards and still-reachable progress are retained, including in older NG+ saves.
func contract_reconcile() -> bool:
	var list: Array = contracts()["list"]
	var pool := contract_pool()
	var replaced := false
	for i in list.size():
		var c: Dictionary = list[i]
		if contract_done(c) or pool.has(str(c["type"])):
			continue
		var taken := []
		for k in list.size():
			if k != i:
				taken.append(list[k]["type"])
		list[i] = contract_new(taken)
		replaced = true
	return replaced

## three contracts, always
func contract_fill() -> void:
	var reconciled := contract_reconcile()
	var c := contracts()
	var list: Array = c["list"]
	while list.size() < 3:
		var taken := []
		for x in list:
			taken.append(x["type"])
		list.append(contract_new(taken))
	if reconciled:
		save_game()

## a foe of this type fell: returns the text to float when a contract just finished ("" otherwise)
func contract_progress(ty: String) -> String:
	var list: Array = contracts()["list"]
	var txt := ""
	for c in list:
		if str(c["type"]) == ty and int(c["have"]) < int(c["need"]):
			c["have"] = int(c["have"]) + 1
			if int(c["have"]) >= int(c["need"]):
				txt = t("Contract complete — claim it at the board.", "قرارداد کامل شد — از تابلو دریافت کن.")
	return txt

func contract_done(c: Dictionary) -> bool:
	return int(c["have"]) >= int(c["need"])

func contract_label(c: Dictionary) -> String:
	# (v0.27.1, side-quest test: "a contract names the foe but not where it lives")
	var where := contract_where(str(c["type"]))
	if lang == "fa":
		return "%s %s را بکش" % [num(int(c["need"])), enemy_name(str(c["type"]))] + ("" if where == "" else " (%s)" % where)
	return "Slay " + enemy_name(str(c["type"])) + " ×" + str(int(c["need"])) + ("" if where == "" else " (" + where + ")")

## pay a finished contract and put a new one in its place. Returns false when it is not finished
func contract_claim(i: int) -> bool:
	var list: Array = contracts()["list"]
	if i < 0 or i >= list.size() or not contract_done(list[i]):
		return false
	var c: Dictionary = list[i]
	var g := int(round(float(c["gold"]) * gold_mul()))
	var x := int(round(float(c["xp"]) * xp_mul()))
	state["gold"] = int(state.get("gold", 0)) + g
	add_xp(x)
	contracts()["claimed"] = contracts_done() + 1
	var taken := []
	for k in list.size():
		if k != i:
			taken.append(list[k]["type"])
	list[i] = contract_new(taken)
	save_game()
	stats_changed.emit()
	return true

# ---------------------------------------------------------------- difficulty (v0.14): Normal, Hard, Nightmare
## a global setting. Foes have more health and hit harder; the rewards grow with them. The numbers are mine:
## the HTML game kept only the three names (data/Tables/V12_DIFF.json).
## (v0.23, playtest) "Story": for players who came for the tale — gentler foes, a little less reward
const DIFFS := {
	"story": {"hp": 0.7, "dmg": 0.65, "reward": 0.85},
	"normal": {"hp": 1.0, "dmg": 1.0, "reward": 1.0},
	"hard": {"hp": 1.5, "dmg": 1.3, "reward": 1.25},
	"nightmare": {"hp": 2.2, "dmg": 1.75, "reward": 1.6},
}

func diff() -> String:
	var d := str(settings.get("diff", "normal"))
	return d if DIFFS.has(d) else "normal"

func diff_mul(key: String) -> float:
	return float(DIFFS[diff()][key])

func diff_name(id: String) -> String:
	var fa: Dictionary = table("V12_DIFF")
	return t({"story": "Story", "normal": "Normal", "hard": "Hard", "nightmare": "Nightmare"}.get(id, id), str(fa.get(id, id)))

# ---------------------------------------------------------------- Jamshid the Exile (v0.13): the Warden Core, the Kindling Key, the Forge
## state.brann: none -> core (Warden Core in hand) -> anvil (key given, the Forge door open) -> anvil_done -> ignarok -> ignarok_done -> done
const Story = preload("res://scripts/story.gd")

func brann() -> String:
	return str(state.get("brann", "none"))

func brann_set(st: String) -> void:
	state["brann"] = st
	save_game()
	stats_changed.emit()

## the world moves ahead of the questline now and then (old saves, a boss killed early): catch up
func brann_sync() -> String:
	var st := brann()
	if st == "none" and is_defeated("boss"):
		st = "core"
	if st == "anvil" and is_defeated("anvilward"):
		st = "anvil_done"
	if st == "ignarok" and is_defeated("ignarok"):
		st = "ignarok_done"
	if st != brann():
		state["brann"] = st
	return st

## the Kindling Key opens the Peaks door
func brann_key() -> bool:
	return ["anvil", "anvil_done", "ignarok", "ignarok_done", "done"].has(brann_sync())

## "" when there is nothing to do with the questline right now
func brann_objective() -> String:
	match brann_sync():
		"core":
			return Story.line("o_core")
		"anvil":
			return Story.line("o_anvil")
		"anvil_done", "ignarok_done":
			return Story.line("o_anvil_back")
		"ignarok":
			return Story.line("o_ign")
	return ""

func brann_target() -> Dictionary:
	var g := world_graph()
	match brann_sync():
		"core", "anvil_done", "ignarok_done":
			return {"map": "village", "pos": _v(g.get("village", {}).get("npcs", {}).get("brann", [213, 504])), "kind": "npc"}
		"anvil":
			return {"map": "emberforge", "pos": _v(g.get("emberforge", {}).get("bosses", {}).get("anvilward", [643, 950])), "kind": "boss"}
		"ignarok":
			return {"map": "emberforge", "pos": _v(g.get("emberforge", {}).get("bosses", {}).get("ignarok", [656, 234])), "kind": "boss"}
	return {}

## Jamshid's turn-in: what he says, and (done afterwards) what he gives. Returns the lines, or [] when he has nothing new
func brann_lines() -> Array:
	var ids := []
	match brann_sync():
		"core":
			ids = ["d_core1", "d_core2", "d_core3", "d_core4"]
			if q(2) == "not_started":
				ids.insert(3, "d_core_road")
		"anvil":
			ids = ["d_anvil"]
		"anvil_done":
			ids = ["d_ab1", "d_ab2", "d_ab3"]
		"ignarok":
			ids = ["d_ign"]
		"ignarok_done":
			ids = ["d_ib1", "d_ib2", "d_ib3"]
		"done":
			ids = ["d_done"]
	var out := []
	for id in ids:
		out.append(Story.line(id))
	return out

## the reward for the step just spoken. Returns the toast text ("" when none)
func brann_step() -> String:
	match brann_sync():
		"core":
			brann_set("anvil")
			return Story.line("key_got")
		"anvil_done":
			state["gold"] = int(state.get("gold", 0)) + 350
			forge()["w"] = maxi(forge_level("w"), 1)
			forge()["a"] = maxi(forge_level("a"), 1)
			brann_set("ignarok")
			return Story.line("reward1")
		"ignarok_done":
			forge()["w"] = mini(FORGE_MAX, forge_level("w") + 2)
			forge()["a"] = mini(FORGE_MAX, forge_level("a") + 2)
			state["bonus_talents"] = int(state.get("bonus_talents", 0)) + 3
			brann_set("done")
			return Story.line("reward2")
	return ""

# ---------------------------------------------------------------- the forge (v0.12): Kavian refines what you carry
const FORGE_MAX := 5
const FORGE_ATK := 2.0          # per weapon level
const FORGE_DEF := 1.0          # per armor level

func forge() -> Dictionary:
	var d = state.get("forge", null)
	if typeof(d) != TYPE_DICTIONARY:
		d = {"w": 0, "a": 0}
		state["forge"] = d
	return d

func forge_level(kind: String) -> int:
	return int(forge().get(kind, 0))

## what the next level of "w" (weapon) or "a" (armor) costs; {} at the maximum
func forge_cost(kind: String) -> Dictionary:
	var lv := forge_level(kind) + 1
	if lv > FORGE_MAX:
		return {}
	return {"herb": lv, "essence": (lv + 1) / 2, "obsidian": maxi(0, lv - 3), "gold": 40 * lv}

## "" when the upgrade can be paid, else "max" or what is missing
func forge_block(kind: String) -> String:
	var c := forge_cost(kind)
	if c.is_empty():
		return "max"
	if herbs() < int(c["herb"]):
		return "herb"
	if essence() < int(c["essence"]):
		return "essence"
	if int(state.get("obsidian", 0)) < int(c["obsidian"]):
		return "obsidian"
	if int(state.get("gold", 0)) < int(c["gold"]):
		return "gold"
	return ""

func forge_upgrade(kind: String) -> bool:
	if forge_block(kind) != "":
		return false
	var c := forge_cost(kind)
	state["herbs"] = herbs() - int(c["herb"])
	state["essence"] = essence() - int(c["essence"])
	state["obsidian"] = int(state.get("obsidian", 0)) - int(c["obsidian"])
	state["gold"] = int(state.get("gold", 0)) - int(c["gold"])
	forge()[kind] = forge_level(kind) + 1
	save_game()
	stats_changed.emit()
	return true

func forge_item_name(kind: String) -> String:
	if kind == "w":
		var w: Dictionary = table("WEAPON_TIERS").get(str(int(state.get("weapon", 0))), {})
		return t(str(w.get("name", "Fists")), t_tier_fa(str(w.get("name", "Fists"))))
	var a: Dictionary = table("ARMOR_TIERS").get(str(int(state.get("armor", 0))), {})
	return t(str(a.get("name", "None")), t_tier_fa(str(a.get("name", "None"))))

func t_tier_fa(en: String) -> String:
	return t(en)

# ---------------------------------------------------------------- alchemy (v0.11): herbs, essence, brewing, scrolls
const SCROLL_IDS := ["fire", "ice", "regen", "frost", "haste"]

func herbs() -> int:
	return int(state.get("herbs", 0))

func essence() -> int:
	return int(state.get("essence", 0))

func scrolls() -> Dictionary:
	var d = state.get("scrolls", null)
	if typeof(d) != TYPE_DICTIONARY:
		d = {}
		state["scrolls"] = d
	return d

func scroll_count(id: String) -> int:
	return int(scrolls().get(id, 0))

## the scroll the button casts: the one picked in the Gear tab, or the first one you own
func scroll_sel() -> String:
	var sel := str(state.get("scroll_sel", ""))
	if sel != "" and scroll_count(sel) > 0:
		return sel
	for id in SCROLL_IDS:
		if scroll_count(id) > 0:
			return id
	return ""

func scroll_name(id: String) -> String:
	var r := recipe(id + "_scroll")
	return craft_name(r) if not r.is_empty() else id

func recipes() -> Array:
	return table("RECIPES")

func recipe(id: String) -> Dictionary:
	for r in recipes():
		if str(r["id"]) == id:
			return r
	return {}

func craft_name(r: Dictionary) -> String:
	var f: Array = table("V12_CRAFT").get(str(r["id"]), [])
	return t(str(r["name"]), str(f[0]) if f.size() > 0 else str(r["name"]))

func craft_desc(r: Dictionary) -> String:
	var f: Array = table("V12_CRAFT").get(str(r["id"]), [])
	return t(str(r["desc"]).strip_edges(), str(f[1]) if f.size() > 1 else str(r["desc"]))

func craft_owned(r: Dictionary) -> int:
	var ty := str(r["result"]["type"])
	match ty:
		"potion":
			return int(state.get("potions", 0))
		"mana_potion":
			return int(state.get("mana_potions", 0))
		"greater_potion":
			return int(state.get("greater", 0))
	return scroll_count(ty.trim_suffix("_scroll"))

## "" when the recipe can be brewed, else what is missing: herb, essence or gold
func craft_block(id: String) -> String:
	var r := recipe(id)
	if r.is_empty():
		return "none"
	var c: Dictionary = r["cost"]
	if herbs() < int(c.get("herb", 0)):
		return "herb"
	if essence() < int(c.get("essence", 0)):
		return "essence"
	if int(state.get("gold", 0)) < int(r.get("gold", 0)):
		return "gold"
	return ""

func craft(id: String) -> bool:
	if craft_block(id) != "":
		return false
	var r := recipe(id)
	var c: Dictionary = r["cost"]
	state["herbs"] = herbs() - int(c.get("herb", 0))
	state["essence"] = essence() - int(c.get("essence", 0))
	state["gold"] = int(state.get("gold", 0)) - int(r.get("gold", 0))
	var n := int(r["result"].get("n", 1))
	var ty := str(r["result"]["type"])
	match ty:
		"potion":
			state["potions"] = int(state.get("potions", 0)) + n
		"mana_potion":
			state["mana_potions"] = int(state.get("mana_potions", 0)) + n
		"greater_potion":
			state["greater"] = int(state.get("greater", 0)) + n
		_:
			var sid := ty.trim_suffix("_scroll")
			scrolls()[sid] = scroll_count(sid) + n
	Ach.add("crafts")
	save_game()
	stats_changed.emit()
	return true

## a scroll was read: false when there is none
func spend_scroll(id: String) -> bool:
	if scroll_count(id) <= 0:
		return false
	scrolls()[id] = scroll_count(id) - 1
	save_game()
	stats_changed.emit()
	return true

## swamp and forest creatures sometimes leave a herb behind
func herb_drop(map_key: String) -> bool:
	var chance: float = {"shadowfen": 0.12, "forest": 0.05, "forest_glen": 0.05}.get(map_key, 0.02)
	if randf() < chance:
		state["herbs"] = herbs() + 1
		return true
	return false

# ---------------------------------------------------------------- things lying about the maps (v0.10)
## the hero walked over one: returns the toast text ("" when nothing happened). `key` = "map:index", remembered so it is not found twice
func collect(kind: String, key: String) -> String:
	# The pre-existing "south" state means a completed route task, even in old saves.
	# New south_search saves need a physically recovered, persistently marked item.
	if kind == "glen_supply":
		if glen_stage() != "south_search" or key != "forest_glen:1" or str(state.get("map", "")) != "forest_glen":
			return ""
		var hero = get_tree().get_first_node_in_group("player")
		if hero == null or hero.dead or hero.world == null or hero.world.key != "forest_glen" or hero.global_position.distance_to(Vector2(1140,1203)) >= 26.0:
			return ""
		var old_picked: Array = state.get("picked", []).duplicate()
		if old_picked.has(key):
			return ""
		state["picked"] = old_picked + [key]
		state["glen_stage"] = "south"
		if not try_save_game():
			state["picked"] = old_picked
			state["glen_stage"] = "south_search"
			return ""
		stats_changed.emit()
		return t("Supplies recovered! Carry them to the refuge.", "توشه پیدا شد! آن را به پناهگاه ببر.")
	var picked: Array = state.get("picked", [])
	if picked.has(key):
		return ""
	picked.append(key)
	state["picked"] = picked
	var txt := ""
	match kind:
		"potion":
			state["potions"] = int(state.get("potions", 0)) + 1
			txt = t("+1 Health Potion", "+۱ معجون جان")
		"mana_potion":
			state["mana_potions"] = int(state.get("mana_potions", 0)) + 1
			txt = t("+1 Mana Potion", "+۱ معجون مانا")
		"greater_potion":
			state["greater"] = int(state.get("greater", 0)) + 1
			txt = t("+1 Greater Potion", "+۱ معجون بزرگ")
		"herb":
			state["herbs"] = int(state.get("herbs", 0)) + 1
			txt = t("+1 Bogbloom", "+۱ گلِ مرداب")
		"obsidian":
			state["obsidian"] = int(state.get("obsidian", 0)) + 1
			txt = t("+1 Obsidian shard", "+۱ تکه شَبَه")
		"frost_scroll":
			scrolls()["frost"] = scroll_count("frost") + 1
			txt = t("+1 Scroll: Frost Lance", "+۱ طومار: نیزهٔ سرما")
		"relic":
			Gear.grant(Gear.roll("rare"))
			txt = "-"
		"relic_frost", "relic_essence":
			Gear.grant(Gear.roll("epic"))
			txt = "-"
		"page1", "page2", "page3":
			txt = Ch2.take_page(int(kind.substr(4)))
		"chest":
			var g := int(round(120.0 * gold_mul()))
			state["gold"] = int(state.get("gold", 0)) + g
			Gear.grant(Gear.roll("rare"))
			txt = t("The chest holds %d gold!" % g, "صندوق %s سکه داشت!" % num(g))
		_:
			picked.erase(key)
			return ""
	save_game()
	stats_changed.emit()
	return txt

# ---------------------------------------------------------------- side quest: Thornwood Toll (Sindokht's strongbox, v0.9)
## state.toll = {st: none | active | box | done, how: how the box was won, ledger: has Ashkbus's ledger, truce: a deal was struck}
func toll() -> Dictionary:
	var d = state.get("toll", null)
	if typeof(d) != TYPE_DICTIONARY:
		d = {"st": "none", "how": "", "ledger": false, "truce": false, "fight_started": false}
		state["toll"] = d
	# Readers default a missing combat lock to false without rewriting unknown history.
	return d

func toll_st() -> String:
	return str(toll().get("st", "none"))

func toll_set(st: String, how := "") -> void:
	var d := toll()
	d["st"] = st
	if how != "":
		d["how"] = how
	save_game()
	stats_changed.emit()

## Sindokht's friends' price (-20%) once the quest is done
func friends_price() -> bool:
	return toll_st() == "done"

# ---------------------------------------------------------------- where to go next (quest compass, minimap, world map)
var _graph := {}

## every region's size, exits, villagers and bosses (data/world_graph.json, made from the map files)
func world_graph() -> Dictionary:
	if _graph.is_empty():
		var g = _json(DATA + "world_graph.json")
		_graph = g if typeof(g) == TYPE_DICTIONARY else {}
	return _graph

## the place the current objective points at: {"map", "pos", "kind": "npc" | "boss"} or {} when free to explore
func quest_target() -> Dictionary:
	if str(state.get("map", "")) == "alborz_highland" and rush.is_empty():
		return _highland_target()
	if str(state.get("map", "")) == "shadowfen_reedward" and rush.is_empty():
		return _reedward_target()
	if str(state.get("map", "")) == "zabol_caravanserai" and rush.is_empty():
		return _caravan_target()
	if rush.is_empty() and (optional_shrine(str(state.get("map", ""))) or str(state.get("map", "")) in SHRINE_ORDER):
		return shrine_target()
	if str(state.get("map", "")) == "forest_glen" and rush.is_empty():
		return _glen_target()
	var tt: Dictionary = Tut.target()      # (v0.24) Rostam's yard first, while the training is offered or under way
	if not tt.is_empty():
		return tt
	if not rush.is_empty():
		return {}
	# Chapter IV targets must take priority over legacy chapter reward returns.
	var c4t: Dictionary = Ch4.target()
	if not c4t.is_empty():
		return c4t
	var g := world_graph()
	var elder := {"map": "village", "pos": _v(g.get("village", {}).get("npcs", {}).get("elder", [443, 334])), "kind": "npc"}
	if q(1) == "complete" or q(2) == "complete" or _sorceress_reward_ready():
		return elder            # (v0.24) as the objective: Zal's reward first
	match _chapter3_opening_route():
		"chapter3": return Ch3.target()
		"brann": return brann_target()
		"toll": return _toll_target(g)
	var jamshid_stage := brann_sync()
	if ["core", "anvil_done", "ignarok_done"].has(jamshid_stage) and not _prefer_peaks_king_to_pending_core(jamshid_stage):
		return brann_target()
	if q(1) == "not_started" or q(1) == "complete" or q(2) == "complete" or _sorceress_reward_ready():
		return elder
	if q(1) == "active":
		return _q1_target(g)
	if q(2) == "not_started":
		return elder
	if q(2) == "active":
		return {"map": "peaks", "pos": _v(g.get("peaks", {}).get("bosses", {}).get("boss2", [588, 186])), "kind": "boss"}
	if q(3) == "not_started":
		return elder
	if q(3) == "active":
		return {"map": "shadowfen", "pos": _v(g.get("shadowfen", {}).get("bosses", {}).get("matriarch", [700, 180])), "kind": "boss"}
	var c2t: Dictionary = Ch2.target()
	if not c2t.is_empty():
		return c2t
	var c3t: Dictionary = Ch3.target()
	if not c3t.is_empty() and Ch3.step() != "":
		return c3t
	if brann_objective() != "":
		return brann_target()
	if toll_st() in ["active","box"]:
		return _toll_target(g)
	if not c3t.is_empty():
		return c3t
	return shrine_target()

func _toll_target(g:Dictionary)->Dictionary:
	if toll_st()=="active":
		return {"map":"camp","pos":_v(g.get("camp",{}).get("bosses",{}).get("captain",[600,430])),"kind":"boss"}
	if toll_st()=="box":
		return {"map":"village","pos":_v(g.get("village",{}).get("npcs",{}).get("merchant",[313,214])),"kind":"npc"}
	return {}

static func _v(a) -> Vector2:
	return Vector2(float(a[0]), float(a[1])) if typeof(a) == TYPE_ARRAY and a.size() >= 2 else Vector2.ZERO

## the next region on the shortest walk from `from` to `to` ("" if none)
func next_hop(from: String, to: String) -> String:
	if from == to:
		return to
	var g := world_graph()
	var prev := {from: ""}
	var queue := [from]
	while not queue.is_empty():
		var m: String = queue.pop_front()
		for e in g.get(m, {}).get("exits", []):
			var n := str(e["to"])
			if prev.has(n):
				continue
			prev[n] = m
			if n == to:
				var step := n
				while prev[step] != from:
					step = prev[step]
				return step
			queue.append(n)
	return ""

## where the compass points in `map`: the target itself, or the exit towards it; {} when nowhere
func compass_point(map: String) -> Dictionary:
	var t := quest_target()
	if t.is_empty():
		return {}
	if t["map"] == map:
		var point := {"pos": t["pos"], "kind": t["kind"], "exit": str(t.get("kind", "")) == "exit"}
		if t.has("to"):
			point["to"] = t["to"]
		if bool(t.get("qaren_worker",false)):
			point["qaren_worker"]=true
		return point
	var hop := next_hop(map, str(t["map"]))
	for e in world_graph().get(map, {}).get("exits", []):
		if str(e["to"]) == hop:
			var r: Array = e["r"]
			return {"pos": Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) * 0.5), "kind": "exit", "exit": true, "to": hop}
	return {}

# ---------------------------------------------------------------- shops
func shop_items(vendor: String) -> Array:
	var out := []
	var shop: Dictionary = table("SHOPS").get(vendor, {})
	var owned := int(state.get("weapon" if vendor == "merchant" else "armor", 0))
	for it in shop.get("items", []):
		if it.has("tier"):
			if owned >= int(it["tier"]):
				continue
			if it.has("requires") and owned < int(it["requires"]):
				continue
		out.append(it)
	return out

func buy(vendor: String, it: Dictionary) -> String:
	var price := int(it.get("price", 0))
	if int(state.get("gold", 0)) < price:
		return ""
	if it.has("tier") and int(it["tier"]) != int(state.get("weapon" if vendor == "merchant" else "armor", 0)) + 1:
		return ""
	state["gold"] = int(state["gold"]) - price
	var id := str(it.get("id", ""))
	if id == "hp_potion":
		state["potions"] = int(state.get("potions", 0)) + 1
	elif id == "mp_potion":
		state["mana_potions"] = int(state.get("mana_potions", 0)) + 1
	elif id == "greater_potion":
		state["greater"] = int(state.get("greater", 0)) + 1
	elif it.has("tier"):
		state["weapon" if vendor == "merchant" else "armor"] = int(it["tier"])
	save_game()
	stats_changed.emit()
	return t("Bought %s." % it.get("name", ""), "%s خریدی." % t(str(it.get("name", ""))))

## every item a vendor has, with its state for the shop cards: "buy" (potions), "owned", "next", "locked"
func shop_catalog(vendor: String) -> Array:
	var out := []
	var shop: Dictionary = table("SHOPS").get(vendor, {})
	var owned := int(state.get("weapon" if vendor == "merchant" else "armor", 0))
	for it in shop.get("items", []):
		var st := "buy"
		if it.has("tier"):
			var tier := int(it["tier"])
			if owned >= tier:
				st = "owned"
			elif tier == owned + 1:
				st = "next"
			else:
				st = "locked"
		var e: Dictionary = it.duplicate()
		e["state"] = st
		if vendor == "merchant" and friends_price() and e.has("price"):
			e["price"] = max(1, int(round(float(e["price"]) * 0.8)))
		out.append(e)
	return out

# ---------------------------------------------------------------- saving
## whole-number fields of the saved state (load_game turns JSON's floats back into ints)
const INT_KEYS := ["level", "xp", "xp_next", "gold", "potions", "mana_potions", "greater", "weapon", "armor", "herbs", "essence",
	"obsidian", "elites", "ng"]

const ZABOL_RESPAWN := Vector2(433, 524)

func save_game() -> void:
	try_save_game()

## Existing save shape, with the write result available to a caller that
## must not commit a reward to the profile when the hero checkpoint failed.
func try_save_game() -> bool:
	var written := _store_hero_checkpoint(state, hp, mp)
	if written and _ordinary_reward_save_pending:
		_cancel_ordinary_reward_checkpoint()
	return written

## Ordinary combat earns gold, XP and quest counters immediately, but the
## hero checkpoint keeps its last established map position. Don't save the
## exact combat position (it might be a hazard or an encounter trigger).
func queue_ordinary_reward_checkpoint(world: Node) -> void:
	if _ordinary_reward_save_pending or not _ordinary_reward_checkpoint_allowed(world):
		return
	_ordinary_reward_save_pending = true
	_ordinary_reward_save_generation += 1
	# Delay from the FIRST kill rather than from the latest, so a long combo
	# can't postpone all progress. Save at most once per 0.75 s burst here.
	get_tree().create_timer(ORDINARY_REWARD_SAVE_DELAY, false).timeout.connect(
		_flush_ordinary_reward_checkpoint.bind(_ordinary_reward_save_generation, weakref(world)), CONNECT_ONE_SHOT)

func _ordinary_reward_checkpoint_allowed(world: Node) -> bool:
	if not is_instance_valid(world) or world.is_queued_for_deletion() or not world.is_inside_tree():
		return false
	var practice: Variant = get("practice_stage")
	if bool(get("rehearsal")) or (practice is String and not practice.is_empty()):
		return false
	if hp <= 0.0 or not fight.is_empty() or not rush.is_empty() or world.rush or world.trial != null or world.key == "trial":
		return false
	var hero := get_tree().get_first_node_in_group("player")
	return (is_instance_valid(hero) and not hero.is_queued_for_deletion() and not hero.dead
		and hero.world == world and str(state.get("map", "")) == world.key)

func _cancel_ordinary_reward_checkpoint() -> void:
	_ordinary_reward_save_pending = false
	_ordinary_reward_save_generation += 1

func _flush_ordinary_reward_checkpoint(generation: int, owner: WeakRef) -> void:
	# A successful map/pause/manual save already committed these rewards.
	if not _ordinary_reward_save_pending or generation != _ordinary_reward_save_generation:
		return
	_ordinary_reward_save_pending = false
	var world := owner.get_ref() as Node
	if _ordinary_reward_checkpoint_allowed(world):
		save_game()

func save_trial_defeat() -> void:
	# The Trial is over and has no rematch. Save the ordinary Zabol
	# respawn with earned rewards while leaving the live defeat UI alone.
	var checkpoint := state.merged({"map": "village", "x": ZABOL_RESPAWN.x, "y": ZABOL_RESPAWN.y}, true)
	_store_hero_checkpoint(checkpoint, max_hp(), max_mp())

func _store_hero_checkpoint(saved_state: Dictionary, saved_hp: float, saved_mp: float) -> bool:
	var checkpoint := {"v": 2, "cls": cls, "state": saved_state, "hp": saved_hp, "mp": saved_mp}
	var quest_bridge := get_node_or_null("/root/QuestBridge")
	if quest_bridge != null and quest_bridge.has_method("write_to_game_state"):
			quest_bridge.write_to_game_state(saved_state)
	var written := write_safe(SAVE_PATH, JSON.stringify(checkpoint),
		_is_usable_hero_save, not _new_hero_pending_save)
	# Keep both old files intact until the first new primary is in place.
	# During that write, never rotate the previous hero into the new hero's backup.
	if written and _new_hero_pending_save:
		var backup := SAVE_PATH + ".bak"
		if not FileAccess.file_exists(backup) or DirAccess.remove_absolute(backup) == OK:
			_new_hero_pending_save = false
	Ach.save_if_dirty()
	return written

## (v0.27, engineering: "Android kills the app while the save is written: the file is left empty, Continue starts a new
## game and saves over it") written to a side file first, then put in place; the last good file is kept as .bak
static func write_safe(path: String, text: String, validate_previous := Callable(), rotate_previous := true) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(tmp) != text:
		return false
	if rotate_previous and FileAccess.file_exists(path):
		var previous = _parse_quiet(FileAccess.get_file_as_string(path))
		# Continue may have loaded a good backup despite a malformed primary.
		# Don't replace that backup with a document we couldn't Continue from.
		var usable: bool = validate_previous.call(previous) if validate_previous.is_valid() else typeof(previous) == TYPE_DICTIONARY
		if usable:
			DirAccess.remove_absolute(path + ".bak")
			DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK

## the file's JSON, or its .bak's when the file is damaged
static func read_safe(path: String) -> Variant:
	for p in [path, path + ".bak"]:
		if FileAccess.file_exists(p):
			var d = _parse_quiet(FileAccess.get_file_as_string(p))
			if typeof(d) == TYPE_DICTIONARY:
				return d
	return null

## JSON without an error in the log when the text is broken (a cut save is expected, not an engine error)
static func _parse_quiet(text: String) -> Variant:
	var j := JSON.new()
	return j.data if j.parse(text) == OK else null

static func _is_usable_hero_save(data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("state")) != TYPE_DICTIONARY:
		return false
	var saved_class = data.get("cls", "warrior")
	return typeof(saved_class) == TYPE_STRING and HEROES.has(saved_class)

## Return the newest structurally usable hero save. A parseable but malformed main file must not hide a good backup.
static func read_game_save(path: String) -> Variant:
	for p in [path, path + ".bak"]:
		if not FileAccess.file_exists(p):
			continue
		var d = _parse_quiet(FileAccess.get_file_as_string(p))
		if _is_usable_hero_save(d):
			return d
	return null

func has_save() -> bool:
	return typeof(read_game_save(SAVE_PATH)) == TYPE_DICTIONARY

## Older parley saves could record an accepted deal a moment before recording the truce.
## Restore only an explicit, still-active peaceful agreement; never replay the choice or its reward.
func _recover_toll_truce() -> void:
	var record = state.get("toll")
	if typeof(record) != TYPE_DICTIONARY:
		return
	# Saves without an explicit combat lock cannot distinguish every older history.
	if not is_same(record.get("fight_started"), false) or not is_same(record.get("truce"), false):
		return
	if record.get("st") != "active" or record.get("how", "") not in ["pay", "fame", "oath", "hand", "ledger"]:
		return
	var defeated = state.get("defeated")
	if typeof(defeated) == TYPE_DICTIONARY and not defeated.has("captain"):
		record["truce"] = true

func _set_story_boss_return(quest: int) -> void:
	state["q%d" % quest] = "complete"
	state["gold"] = int(state.get("gold", 0)) + STORY_BOUNTY[quest]

## The old save order could leave defeat written before quest settlement.
## Active is deliberately required; completed or unaccepted quests are untouched.
func _recover_story_boss_return() -> void:
	var defeated = state.get("defeated")
	if typeof(defeated) != TYPE_DICTIONARY:
		return
	for type: String in ["boss2", "matriarch"]:
		var quest: int = BOSS_QUEST[type]
		if q(quest) == "active" and is_same(defeated.get(type), true):
			_set_story_boss_return(quest)

func load_game() -> bool:
	var d = read_game_save(SAVE_PATH)
	if typeof(d) != TYPE_DICTIONARY:
		return false
	_cancel_ordinary_reward_checkpoint()
	_new_hero_pending_save = false
	cls = d.get("cls", "warrior")
	state = SaveSchemaMigrator.migrate(d["state"])
	var quest_bridge := get_node_or_null("/root/QuestBridge")
	if quest_bridge != null and quest_bridge.has_method("read_from_game_state"):
		quest_bridge.read_from_game_state(state)
	_recover_toll_truce()
	# (v0.23) JSON gives every number back as a float: the counts and tiers are whole numbers again (a weapon tier read as
	# "1.0" found no row in WEAPON_TIERS, so after a reload the hero lost his weapon's attack and his armour's defence)
	for k in INT_KEYS:
		if state.has(k) and typeof(state[k]) == TYPE_FLOAT:
			state[k] = int(state[k])
	hp = float(d.get("hp", max_hp()))
	if hp <= 0.0:          # saved while the "You have fallen" panel was open
		hp = max_hp()
	mp = clamp(float(d.get("mp", max_mp())), 0.0, max_mp())
	# a hero saved before v0.6: no talents yet (all his points are free), default spell buttons
	talents()
	slots()
	if not state.has("mana_potions"):
		state["mana_potions"] = 1
	fight = {}
	rush = {}
	Rush.restore_kept()        # (v0.21) a Boss Rush cut short by quitting gives back what it set aside
	Ch2.recover_saved_judgement()
	Ch2.recover_saved_memory()
	_recover_story_boss_return()
	return true

func _load_settings() -> void:
	var defaults := settings.duplicate()
	defaults["lang"] = lang
	var loaded := DivslayerSettingsStore.load_settings(defaults)
	if ConfigFile.new().load(DivslayerSettingsStore.CFG_PATH) != OK and FileAccess.file_exists(SETTINGS_PATH + ".bak"):
		var bak = read_safe(SETTINGS_PATH)
		if typeof(bak) == TYPE_DICTIONARY:
			for k in defaults:
				if bak.has(k):
					var value: Variant = bak[k]
					if typeof(defaults[k]) == TYPE_INT and typeof(value) == TYPE_FLOAT:
						value = int(round(value))
					loaded[k] = value
			DivslayerSettingsStore.save_settings(loaded)
	lang = str(loaded.get("lang", "fa"))
	for k in settings:
		if loaded.has(k):
			settings[k] = loaded[k]
	_apply_settings()

func _save_settings() -> void:
	var d := settings.duplicate()
	d["lang"] = lang
	DivslayerSettingsStore.save_settings(d)
	write_safe(SETTINGS_PATH, JSON.stringify(d))

func set_setting(k: String, v) -> void:
	settings[k] = v
	_apply_settings()
	_save_settings()
	settings_changed.emit()

func _apply_settings() -> void:
	var sfx = get_node_or_null("/root/Sfx")
	if sfx:
		sfx.muted = not bool(settings.get("sound", true))
		sfx.apply_volume()
	var mu = get_node_or_null("/root/Music")
	if mu:
		mu.apply_volume()

func ui_scale() -> float:
	return float(UI_SCALES[clamp(int(settings.get("ui", 1)), 0, 2)])

func cam_zoom() -> float:
	return float(CAM_ZOOMS[clamp(int(settings.get("cam", 1)), 0, 2)])

# ---------------------------------------------------------------- setup
func _setup_font() -> void:
	var base = load("res://assets/fonts/vazir_latin.woff2")
	var ar = load("res://assets/fonts/vazir_arabic.woff2")
	if base is Font and ar is Font:
		var fb: Array[Font] = [ar]
		base.fallbacks = fb
		ThemeDB.fallback_font = base
		ThemeDB.fallback_font_size = 15

func _setup_input() -> void:
	var keys := {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"attack": [KEY_SPACE, KEY_J], "dodge": [KEY_V, KEY_K], "potion": [KEY_Q], "interact": [KEY_E],
		"skill1": [KEY_SHIFT, KEY_1, KEY_L], "skill2": [KEY_X, KEY_2, KEY_I], "ult": [KEY_R, KEY_3, KEY_U], "mana": [KEY_T], "block": [KEY_C, KEY_N], "sneak": [KEY_Z, KEY_CTRL], "scroll": [KEY_B], "shove": [KEY_F, KEY_H],
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in keys[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
