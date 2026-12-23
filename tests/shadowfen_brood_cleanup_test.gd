extends Node
## Trigger the native eggs and hatch, then resolve the real story death signal.

const Fixture = preload("res://tests/bosstest.gd")
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + name + " " + str(detail))

func living(nodes: Array) -> Array:
	return nodes.filter(func(n): return is_instance_valid(n) and not n.dead and n.is_in_group("enemies"))


func exact_shadowfen_hazards(world: Node) -> bool:
	var original: Array[Rect2] = [Rect2(200,200,120,70), Rect2(520,220,120,70), Rect2(780,200,120,70), Rect2(280,560,140,80), Rect2(540,540,120,80), Rect2(820,600,140,80), Rect2(200,860,160,80), Rect2(480,880,160,80), Rect2(800,880,160,80)]
	var extension: Array[Rect2] = [Rect2(120,1510,100,85), Rect2(500,1580,130,75), Rect2(1080,1520,90,90), Rect2(650,1840,100,80)]
	var actual: Array[Rect2] = []
	for h: Dictionary in world.hazards:
		if str(h.get("type", "")) != "poison":
			return false
		actual.append(h["rect"])
	return actual == original + extension

func run(main: Node) -> void:
	await frames(2)
	Game.new_game("warrior")
	main.start_world()
	await frames(5)
	var f := Fixture.new()
	add_child(f)
	f.main = main
	var boss: Node = await f.arena("matriarch", true, false)
	if not is_instance_valid(boss):
		check("native_story_boss_spawned", false)
		get_tree().quit(1)
		return
	var world: Node = main.world
	var p: Node = main.player
	boss.global_position = Vector2(704, 150)
	p.global_position = Vector2(786, 143)
	f.hold(boss)
	await frames(5)
	# Keep one ordinary marsh mosquito, the same enemy type as the hatchlings,
	# far enough away that it cannot affect this measured sequence.
	var resident: Node = world.spawn_enemy("mosquito", Vector2(1010, 765))
	boss.busy = 0.0
	boss.gcd = 0.0
	boss.cd = {"dive": 30.0, "eggs": 0.0}
	var delta: Vector2 = p.pc() - boss.center()
	boss._ai_matriarch(1.0 / 60.0, delta.length(), delta)
	f.hold(boss)
	var eggs := []
	for e in get_tree().get_nodes_in_group("arena"):
		if e.world == world and e.type == "bogegg" and e.owner_boss == boss:
			eggs.append(e)
	check("boss_lays_eggs_via_its_own_ai", eggs.size() == 3, eggs.size())
	if eggs.is_empty():
		get_tree().quit(1)
		return
	# Advance one egg to the end of its timer; its normal physics callback
	# hatches it. Leave the other eggs unhatched to exercise both cases.
	eggs[0].hatch = 0.01
	await frames(3)
	var brood := []
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world == world and e.type == "mosquito" and e != resident and not e.dead:
			brood.append(e)
	check("the_live_egg_hatches_two_native_minions", brood.size() == 2, brood.size())
	var probe := Vector2(787, 141)
	p.global_position = probe
	for e in brood:
		e.global_position = probe + Vector2(0, -3)
	p.invuln = 0.0
	Game.hp = Game.max_hp()
	var damage_before: int = p.damage_taken
	boss.hp = 1.0
	boss.inv = 0.0
	boss.hurt(9999.0, false, Vector2.RIGHT)
	var purse := int(Game.state.get("gold", 0))
	var xp := int(Game.state.get("xp", 0))
	await frames(2)
	check("victory_closes_the_story_objective_and_retires_unhatched_eggs",
		Game.q(3) == "complete" and Game.is_defeated("matriarch") and world.count_arena("bogegg") == 0)
	await frames(90)
	check("hatched_brood_retires_without_post_victory_damage", living(brood).is_empty() and p.damage_taken == damage_before,
		[living(brood).size(), p.damage_taken - damage_before])
	check("dismissal_does_not_award_extra_gold_or_xp", int(Game.state.get("gold", 0)) == purse
		and int(Game.state.get("xp", 0)) == xp)
	check("ordinary_mosquito_and_world_hazards_remain", is_instance_valid(resident) and not resident.dead
		and resident.is_in_group("enemies") and exact_shadowfen_hazards(world))
	get_tree().quit(1 if failures else 0)
