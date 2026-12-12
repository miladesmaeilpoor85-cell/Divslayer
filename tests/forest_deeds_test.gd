extends "res://tests/questpointtest.gd"
## Staged forest foes. Use actual impact callbacks and both live clue transitions.
const START := Vector2(560, 500)

func run(m: Node) -> void:
	main = m
	for hero in ["warrior", "mage", "rogue", "paladin"]:
		Game.new_game(hero)
		Game.Tut.skip()
		Game.set_lang("en" if Game.has_arg("--en") else "fa")
		Game.set_setting("sound", false)
		Game.set_setting("music", false)
		Game.elder_lines()
		main.start_world()
		await frames(5)
		main.goto_map("forest", START)
		await frames(6)
		Game.quest_point_interact("forest", "forest_wagon")
		await strike(hero, "first")
		check(hero + "_first", done(1) and not done(2))
		Game.quest_point_interact("forest", "forest_stone")
		check(hero + "_second_not_automatic", Game.q1_crypt_open() and not done(2))
		await strike(hero, "repeat")
		check(hero + "_repeat_basic_is_not_mastery", not done(2))
		await strike(hero, "mastery")
		check(hero + "_mastery", done(1) and done(2))
		main.world.queue_free()
		main.hud.queue_free()
		main.world = null
		main.player = null
		main.hud = null
		await frames(4)
	print("FOREST_DEEDS_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func done(tier: int) -> bool:
	return Game.quest_progress("q1").get("deed_%d" % tier, false)

func foe(offset: Vector2, hp: float) -> Node:
	var e: Node = main.world.spawn_enemy("slime", START + offset)
	e.hp = hp
	e.max_hp = hp
	e.spd = 0.0
	e.dmg = 3.0
	e.hit_cd = 999.0
	e.calm = 5.0
	return e

func strike(hero: String, stage: String) -> void:
	var mastery := stage == "mastery"
	for e in get_tree().get_nodes_in_group("enemies"):
		e.remove_from_group("enemies")
		e.queue_free()
	await frames(3)
	var p: Node = main.player
	p.global_position = START
	p.facing = "right"
	p.invuln = 0.0
	p.atk_cd = 0.0
	var distance := 150 if hero == "mage" and mastery else (20 if hero == "paladin" else 30)
	var target := foe(Vector2(distance, 0), 1.0 if hero == "rogue" and mastery else 500.0)
	var label := hero + "_" + stage + "_impact"
	match hero:
		"warrior":
			var second: Node = foe(Vector2(36, -4), 500.0) if mastery else null
			p.attack(true)
			await frames(35)
			check(label, target.hp < 500.0 and (not mastery or second.hp < 500.0))
		"mage":
			p.caster.hit(target, 6.0, Vector2.RIGHT)
			check(label, target.hp < 500.0)
		"rogue":
			p.sneaking = true
			p.attack()
			await frames(35)
			check(label, not p.sneaking and ((not is_instance_valid(target) or target.dead) if mastery else target.hp < 500.0))
		"paladin":
			var before := int(p.parries if mastery else p.blocks)
			p.block_start()
			p.block_t = 0.0 if mastery else 1.0
			target._contact(p)
			p.block_end()
			check(label, int(p.parries if mastery else p.blocks) == before + 1)
