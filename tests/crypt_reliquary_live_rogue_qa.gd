extends "res://tests/crypt_reliquary_independent_qa.gd"
## Full native Crypt population retained. Genuine early-game Rogue stealth
## hugs west wall, reaches latch and cache while live guardian unaware.
## No normal dungeon AI, HP, position, patrol, spawn or reward edits;
## only preceding forest gate checkpoint is staged with unrelated mobs isolated.

func live_population()->Array:
	var out:Array=[]
	for n in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(n) and not n.dead and n.world==main.world and not n.is_queued_for_deletion():
			out.append(n.type)
	out.sort()
	return out

func run(m:Node)->void:
	main=m;process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():check("fresh_disposable_profile",false);get_tree().quit(2);return
	Game.new_game("rogue");Game.Tut.skip();main.start_world();await frames(10)
	for k in ["sound","music","shake"]:Game.set_setting(k,false)
	Game.set_setting("fx",0);Game.set_setting("ui",1)
	await setup_profile("rogue",true)
	main.goto_map("forest",Vector2(560,127))
	for n in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(n) and n.world==main.world and not n.boss:n.queue_free()
	await frames(45)
	var gate:=await cross_exit(Vector2.UP,CRYPT)
	check("full_crypt_real_gate",gate and main.player.global_position.distance_to(Vector2(413,764))<3)
	if not gate:get_tree().quit(1);return
	relic=main.world.get("reliquary")
	var e:=guardian()
	var pop:=live_population()
	check("all_original_crypt_roamers_and_guardian_live",pop==["archer","skeleton","skeleton","skeleton","wraith"],pop)
	var before:=ledger();var hp:=Game.hp
	check("real_sneak_touch",await action_tap("sneak") and main.player.sneaking)
	if await path([Vector2(25,764),Vector2(25,166),Vector2(60,170),Vector2(140,170),Vector2(150,76)],"full_population_west_hug"):
		check("live_guardian_unalerted_at_latch",is_instance_valid(e) and not e.dead and not e.alert and main.player.sneaking and Game.hp==hp and live_population()==pop,[main.player.global_position,e.global_position if is_instance_valid(e) else "missing",Game.hp,hp,live_population()])
		if await marker_at(LATCH,Vector2(150,76),"full_population_latch"):
			check("full_population_quiet_open",await action_tap("talk") and panels_open() and is_instance_valid(e) and not e.dead and not e.alert)
			if await claim("full_population",false):
				before["gold"]=320
				check("full_population_no_combat_farming",ledger()==before and Game.hp==hp and old_chest_present() and not main.player.dead,[ledger(),before,Game.hp,hp,live_population()])
				if await path([Vector2(60,170),Vector2(25,166),Vector2(25,764),Vector2(460,764)],"full_population_return_path"):
					check("full_population_real_return",await cross_exit(Vector2.DOWN,"forest") and Game.hp==hp and money()==320,[main.world.key,Game.hp,hp])
	check("full_population_completion",results.has("full_population_one_time_claim") and state_r().get("claimed",false))
	printerr("CRYPT_RELIQUARY_LIVE_ROGUE_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)
