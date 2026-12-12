extends "res://tests/wyrm_door_route_test.gd"
## Actual guard squad followed by real save/title/new-process Continue.
const REJOIN := "user://alborz_scout_reload_witness.json"

func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Game.has_arg("--consume"):
		await consume()
		return
	seed(OS.get_environment("ALBORZ_SCOUT_SEED").to_int() if OS.has_environment("ALBORZ_SCOUT_SEED") else 31)
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang(OS.get_environment("ALBORZ_SCOUT_LANG") if OS.has_environment("ALBORZ_SCOUT_LANG") else "fa")
	Game.set_setting("fx", 0)
	Game.set_setting("left_hand", Game.lang == "en")
	for option in ["music", "sound", "shake"]:
		Game.set_setting(option, false)
	Game.state["level"] = 20
	Game.state["weapon"] = 6
	Game.state["armor"] = 5
	Game.state["potions"] = 5
	Game.hp = Game.max_hp()
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.state["defeated"] = {"boss": true, "boss2": true, "matriarch": true, "arbiter": true, "glaciertitan": true,
		"ancientwyrm": true, "kondrow": true, "zahhak": true}
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("done")
	Game.Ch4.set_step("pass")
	main.start_world()
	await frames(9)
	main.goto_map("peaks", Vector2(985, 226))
	await clear_roamers()
	await follow("peaks", 330)
	await frames(42)
	var p: Node = main.player
	check("scout_live_enters_from_the_real_peaks_door", main.world.key == "alborz" and Game.Ch4.step() == "rescue",
		[main.world.key, p.global_position])
	if main.world.key != "alborz":
		done()
		return
	var initial := guards()
	check("scout_live_starts_with_three_authored_guards_and_locked_eyrie",
		initial.size() == 3 and not Game.Ch4.guards_cleared(main.world)
		and not Game.Ch4.exit_block("alborz_eyrie").is_empty())
	if Game.has_arg("--summon-probe"):
		var stage_before:= Game.Ch4.step()
		var fake: Node = main.world.spawn_enemy("serpentguard", p.global_position + Vector2(30, 0))
		check("same_type_dynamically_spawned_guard_has_no_authored_id", not fake.has_meta("alborz_guard_id"))
		fake.hurt(99999.0, false, Vector2.ZERO)
		await frames(2)
		check("dynamic_guard_does_not_change_authored_progress", Game.Ch4.step() == stage_before
			and Game.Ch4.st().get("defeated_guards", {}).is_empty()
			and guards().size() == 3 and not Game.Ch4.guards_cleared(main.world))
		done()
		return
	if OS.has_environment("SCOUT_REJOIN_FROM_SHELTER"):
		await verify_scout_shelter_rejoin(p, initial)
		done()
		return
	var route_only := OS.has_environment("SCOUT_ROUTE_ONLY")
	if route_only:
		for en in initial:
			en.queue_free()
		await frames(2)
	var w: Node = main.world
	var wind = w.wind_zones[0]["controller"]
	var stages := {}
	var active_frames := 0
	var max_drift := 0.0
	var arrow: Node2D = w.fx.overlay.get_node("Compass")
	var path: Array[Vector2] = []
	var found := false
	var hunt_remaining := false
	var cooldown := 0.0
	var start_gold := int(Game.state["gold"])
	for i in 2350:
		if Game.has_arg("--partial") and guards().size()==2:
			p.joy=Vector2.ZERO
			var defeated: Dictionary = Game.Ch4.st().get("defeated_guards", {})
			check("partial_kill_records_one_authored_id", defeated.size() == 1
				and int(Game.state.gold) == start_gold + 26)
			if Game.has_arg("--legacy-partial"):
				Game.Ch4.st().erase("defeated_guards")
				await stop_and_save("legacy_partial")
			else:
				await stop_and_save("partial")
			return
		if i % 140 == 0:
			path.append(p.global_position)
		if p.dead:
			break
		var at_scout: bool = is_instance_valid(p.near_npc) and p.near_npc.get_meta("id") == "alborz_scout"
		if at_scout:
			if guards().is_empty():
				found = true
				break
			# The test player must seek a remaining guard rather than follow
			# the rescue arrow in place. The real quest still requires all three.
			hunt_remaining = true
		p.joy = Vector2.from_angle(arrow.rotation)
		var drift: Vector2 = w.wind_drift(p.global_position, false)
		if Rect2(360, 350, 840, 440).has_point(p.global_position):
			stages[wind.phase_name()] = true
			if drift.x > 0.0:
				active_frames += 1
				max_drift = maxf(max_drift, drift.x)
		if not route_only:
			var target: Node = null
			var distance := INF if hunt_remaining else 150.0
			for en in guards():
				var d: float = p.pc().distance_to(en.center())
				if d < distance:
					distance = d
					target = en
			if is_instance_valid(target):
				var to: Vector2 = target.center() - p.pc()
				p.facing = p._dir_name(to)
				p.joy = to.normalized() if distance > 47.0 else Vector2.ZERO
				# Use open ground north of the lower pillar when returning
				# from the scout to a guard that retreated east of it.
				if hunt_remaining and p.global_position.x < 625.0 and target.global_position.x > 619.0:
					p.joy = (Vector2(628.0, 583.0) - p.global_position).normalized()
				if distance < 63.0:
					p.attack()
			if Game.hp < Game.max_hp() * 0.35 and int(Game.state["potions"]) > 0 and cooldown <= 0.0:
				p.drink()
				cooldown = 1.0
			cooldown -= 1.0 / 60.0
		await frames(1)
	p.joy = Vector2.ZERO
	check("scout_live_compass_reaches_scout_alive", found, [p.global_position, path, guards().size(), Game.hp, p.damage_taken])
	check("scout_live_crossing_sees_warning_and_real_drift", stages.has("warning") and stages.has("active")
		and active_frames > 0 and is_equal_approx(max_drift, 44.0), [stages, active_frames, max_drift])
	if not found or route_only:
		done()
		return
	check("scout_live_three_guard_deaths_use_normal_combat", initial.all(func(en): return not is_instance_valid(en) or en.dead)
		and guards().is_empty() and int(Game.state["gold"]) > start_gold and p.damage_taken >= 0.0)

	if Game.has_arg("--rescued"):
		check("actual_scout_rescue_option_opens",await tap_sorush() and main.hud.dialogue.lines.has(Game.Ch4.line("s_free1")))
		await finish_dialogue()
		check("rescue_before_real_title",Game.Ch4.step()=="return" and bool(Game.Ch4.st().get("scout_rescued")))
		# Safe compatibility arm: simulate a legacy document generated
		# before the new flag, with real scout_rescued from dialogue intact.
		Game.Ch4.st().erase("guards_cleared")
		Game.Ch4.st().erase("defeated_guards")
		await stop_and_save("rescued")
	else:
		await stop_and_save("cleared")

func _tap_b(button:Button) -> bool:
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		return false
	var at:=get_tree().root.get_final_transform()*(button.get_global_transform_with_canvas()*(button.size*.5))
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=5
		e.position=at
		e.pressed=down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame
		await get_tree().process_frame
	return true

func stop_and_save(which:String)->void:
	check("real_pause",await _tap_b(main.hud.menu_btn) and main.hud.pause.visible)
	var quit:Button
	if main.hud.pause.visible:
		for option in main.hud.pause.nav.get_children():
			if option is Button and option.text==Game.t("Save & quit","ذخیره و خروج"):
				quit=option
				break
	var quit_worked:=await _tap_b(quit)
	var disk:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
	var saved:Dictionary=disk.state
	check("real_save_and_quit_loads_title",quit_worked and main.menu != null and saved.map=="alborz",[which,saved.x,saved.y,saved.gold])
	var witness:=FileAccess.open(REJOIN,FileAccess.WRITE)
	witness.store_string(JSON.stringify({ "kind": which, "feet": [saved.x, saved.y], "gold": int(saved.gold), "hp": float(disk.hp), "defeated": saved.c4.get("defeated_guards", {})}))
	witness.close()
	done()

func consume()->void:
	get_tree().root.size=Vector2i(1280,576)
	Game.set_lang(OS.get_environment("ALBORZ_SCOUT_LANG"))
	main.show_menu()
	await frames(9)
	var spec:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(REJOIN))
	var feet:=Vector2(spec.feet[0],spec.feet[1])
	var expected_step:="return" if spec.kind=="rescued" else "rescue"
	var clicked:=await _tap_b(main.menu.find_child("Continue",true,false) as Button)
	var p:Node=main.player
	check("actual_continue_preserves_feet_hp_purse_and_stage",clicked and is_instance_valid(p)
		and main.world.key=="alborz" and p.global_position.distance_to(feet)<.015
		and int(Game.state.gold)==int(spec.gold) and Game.Ch4.step()==expected_step and Game.hp==float(spec.hp),[feet,Game.state.gold,Game.hp])
	if not is_instance_valid(p):
		done()
		return
	await frames(9)
	var present:=guards().size()
	var expected: int = 3 if spec.kind == "legacy_partial" else(3 - spec.defeated.size() if spec.kind == "partial" else 0)
	check("saved_pass_respawns_only_remaining_authored_guards", present == expected, [spec.kind, present, expected])
	var ids: Array = guards().map(func(en): return en.get_meta("alborz_guard_id", ""))
	check("saved_id_does_not_respawn_other_same_type_can", ids.all(func(id): return id != "" and not spec.defeated.has(id))
		and ids.size() == ids.duplicate().filter(func(id): return ids.count(id) == 1).size(), [ids, spec.defeated])
	if spec.kind == "partial" and Game.has_arg("--repeat"):
		var purse := int(Game.state.gold)
		# The partial checkpoint can be east of the stone wall. Guide the
		# test player around its north end rather than steering into it.
		# This changes only the fixture's navigation, not the live game.
		var route: Array[Vector2] = []
		if p.global_position.x >= 1026.0:
			route.assign([Vector2(1040, 468), Vector2(1040, 430), Vector2(810, 430)])
		for _i in 850:
			var pack:= guards()
			if pack.size() < present or p.dead:
				break
			var target: Node = pack[0]
			for en in pack:
				if p.pc().distance_to(en.center()) < p.pc().distance_to(target.center()):
					target = en
			var to: Vector2 = target.center() - p.pc()
			p.joy = to.normalized() if to.length() > 47.0 else Vector2.ZERO
			if not route.is_empty() and p.global_position.distance_to(route[0]) < 12.0:
				route.pop_front()
			if not route.is_empty():
				p.joy = (route[0] - p.global_position).normalized()
			p.facing = p._dir_name(to)
			if to.length() < 63.0:
				p.attack()
			await frames(1)
		p.joy = Vector2.ZERO
		check("remaining_guard_kill_credits_reward_once", guards().size() == present - 1
			and int(Game.state.gold) == purse + 26 and Game.Ch4.step() == "rescue",
			[purse, int(Game.state.gold), guards().size(), Game.hp, int(Game.state.level)])
		if guards().size() == present - 1:
			await stop_and_save("partial")
			return
	check("eyrie_still_waits_for_zal",not Game.Ch4.eyrie_open())
	if spec.kind=="cleared":
		check("actual_post_continue_tap_recognizes_clear",await tap_sorush() and main.hud.dialogue.lines.has(Game.Ch4.line("s_free1")))
		await finish_dialogue()
		check("can_finish_rescue_without_rekill_or_gold",Game.Ch4.step()=="return" and int(Game.state.gold)==int(spec.gold))
	done()

## Reproduce the feet positions reached by combat near the central baffle.
## Only the start position is seeded; the live arrow, wind, and walls move the hero.
func verify_scout_shelter_rejoin(p: Node, initial: Array) -> void:
	for en in initial:
		en.queue_free()
	await frames(3)
	var w: Node = main.world
	var arrow: Node2D = w.fx.overlay.get_node("Compass")
	var wind = w.wind_zones[0]["controller"]
	for start in [Vector2(889.08, 571.0), Vector2(945.0, 615.0), Vector2(918.0, 480.0)]:
		p.global_position = start
		p.joy = Vector2.ZERO
		wind.reset()
		await frames(5)
		var contacts := 0
		var reached := false
		for i in 410:
			if is_instance_valid(p.near_npc) and p.near_npc.get_meta("id") == "alborz_scout":
				reached = true
				break
			if p.get_slide_collision_count() > 0:
				contacts += 1
			p.joy = Vector2.from_angle(arrow.rotation)
			await frames(1)
		p.joy = Vector2.ZERO
		check("shelter_rejoins_scout_route_%d_%d" % [start.x, start.y],
			reached and contacts == 0 and not p.dead and Game.Ch4.step() == "rescue",
			[p.global_position, contacts])

func wind_timing(p: Node, wind: WindGust, start: Vector2) -> Vector2:
	# Restart an isolated cycle here, not during the full passage.
	wind.reset()
	p.global_position = start
	p.joy = Vector2.ZERO
	await frames(24)
	var warning: float = p.global_position.x - start.x
	for i in 65:
		if wind.is_active():
			break
		await frames(1)
	var before: float = p.global_position.x
	await frames(30)
	return Vector2(warning, p.global_position.x - before)

func guards() -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(en):
		return en.world == main.world and en.type in Game.Ch4.GUARDS and not en.dead)
