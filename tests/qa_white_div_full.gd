extends "res://tests/bosstest.gd"
## Single-life post-Shadowfen checkpoint, at the west entrance to the Sanctum.
## Uses built-in Warrior stats, native ice, boss echoes, and the shared cue bot.
## Ordinary roamers are removed to isolate the encounter. No manual damage or revival.
## Run with: godot --headless --fixed-fps 60 --path . -- --test res://tests/qa_white_div_full.gd

const Handoff = preload("res://tests/sanctum_first_shard_test.gd")
var handoff: Node

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	handoff = Handoff.new()
	add_child(handoff)
	handoff.main = main
	Game.new_game("warrior")
	Game.set_lang("fa")
	Game.set_setting("fx", 0)
	for option in ["music", "sound", "shake"]:
		Game.set_setting(option, false)
	main.start_world()
	await frames(9)
	var requested := int(OS.get_environment("WHITE_DIV_SEED"))
	for n: int in ([requested] if requested > 0 else [31, 57, 91]):
		seed(n)
		var data := await play(n)
		print("WHITE_DIV_FULL " + JSON.stringify(data))
		if not data.get("pass", false):
			get_tree().quit(1)
			return
	get_tree().quit()

func play(n: int) -> Dictionary:
	Game.new_game("warrior")
	Game.test_hp = -1.0
	Game.test_atk = -1.0
	Game.state["level"] = SPEC["arbiter"][2]
	Game.state["weapon"] = SPEC["arbiter"][3]
	Game.state["armor"] = SPEC["arbiter"][4]
	Game.state["potions"] = 5
	Game.hp = Game.max_hp()
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true}
	Game.Ch2.set_step("keeper")
	var p: Node = main.player
	p.revive() # new isolated fixture only, never during a fight
	p.refresh_look()
	main.goto_map("sanctum", Vector2(65, 557))
	await frames(3)
	var b: Node
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world:
			if en.type == "arbiter":
				b = en
			else:
				en.queue_free()
	if not is_instance_valid(b):
		return {"seed": n, "reason": "missing boss"}
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	await frames(35)
	for i in 270:
		if is_instance_valid(p.near_npc) or get_tree().paused:
			break
		p.joy = Vector2.from_angle(arrow.rotation)
		await frames(1)
	p.joy = Vector2.ZERO
	if b.engaged or not await handoff.tap_npc("keeper"):
		return {"seed": n, "reason": "handoff blocked", "pos": str(p.global_position), "boss_engaged": b.engaged}
	await handoff.finish_dialogue()
	var quest_started: bool = Game.Ch2.step() == "shards" and Game.Ch2.shards_have() == 0
	var bfx: Node = main.world.bossfx
	var st := {"pt": 0.0, "dodges": 0, "lp": p.global_position, "stuck": 0.0, "side": 0.0, "sv": Vector2.ZERO}
	var t := 0.0
	var intro := false
	var low: float = Game.hp
	var echoes := 0
	var first_echo := -1.0
	var start := {"level": Game.lvl(), "hp": Game.max_hp(), "atk": Game.atk(), "def": Game.defense(), "boss_hp": b.max_hp}
	for i in 60 * 190:
		if p.dead or b.dead:
			break
		if get_tree().paused:
			if main.hud.intro.on:
				intro = true
				main.hud.intro.finish()
			else:
				break
		else:
			t += 1.0 / 60.0
			low = minf(low, Game.hp)
			var live_echoes: int = b.echoes().size()
			echoes = maxi(echoes, live_echoes)
			if live_echoes and first_echo < 0.0:
				first_echo = t
			if i % 6 == 0:
				_bot_step(b, p, bfx, st, t)
		await frames(1)
	p.joy = Vector2.ZERO
	var won: bool = b.dead and not p.dead
	var shard: bool = Game.Ch2.shards_have() == 1 and Game.Ch2.next_shard() == "frost"
	var cleared: bool = b.echoes().is_empty() and not bfx.busy() and bfx.laters.is_empty()
	var phases: Dictionary = b.phase_at.duplicate()
	var phase: int = b.ph
	var boss_left: float = b.hp
	var moves: Dictionary = b.moves.duplicate()
	var damage: Dictionary = bfx.dmg_by.duplicate()
	var final_hp: float = Game.hp
	var checkpoint_ok := false
	var actual_exit := false
	var final_pos: Vector2 = p.global_position
	if won:
		checkpoint_ok = Game.load_game() and Game.is_defeated("arbiter") and Game.Ch2.shards_have() == 1 and Game.quest_target().get("map") == "frostvale"
		await frames(100)
		for i in 650:
			if main.switching or main.world.key != "sanctum" or p.dead:
				break
			p.joy = Vector2.from_angle(arrow.rotation)
			final_pos = p.global_position
			await frames(1)
		p.joy = Vector2.ZERO
		await frames(24)
		actual_exit = main.world.key == "frostvale"

	return {"seed": n, "pass": quest_started and intro and won and phase == 3 and echoes > 0 and shard and cleared and checkpoint_ok and actual_exit,
		"won": won, "alive": not p.dead, "intro": intro, "start": start, "time": snapped(t, 0.01), "lowest_hp": low,
		"hp": final_hp, "boss_left": boss_left, "phases": phases, "moves": moves, "boss_damage_by_move": damage,
		"potions_left": int(Game.state["potions"]), "dodges": st["dodges"], "echo_peak": echoes,
		"echo_at": snapped(first_echo, 0.01), "shard": shard, "effects_cleared": cleared, "reload": checkpoint_ok, "actual_exit": actual_exit, "exit_pos": str(final_pos)}
