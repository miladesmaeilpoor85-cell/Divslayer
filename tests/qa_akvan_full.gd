extends "res://tests/bosstest.gd"
## Reproducible, single-life Akvan fight from the west entrance to the Vale.
## The pilot uses Godot movement/attacks and live telegraphs. Native ice and
## Akvan's summons remain; unrelated roaming foes are removed.

func run(m: Node) -> void:
	main = m
	seed(int(OS.get_environment("AKVAN_SEED")) if OS.has_environment("AKVAN_SEED") else 31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang("fa")
	Game.set_setting("fx", 0)
	for option in ["music", "sound", "shake"]:
		Game.set_setting(option, false)
	Game.state["level"] = SPEC["glaciertitan"][2]
	Game.state["weapon"] = SPEC["glaciertitan"][3]
	Game.state["armor"] = SPEC["glaciertitan"][4]
	Game.state["potions"] = 5
	Game.hp = Game.max_hp()
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true, "arbiter": true}
	Game.Ch2.set_step("shards")
	Game.Ch2.take_shard("judgement")
	main.start_world()
	await frames(9)
	main.goto_map("sanctum", Vector2(1020, 520))
	await frames(36)
	var p: Node = main.player
	p.joy = Vector2.RIGHT
	for i in 200:
		if main.switching or main.world.key != "sanctum":
			break
		await frames(1)
	p.joy = Vector2.ZERO
	await frames(40)
	if main.world.key != "frostvale":
		result({"pass": false, "reason": "east exit", "map": main.world.key})
		return
	var b: Node
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world:
			if en.type == "glaciertitan":
				b = en
			else:
				en.queue_free()
	await frames(40)
	if not is_instance_valid(b):
		result({"pass": false, "reason": "Akvan not present"})
		return
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	var ice := 0
	var start_hp: float = Game.hp
	for i in 800:
		if b.engaged or p.dead:
			break
		p.joy = Vector2.from_angle(arrow.rotation)
		if main.world.on_ice(p.body_rect()):
			ice += 1
		await frames(1)
	p.joy = Vector2.ZERO
	if not b.engaged or p.dead or ice != 0 or Game.hp != start_hp:
		result({"pass": false, "reason": "pre-fight", "engaged": b.engaged, "ice": ice, "hp": Game.hp})
		return
	var contact_probe := OS.get_environment("AKVAN_CONTACT") == "1"
	var ordinary: Node
	if OS.get_environment("AKVAN_ORDINARY") == "1":
		ordinary = main.world.spawn_enemy("iceling", Vector2(106, 848))
		ordinary.set_physics_process(false)
	var bfx: Node = main.world.bossfx
	var st := {"pt": 0.0, "dodges": 0, "lp": p.global_position, "stuck": 0.0, "side": 0.0, "sv": Vector2.ZERO}
	var t := 0.0
	var low: float = Game.hp
	var adds_peak := 0
	var start := {"level": Game.lvl(), "hp": Game.max_hp(), "atk": Game.atk(), "def": Game.defense(), "boss_hp": b.max_hp}
	for i in 60 * 190:
		if p.dead or b.dead:
			break
		if get_tree().paused:
			break
		t += 1.0 / 60.0
		low = minf(low, Game.hp)
		adds_peak = maxi(adds_peak, b._alive_minions())
		if i % 6 == 0:
			_bot_step(b, p, bfx, st, t)
		await frames(1)
	p.joy = Vector2.ZERO
	var won: bool = b.dead and not p.dead
	var shard: bool = Game.Ch2.shards_have() == 2 and Game.Ch2.next_shard() == "memory"
	var heart: bool = Game.Ch2.st()["heart"] == "have"
	var cleared: bool = not bfx.busy() and bfx.laters.is_empty()
	var phase: int = b.ph
	var phase_times: Dictionary = b.phase_at.duplicate()
	var moves: Dictionary = b.moves.duplicate()
	var damage: Dictionary = bfx.dmg_by.duplicate()
	var boss_hp: float = b.hp
	var adds_after: int = b._alive_minions()
	var remaining := int(Game.state["potions"])
	var after_damage := 0.0
	var checkpoint_ok := false
	var ordinary_survives: bool = OS.get_environment("AKVAN_ORDINARY") != "1" or (is_instance_valid(ordinary) and not ordinary.dead)
	if won:
		var damage_before: float = p.damage_taken
		if contact_probe and adds_after > 0:
			# Controlled observation after natural victory: stand where a surviving
			# summon can apply ordinary contact damage. Not part of the full-run sample.
			p.invuln = 0.0
			for i in 45:
				if not is_instance_valid(b) or b._alive_minions() == 0:
					break
				p.global_position = b.minions[0].global_position
				await frames(1)
		await frames(100)
		after_damage = p.damage_taken - damage_before
		checkpoint_ok = Game.load_game() and Game.is_defeated("glaciertitan") and Game.Ch2.shards_have() == 2 			and Game.Ch2.next_shard() == "memory" and Game.Ch2.st()["heart"] == "have" 			and Game.quest_target().get("map") == "sanctum"
	result({"pass": won and phase == 2 and shard and heart and cleared and checkpoint_ok and adds_peak > 0 and adds_after == 0 and after_damage == 0.0 and ordinary_survives,
		"won": won, "alive": not p.dead, "start": start, "time": snapped(t, 0.01), "lowest_hp": low, "hp": Game.hp,
		"phases": phase_times, "moves": moves, "boss_left": boss_hp, "damage_by_move": damage, "potions_left": remaining,
		"dodges": st["dodges"], "adds_peak": adds_peak, "adds_after": adds_after, "after_damage": after_damage,
		"shard": shard, "heart": heart, "effects_cleared": cleared, "reload": checkpoint_ok, "ordinary_survives": ordinary_survives})

func result(data: Dictionary) -> void:
	print("AKVAN_FULL " + JSON.stringify(data))
	get_tree().quit(0 if data.get("pass", false) else 1)
