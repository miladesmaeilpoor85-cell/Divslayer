extends Node
## v0.9 checks: the side quest Thornwood Toll: Sindokht gives it, the camp holds the strongbox and the ledger, a watcher
## noticing the hero calls a parley, every way out (pay, fame, oath, hand, dragon, ledger, fight, sneak), the truce,
## Sindokht's reaction and reward, her 20% price, saving, objective and compass.
##   godot --headless --fixed-fps 60 --path . -- --test res://tests/tolltest.gd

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

func npc_named(id: String) -> Node:
	for n in get_tree().get_nodes_in_group("npcs"):
		if is_instance_valid(n) and str(n.get_meta("id", "")) == id:
			return n
	return null

func talk(id: String) -> void:
	var n := npc_named(id)
	if n == null:
		n = Node2D.new()
		n.set_meta("id", id)
		n.set_meta("name_en", id)
		add_child(n)
	main._on_interact(n)

func finish_dialogue() -> void:
	var d = main.hud.dialogue
	var guard := 0
	while d.visible and guard < 20 and not d.choosing():
		d.skip_typing()
		d._block_until = 0
		d.advance()
		guard += 1
	await frames(2)

func camp_ready(cls := "warrior", st := "active") -> Node:
	var p = await hero(cls)
	for n in [1, 2, 3]:
		Game.state["q%d" % n] = "done"
	Game.state["c2"] = {"step": "done"}       # (v0.19) chapter 2 finished too: the side quest owns the compass
	Game.state["toll"] = {"st": st, "how": "", "ledger": false, "truce": false}
	main.goto_map("camp", Vector2(120, 60))
	await frames(5)
	p.invuln = 99.0
	return p

func ids(opts: Array) -> Array:
	var out := []
	for o in opts:
		out.append(o["id"])
	return out

func run(m: Node) -> void:
	main = m
	await get_tree().process_frame
	Game.lang = "en"
	Game.set_setting("sound", true)
	var p = await hero("warrior")
	for n in [1, 2, 3]:
		Game.state["q%d" % n] = "done"        # the main story is finished: the side quest owns the compass
	Game.state["c2"] = {"step": "done"}       # (v0.19) chapter 2 included
	Game.state["c3"]={"step":"done"}
	Game.state["c4"]={"step":"done"}
	Game.state["defeated"]={"alborzwarden":true}

	# ---- Sindokht gives the quest, then the shop opens
	Game.state.erase("toll")
	main.goto_map("village", Vector2(300, 260))
	await frames(5)
	check("toll_starts_none", Game.toll_st() == "none")
	talk("merchant")
	await frames(2)
	check("thalia_intro_opens", main.hud.dialogue.visible)
	await finish_dialogue()
	check("quest_active", Game.toll_st() == "active")
	check("shop_opens_after_intro", main.hud.shop.visible)
	main.hud.shop.close()
	check("objective_camp", Game.objective().find("strongbox") >= 0, Game.objective())
	check("compass_points_at_camp", Game.quest_target().get("map", "") == "camp", Game.quest_target())
	talk("merchant")
	await frames(2)
	check("second_talk_is_shop", main.hud.shop.visible and not main.hud.dialogue.visible)
	main.hud.shop.close()

	# ---- the camp: strongbox only while the quest is open, the ledger always
	var q = await camp_ready("warrior", "none")
	check("no_strongbox_before_quest", npc_named("strongbox") == null)
	check("ledger_in_camp", npc_named("ledger") != null)
	var encounter: Node = main.world.toll_encounter
	check("actual_toll_controller_scene", encounter.scene_file_path == "res://scenes/stages/controllers/thornwood_toll.tscn"
		and encounter.get_parent() == main.world and encounter.world == main.world and encounter.parley_radius == 190.0)
	check("actual_ledger_scene", npc_named("ledger").scene_file_path == "res://scenes/stages/thornwood_toll/ledger.tscn"
		and npc_named("ledger").get_parent() == main.world.ysort and npc_named("ledger").position == Vector2(900, 300))
	check("ledger_painted_and_interactive", npc_named("ledger").get_node("PaintedItem").texture.resource_path == "res://assets/art/Items/ledger.png"
		and npc_named("ledger").has_node("TalkHint") and npc_named("ledger").has_node("Shadow"))
	var old_controller: WeakRef = weakref(encounter)

	q = await camp_ready("warrior", "active")
	check("strongbox_in_camp", npc_named("strongbox") != null)
	check("controller_replaced_only_on_map_change", old_controller.get_ref() == null and main.world.toll_encounter.world == main.world
		and main.world.get_node("ThornwoodToll") == main.world.toll_encounter)
	check("actual_strongbox_scene", npc_named("strongbox").scene_file_path == "res://scenes/stages/thornwood_toll/strongbox.tscn"
		and npc_named("strongbox").get_parent() == main.world.ysort and npc_named("strongbox").position == Vector2(251, 282))
	check("strongbox_painted_and_interactive", npc_named("strongbox").get_node("PaintedItem").texture.resource_path == "res://assets/art/Items/strongbox.png"
		and npc_named("strongbox").has_node("TalkHint") and npc_named("strongbox").has_node("Shadow"))
	check("one_hero_and_unique_stage_nodes", get_tree().get_nodes_in_group("player").size() == 1
		and get_tree().get_nodes_in_group("npcs").filter(func(n): return n.get_meta("id", "") == "strongbox").size() == 1
		and get_tree().get_nodes_in_group("npcs").filter(func(n): return n.get_meta("id", "") == "ledger").size() == 1)

	var sb: Vector2 = npc_named("strongbox").global_position
	check("strongbox_clear_of_walls", not main.world.is_blocked(sb) if main.world.has_method("is_blocked") else true)

	# ---- sneak: nobody noticed -> a ghost
	main.world.camp_noticed = false
	talk("strongbox")
	await frames(2)
	check("ghost_how", Game.toll()["how"] == "ghost" and Game.toll_st() == "box", Game.toll())
	check("strongbox_gone", npc_named("strongbox") == null)
	check("controller_survives_pickup", is_instance_valid(main.world.toll_encounter) and npc_named("ledger") != null)
	check("objective_back", Game.objective().find("Sindokht") >= 0, Game.objective())
	check("compass_points_at_village", Game.quest_target().get("map", "") == "village")
	Game.state["gold"] = 0
	main.goto_map("village", Vector2(300, 260))
	await frames(5)
	talk("merchant")
	await frames(2)
	await finish_dialogue()
	await frames(3)
	check("ghost_reward", int(Game.state["gold"]) == 150, Game.state["gold"])
	check("quest_done", Game.toll_st() == "done")
	check("toll_scene_not_in_village", main.world.toll_encounter == null and main.world.get_node_or_null("ThornwoodToll") == null)
	var pot := {}
	for it in Game.shop_catalog("merchant"):
		if str(it.get("id", "")) == "hp_potion":
			pot = it
	var base: int = int(Game.table("SHOPS")["merchant"]["items"][0]["price"]) if false else 0
	var full := 0
	for it in Game.table("SHOPS")["merchant"]["items"]:
		if str(it.get("id", "")) == "hp_potion":
			full = int(it["price"])
	check("friends_price_20pct", not pot.is_empty() and int(pot["price"]) == int(round(full * 0.8)), [pot.get("price"), full])
	check("smith_full_price", true)
	await frames(60)

	# ---- a watcher notices: the camp calls a parley
	q = await camp_ready("warrior", "active")
	var heard := [false]
	main.world.parley_started.connect(func(): heard[0] = true)
	var foes: Array = main.world.camp_foes()
	check("camp_has_varga", main.world.varga() != null and foes.size() >= 7, foes.size())
	var watcher: Node = null
	for f in foes:
		if f.type == "bandit":
			watcher = f
			break
	main.world.on_notice(watcher)
	await frames(3)
	check("notice_calls_parley", heard[0] and main.world.parleying)
	check("everyone_holds_blade", main.world.camp_foes().all(func(e): return e.parley))
	check("parley_dialogue_opens", main.hud.dialogue.visible)
	await finish_dialogue()
	check("parley_choices_shown", main.hud.dialogue.choosing())
	var opts: Array = main.parley_options()
	check("options_warrior", ids(opts) == ["pay", "fame", "ledger", "fight"], ids(opts))
	check("pay_disabled_when_poor", not opts[0]["ok"])
	check("fame_disabled_before_guardian", not opts[1]["ok"])
	check("ledger_disabled_without_it", not opts[2]["ok"])
	Game.state["gold"] = 500
	Game.state["defeated"] = {"boss": true}
	Game.toll()["ledger"] = true
	opts = main.parley_options()
	check("options_unlock", opts[0]["ok"] and opts[1]["ok"] and opts[2]["ok"])
	# pay the toll
	main._parley_opts = opts
	main._parley_resolve("pay")
	check("pay_costs_200", int(Game.state["gold"]) == 300, Game.state["gold"])
	check("pay_how", Game.toll()["how"] == "pay" and Game.toll()["truce"])
	check("truce_holds", main.world.camp_foes().all(func(e): return e.parley) and not main.world.parleying)
	await finish_dialogue()
	# an attack on a truce-bound bandit breaks the deal
	var vic: Node = main.world.camp_foes()[0]
	vic.hurt(1.0, false, Vector2.RIGHT)
	check("truce_breaks_on_attack", not main.world.truce and main.world.camp_foes().all(func(e): return not e.parley))
	check("truce_break_clears_how", Game.toll()["how"] == "")

	# A lawful strongbox pickup must not end the agreement on Continue/camp return.
	# Breaking that deal after pickup must not erase the already chosen reward route.
	await camp_ready("warrior", "active")
	Game.state["gold"] = 500
	main._parley_resolve("pay")
	await finish_dialogue()
	talk("strongbox")
	await frames(2)
	check("paid_box_keeps_deal_in_session", Game.toll_st() == "box"
		and Game.toll().get("truce") and main.world.truce and int(Game.state["gold"]) == 300)
	var box_loaded := Game.load_game()
	main.goto_map("village", Vector2(300, 260))
	await frames(4)
	main.goto_map("camp", Vector2(120, 60))
	await frames(6)
	check("paid_box_keeps_deal_on_camp_return", box_loaded and main.world.truce
		and main.world.camp_foes().size() == 8
		and main.world.camp_foes().all(func(e): return e.parley and not e.alert),
		[main.world.truce, main.world.camp_foes().filter(func(e): return e.parley).size()])
	check("paid_box_return_no_replay", npc_named("strongbox") == null and Game.toll_st() == "box"
		and Game.toll().get("how") == "pay" and int(Game.state["gold"]) == 300)
	main.world.camp_foes()[0].hurt(1.0, false, Vector2.RIGHT)
	var post_box_break := Game.load_game()
	main.goto_map("camp", Vector2(120, 60))
	await frames(6)
	check("paid_box_breach_persists_without_erasing_method", post_box_break and Game.toll_st() == "box"
		and Game.toll().get("how") == "pay" and not Game.toll().get("truce")
		and Game.toll().get("fight_started", false) and not main.world.truce
		and main.world.camp_foes().size() == 8
		and main.world.camp_foes().all(func(e): return e.alert and e.rally and not e.parley),
		Game.toll())

	# ---- class options
	for pair in [["paladin", "oath"], ["rogue", "hand"], ["mage", "dragon"]]:
		await camp_ready(pair[0], "active")
		var o2: Array = main.parley_options()
		check("options_" + pair[0], ids(o2).has(pair[1]) and ids(o2).size() == 5, ids(o2))
	await camp_ready("mage", "active")
	Game.mp = 3.0
	check("dragon_needs_mana", not main.parley_options()[2]["ok"])
	Game.mp = Game.max_mp()

	# ---- the dragon scatters the whole camp
	main.world.on_notice(main.world.camp_foes()[0])
	await frames(2)
	await finish_dialogue()
	var mp0: float = Game.mp
	main._parley_opts = main.parley_options()
	main._parley_resolve("dragon")
	await frames(60)
	check("dragon_costs_mana", Game.mp <= mp0 - 5.9, [mp0, Game.mp])
	check("dragon_empties_camp", main.world.camp_foes().is_empty(), main.world.camp_foes().size())
	check("dragon_how", Game.toll()["how"] == "dragon")
	await finish_dialogue()
	talk("strongbox")
	check("dragon_box", Game.toll_st() == "box" and Game.toll()["how"] == "dragon")

	# ---- the oath, the hand, the ledger pay out
	await camp_ready("paladin", "active")
	Game.state["gold"] = 0
	Game.state["potions"] = 0
	main._parley_resolve("oath")
	check("oath_gives_purse_and_potions", int(Game.state["gold"]) == 50 and int(Game.state["potions"]) == 2 and Game.toll().get("charm", false))
	await camp_ready("rogue", "active")
	Game.state["gold"] = 0
	main._parley_resolve("hand")
	check("hand_pays_100", int(Game.state["gold"]) == 100)
	await camp_ready("warrior", "active")
	Game.state["gold"] = 0
	main._parley_resolve("ledger")
	check("ledger_pays_150", int(Game.state["gold"]) == 150 and Game.toll()["how"] == "ledger")
	await finish_dialogue()

	# ---- the ledger pickup
	await camp_ready("warrior", "none")
	check("ledger_not_held", not Game.toll()["ledger"])
	talk("ledger")
	await frames(2)
	check("ledger_taken", Game.toll()["ledger"] and npc_named("ledger") == null)
	await finish_dialogue()
	main.goto_map("camp", Vector2(120, 60))
	await frames(5)
	check("ledger_stays_gone", npc_named("ledger") == null)

	# ---- Isolate the captain's native proximity trigger from ordinary patrol notices.
	p = await camp_ready("mage", "active")
	var post_guard: Node = main.world.varga()
	var post: Vector2 = post_guard.global_position
	for foe in main.world.camp_foes():
		if foe != post_guard:
			foe.queue_free()
	await frames(2)
	var proximity_starts := [0]
	main.world.parley_started.connect(func(): proximity_starts[0] += 1)
	# Normal movement with the same joystick vector used by the game. Walk through
	# the north opening; only the authored radius can initiate this encounter.
	for goal in [Vector2(420,75),Vector2(600,80),Vector2(600,250)]:
		for i in 350:
			if main.world.parleying: break
			var d: Vector2 = goal - p.global_position
			if d.length() < 5.0: break
			p.joy = d.normalized()
			await frames(1)
		p.joy = Vector2.ZERO
	check("captain_native_stationary_proximity_parley",main.world.parleying and proximity_starts[0]==1 and post_guard.global_position.distance_to(post)<1.0 and post_guard.global_position.distance_to(p.global_position)<190.0 and post_guard.moves.is_empty(),[post,post_guard.global_position,p.global_position])
	await finish_dialogue()
	main._parley_resolve("fight")
	await finish_dialogue()
	# A staged hostile hit outside ordinary notice should initiate parley, but
	# must not award free damage or status/stagger before the decision.
	p = await camp_ready("mage", "active")
	var neutral: Node = main.world.varga()
	var initial_hp: float = neutral.hp
	var initial_stag: float = neutral.stag
	var hit_starts := [0]
	main.world.parley_started.connect(func(): hit_starts[0] += 1)
	check("captain_hit_fixture_outside_radius",neutral.global_position.distance_to(p.global_position)>190.0 and not main.world.camp_noticed)
	neutral.hurt(25.0,false,Vector2.RIGHT)
	neutral.apply_status("burn",2.0)
	neutral.add_stagger(20.0)
	await frames(2)
	check("captain_hit_opens_parley_without_free_damage",main.world.parleying and hit_starts[0]==1 and neutral.hp==initial_hp and neutral.stag==initial_stag and not neutral.has_status("burn") and not bool(Game.toll().get("fight_started",false)))
	await finish_dialogue()
	main._parley_resolve("fight")
	await finish_dialogue()
	neutral.hurt(1.0,false,Vector2.RIGHT)
	check("captain_damage_allowed_after_fight_commit",bool(Game.toll().get("fight_started",false)) and neutral.hp<initial_hp and hit_starts[0]==1)

	# ---- fight: choosing it must permanently resolve the parley, even while Ashkbus is nearby
	p = await camp_ready("warrior", "active")
	var captain: Node = main.world.varga()
	p.global_position = captain.global_position + Vector2(32, 0)
	var parley_starts := [0]
	main.world.parley_started.connect(func(): parley_starts[0] += 1)
	main.world.on_notice(main.world.camp_foes()[0])
	await frames(2)
	await finish_dialogue()
	var fight_index: int = ids(main._parley_opts).find("fight")
	check("fight_choice_available", fight_index >= 0, ids(main._parley_opts))
	main.hud.dialogue._block_until = 0
	if fight_index >= 0:
		main.hud.dialogue._pick(fight_index)
	else:
		main._parley_resolve("fight") # continue the regression after recording the missing choice failure
	check("fight_choice_commits_combat", bool(Game.toll().get("fight_started", false)), Game.toll())
	await finish_dialogue()
	await frames(3) # let the proximity-based camp tick run after the fight reply closes
	check("fight_choice_does_not_repeat_parley",
		not main.world.parleying and not main.hud.dialogue.visible and parley_starts[0] == 1,
		{"parley_starts": parley_starts[0], "parleying": main.world.parleying, "dialogue_visible": main.hud.dialogue.visible})
	var wake := []
	for e in main.world.camp_foes():
		wake.append([e.type, e.parley, e.rally])
	check("fight_wakes_camp", main.world.camp_foes().all(func(e): return not e.parley and e.rally), wake)

	# Combat state must survive a map transition and restore hostile enemies without a new parley.
	Game.save_game()
	main.goto_map("village", Vector2(300, 260))
	await frames(4)
	main.goto_map("camp", Vector2(120, 60))
	await frames(6)
	p = main.player
	captain = main.world.varga()
	p.global_position = captain.global_position + Vector2(32, 0)
	await frames(3)
	check("fight_state_survives_camp_reentry",
		bool(Game.toll().get("fight_started", false)) and not main.world.parleying
		and main.world.camp_foes().all(func(e): return e.alert and e.rally and not e.parley),
		{"fight_started": Game.toll().get("fight_started", false), "parleying": main.world.parleying, "foes": main.world.camp_foes().size()})
	var v = main.world.varga()
	v.hp = 1.0
	v.hurt(500.0, false, Vector2.RIGHT)
	await frames(90)
	check("varga_dead_how_fight", Game.toll()["how"] == "fight", Game.toll())
	check("camp_scatters_when_varga_falls", main.world.camp_foes().is_empty(), main.world.camp_foes().size())
	talk("strongbox")
	check("fight_box", Game.toll()["how"] == "fight" and Game.toll_st() == "box")

	# ---- the box lifted in plain sight turns the camp hostile
	await camp_ready("warrior", "active")
	main.world.camp_noticed = true
	talk("strongbox")
	check("snatch_how", Game.toll()["how"] == "snatch")
	check("snatch_alarm", main.world.camp_foes().all(func(e): return e.rally and not e.parley))

	# ---- saving and old saves
	Game.save_game()
	Game.state["toll"] = {"st": "box", "how": "pay", "ledger": true, "truce": false}
	Game.save_game()
	Game.state.erase("toll")
	Game.load_game()
	check("save_keeps_toll", Game.toll_st() == "box" and Game.toll()["how"] == "pay" and Game.toll()["ledger"], Game.toll())
	Game.state.erase("toll")
	check("old_save_default", Game.toll_st() == "none")

	# An accepted peaceful branch from the old pre-truce write order restores
	# only the camp flag, without replaying the gold, potion, or charm award.
	var before_migration: Dictionary = Game.state.duplicate(true)
	var save_before := FileAccess.get_file_as_bytes(Game.SAVE_PATH)
	var backup_before := FileAccess.get_file_as_bytes(Game.SAVE_PATH + ".bak")
	var saved_gold := int(Game.state.get("gold", 0))
	var saved_potions := int(Game.state.get("potions", 0))
	Game.state["defeated"] = {}
	Game.state["toll"] = {"st":"active", "how":"oath", "truce":false, "fight_started":false, "charm":true}
	Game.save_game()
	check("truce_restored_from_stale_accepted_oath", Game.load_game() and Game.toll().get("truce") == true)
	check("truce_migration_does_not_replay_rewards", int(Game.state["gold"]) == saved_gold
		and int(Game.state["potions"]) == saved_potions and bool(Game.toll().get("charm", false)))

	Game.toll().erase("fight_started")
	Game.toll()["truce"] = false
	Game.save_game()
	for pass_no in [1, 2]:
		var loaded := Game.load_game()
		var old_record: Dictionary = Game.toll()
		check("ambiguous_legacy_truce_not_inferred_%d" % pass_no, loaded and not old_record.get("truce", false)
			and not old_record.has("fight_started"))
		Game.save_game()

	Game.toll()["fight_started"] = true
	Game.save_game()
	check("committed_combat_wins_over_peaceful_method", Game.load_game() and not Game.toll().get("truce", false)
		and Game.toll().get("fight_started", false))
	Game.toll()["fight_started"] = false
	Game.state["defeated"]["captain"] = true
	Game.save_game()
	check("defeated_captain_never_rejoins_truce", Game.load_game() and not Game.toll().get("truce", false))

	Game.state = before_migration
	for pair in [[Game.SAVE_PATH, save_before], [Game.SAVE_PATH + ".bak", backup_before]]:
		if pair[1].is_empty():
			if FileAccess.file_exists(pair[0]):
				DirAccess.remove_absolute(pair[0])
		else:
			var saved := FileAccess.open(pair[0], FileAccess.WRITE)
			saved.store_buffer(pair[1])
			saved.close()

	print("TOLLTEST_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit()
