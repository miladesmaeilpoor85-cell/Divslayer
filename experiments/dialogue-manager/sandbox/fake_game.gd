extends Node
## Test-only implementation of the small Game API used by this prototype.
## Signatures mirror scripts/game.gd; this is not shipped with Divslayer.

var lang: String = "en"
var _toll: Dictionary = {}
var save_count: int = 0


func _ready() -> void:
	reset_for_test()


func reset_for_test() -> void:
	lang = "en"
	_toll = {
		"st": "none",
		"how": "",
		"ledger": false,
		"truce": false,
		"fight_started": false,
	}
	save_count = 0


func t(en: String, fa: String = "") -> String:
	if lang != "fa":
		return en
	if fa != "":
		return fa
	return en


func toll() -> Dictionary:
	return _toll


func toll_set(st: String, how: String = "") -> void:
	_toll["st"] = st
	if how != "":
		_toll["how"] = how
	save_game()


func save_game() -> void:
	save_count += 1
