extends "res://tests/crypt_inscription_handoff_test.gd"
## Real Vale exits/foot movement and contextual screen taps. Stage the
## chapter and remove mobile enemies to isolate the trail's walkthrough.
## Separate disk-backed legacy fixtures retain their original contract.

const OLD := "hom_tracks_old"
const FRESH := "hom_tracks_fresh"
const BANK := "hom_bank_cairn"

func run(m: Node) -> void:
	main = m
	seed(int(OS.get_environment("HOM_TRAIL_SEED")) if OS.has_environment("HOM_TRAIL_SEED") else 31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	for k in ["sound", "music", "shake"]:
		Game.set_setting(k, false)
	Game.set_setting("ui", 1)
	Game.set_setting("fx", 0)
	main.start_world()
	await frames(9)
	for loc in ["fa", "en"]:
		await _trail_route(loc)
	_legacy()
	get_tree().quit(0 if fails.is_empty() else 1)

func _trail_route(loc: String) -> void:
	if main.world.key != "village":
		main._quit_to_title()
		await frames(6)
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
	main.goto_map("sanctum", Vector2(1140, 517))
	await frames(20)
	await _clear_roamers()
	var p: Node = main.player
	p.joy = Vector2.RIGHT
	for i in 100:
		if main.switching or main.world.key == "frostvale":
			break
		await frames(1)
	p.joy = Vector2.ZERO
	await frames(45)
	check("hom_reaches_real_vale_entrance_" + loc, main.world.key == "frostvale", p.global_position)
	if main.world.key != "frostvale":
		return
	if not OS.has_environment("HOM_TRAIL_LIVE"):
		await _clear_roamers()
	else:
		await _tap_pad("sneak")
		check("hom_live_route_uses_the_touch_sneak_" + loc, p.sneaking)
	var start_hp: float = Game.hp
	var old_goal := Game.quest_target()
	check("hom_cannot_inspect_trails_before_accepting_" + loc, not Game.quest_point_available("frostvale", OLD)
		and not Game.quest_point_available("frostvale", FRESH) and not Game.quest_point_available("frostvale", BANK))
	await _walk([Vector2(89, 625), Vector2(148, 658), Vector2(152, 830), Vector2(273, 858)])
	if not await _talk("hesk", loc):
		return
	var initial := " ".join(main.hud.dialogue.lines)
	check("hom_teaches_the_difference_in_both_languages_" + loc,
		Game.t("fresh claws cut the crust", "چنگالِ تازه پوستهٔ برف را می‌شکافد") in initial)
	await finish_dialogue()
	main.hud.shop.close()
	check("hom_offer_unlocks_two_tracks_but_not_the_bank_" + loc, Game.Ch2.wolf_uses_trail()
		and Game.quest_point_available("frostvale", OLD) and Game.quest_point_available("frostvale", FRESH)
		and not Game.quest_point_available("frostvale", BANK) and Game.quest_target() == old_goal,
		[Game.Ch2.hesk(), Game.quest_target(), old_goal])
	if loc == "fa":
		var old_walk := await _walk([Vector2(326, 858), Vector2(328, 704)])
		check("hom_old_track_can_be_read_from_dry_ground_" + loc, old_walk, p.global_position)
		if not await _talk(OLD, loc):
			return
		check("hom_wrong_track_gives_explanation_without_progress_" + loc,
			"ردها کهنه‌اند" in " ".join(main.hud.dialogue.lines) and Game.Ch2.hesk()["wolf_stage"] == "tracks"
			and not Game.quest_point_available("frostvale", BANK))
		await finish_dialogue()
		var retreated := await _walk([Vector2(326, 858), Vector2(426, 863)])
		check("hom_old_track_is_recoverable_without_ice_" + loc, retreated, p.global_position)
	else:
		await _walk([Vector2(328, 861), Vector2(426, 863)])
	var approach := await _walk([Vector2(448, 862)])
	check("hom_fresh_track_has_a_clear_approach_" + loc, approach, p.global_position)
	if not await _talk(FRESH, loc):
		return
	await finish_dialogue()
	check("hom_fresh_tracks_open_only_the_bank_" + loc, Game.load_game() and Game.Ch2.hesk()["wolf_stage"] == "bank"
		and not Game.quest_point_available("frostvale", OLD) and not Game.quest_point_available("frostvale", FRESH)
		and Game.quest_point_available("frostvale", BANK))
	var bank_walk := await _walk([Vector2(440, 899), Vector2(371, 902)])
	check("hom_uses_safe_bank_without_contacts_" + loc, bank_walk, p.global_position)
	if not await _talk(BANK, loc):
		return
	await finish_dialogue()
	check("hom_reaching_the_bank_not_killing_completes_the_fieldwork_" + loc,
		Game.Ch2.hesk()["wolves_st"] == "ready" and int(Game.Ch2.hesk()["wolves"]) == 0
		and Game.Ch2.has_news("hesk") and Game.quest_target() == old_goal)
	var purse: int = int(Game.state["gold"])
	var reward := int(round(250 * Game.gold_mul()))
	var home := await _walk([Vector2(350, 869), Vector2(331, 866)])
	check("hom_can_walk_back_to_report_" + loc, home, [p.global_position, p.dead, Game.hp, p.sneaking])
	if not home or p.dead or not await _talk("hesk", loc):
		return
	if OS.has_environment("HOM_TRAIL_LIVE"):
		check("hom_live_bank_keeps_all_wolves_and_hero_unhurt_" + loc, not p.dead and is_equal_approx(Game.hp, start_hp)
			and get_tree().get_nodes_in_group("enemies").filter(func(en):
				return en.world == main.world and en.type == "frostwolf" and not en.dead).size() == 9,
			[Game.hp, start_hp])
	await finish_dialogue()
	main.hud.shop.close()
	check("hom_reward_survives_reload_without_moving_main_quest_" + loc,
		Game.load_game() and Game.Ch2.hesk()["wolves_st"] == "done"
		and Game.Ch2.hesk()["pages_st"] == "active" and int(Game.state["gold"]) == purse + reward
		and Game.quest_target() == old_goal)
	if not await _talk("hesk", loc):
		return
	await finish_dialogue()
	main.hud.shop.close()
	check("hom_cannot_repeat_the_reward_or_reopen_the_trail_" + loc,
		int(Game.state["gold"]) == purse + reward and not Game.quest_point_available("frostvale", BANK))
	if loc == "en":
		main._quit_to_title()
		await frames(9)
		main._on_start("warrior", true)
		await frames(20)
		check("hom_title_continue_restores_paid_quest_without_trail_nodes",
			main.world.key == "frostvale" and Game.Ch2.hesk()["wolves_st"] == "done"
			and not is_instance_valid(quest_point(BANK)) and int(Game.state["gold"]) == purse + reward)

func _tap_pad(id: String) -> void:
	var pad: Control = main.hud.pad
	var button: Dictionary = pad.buttons().get(id, {})
	if button.is_empty():
		return
	for down in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 4
		ev.position = pad.get_global_transform_with_canvas() * button["pos"]
		ev.pressed = down
		get_viewport().push_input(ev, true)
		await frames(1)

func _clear_roamers() -> void:
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world:
			en.queue_free()
	await frames(14)

func _walk(points: Array) -> bool:
	var p: Node = main.player
	var w: Node = main.world
	var clear := true
	var last_hp: float = Game.hp
	for goal in points:
		for i in 190:
			if main.switching or main.world != w or p.dead:
				p.joy = Vector2.ZERO
				return false
			var delta: Vector2 = goal - p.global_position
			if delta.length() < 5.0:
				break
			p.joy = delta.normalized()
			await frames(1)
			if OS.has_environment("HOM_TRACE") and Game.hp < last_hp:
				var active: Array = []
				for en in get_tree().get_nodes_in_group("enemies"):
					if en.world == w and en.global_position.distance_to(p.global_position) < 225:
						active.append([en.type, en.global_position, en.alert])
				print("HOM_TRACE ", [p.global_position, Game.hp, p.sneaking, active])
				last_hp = Game.hp
			if p.get_slide_collision_count() > 0:
				clear = false
			for danger in w.hazards:
				if danger["rect"].intersects(p.body_rect()):
					clear = false
		p.joy = Vector2.ZERO
		if p.global_position.distance_to(goal) >= 5:
			return false
	await frames(2)
	return clear and not p.dead

func _talk(id: String, loc: String) -> bool:
	var target: Node = main.player.near_npc
	var correct := is_instance_valid(target) and str(target.get_meta("point_id", target.get_meta("id"))) == id
	check("hom_walk_brings_up_the_context_action_%s_%s" % [id, loc], correct,
		[main.player.global_position, target])
	if not correct:
		return false
	var shots := OS.get_environment("HOM_TRAIL_SHOTS")
	if not shots.is_empty() and id != "hesk" and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join(loc + "_" + id + ".png"))
	var tapped := await _tap_talk()
	check("hom_touch_opens_%s_%s" % [id, loc], tapped and main.hud.dialogue.visible)
	return tapped and main.hud.dialogue.visible

func _legacy() -> void:
	var chapter := Game.Ch2.st()
	chapter["hesk"] = {"met": true, "wolves": 6, "wolves_st": "active", "pages": 2, "pages_st": "active"}
	Game.save_game()
	check("legacy_active_count_and_pages_are_not_replaced", Game.load_game() and not Game.Ch2.wolf_uses_trail()
		and Game.Ch2.hesk()["wolves"] == 6 and Game.Ch2.hesk()["pages"] == 2
		and not Game.quest_point_available("frostvale", FRESH))
	Game.Ch2.on_kill("frostwolf")
	Game.Ch2.on_kill("frostwolf")
	check("legacy_wolf_contract_still_finishes_normally", Game.Ch2.hesk()["wolves_st"] == "ready"
		and Game.Ch2.hesk()["wolves"] == 8)
	Game.save_game()
	var purse: int = int(Game.state["gold"])
	var reward := int(round(250 * Game.gold_mul()))
	check("legacy_ready_save_pays_exactly_once", Game.load_game() and Game.Ch2.hesk_done().size() == 1
		and Game.load_game() and Game.Ch2.hesk()["wolves_st"] == "done" and Game.Ch2.hesk_done().is_empty()
		and int(Game.state["gold"]) == purse + reward)
