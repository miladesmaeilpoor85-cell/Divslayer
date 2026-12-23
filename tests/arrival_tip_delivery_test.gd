extends "res://tests/forest_glen_route_test.gd"
## Verify the actual HUD notification state, never infer display from the seen flag.
const STOREHOUSE_EN := "Optional: Stone Sluice Storehouse"
const STOREHOUSE_FA := "اختیاری: انبار آب‌بند سنگی"
const GALLERY_EN := "Optional: Hall of the Sealed Light"
const GALLERY_FA := "اختیاری: تالار نور مهرشده"

func message_count(text: String) -> int:
	var notify: Control = main.hud.notify
	var count := 1 if notify.showing_text() == text else 0
	for q in notify.queue:
		if q[0] == text:
			count += 1
	return count

func saved_seen(id: String) -> bool:
	var save = Game.read_game_save(Game.SAVE_PATH)
	return typeof(save) == TYPE_DICTIONARY and bool(save.state.get("v18", {}).get("tips", {}).get(id, false))

func run(m: Node) -> void:
	main = m
	for loc in ["en", "fa"]:
		Game.new_game("warrior")
		Game.Tut.skip()
		Game.set_lang(loc)
		Game.set_setting("sound", false)
		Game.set_setting("music", false)
		Game.set_setting("fx", 0)
		main.start_world()
		await frames(45)
		var storehouse: String = STOREHOUSE_EN if loc == "en" else STOREHOUSE_FA
		var gallery: String = GALLERY_EN if loc == "en" else GALLERY_FA
		check("generic_shrine_tip_reaches_visible_hud_" + loc, not main.hud.notify.showing_text().is_empty() and saved_seen("shrines"))
		main.goto_map("forest", Vector2(1030, 155))
		main.player.invuln = 99999.0
		await frames(45)
		check("fresh_storehouse_tip_is_unseen_" + loc, not saved_seen("storehouse"))
		check("real_forest_exit_reaches_glen_" + loc, await cross_exit(Vector2.RIGHT, "forest_glen"))
		check("storehouse_first_arrival_is_visible_and_saved_once_" + loc,
			main.hud.notify.showing_text() == storehouse and message_count(storehouse) == 1 and saved_seen("storehouse"),
			[main.hud.notify.showing_text(), main.hud.notify.queue, Game.v18().get("tips", {})])
		# Ordinary post-arrival one-time hints still follow the same HUD queue.
		main.world.tip("test_runtime_tip", "runtime delivery", "runtime delivery")
		main.world.tip("test_runtime_tip", "runtime delivery", "runtime delivery")
		check("running_map_tip_still_queues_once_" + loc, message_count("runtime delivery") == 1 or main.hud.notify.text_l.text == "runtime delivery")
		var old_world: Node = main.world
		main.goto_map("forest", Vector2(1030, 155))
		# Force a late signal before the old world's queue_free has executed.
		old_world.tip_shown.emit("STALE_ARRIVAL_TIP")
		await frames(45)
		check("stale_world_tip_is_not_forwarded_" + loc, message_count("STALE_ARRIVAL_TIP") == 0)
		check("real_reentry_still_works_" + loc, await cross_exit(Vector2.RIGHT, "forest_glen"))
		check("storehouse_tip_does_not_repeat_" + loc, message_count(storehouse) == 0 and saved_seen("storehouse"))
		main._quit_to_title()
		await frames(9)
		main._on_start("warrior", true)
		await frames(45)
		check("continue_glen_keeps_seen_without_repeating_" + loc, main.world.key == "forest_glen"
			and message_count(storehouse) == 0 and saved_seen("storehouse"))
		main.goto_map("dungeon", Vector2(400, 730))
		await frames(45)
		check("other_optional_arrival_tip_is_visible_" + loc,
			main.hud.notify.showing_text() == gallery and message_count(gallery) == 1 and saved_seen("crypt_lightgallery"))
		main.goto_map("dungeon", Vector2(400, 730))
		await frames(45)
		check("other_optional_tip_does_not_repeat_" + loc, message_count(gallery) == 0)
		main._quit_to_title()
		await frames(9)
	# Simulate a saved location with no previous arrival hint: Continue should show the first tip.
	Game.new_game("mage")
	Game.Tut.skip()
	Game.set_lang("en")
	Game.state["map"] = "forest_glen"
	Game.state["x"] = 43.0
	Game.state["y"] = 691.0
	Game.save_game()
	main._on_start("mage", true)
	await frames(45)
	check("cold_continue_arrival_shows_unseen_storehouse_tip", main.world.key == "forest_glen"
		and main.hud.notify.showing_text() == STOREHOUSE_EN and saved_seen("storehouse"))
	# Cold continuation into the Crypt has two unseen entrance tips. Verify
	# their authored emission order and actual display, not merely queue size.
	main._quit_to_title()
	await frames(9)
	Game.new_game("mage")
	Game.Tut.skip()
	Game.set_lang("en")
	Game.state["map"] = "dungeon"
	Game.state["x"] = 400.0
	Game.state["y"] = 730.0
	Game.save_game()
	main._on_start("mage", true)
	await frames(45)
	var generic := "Each wild region hides an ancient shrine — look for a pillar of light."
	check("two_cold_arrival_tips_in_emission_order", main.hud.notify.showing_text() == generic
		and message_count(GALLERY_EN) == 1 and saved_seen("shrines") and saved_seen("crypt_lightgallery"))
	var displayed_second := false
	for i in 600:
		if main.hud.notify.showing_text() == GALLERY_EN:
			displayed_second = true
			break
		await frames(1)
	check("second_cold_arrival_tip_really_displayed", displayed_second, [main.hud.notify.showing_text(), main.hud.notify.queue])
	print("ARRIVAL_TIP_RESULT " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
