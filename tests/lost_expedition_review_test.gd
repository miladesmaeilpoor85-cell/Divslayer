extends "res://tests/crypt_inscription_handoff_test.gd"
## Walk onto the native pickups, then use Hom's contextual Talk and rendered
## choice controls. Setup stages the chapter and removes ordinary enemies.
## Page pickup, after-reading logic, rewards and saved states are production.

var large_choices := false

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(960, 432) if large_choices else Vector2i(1280, 576)
	Game.new_game("warrior")
	for k in ["sound", "music", "shake"]:
		Game.set_setting(k, false)
	Game.set_setting("ui", 2 if large_choices else 1)
	Game.set_setting("fx", 0)
	main.start_world()
	await frames(9)
	for loc in ["fa", "en"]:
		await _expedition(loc)
	_legacy()
	get_tree().quit(0 if fails.is_empty() else 1)

func _expedition(loc: String) -> void:
	if main.world.key != "village":
		main._quit_to_title()
		await frames(8)
		main._on_start("warrior", false)
		await frames(12)
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_lang(loc)
	Game.set_setting("left_hand", loc == "en")
	for n in [1, 2, 3]:
		Game.state["q%d" % n] = "done"
	Game.state["c2"] = {"step": "shards", "shards": {"judgement": true, "frost": false, "memory": true}}
	main.player.revive()
	main.goto_map("frostvale", Vector2(294, 886))
	await frames(14)
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world:
			en.queue_free()
	await frames(12)
	var C = Game.Ch2
	var objective := Game.quest_target()
	var purse: int = int(Game.state["gold"])
	if loc == "fa":
		check("expedition_accepts_from_homs_context_button_" + loc, await _talk())
		await finish_dialogue()
		main.hud.shop.close()
	var page_count := 0
	for n in [3, 1, 2]:
		var item := _page(n)
		if not is_instance_valid(item):
			check("expedition_native_page_%d_%s" % [n, loc], false)
			return
		var art := item.get_node_or_null("PageArt") as Sprite2D
		var duplicates := 0
		for candidate in get_tree().get_nodes_in_group("pickups"):
			if main.world.ysort.is_ancestor_of(candidate) and candidate.get_meta("kind", "") == "page%d" % n:
				duplicates += 1
		check("expedition_live_page_scene_%d_%s" % [n, loc], item.scene_file_path == "res://scenes/stages/lost_expedition/page%d.tscn" % n
			and item.get_meta("key", "") == "frostvale:%d" % (5 + n) and duplicates == 1
			and art != null and art.texture != null and art.texture.resource_path == "res://assets/art/Items/page.png"
			and item.global_position == [Vector2(327, 183), Vector2(935, 186), Vector2(1240, 991)][n - 1])
		var p: Node = main.player
		var point: Vector2 = item.global_position
		# The original first page abutted a tree collider. Approach from
		# the south to verify the clearer pocket, including on a low march.
		var approach := Vector2.DOWN
		p.global_position = point + approach * 36.0
		p.velocity = Vector2.ZERO
		p.joy = -approach
		for i in 55:
			if main.hud.dialogue.visible:
				break
			await frames(1)
		p.joy = Vector2.ZERO
		page_count += 1
		check("expedition_native_page_%d_%s" % [n, loc], main.hud.dialogue.visible
			and main.hud.dialogue.lines == C.page_lines(n) and C.hesk()["pages"] == page_count,
			[p.global_position, point, C.hesk()])
		var saved_page = Game.read_game_save(Game.SAVE_PATH)
		check("expedition_legacy_page_key_saved_%d_%s" % [n, loc], typeof(saved_page) == TYPE_DICTIONARY
			and "frostvale:%d" % (5 + n) in saved_page.state.get("picked", [])
			and not is_instance_valid(_page(n)))
		if main.hud.dialogue.visible:
			var page_dialogue: Control = main.hud.dialogue
			await frames(2)
			page_dialogue.skip_typing()
			check("pickup_badge_matches_its_page_%d_%s" % [n, loc], has_page_mark(page_dialogue, n))
			await _shot("%s_pickup_%d" % [loc, n])
		await finish_dialogue()
		if page_count < 3:
			check("expedition_cannot_solve_before_all_pages_%d_%s" % [page_count, loc], not C.expedition_solve())
	if loc == "en":
		check("expedition_precontact_pickups_save_without_paying", Game.load_game()
			and C.expedition_uses_review() and C.hesk()["pages"] == 3 and not C.hesk()["met"])
		check("expedition_can_accept_after_collecting", await _talk())
		await finish_dialogue()
		main.hud.shop.close()
	check("expedition_three_pages_unlock_review_not_payment_" + loc,
		C.expedition_review_pending() and int(Game.state["gold"]) == purse
		and Game.quest_target() == objective and C.has_news("hesk"))
	if not await _talk():
		check("expedition_review_uses_context_action_" + loc, false)
		return
	await frames(3)
	var d: Control = main.hud.dialogue
	var review: Node = main.world.get_node_or_null("LostExpeditionReview")
	var review_id: int = review.get_instance_id() if review != null else 0
	check("expedition_live_review_scene_" + loc, review != null
		and review.scene_file_path == "res://scenes/stages/lost_expedition/hom_review.tscn"
		and d.chosen.is_connected(Callable(review, "_pick_review")))
	var frame := get_viewport().get_visible_rect()
	var choices_ok: bool = d.choosing() and d._choice_box.get_child_count() == 5
	var widest := 0.0
	if d.choosing():
		for btn in d._choice_box.get_children():
			if large_choices:
				d._choice_scroll.ensure_control_visible(btn)
				await frames(2)
			choices_ok = choices_ok and frame.encloses(btn.get_global_rect()) \
				and d._choice_scroll.get_global_rect().grow(1.0).encloses(btn.get_global_rect())
			widest = maxf(widest, btn.get_global_rect().size.x)
		d._choice_scroll.scroll_vertical = 0
		await frames(2)
		if large_choices:
			await _scroll_with_wheel(loc, d._choice_scroll)
		else:
			check("normal_layout_does_not_need_scrolling_" + loc, not d._choice_scroll.get_v_scroll_bar().visible)
	check("expedition_all_choices_are_reachable_in_the_viewport_" + loc, choices_ok, [frame, widest])
	check("expedition_choice_does_not_show_an_unusable_advance_arrow_" + loc, not d.arrow.visible)
	check("no_page_marks_in_the_answer_choices_" + loc, not d.page_badge.visible)
	await _shot(loc + "_choice")
	check("expedition_wrong_answer_gives_specific_clue_" + loc, await _click_choice(0)
		and d.lines == [C.line("h_case_road_hint")] and C.expedition_review_pending()
		and int(Game.state["gold"]) == purse)
	await finish_dialogue()
	var reopened_review: Node = main.world.get_node_or_null("LostExpeditionReview")
	check("expedition_review_uses_same_scene_after_wrong_answer_" + loc, reopened_review != null
		and reopened_review.get_instance_id() == review_id)
	check("expedition_treasure_answer_has_its_own_feedback_" + loc, await _click_choice(2)
		and d.lines == [C.line("h_case_treasure_hint")] and C.expedition_review_pending())
	await finish_dialogue()
	check("expedition_reread_presents_original_pages_in_order_" + loc, await _click_choice(3)
		and d.lines == C.page_lines(1) + C.page_lines(2) + C.page_lines(3))
	for n in [1, 2, 3]:
		d.skip_typing()
		check("reread_badge_matches_its_page_%d_%s" % [n, loc], d.idx == n - 1 and has_page_mark(d, n))
		await _shot("%s_reread_%d" % [loc, n])
		if n < 3:
			d._block_until = 0
			d.advance()
			await frames(2)
	await finish_dialogue()
	check("expedition_can_defer_and_revisit_without_losing_pages_" + loc, await _click_choice(4)
		and main.hud.shop.visible and C.hesk()["pages"] == 3 and C.expedition_review_pending()
		and int(Game.state["gold"]) == purse)
	main.hud.shop.close()
	if not await _talk():
		check("expedition_review_reopens_" + loc, false)
		return
	check("expedition_correct_answer_records_a_conclusion_without_paying_" + loc, await _click_choice(1)
		and C.hesk()["pages_st"] == "reconstructed" and int(Game.state["gold"]) == purse
		and d.lines.has(C.line("h_case2")))
	if OS.has_environment("EXPEDITION_SHOTS") and d.visible:
		d.skip_typing()
	await _shot(loc + "_conclusion")
	if loc == "en":
		# Simulate a restart after the answer was saved but before hearing
		# the ending. Use the actual Continue startup path.
		main._quit_to_title()
		await frames(9)
		main._on_start("warrior", true)
		await frames(20)
		check("expedition_continue_retains_solved_but_unpaid_state",
			main.world.key == "frostvale" and C.hesk()["pages_st"] == "reconstructed" and int(Game.state["gold"]) == purse
			and not is_instance_valid(_page(1)) and not is_instance_valid(_page(2)) and not is_instance_valid(_page(3)))
		check("expedition_continue_can_hear_conclusion_again", await _talk()
			and main.hud.dialogue.lines.has(C.line("h_case2")))
	await finish_dialogue()
	main.hud.shop.close()
	var reward := int(round(300 * Game.gold_mul()))
	check("expedition_reward_and_other_contract_survive_reload_" + loc, Game.load_game()
		and C.hesk()["pages_st"] == "done" and C.hesk()["wolves_st"] == "active"
		and C.hesk()["wolves"] == 0 and int(Game.state["gold"]) == purse + reward
		and Game.quest_target() == objective)
	check("expedition_after_payment_hom_has_no_second_review_" + loc, await _talk() and not main.hud.dialogue.choosing())
	await finish_dialogue()
	main.hud.shop.close()
	check("expedition_payment_cannot_repeat_" + loc, int(Game.state["gold"]) == purse + reward)

func has_page_mark(dialogue: Control, n: int) -> bool:
	var badge: TextureRect = dialogue.page_badge
	var atlas := badge.texture as AtlasTexture
	return badge.visible and atlas != null and atlas.atlas.get_size() == Vector2(144, 48) \
		and atlas.region == Rect2((n - 1) * 48, 0, 48, 48) \
		and get_viewport().get_visible_rect().encloses(dialogue.name_tab.get_global_rect())

func _page(n: int) -> Node:
	for p in get_tree().get_nodes_in_group("pickups"):
		if main.world.ysort.is_ancestor_of(p) and p.get_meta("kind", "") == "page%d" % n:
			return p
	return null

func _talk() -> bool:
	main.player.global_position = Vector2(294, 886)
	await frames(4)
	var target: Node = main.player.near_npc
	return is_instance_valid(target) and target.get_meta("id", "") == "hesk" and await _tap_talk() 		and main.hud.dialogue.visible

func _click_choice(index: int) -> bool:
	await frames(4)
	var d: Control = main.hud.dialogue
	if not d.choosing() or d._choice_box.get_child_count() != 5:
		return false
	var button: Button = d._choice_box.get_child(index)
	d._choice_scroll.ensure_control_visible(button)
	await frames(2)
	var position: Vector2 = button.get_global_transform_with_canvas() * (button.size / 2.0)
	d._block_until = 0
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
		event.pressed = pressed
		get_viewport().push_input(event, true)
		await frames(2)
	return true

func _scroll_with_wheel(loc: String, scroll: ScrollContainer) -> void:
	var point := scroll.get_global_transform_with_canvas() * (scroll.size * 0.5)
	for pressed in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_WHEEL_DOWN
		mouse.position = point
		mouse.pressed = pressed
		get_viewport().push_input(mouse, true)
	await frames(3)
	check("wheel_scrolls_large_font_" + loc, scroll.scroll_vertical > 0 and scroll.get_v_scroll_bar().visible)
	await _shot(loc + "_choice_scrolled")
	await get_tree().create_timer(0.4, true).timeout
	scroll.scroll_vertical = 0
	await frames(2)

func _shot(key: String) -> void:
	var dir := OS.get_environment("EXPEDITION_SHOTS")
	if not dir.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join(key + ".png"))

func _legacy() -> void:
	var C = Game.Ch2
	C.st()["hesk"] = {"met": true, "wolves": 6, "wolves_st": "active", "pages": 2, "pages_st": "active"}
	Game.save_game()
	check("expedition_old_partial_save_stays_on_its_original_contract", Game.load_game()
		and C.hesk()["pages"] == 2 and not C.expedition_uses_review())
	C.take_page(3)
	Game.save_game()
	check("expedition_old_ready_save_can_turn_in_without_review", Game.load_game()
		and not C.expedition_review_pending() and C.hesk_lines().has(C.line("h_p1")))
	var purse: int = int(Game.state["gold"])
	check("expedition_old_ready_reward_is_unchanged_and_not_repeated", C.hesk_done().size() == 1
		and Game.load_game() and C.hesk()["pages_st"] == "done" and C.hesk_done().is_empty()
		and int(Game.state["gold"]) == purse + int(round(300 * Game.gold_mul())))
