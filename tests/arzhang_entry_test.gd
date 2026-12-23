extends Node
## A freshly unlocked story Arzhang must not start chasing before the player reaches the encounter.
var failed := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail = null) -> void:
	if not ok:
		failed += 1
	print(("PASS " if ok else "FAIL ") + name + " " + str(detail))

func run(main: Node) -> void:
	await frames(5)
	Game.new_game("warrior")
	Game.rehearsal = false
	Game.set_q(1, "active")
	Game.begin_quest_progress("q1", "crypt_inscription")
	Game.v18()["seen"]["boss"] = true
	main.start_world()
	await frames(5)
	main.goto_map("dungeon", Vector2(426, 742))
	main.player.set_physics_process(false)
	main.player.invuln = 999.0
	await frames(5)
	check("story_boss_not_spawned_before_inscription", main.world.ysort.get_node_or_null("Enemy_boss") == null)
	var result: Dictionary = Game.quest_point_interact("dungeon", "crypt_inscription")
	main.world._ensure_q1_boss()
	var boss: Node = main.world.ysort.get_node_or_null("Enemy_boss")
	check("inscription_spawns_the_actual_story_boss", not result.is_empty() and is_instance_valid(boss))
	if not is_instance_valid(boss):
		get_tree().quit(1)
		return
	var initial: Vector2 = boss.global_position
	await frames(180)
	var displacement: float = boss.global_position.distance_to(initial)
	check("unengaged_boss_waits_at_spawn", displacement < 0.1 and not boss.engaged, displacement)
	check("no_early_boss_attack_or_hud", boss.moves.is_empty() and not main.hud.boss_ui.showing(), boss.moves)
	main.player.global_position = initial + Vector2(-220, 0)
	await frames(6)
	check("entering_encounter_activates_existing_fight_and_hud", boss.engaged
		and Game.fight.get("type", "") == "boss" and main.hud.boss_ui.showing())
	# A fresh entry in engagement range can pause the tree before the skin's
	# first physics tick. Neither that frame nor the intro should show two bodies.
	Game.v18()["seen"].erase("boss")
	main.goto_map("dungeon", Vector2(693, 685))
	await frames(12)
	boss = main.world.ysort.get_node_or_null("Enemy_boss")
	var skin: Node = boss.get_node_or_null("Arzhang3D") if is_instance_valid(boss) else null
	var sprite_alpha: float = boss.anim.self_modulate.a if is_instance_valid(boss) else -1.0
	check("arzhang_intro_uses_one_visible_body_before_first_physics",
		main.hud.intro.on and get_tree().paused and is_instance_valid(skin) and skin.visible
			and is_zero_approx(sprite_alpha), [main.hud.intro.on, sprite_alpha])
	if main.hud.intro.on:
		main.hud.intro.finish()
	await ranged_gate(main)
	print("ARZHANG_ENTRY_FAILURES ", failed)
	get_tree().quit(0 if failed == 0 else 1)

## The pre-engagement safety corridor must not let a real ranged Mage
## earn a boss victory while its AI and introductory card remain dormant.
func touch_spell(main: Node) -> void:
	var pad: Control=main.hud.pad
	if not pad.buttons().has("skill1"):
		return
	var point: Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["skill1"]["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=7;ev.position=point;ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(6)

func ranged_gate(main: Node) -> void:
	Game.new_game("mage")
	Game.Tut.skip()
	Game.set_q(1,"active")
	Game.begin_quest_progress("q1","boss_ready")
	main.goto_map("dungeon",Vector2(762,582))
	main.player.revive()
	main.player.set_physics_process(true)
	await frames(40)
	var b: Node=main.world.ysort.get_node_or_null("Enemy_boss")
	var p: Node=main.player
	if not is_instance_valid(b):
		check("mage_corridor_actual_boss_exists",false)
		return
	for other in get_tree().get_nodes_in_group("enemies"):
		if other != b and other.world == main.world:
			other.queue_free()
	await frames(3)
	var hp: float=b.hp
	var casts: int=p.caster.casts
	var hits: int=p.caster.spell_hits
	check("mage_corridor_before_arena",not b.engaged and p.global_position.y<625.0 and b.center().distance_to(p.pc())<300.0)
	# Aim down/east from the exact professional route position. This is
	# ordinary movement and a real native spell touch, not an injected hit.
	p.joy=(b.center()-p.pc()).normalized()
	await frames(2)
	await touch_spell(main)
	p.joy=Vector2.ZERO
	await frames(35)
	check("mage_corridor_real_bolt_cast",p.caster.casts==casts+1)
	check("mage_corridor_cannot_hurt_dormant_arzhang",b.hp==hp and not b.engaged and p.caster.spell_hits==hits and Game.fight.is_empty(),[hp,b.hp,hits,p.caster.spell_hits,p.global_position])
	# Enter the intended arena with movement; the actual cinematic and
	# fight snapshot must start before a damaging attack is possible.
	p.joy=Vector2.DOWN
	for i in 60:
		if b.engaged:break
		await frames(1)
	p.joy=Vector2.ZERO
	check("mage_arena_native_engagement",b.engaged and b.targetable() and Game.fight.get("type","")=="boss" and main.hud.intro.on and b.hp==hp)
	if main.hud.intro.on:main.hud.intro.finish()
	await frames(45)
	casts=p.caster.casts
	await touch_spell(main)
	await frames(35)
	check("mage_arena_valid_ranged_damage",p.caster.casts==casts+1 and b.hp<hp and p.caster.spell_hits>hits,[hp,b.hp,p.caster.spell_hits])
