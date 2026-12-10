extends "res://tests/exit_fade_death_test.gd"
## Play through the existing lethal exit-fade fixture, then inspect the
## exact first stamina value from the actual Respawn in Zabol touch.
const Gear = preload("res://scripts/gear.gd")
var equipped_probe := false

func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.Tut.skip()
	for k in ["sound", "music", "shake"]:
		Game.set_setting(k, false)
	Game.set_setting("fx", 0)
	main.start_world()
	await frames(9)
	for loc in ["fa", "en"]:
		Game.set_lang(loc)
		Game.set_setting("left_hand", loc == "en")
		for belt in [false, true]:
			equipped_probe = belt
			await _cross(loc, true)
	print("REVIVE_STAMINA_CHECKS failed=", fails.size())
	get_tree().quit(0 if fails.is_empty() else 1)

func frames(count: int) -> void:
	# The parent fixture waits 44 frames at Shadowfen arrival before it
	# takes the pre-exit save snapshot and begins the real exit walk.
	if count == 44 and equipped_probe and main.world.key == "shadowfen":
		var b: Dictionary = Gear.POOL.filter(func(item): return item["stat"]["key"] == "stamMax")[0]
		Gear.add({"slot": b["slot"], "rarity": b["rarity"], "name": [b["name"], b["fa"]], "stat": b["stat"].duplicate()})
		Game.save_game()
	await super.frames(count)

func _tap(button: Button) -> void:
	var p: Node = main.player
	var expected := 120.0 if equipped_probe else 100.0
	var label := Game.lang + ("_belt" if equipped_probe else "_no_belt")
	var initial := []
	main.hud.death.respawn.connect(func(): initial.append(p.stamina), CONNECT_ONE_SHOT)
	await super._tap(button)
	check("real_respawn_stamina_at_resume_" + label, initial == [expected] and Game.max_stamina() == expected, initial)
