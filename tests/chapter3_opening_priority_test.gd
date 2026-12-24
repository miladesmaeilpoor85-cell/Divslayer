extends Node
## A staged QA checkpoint matches the genuine pro-play post-Wyrm state.
## Actual native Elder/Kavian interaction; no alteration to save semantics.
var main:Node
var failures:=0
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
func check(label:String,ok:bool,v:Variant="")->void:
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label+" "+str(v))
func native_talk(id:String)->bool:
	var n:Node=main.player.near_npc
	var pad:Control=main.hud.pad
	if not is_instance_valid(n) or n.get_meta("id","")!=id or not pad.buttons().has("talk"):return false
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["talk"]["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=8;ev.position=pos;ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(2)
	return main.hud.dialogue.visible
func finish_dialogue()->void:
	var d:Node=main.hud.dialogue
	# Existing native dialogue UI advances through its normal finished signal.
	for i in 40:
		if not d.visible or d.choosing():break
		d._block_until=0
		d.advance()
		await frames(1)
	await frames(35)
func run(m:Node)->void:
	main=m
	Game.new_game("paladin")
	Game.Tut.skip()
	main.start_world()
	await frames(8)
	for lang:String in ["fa","en"]:
		Game.new_game("paladin")
		Game.Tut.skip()
		Game.set_lang(lang)
		for n in [1,2,3]:Game.set_q(n,"done")
		Game.state["c2"]={"step":"slain"}
		Game.state["c3"]={"step":""}
		Game.brann_set("anvil")
		Game.state["toll"]={"st":"active"}
		Game.state["defeated"]={"boss":true,"boss2":true,"matriarch":true,"arbiter":true,"glaciertitan":true,"ancientwyrm":true}
		main.goto_map("village",Vector2(459,358))
		main.player.revive()
		await frames(12)
		check(lang+"_earned_chapter2_return_target",Game.quest_target().get("map")=="village" and Game.quest_target()==Game.Ch2.target())
		check(lang+"_native_zal_talk",await native_talk("elder"))
		var lines:String=" ".join(main.hud.dialogue.lines)
		check(lang+"_zal_explicit_next_main_step",lines.contains(Game.t("Kavian","کاویان")) and lines.contains(Game.t("Damavand","دماوند")),lines)
		await finish_dialogue()
		if main.hud.ending.visible:
			main.hud.ending.close()
			await frames(4)
		check(lang+"_actual_chapter2_turnin_done",Game.Ch2.step()=="done" and Game.Ch3.step()=="")
		check(lang+"_new_main_objective_and_target",Game.objective()==Game.Ch3.objective() and Game.quest_target()==Game.Ch3.target() and main.hud.quest_l.text==Game.objective(),[Game.objective(),Game.quest_target(),main.hud.quest_l.text])
		check(lang+"_old_side_flags_unchanged",Game.brann()=="anvil" and Game.toll_st()=="active" and Game.q(1)=="done" and Game.q(2)=="done" and Game.q(3)=="done")
		# If the player explicitly enters an old side region, the local old
		# side must still guide its actual objective without touching Ch3.
		Game.state["map"]="emberforge"
		check(lang+"_local_forge_guide_preserved",Game.objective()==Game.brann_objective() and Game.quest_target()==Game.brann_target())
		Game.state["map"]="camp"
		check(lang+"_local_toll_guide_preserved",Game.objective()==Game.Toll.line("obj_camp") and Game.quest_target().get("map")=="camp")
		Game.state["map"]="village"
		main.goto_map("village",Vector2(613,258))
		await frames(8)
		check(lang+"_return_to_village_restores_main_guide",Game.objective()==Game.Ch3.objective() and Game.quest_target()==Game.Ch3.target())
		check(lang+"_native_kavian_talk",await native_talk("smith"))
		await finish_dialogue()
		check(lang+"_actual_kavian_starts_main_jewels",Game.Ch3.step()=="jewels" and Game.Ch3.road_open() and Game.quest_target().get("map")=="damavand",Game.quest_target())
		check(lang+"_older_side_still_available",Game.brann_key() and Game.toll_st()=="active")
	get_tree().quit(1 if failures else 0)
