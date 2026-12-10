extends "res://tests/wyrm_door_route_test.gd"
## Seed and reload a completed Chapter IV save, then use the real Sorush choice UI.

func run(m: Node) -> void:
	main = m
	var locale := "fa" if Game.has_arg("--fa") else "en"
	get_tree().root.size = Vector2i(1280,576)
	Game.new_game("warrior")
	Game.set_lang(locale)
	Game.Tut.skip()
	for k in ["music","sound","shake"]:
		Game.set_setting(k,false)
	Game.set_setting("fx",0)
	Game.state["level"] = 20
	Game.state["gold"] = 1095
	Game.state["weapon"] = 4
	Game.state["armor"] = 3
	Game.state["sigils"] = {"vit": 2}
	Game.state["forge"] = {"w": 3, "a": 2}
	Game.state["map"] = "sanctum"
	Game.state["x"] = 600.0
	Game.state["y"] = 535.0
	for q in [1,2,3]:
		Game.set_q(q,"done")
	Game.state["defeated"] = {"boss":true,"boss2":true,"matriarch":true,"ancientwyrm":true,"kondrow":true,"zahhak":true,"alborzwarden":true}
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("done")
	Game.Ch4.st()["scout_rescued"] = true
	Game.Ch4.set_step("done")
	check("old_completed_save_loads_with_chapter_and_gear_before_explicit_ngplus_" + locale, Game.load_game() and Game.Ch4.step() == "done"
		and Game.Ch4.st().get("scout_rescued") == true and Game.sigil("vit") == 2 and Game.forge_level("w") == 3)
	main.start_world()
	await frames(32)
	check("actual_keeper_is_nearby_" + locale, is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("id") == "keeper", main.player.global_position)
	var talk: Dictionary = main.hud.pad.buttons().get("talk",{})
	if talk.is_empty():
		done()
		return
	var xf: Transform2D = main.hud.pad.get_global_transform_with_canvas()
	await at(xf * talk["pos"])
	var dialogue: Control = main.hud.dialogue
	# The offer and explicit confirmation are chosen by primary mouse through the viewport.
	check("real_keeper_offer_shows_new_game_plus_" + locale, dialogue.visible and dialogue.choosing() and dialogue._choice_box.get_child_count() == 3)
	if not dialogue.visible or not dialogue.choosing():
		done()
		return
	await slot(dialogue,1)
	check("real_irreversible_confirmation_is_visible_" + locale, dialogue.visible and dialogue.choosing()
		and dialogue._choice_box.get_child_count() == 2 and Game.ng() == 0)
	await slot(dialogue,0)
	await frames(65)
	check("real_confirm_restarts_in_zabol_retaining_equipment_" + locale, Game.ng() == 1 and main.world.key == "village" and Game.q(1) == "not_started"
		and Game.state["gold"] == 1095 and Game.state["weapon"] == 4 and Game.state["armor"] == 3
		and Game.sigil("vit") == 2 and Game.forge_level("w") == 3 and Game.lvl() == 20)
	var saved = Game.read_game_save(Game.SAVE_PATH)
	var previous_c4: Dictionary = saved["state"].get("c4",{}) if typeof(saved) == TYPE_DICTIONARY else {}
	check("new_game_plus_save_does_not_keep_completed_chapter_four_" + locale,
		not bool(previous_c4.get("scout_rescued",false)) and str(previous_c4.get("step","")) == "", previous_c4)
	check("fresh_new_campaign_save_reloads_without_any_lost_gear_" + locale, Game.load_game() and Game.ng() == 1 and Game.sigil("vit") == 2
		and Game.state["armor"] == 3 and Game.state["weapon"] == 4 and Game.state["gold"] == 1095 and Game.forge_level("w") == 3)
	check("fresh_replay_keeps_new_chapter_closed_before_chapter_three_" + locale, not Game.Ch4.path_open() and not Game.Ch4.open())
	# Scope: fixture simulates re-clearing Chapter III to inspect the specific persisted late-game effect.
	Game.Ch3.set_step("done")
	check("replay_chapter_four_starts_with_zal_not_old_eyrie_" + locale,
		Game.Ch4.step() == "" and Game.Ch4.target().get("map","") == "village" and not Game.Ch4.eyrie_open(),
		[Game.Ch4.step(),Game.Ch4.target(),Game.Ch4.exit_block("alborz"),Game.Ch4.exit_block("alborz_eyrie")])
	# Place the hero near the known pass entrance, then walk through actual exits without any Zal/scout interactions.
	# Legacy control: a correct campaign re-entry must reject the first door before the new Zal briefing.
	main.player.invuln = 99999.0
	main.goto_map("peaks", Vector2(990,85))
	await clear_roamers()
	var blocked := await walk_to_exit(Vector2.UP)
	check("new_campaign_does_not_pass_real_peaks_gate_before_zal_" + locale, main.world.key == "peaks" and blocked > 0,
		[main.world.key, Game.Ch4.step(), Game.Ch4.st().get("scout_rescued"), blocked])
	# Second independent closed gate, even if a fixture places the hero inside the pass.
	main.goto_map("alborz", Vector2(1343,532))
	await frames(45)
	blocked = await walk_to_exit(Vector2.RIGHT)
	check("new_campaign_has_no_access_to_real_eyrie_gate_before_scout_" + locale, main.world.key == "alborz" and blocked > 0,
		[main.world.key, Game.Ch4.step(), Game.Ch4.st().get("scout_rescued"), blocked])
	done()

func walk_to_exit(direction: Vector2) -> int:
	var blocked := [0]
	var key: String = main.world.key
	main.world.message.connect(func(_copy: String): blocked[0] += 1)
	for i in 200:
		if blocked[0] > 0 or main.world.key != key or main.switching:
			break
		main.player.joy = direction
		await frames(1)
	main.player.joy = Vector2.ZERO
	await frames(44)
	return blocked[0]

func slot(d: Control, i: int) -> void:
	if not d.visible or not d.choosing() or d._choice_box.get_child_count() <= i:
		return
	var b: Button = d._choice_box.get_child(i)
	d._choice_scroll.ensure_control_visible(b)
	await frames(3)
	OS.delay_msec(maxi(0, int(d._block_until) - Time.get_ticks_msec() + 1))
	var p: Vector2 = b.get_global_transform_with_canvas() * (b.size * .5)
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = p
		click.global_position = p
		click.pressed = down
		get_viewport().push_input(click,true)
		await frames(3)

func at(pos: Vector2) -> void:
	for down in [true,false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 9
		ev.position = pos
		ev.pressed = down
		get_viewport().push_input(ev,true)
		await frames(3)
