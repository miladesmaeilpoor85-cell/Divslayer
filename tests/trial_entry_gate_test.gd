extends "res://tests/trialtest.gd"
## Staged input/policy regression. No real campaign completion is claimed.
## Main arena combat tests cover actual physical entry after the post-Q1 fixture.

func gate_menu(who: String, allowed: bool, label: String) -> void:
	main._open_arena(who)
	await frames(4)
	var d: Control = main.hud.dialogue
	check(label + "_chooses", d.visible and d.choosing() and d._choice_box.get_child_count() == 2)
	if not d.choosing():
		return
	check(label + "_enter_disabled", bool(d._choice_box.get_child(0).disabled) == (not allowed))
	check(label + "_leave_enabled", not d._choice_box.get_child(1).disabled)
	if not allowed:
		check(label + "_localized_hint", str(d.text_l.text).contains("ارژنگ" if Game.lang == "fa" else "Arzhang"))
	d._block_until = 0
	d._pick(1)
	await frames(3)

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280,576)
	Game.new_game("paladin")
	Game.Tut.skip()
	main.start_world()
	await frames(15)
	Game.state.erase("trial")
	check("fresh_policy_is_locked", not Game.trial_entry_open() and not Game.state.has("trial"))
	Game.lang = "fa"
	await gate_menu("سیاوش", false, "fresh_fa")
	Game.lang = "en"
	await gate_menu("", false, "fresh_gate_en")
	Game.set_q(1,"active")
	check("active_q1_locked",not Game.trial_entry_open())
	Game.set_q(1,"complete")
	check("boss_beaten_but_no_zal_return_locked",not Game.trial_entry_open())
	await gate_menu("Siavash",false,"complete_not_turned_in")
	Game.set_q(1,"done")
	check("zal_turnin_unlocks",Game.trial_entry_open())
	await gate_menu("Siavash",true,"turned_in")
	# A stale allowed menu must not travel after a gate invalidation.
	main._open_arena()
	await frames(3)
	Game.set_q(1,"not_started")
	main._arena_pick(0)
	await frames(110)
	check("stale_choice_rejected",main.world.key=="village")
	main.hud.dialogue._block_until=0
	main.hud.dialogue._pick(1)
	await frames(4)
	main._arena_pick(999)
	await frames(8)
	check("invalid_choice_ignored",main.world.key=="village")
	# Grandfather old genuine/legacy run records independently of Q1.
	Game.state["trial"]={"best":5,"runs":0}
	check("legacy_best_retained",Game.trial_entry_open() and Game.trial()["best"]==5)
	await gate_menu("Siavash",true,"legacy_best")
	Game.state["trial"]={"best":0,"runs":1}
	check("legacy_zero_wave_run_retained",Game.trial_entry_open())
	Game.state.erase("trial")
	Game.state["map"]="trial"
	check("already_inside_can_continue",Game.trial_entry_open())
	Game.state["map"]="village"
	Game.state["ng"]=1
	check("new_game_plus_preserves_unlocked_arena",Game.trial_entry_open())
	Game.state.erase("ng")
	check("fresh_default_not_minted",not Game.trial_entry_open() and not Game.state.has("trial"))
	print("TRIAL_ENTRY_GATE_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
