extends "res://tests/forest_deeds_test.gd"
## Resolve a single contact synchronously so passive regen cannot mask the reward.

func run(m: Node) -> void:
	main = m
	for hero in ["warrior", "mage", "rogue", "paladin"]:
		Game.new_game(hero)
		Game.Tut.skip()
		Game.set_setting("sound", false)
		Game.set_setting("music", false)
		main.start_world()
		await frames(5)
		main.goto_map("forest", START)
		await frames(6)
		for enemy in get_tree().get_nodes_in_group("enemies"):
			enemy.remove_from_group("enemies")
			enemy.queue_free()
		await frames(2)
		exercise(hero, main.player)
		main.world.queue_free()
		main.hud.queue_free()
		main.world = null
		main.player = null
		main.hud = null
		await frames(4)
	print("CLASS_RHYTHM_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func exercise(hero: String, p: Node) -> void:
	p.global_position = START
	p.facing = "right"
	var a := foe(Vector2(22, 0), 500.0)
	var hit := {"facing": "right", "reach": 40.0, "heavy": true}
	Game.state["ult"] = 0.0
	Game.mp = 0.0
	p._resolve_attack_impact(hit)
	check(hero + "_plain_hit", Game.ult() in [5.0, 7.0] and Game.mp == Game.Skills.MP_PER_HIT)
	var b := foe(Vector2(28, -2), 500.0)
	a.apply_status("burn", 2.0)
	b.apply_status("freeze", 2.0)
	a.alert = false
	b.alert = false
	p.sneaking = true
	p.dodge_cd = 0.5
	p.stamina = 35.0
	Game.mp = 0.0
	Game.state["ult"] = 0.0
	hit["sneak_attack"] = true
	p._resolve_attack_impact(hit)
	check(hero + "_two_contacts", p.backstabs == 2)
	check(hero + "_charge", Game.ult() in ([13.0, 15.0] if hero == "warrior" else [9.0, 11.0]), Game.ult())
	check(hero + "_mana", Game.mp == Game.Skills.MP_PER_HIT + (1.0 if hero == "mage" else 0.0))
	check(hero + "_escape", p.stamina == (50.0 if hero == "rogue" else 35.0) and p.dodge_cd == (0.0 if hero == "rogue" else 0.5))
	Game.hp = Game.max_hp() - 2.0
	p.block_start()
	p.block_t = 1.0
	p._guard(3.0)
	check(hero + "_held", Game.hp == Game.max_hp() - 2.0)
	p.block_t = 0.0
	p._guard(3.0)
	check(hero + "_timed", Game.hp == Game.max_hp() - (1.0 if hero == "paladin" else 2.0))
	Game.hp = Game.max_hp()
	p._guard(3.0)
	check(hero + "_cap", Game.hp == Game.max_hp())
