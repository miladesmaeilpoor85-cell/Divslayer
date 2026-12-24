extends "res://tests/trial_champion_controls_qa.gd"

const PROBE := "user://trial_reflect_backup_witness.json"
var arm := OS.get_environment("TRIAL_ARM")
var lang := OS.get_environment("TRIAL_LANG")

func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.content_scale_size = Vector2i(640, 360)
	get_tree().root.size = Vector2i(640, 360)
	Game.set_lang(lang)
	Game.set_setting("left_hand", lang == "en")
	Game.set_setting("ui", 1)
	Game.set_setting("fx", 0)
	for name in ["sound", "music", "shake"]:
		Game.set_setting(name, false)
	match OS.get_environment("TRIAL_STAGE"):
		"read", "backup":
			await read_reflect()
		_:
			await write_reflect()
	get_tree().quit(0 if fails.is_empty() else 1)

func write_reflect() -> void:
	seed(90)
	check("isolated_profile", not Game.has_save())
	Game.new_game("warrior")
	Game.Tut.skip()
	# Fixture starts after the Chapter I arena entry milestone.
	Game.set_q(1, "done")
	main.start_world()
	await frames(8)
	var gate: Node2D
	for node in get_tree().get_nodes_in_group("npcs"):
		if str(node.get_meta("id", "")) == "arena":
			gate = node
			break
	check("real_trial_gate", is_instance_valid(gate))
	if not is_instance_valid(gate):
		return
	main.player.global_position = gate.global_position + Vector2(0, 36)
	await frames(8)
	var pad: Control = main.hud.pad
	var action: Dictionary = pad.buttons().get("talk", {})
	if action.is_empty():
		check("arena_talk_contextual", false)
		return
	await _point(pad.get_global_transform_with_canvas() * action["pos"])
	var dialogue: Control = main.hud.dialogue
	check("real_Siavash_choice", dialogue.visible and dialogue.choosing() and main._arena_opts[0]["id"] == "enter")
	if not dialogue.visible or not dialogue.choosing():
		return
	OS.delay_msec(maxi(0, int(dialogue._block_until) - Time.get_ticks_msec() + 1))
	var entered := await _ui_touch(dialogue._choice_box.get_child(0))
	await frames(100)
	check("enters_real_trial", entered and main.world.key == "trial" and main.world.trial.active)
	if main.world.key != "trial":
		return
	var tr: Node = main.world.trial
	var p: Node = main.player
	p.invuln = 99999.0
	for i in 240:
		if tr.wave == 1 and tr.mode == "fighting":
			break
		await frames(1)
	Game.state["xp_next"] = 100000
	for w in range(1,5):
		for e in tr.foes.duplicate():
			e.hp = 1.0
			e.hurt(99999.0,false,Vector2.RIGHT)
		tr.timer = .02
		await frames(8)
		check("actual_earlier_wave_settled_"+str(w), tr.mode == "rest" and tr.cleared == w)
		tr.timer = .02
		await frames(8)
		check("native_next_wave_spawned_"+str(w), tr.mode == "fighting" and tr.wave == w+1)
	var pending: Array = tr.foes.duplicate()
	if pending.is_empty():
		check("real_champion_exists", false)
		return
	var last: Node = pending.pop_back()
	for e in pending:
		e.hp = 1.0
		e.hurt(99999.0,false,Vector2.RIGHT)
	last.hp = 1.0
	last.global_position = p.global_position + Vector2(4,0)
	last.hit_cd = 0.0
	last.dmg = 12.0 # Staged ordinary contact: enough to drop 1 HP, but not a synthetic damage callback.
	p.dash_t = 0.0
	p.invuln = 0.0
	tr.timer = .35
	Game.Gear.eq()["amulet"] = Game.Gear.relic("boss2")
	var xp_foe := int(round(last.xp * Game.xp_mul()))
	var gold_foe := int(round(last.gold * Game.gold_mul()))
	var plan: Dictionary = preload("res://scripts/trial.gd").plan(5)
	var wx := int(round(float(plan.xp) * Game.xp_mul()))
	var wg := int(round(float(plan.gold) * Game.gold_mul()))
	check("prestrike_live_champion_and_authored_amulet", tr.foes.has(last) and not last.elite.is_empty()
		and tr.active and tr.cleared == 4 and Game.Gear.uniq("thorns"), [last.type,last.elite,xp_foe,wg,wx])
	Game.state["xp_next"] = 1000
	var lv_on_foe := arm in ["at_threshold","above_threshold"]
	var gap := xp_foe + (-1 if arm == "above_threshold" else (0 if lv_on_foe else 1))
	Game.state["xp"] = 1000 - gap
	Game.hp = 1.0 if arm != "nonlethal" else 30.0
	Game.mp = 2.0
	var purse := int(Game.state.gold)
	var initial_gear := _gear_count(Game.state)
	var initial_runs := int(Game.trial().runs)
	var initial_level := Game.lvl()
	Game.save_game()
	var primary := FileAccess.get_file_as_bytes(Game.SAVE_PATH)
	var previous_state: Dictionary = Game.read_game_save(Game.SAVE_PATH).state
	var before_step := p.damage_taken as int
	var died := []
	p.died.connect(func(): died.append(true))
	seed(2731)
	# Execute the actual contact method on an authored live champion; thorns,
	# the true enemy defeat signal and all checkpoint writes are unmodified.
	last._contact(p)
	var after_hit := [Game.hp,Game.mp,Game.lvl(),Game.state.gold,Game.trial().duplicate(),_gear_count(Game.state)]
	check("champion_dies_from_native_reflection_and_grants_real_loot", last.dead and p.damage_taken > before_step
		and _gear_count(Game.state) >= initial_gear+1, after_hit)
	if arm == "death":
		check("actual_pending_wave_levels_without_reviving_dead_hero", p.dead and Game.hp == 0.0 and Game.mp == 2.0
			and died.size() == 1 and not tr.active and Game.lvl() == initial_level + 1 and Game.state.xp == wx-1, after_hit)
		var checkpoint: Dictionary = Game.read_game_save(Game.SAVE_PATH)
		check("one_primary_zabol_checkpoint_keeps_both_champion_and_wave_reward",
			checkpoint.state.map == "village" and checkpoint.hp == Game.max_hp() and checkpoint.mp == Game.max_mp()
			and int(checkpoint.state.gold) == purse+gold_foe+wg and int(checkpoint.state.trial.best) == 5
			and int(checkpoint.state.trial.runs) == initial_runs+1 and _gear_count(checkpoint.state) == _gear_count(Game.state)
			and _gear_count(checkpoint.state) >= initial_gear+2)
		var actual_backup := FileAccess.get_file_as_bytes(Game.SAVE_PATH+".bak")
		var raw_backup: Dictionary = Game._parse_quiet(actual_backup.get_string_from_utf8())
		check("backup_is_prestrike_alive_and_not_intermediate_zero_hp", actual_backup == primary,
			[raw_backup.state.map,raw_backup.hp,raw_backup.state.gold,raw_backup.state.trial])
		var final_saved := FileAccess.get_file_as_bytes(Game.SAVE_PATH)
		tr.end_run(true)
		await frames(65)
		check("defeat_panel_and_duplicate_no_write", main.hud.death.visible
			and FileAccess.get_file_as_bytes(Game.SAVE_PATH) == final_saved
			and FileAccess.get_file_as_bytes(Game.SAVE_PATH+".bak") == actual_backup)
		var w := FileAccess.open(PROBE,FileAccess.WRITE)
		w.store_string(JSON.stringify({"primary": _digest(checkpoint.state,checkpoint.hp,checkpoint.mp),
			"previous":_digest(previous_state,1.0,2.0)}))
		w.close()
	else:
		var expected_hp: float = Game.max_hp() if lv_on_foe else 30.0 - (p.damage_taken-before_step)
		check("native_reflect_survival_order_unchanged", not p.dead and died.is_empty() and tr.active and tr.cleared == 4
			and is_equal_approx(Game.hp,expected_hp) and Game.lvl() == initial_level+int(lv_on_foe),after_hit)
		check("ordinary_surviving_drop_autosave_unchanged", FileAccess.get_file_as_bytes(Game.SAVE_PATH)!=primary)
		await frames(35)
		check("living_wave_polls_and_pays_once", tr.active and tr.cleared == 5 and Game.trial().best == 5
			and int(Game.state.gold) == purse+gold_foe+wg and int(Game.trial().runs) == initial_runs)

func _digest(s: Dictionary,h: float,m: float) -> Dictionary:
	return {"map":s.map,"gold":float(s.gold),"xp":float(s.xp),"level":float(s.level),"runs":float(s.trial.runs),"best":float(s.trial.best),
		"gear":float(_gear_count(s)),"hp":h,"mp":m}

func read_reflect() -> void:
	var raw := JSON.parse_string(FileAccess.get_file_as_string(PROBE)) as Dictionary
	check("isolated_witness_came_from_prior_process", not raw.is_empty() and main.player == null)
	if raw.is_empty():
		return
	var w := raw
	var backup := OS.get_environment("TRIAL_STAGE") == "backup"
	var expected: Dictionary = w.previous if backup else w.primary
	if backup:
		var cut := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
		cut.store_string("{")
		cut.close()
	var chosen: Dictionary = Game.read_game_save(Game.SAVE_PATH)
	check("correct_primary_or_fallback_bytes", _digest(chosen.state,chosen.hp,chosen.mp) == expected,
		_digest(chosen.state,chosen.hp,chosen.mp))
	main.show_menu()
	await frames(12)
	var clicked := await _ui_touch(main.menu.find_child("Continue", true, false))
	await frames(12)
	check("actual_fresh_continue_expected_entitlements", clicked and main.menu == null and is_instance_valid(main.player)
		and main.world.key == expected.map and not main.player.dead and _digest(Game.state,expected.hp,expected.mp) == expected,
		[main.world.key, Game.hp, Game.mp, expected])
	check("fresh_continue_preserves_hp_and_mp_not_corrupt_fallback", is_equal_approx(Game.hp,float(expected.hp))
		and Game.mp >= float(expected.mp) and Game.mp <= float(expected.mp) + 0.25, [Game.hp,Game.mp])
