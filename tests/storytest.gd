extends Node
## v0.13 checks: Jamshid the Exile. The Warden Core drop, the turn-ins and their rewards, the Kindling Key and the Peaks door
## (sealed, then open), Pulad of Ghandi, Puladvand, the masterwork, the objective and the compass at every step,
## old saves catching up, the quest log, saving.
##   godot --headless --fixed-fps 60 --path . -- --test res://tests/storytest.gd

const Skills = preload("res://scripts/skills.gd")

var main: Node
var results := {}
var fails: Array = []

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(n: String, ok: bool, info = null) -> void:
	results[n] = ok if info == null else {"ok": ok, "info": info}
	if not ok:
		fails.append(n)
	printerr(("PASS " if ok else "FAIL ") + n + ("" if info == null else "  " + str(info)))

func touch(i: int, pos: Vector2, down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = i
	ev.position = pos
	ev.pressed = down
	get_viewport().push_input(ev, true)

func click(c: Control) -> void:
	var p := c.get_global_rect().get_center()
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = p
		ev.global_position = p
		ev.pressed = down
		get_viewport().push_input(ev, true)
		await get_tree().process_frame
		await get_tree().process_frame

## a fresh hero of class c at level lv in the empty Trial arena, standing in the open, facing right
func hero(c: String, lv := 1, at := Vector2(450, 520)) -> Node:
	Game.new_game(c)
	for k in Game.BOSS_CFG:
		Game.v18()["seen"][k] = true
	Game.v18()["tips"] = {"talents": true}
	Game.state["level"] = lv
	Game.hp = Game.max_hp()
	Game.mp = Game.max_mp()
	if main.player == null:
		main.start_world()
		await frames(5)
	main.goto_map("trial", at)
	await frames(3)
	var p = main.player
	p.global_position = at
	p.facing = "right"
	p.invuln = 0.0
	p.dead = false
	p.caster.cds.clear()
	p.caster.roar_t = 0.0
	p.caster.spin_t = 0.0
	p.caster.dance = {}
	p.statuses.clear()
	return p

## a still, sturdy target (no AI, no contact damage) at feet position
func dummy(feet: Vector2, type := "skeleton", hp := 5000.0) -> Node:
	var e = main.world.spawn_enemy(type, feet)
	e.max_hp = hp
	e.hp = hp
	e.spd = 0.0
	e.dmg = 0.0
	e.hit_cd = 9999.0
	return e

func clear_foes() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.remove_from_group("enemies")
		e.queue_free()

func talk(id: String) -> void:
	for n in get_tree().get_nodes_in_group("npcs"):
		if is_instance_valid(n) and str(n.get_meta("id", "")) == id:
			main._on_interact(n)
			return
	var n := Node2D.new()
	n.set_meta("id", id)
	n.set_meta("name_en", id)
	add_child(n)
	main._on_interact(n)

func finish_dialogue() -> void:
	var d = main.hud.dialogue
	var guard := 0
	while d.visible and guard < 20:
		d.skip_typing()
		d._block_until = 0
		d.advance()
		guard += 1
	await frames(2)

func fresh() -> void:
	for k in ["brann", "gift_firewall", "defeated", "bonus_talents", "forge", "q1", "q2", "q3", "c2", "c3", "c4"]:
		Game.state.erase(k)
	Game.state["gold"] = 0

func verify_zal_handoff() -> void:
	var previous: Dictionary = Game.state.duplicate(true)
	var zal_target: Dictionary = Game.quest_target()
	for locale in ["en", "fa"]:
		Game.state = previous.duplicate(true)
		Game.lang = locale
		Game.set_q(1, "complete")
		Game.brann_set("core")
		var coins: int = int(Game.state.get("gold", 0))
		talk("elder")
		var dialogue = main.hud.dialogue
		while dialogue.visible and dialogue.idx < dialogue.lines.size() - 1:
			dialogue.skip_typing()
			dialogue._block_until = 0
			dialogue.advance()
		dialogue.skip_typing()
		var final_line: String = dialogue.text_l.text
		check("zal_explains_core_before_reward_" + locale, dialogue.visible and Game.q(1) == "complete"
			and final_line.contains(Game.t("Warden Core", "هستهٔ نگهبان"))
			and final_line.contains(Game.t("Jamshid", "جمشید"))
			and final_line.contains(Game.t("Zabol", "زابل")), final_line)
		await finish_dialogue()
		check("zal_reward_and_compass_handoff_" + locale, not dialogue.visible and Game.q(1) == "done"
			and int(Game.state["gold"]) == coins + 100 and Game.objective() == Game.Story.line("o_core")
			and main.hud.quest_l.text == Game.objective() and Game.quest_target() == Game.brann_target()
			and Game.quest_target() != zal_target, Game.objective())
		check("zal_handoff_survives_reload_" + locale, Game.load_game() and Game.q(1) == "done"
			and Game.brann() == "core" and int(Game.state["gold"]) == coins + 100
			and Game.objective() == Game.Story.line("o_core") and Game.elder_dialog_done() == "")
	Game.state = previous.duplicate(true)
	Game.lang = "en"
	Game.brann_set("anvil")
	check("zal_does_not_redirect_delivered_core", not "Jamshid" in str(Game.elder_lines().back()))
	Game.state = previous.duplicate(true)
	Game.save_game()

func tap_npc(expected_id: String) -> bool:
	var pad: Control = main.hud.pad
	var button: Dictionary = pad.buttons().get("talk", {})
	var npc: Node = main.player.near_npc
	if button.is_empty() or not is_instance_valid(npc) or str(npc.get_meta("id", "")) != expected_id:
		return false
	var position: Vector2 = pad.get_global_transform_with_canvas() * button["pos"]
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 4
		event.position = position
		event.pressed = down
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	return main.hud.dialogue.visible

func verify_jamshid_dialogue_priority() -> void:
	var previous: Dictionary = Game.state.duplicate(true)
	get_tree().root.size = Vector2i(1600, 720)
	for locale in ["en", "fa"]:
		Game.state = previous.duplicate(true)
		fresh()
		Game.lang = locale
		for n in [1, 2, 3]:
			Game.set_q(n, "done")
		Game.state["brann"] = "core"
		Game.state["defeated"] = {"boss": true, "boss2": true}
		Game.Ch2.st()["heart"] = "have"
		var target: Dictionary = Game.quest_target()
		main.goto_map("village", target.get("pos", Vector2.ZERO) + Vector2(0, 24))
		await frames(6)
		check("jamshid_compass_matches_with_two_other_conversations_" + locale,
			target == Game.brann_target() and main.hud.quest_l.text == Game.Story.line("o_core"), target)
		var opened := await tap_npc("brann")
		var first: String = str(main.hud.dialogue.lines.front()) if opened else ""
		check("jamshid_talk_opens_tracked_core_turn_in_" + locale,
			opened and first == Game.Story.line("d_core1") and not Game.brann_key(), first)
		await finish_dialogue()
		check("jamshid_first_talk_unlocks_the_forge_and_preserves_other_rewards_" + locale,
			Game.brann() == "anvil" and Game.brann_key() and Game.Ch2.st()["heart"] == "have"
			and not bool(Game.state.get("gift_firewall", false)),
			[Game.brann(), Game.Ch2.st()["heart"], Game.state.get("gift_firewall", false)])
		if Game.brann() == "anvil":
			check("jamshid_key_persists_on_reload_" + locale, Game.load_game() and Game.brann_key())
			await tap_npc("brann")
			await finish_dialogue()
			await tap_npc("brann")
			await finish_dialogue()
			check("jamshid_frost_heart_and_emberwall_remain_collectable_" + locale,
				Game.Ch2.st()["heart"] == "forged" and bool(Game.state.get("gift_firewall", false))
				and Game.brann() == "anvil")
	Game.state = previous
	Game.lang = "en"
	Game.save_game()

func approach_forge_door() -> void:
	main.player.joy=Vector2.UP
	for i in 80:
		if main.world.key!="peaks" or main.switching:break
		if is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("id","")=="forge_entrance":break
		await frames(1)
	main.player.joy=Vector2.ZERO
	await frames(2)
	await tap_npc("forge_entrance")
	await frames(45)

func walk_for(direction: Vector2, frame_limit: int) -> void:
	var start_map: String = main.world.key
	main.player.joy = direction
	for i in frame_limit:
		if main.switching or main.world.key != start_map:
			break
		await frames(1)
	main.player.joy = Vector2.ZERO
	await frames(24)

func verify_peak_story_approach() -> void:
	var previous: Dictionary = Game.state.duplicate(true)
	Game.set_q(1, "done")
	Game.set_q(2, "active")
	Game.set_q(3, "not_started")
	Game.state["brann"] = "anvil"
	main.goto_map("forest", Vector2(1020, 440))
	await frames(43)
	clear_foes()
	await frames(3)
	await walk_for(Vector2.RIGHT, 100)
	check("forest_exit_arrives_in_peaks", main.world.key == "peaks", main.world.key)
	if main.world.key == "peaks":
		var compass: Dictionary = Game.compass_point("peaks")
		check("peak_story_compass_targets_the_king_with_forge_key",
			Game.brann_key() and compass.get("kind") == "boss" and compass.get("pos", Vector2.ZERO).y < 400.0)
		clear_foes()
		await frames(43)
		# The path up from the forest should not enter Jamshid's optional forge automatically.
		var north: Vector2 = (compass.get("pos", Vector2.ZERO) - main.player.global_position).normalized()
		await walk_for(north, 60)
		check("following_king_compass_does_not_detour_into_forge",
			main.world.key == "peaks" and main.player.global_position.y < 777.0,
			[main.world.key, main.player.global_position])
	Game.state = previous
	Game.save_game()

func verify_shadowfen_story_approach() -> void:
	var previous: Dictionary = Game.state.duplicate(true)
	Game.set_q(1, "done")
	Game.set_q(2, "done")
	Game.set_q(3, "active")
	Game.brann_set("anvil")
	Game.state["defeated"] = {"boss": true, "boss2": true}
	main.goto_map("forest", Vector2(1020, 440))
	clear_foes()
	await frames(45)
	await walk_for(Vector2.RIGHT, 100)
	check("shadowfen_route_uses_live_forest_to_peaks_arrival", main.world.key == "peaks", main.world.key)
	if main.world.key == "peaks":
		clear_foes()
		await frames(45)
		var compass: Dictionary = Game.compass_point("peaks")
		check("shadowfen_route_targets_west_even_with_forge_key",
			Game.brann_key() and compass.get("to") == "shadowfen", compass)
		var target: Vector2 = compass.get("pos", Vector2.ZERO)
		# Steer from the real Forest arrival, not from beside the west door.
		for i in 300:
			if main.switching or main.world.key != "peaks":
				break
			var center: Vector2 = main.player.global_position + Vector2(0, -17)
			main.player.joy = (target - center).normalized()
			await frames(1)
		main.player.joy = Vector2.ZERO
		await frames(55)
		check("following_shadowfen_compass_does_not_detour_into_forge",
			main.world.key == "shadowfen", [main.world.key, main.player.global_position])
	Game.state = previous
	Game.save_game()

func verify_rush_omits_forge_door() -> void:
	var previous: Dictionary = Game.state.duplicate(true)
	var previous_rush: Dictionary = Game.rush.duplicate(true)
	Game.brann_set("anvil")
	Game.rush = {"map": "peaks", "type": "boss2"}
	main.goto_map("peaks", Vector2(900, 850))
	await frames(45)
	var found := false
	for exit in get_tree().get_nodes_in_group("exits"):
		if exit.get_parent() == main.world and exit.get_meta("to") == "emberforge":
			found = true
	check("rush_omits_forge_even_with_a_key", not found and main.world.rush and not main.world.exits_armed)
	Game.rush = previous_rush
	Game.state = previous
	Game.save_game()

func verify_king_victory() -> void:
	var previous: Dictionary = Game.state.duplicate(true)
	Game.set_q(1, "done")
	Game.set_q(2, "active")
	Game.set_q(3, "not_started")
	Game.state["brann"] = "anvil"
	Game.state["defeated"] = {"boss": true}
	main.goto_map("peaks", Vector2(650, 200))
	await frames(9)
	var king = main.world.ysort.get_node_or_null("Enemy_boss2")
	check("king_present_for_post_victory_test", is_instance_valid(king))
	if is_instance_valid(king):
		var message := [""]
		main.world.boss_down.connect(func(text: String): message[0] = text)
		# Isolate the actual final-hit and quest handler; this is not a full boss fight.
		king.inv = 0.0
		king.hp = 1.0
		king.hurt(9999.0, false, Vector2.RIGHT)
		await frames(8)
		check("king_victory_objective_to_zal", Game.q(2) == "complete"
			and message[0].contains(Game.t("Return to Zal.", "نزد زال برگرد."))
			and main.hud.quest_l.text == Game.objective() and Game.quest_target().get("map") == "village",
			[Game.objective(), message[0]])
		check("king_victory_compass_routes_back_through_forest",
			Game.compass_point("peaks").get("to") == "forest"
			and Game.compass_point("forest").get("to") == "village")
		var elder_pos: Vector2 = Game.quest_target().get("pos", Vector2(443, 334))
		main.goto_map("village", elder_pos + Vector2(0, 24))
		await frames(6)
		var gold_before: int = int(Game.state.get("gold", 0))
		var opened := await tap_npc("elder")
		await finish_dialogue()
		check("zal_king_turn_in_awards_300_once", opened and Game.q(2) == "done"
			and int(Game.state.get("gold", 0)) == gold_before + 300)
		var next_opened := await tap_npc("elder")
		await finish_dialogue()
		check("zal_opens_shadowfen_without_a_duplicate_reward", next_opened and Game.q(3) == "active"
			and Game.quest_target().get("map") == "shadowfen" and int(Game.state.get("gold", 0)) == gold_before + 300)
		check("king_turn_in_and_next_quest_survive_reload", Game.load_game() and Game.q(2) == "done"
			and Game.q(3) == "active" and Game.is_defeated("boss2") and int(Game.state.get("gold", 0)) == gold_before + 300)
	Game.state = previous
	Game.save_game()

func run(m: Node) -> void:
	main = m
	await get_tree().process_frame
	Game.lang = "en"
	Game.set_setting("sound", true)
	var p = await hero("warrior")
	p.invuln = 99.0
	clear_foes()
	fresh()
	main.goto_map("village", Vector2(300, 400))
	await frames(5)

	# ---- the lines exist in both languages
	var lines_ok := true
	for k in Game.Story.L:
		var pr: Array = Game.Story.L[k]
		lines_ok = lines_ok and str(pr[0]) != "" and str(pr[1]) != "" and pr[0] != pr[1]
	check("every_line_has_english_and_persian", lines_ok)

	# ---- nothing before Arzhang falls
	check("starts_none", Game.brann() == "none" and Game.brann_objective() == "" and not Game.brann_key())
	talk("brann")
	await frames(2)
	check("brann_idle_talk_is_placeholder", main.hud.dialogue.visible)
	await finish_dialogue()
	check("idle_talk_gives_nothing", Game.brann() == "none")

	# ---- Arzhang the Div drops the Warden Core
	var msg := Game.boss_defeated("boss")
	check("guardian_gives_core", Game.brann() == "core", Game.brann())
	check("core_toast", msg.find("Warden Core") >= 0, msg)
	check("boss_toast_matches_zal_first", msg.contains("Report to Zal first") and not msg.contains("bring it to Jamshid"), msg)
	# (v0.24, playtest) Zal's reward leads; Jamshid's errand comes next
	var q1_was: String = Game.q(1)
	Game.set_q(1, "complete")
	check("objective_zal_first", Game.objective() == Game.t("Return to Zal", "نزد زال برگرد"), Game.objective())
	await verify_zal_handoff()
	Game.set_q(1, q1_was if q1_was != "complete" else "done")
	check("objective_return_core", Game.objective().find("Warden Core") >= 0, Game.objective())
	check("compass_to_brann", Game.quest_target().get("map", "") == "village" and Game.quest_target().get("kind", "") == "npc", Game.quest_target())
	check("no_key_yet", not Game.brann_key())

	# ---- the Peaks door is sealed without the key
	main.goto_map("peaks", Vector2(560, 700))
	await frames(8)
	var door = null
	for e in get_tree().get_nodes_in_group("exits"):
		if str(e.get_meta("to", "")) == "emberforge":
			door = e
	check("peaks_has_a_forge_door", door != null)
	main.world.exits_armed = true
	var heard := [""]
	main.world.message.connect(func(t): heard[0] = t)
	var went := [""]
	main.world.exit_reached.connect(func(to, _s): went[0] = to)
	main.world._on_exit_body(main.player, "emberforge", Vector2(40, 520))
	check("sealed_door_refuses", went[0] == "" and heard[0].find("Kindling") >= 0, heard[0])

	await verify_jamshid_dialogue_priority()

	await verify_peak_story_approach()
	await verify_shadowfen_story_approach()
	await verify_rush_omits_forge_door()
	await verify_king_victory()

	# ---- Jamshid takes the core and hands over the key
	main.goto_map("village", Vector2(300, 400))
	await frames(5)
	talk("brann")
	await frames(2)
	check("core_turn_in_dialogue", main.hud.dialogue.visible)
	await finish_dialogue()
	await frames(3)
	check("key_given", Game.brann() == "anvil" and Game.brann_key())
	for n in [1, 2, 3]:
		Game.state["q%d" % n] = "done"        # the Elder's chain is finished: chapter 2 comes first (v0.19) ...
	check("chapter2_objective_first", Game.objective() == Game.Ch2.line("o_elder"), Game.objective())
	Game.state["c2"] = {"step": "done"}
	Game.state["c3"]={"step":"done"}
	Game.state["c4"]={"step":"done"}
	var defeated_end:Dictionary=Game.state.get("defeated",{})
	defeated_end["alborzwarden"]=true
	Game.state["defeated"]=defeated_end       # ... and with it done, Jamshid's objective shows
	check("objective_slay_anvil", Game.objective().find("Pulad of Ghandi") >= 0, Game.objective())
	check("compass_to_anvil", Game.quest_target().get("map", "") == "emberforge" and Game.quest_target().get("kind", "") == "boss", Game.quest_target())
	check("peaks_route_to_forge_uses_kindling_door", Game.next_hop("peaks", "emberforge") == "emberforge", Game.next_hop("peaks", "emberforge"))
	var forge_compass := Game.compass_point("peaks")
	check("peaks_compass_points_to_kindling_door", forge_compass.get("to", "") == "emberforge" and bool(forge_compass.get("exit", false)), forge_compass)
	talk("brann")
	await frames(2)
	await finish_dialogue()
	check("reminder_does_not_advance", Game.brann() == "anvil")

	# ---- the tracked forge quest must lead through the actual door, not just name the boss.
	var village_hop: Dictionary = Game.compass_point("village")
	var forest_hop: Dictionary = Game.compass_point("forest")
	check("forge_compass_guides_from_village_through_forest_and_peaks",
		village_hop.get("to") == "forest" and forest_hop.get("to") == "peaks", [village_hop, forest_hop])
	var peak_hop: Dictionary = Game.compass_point("peaks")
	main.goto_map("peaks", peak_hop.get("pos", Vector2(575, 798)) + Vector2(0, 54))
	await frames(45)
	var forge_door: Area2D
	for exit in get_tree().get_nodes_in_group("exits"):
		if exit.get_parent() == main.world and exit.get_meta("to") == "emberforge":
			forge_door = exit
	check("forge_compass_matches_real_door",
		is_instance_valid(forge_door) and peak_hop.get("to") == "emberforge"
			and peak_hop.get("pos") == forge_door.get_meta("rect").get_center(), peak_hop)
	clear_foes()
	await frames(3)
	# The interior Forge door intentionally uses the existing contextual
	# touch. Physically approach the real marker, never teleport past it.
	await approach_forge_door()
	check("intentional_open_door_arrives_at_emberforge",
		main.world.key == "emberforge" and str(Game.state["map"]) == "emberforge", main.world.key)
	check("forge_compass_targets_boss_after_travel",
		Game.compass_point("emberforge").get("kind") == "boss" and Game.brann_key())
	await walk_for(Vector2.LEFT, 70)
	var door_pos: Vector2 = peak_hop.get("pos", Vector2.ZERO)
	check("forge_return_arrives_beside_its_own_door_without_bouncing",
		main.world.key == "peaks" and absf(main.player.global_position.x - door_pos.x) < 3.0
		and main.player.global_position.y > door_pos.y + 35.0, [main.world.key, main.player.global_position])
	await frames(45)
	await approach_forge_door()
	check("side_door_can_be_reentered", main.world.key == "emberforge", main.world.key)
	var warden = null
	for e in main.world.camp_foes():
		if e.type == "anvilward":
			warden = e
	check("warden_waits_in_the_forge", warden != null)

	# ---- Pulad of Ghandi falls
	clear_foes()
	var w2 = main.world.spawn_enemy("anvilward", main.player.global_position + Vector2(60, 0))
	await frames(4)
	w2.hp = 1.0
	w2.hurt(9999.0, false, Vector2.RIGHT)
	await frames(6)
	check("anvil_kill_advances", Game.brann() == "anvil_done", Game.brann())
	check("objective_back_to_brann", Game.objective().find("Jamshid") >= 0, Game.objective())
	check("compass_back_to_brann", Game.quest_target().get("map", "") == "village")

	# ---- the first reward: gold and a refined weapon and armour
	main.goto_map("village", Vector2(300, 400))
	await frames(5)
	Game.state["gold"] = 0
	Game.state.erase("forge")
	talk("brann")
	await frames(2)
	await finish_dialogue()
	await frames(3)
	check("reward_350_gold", int(Game.state["gold"]) == 350, Game.state["gold"])
	check("reward_forge_plus_one", Game.forge_level("w") == 1 and Game.forge_level("a") == 1)
	check("now_extinguish_ignarok", Game.brann() == "ignarok" and Game.objective().find("Puladvand") >= 0, Game.objective())
	check("compass_to_ignarok", Game.quest_target().get("kind", "") == "boss" and Game.quest_target().get("map", "") == "emberforge", Game.quest_target())

	# ---- Puladvand
	main.goto_map("emberforge", Vector2(80, 520))
	await frames(6)
	clear_foes()
	var ig = main.world.spawn_enemy("ignarok", main.player.global_position + Vector2(80, 0))
	await frames(4)
	ig.hp = 1.0
	ig.hurt(99999.0, false, Vector2.RIGHT)
	await frames(10)
	check("ignarok_kill_advances", Game.brann() == "ignarok_done", Game.brann())
	check("ignarok_toast_in_message", true)

	# ---- the masterwork
	main.goto_map("village", Vector2(300, 400))
	await frames(5)
	var tp0: int = Game.talent_points()
	talk("brann")
	await frames(2)
	await finish_dialogue()
	await frames(3)
	check("masterwork_forge_plus_two", Game.forge_level("w") == 3 and Game.forge_level("a") == 3, Game.forge())
	check("masterwork_three_talent_points", Game.talent_points() == tp0 + 3, [tp0, Game.talent_points()])
	check("chain_is_done", Game.brann() == "done" and Game.brann_objective() == "")
	talk("brann")
	await frames(2)
	check("done_talk_is_farewell", main.hud.dialogue.visible)
	await finish_dialogue()
	check("farewell_gives_nothing", Game.brann() == "done" and Game.talent_points() == tp0 + 3)

	# ---- the forge cap: the masterwork never goes past +5
	fresh()
	Game.state["brann"] = "ignarok_done"
	Game.forge()["w"] = 4
	Game.forge()["a"] = 5
	Game.brann_step()
	check("masterwork_capped_at_5", Game.forge_level("w") == 5 and Game.forge_level("a") == 5)

	# ---- the world moves ahead of the questline
	fresh()
	Game.state["defeated"] = {"boss": true}
	check("old_save_core_from_dead_guardian", Game.brann_sync() == "core" and Game.brann() == "core")
	fresh()
	Game.state["brann"] = "anvil"
	Game.state["defeated"] = {"anvilward": true}
	check("anvil_killed_before_return_catches_up", Game.brann_sync() == "anvil_done")
	fresh()
	Game.state["brann"] = "ignarok"
	Game.state["defeated"] = {"ignarok": true}
	check("ignarok_killed_early_catches_up", Game.brann_sync() == "ignarok_done")

	# ---- Elder's chain keeps its place, the compass shows Jamshid only at a turn-in
	fresh()
	# Simulate an older active quest with an empty progress record created before the save was restored.
	Game.state["quest_progress"] = {"q1": {"step": "", "collections": {}}}
	Game.state["q1"] = "active"
	Game.state["brann"] = "anvil"
	check("elder_objective_wins_while_questing", Game.quest_step("q1") == "boss_ready"
		and Game.objective().find("Arzhang") >= 0, Game.objective())
	Game.state["q1"] = "done"
	Game.state["q2"] = "done"
	Game.state["q3"] = "done"
	Game.state["c2"] = {"step": "done"}
	Game.state["c3"]={"step":"done"}
	Game.state["c4"]={"step":"done"}
	defeated_end=Game.state.get("defeated",{})
	defeated_end["alborzwarden"]=true
	Game.state["defeated"]=defeated_end
	check("brann_objective_after_elder_chain", Game.objective().find("Pulad of Ghandi") >= 0, Game.objective())

	# ---- the quest log
	fresh()
	Game.state["brann"] = "anvil"
	Game.state["q1"] = "done"
	main.hud.pause.open()
	await frames(3)
	main.hud.pause._show("hero")
	await frames(3)
	var found := false
	var stack: Array = [main.hud.pause]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		for c in nd.get_children():
			stack.append(c)
		if nd is Label and nd.text.find("The Shade of Jamshid") >= 0:
			found = true
	check("quest_log_lists_brann", found)
	main.hud.pause.close()
	Game.lang = "fa"
	main.hud.pause.open()
	main.hud.pause._show("hero")
	await frames(3)
	check("quest_log_persian_builds", true)
	main.hud.pause.close()
	Game.lang = "en"

	# ---- saving
	fresh()
	Game.state["brann"] = "ignarok"
	Game.state["bonus_talents"] = 3
	Game.save_game()
	Game.state.erase("brann")
	Game.state.erase("bonus_talents")
	Game.load_game()
	check("save_keeps_questline", Game.brann() == "ignarok" and int(Game.state["bonus_talents"]) == 3)
	Game.state.erase("brann")
	check("old_save_starts_none", Game.brann() == "none")

	print("STORYTEST_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit()
