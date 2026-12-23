extends "res://tests/caravan_cargo_independent_qa.gd"
## Baseline negative (PEAKS_QA_BASELINE=1) and corrected story approach.
## Physical Forest→Peaks gate. Ordinary roamers isolated only to measure
## existing King's own AI; no changes to King or player health/position.
func run(m:Node)->void:
	main=m;process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():get_tree().quit(2);return
	Game.new_game("warrior");Game.Tut.skip();Game.set_q(1,"done");Game.set_q(2,"active");Game.state["defeated"]={"boss":true}
	Game.state["level"]=8;Game.state["weapon"]=3;Game.state["armor"]=2
	Game.set_setting("sound",false);Game.set_setting("music",false);Game.set_setting("fx",0)
	main.start_world();await frames(12)
	main.goto_map("forest",Vector2(1030,445));main.player.revive()
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world==main.world and not e.boss:e.queue_free()
	await frames(45)
	var entered:=await cross_exit(Vector2.RIGHT,"peaks")
	check("actual_forest_gate",entered and main.player.global_position.distance_to(Vector2(573,890))<3,[main.world.key,main.player.global_position])
	if not entered:get_tree().quit(1);return
	var king:Node
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world!=main.world:continue
		if e.type=="boss2":king=e
		elif not e.boss:e.queue_free()
	await frames(2)
	check("one_story_king",is_instance_valid(king) and not king.engaged)
	if not is_instance_valid(king):get_tree().quit(1);return
	var first:Vector2=king.global_position
	var home:Vector2=king.home
	var moved:=0.0
	var last:=first
	var max_from_home:=first.distance_to(home)
	var frames_unengaged:=0
	for i in 180:
		if king.engaged:break
		await frames(1)
		frames_unengaged+=1
		moved+=king.global_position.distance_to(last);last=king.global_position
		max_from_home=maxf(max_from_home,last.distance_to(home))
	var details:=[home,first,last,moved,max_from_home,frames_unengaged,king.engaged,king.fight_t,Game.fight,main.player.global_position]
	if OS.has_environment("PEAKS_QA_BASELINE"):
		check("baseline_reproduces_early_unengaged_pursuit",moved>20 and frames_unengaged>30,details)
	else:
		check("corrected_king_waits_at_home",moved<0.5 and max_from_home<0.5 and not king.engaged and king.fight_t==0.0 and Game.fight.is_empty(),details)
	printerr("PEAKS_KING_APPROACH_JSON "+JSON.stringify({"fails":fails,"results":results}));get_tree().quit(0 if fails.is_empty() else 1)
