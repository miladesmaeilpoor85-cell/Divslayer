extends "res://tests/forest_glen_route_test.gd"
## Playtest the content junction, not a seeded direct entrance. Complete the
## actual Glen branch, read the live refuge dialogue, then follow east to the
## optional puzzle and return west. No debug invulnerability or removed foes.
const STOREHOUSE := "shrine_glen_storehouse"
const GLEN := "forest_glen"

func open_refuge() -> bool:
	await frames(3)
	var n: Node=main.player.near_npc
	if not is_instance_valid(n) or n.get_meta("point_id","")!="glen_refuge":return false
	var pad: Control=main.hud.pad
	if not pad.buttons().has("talk"):return false
	var p: Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["talk"]["pos"]
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=5
		e.position=p
		e.pressed=down
		get_viewport().push_input(e,true)
		await frames(2)
	return main.hud.dialogue.visible

func way_glen(points: Array, tag: String) -> bool:
	for p in points:
		if not await walk_to(p,GLEN):
			check("route_stall_"+tag,false,[p,main.player.global_position])
			return false
	return true

func tip_probe(tag: String) -> void:
	# Observational evidence only: do not make a future fix to the early
	# tip fail this unrelated data-copy regression.
	var notify: Node=main.hud.notify
	var name:=Game.t("Stone Sluice Storehouse","انبار آب‌بند سنگی")
	var queued:=false
	for entry in notify.queue:
		if str(entry[0]).contains(name):queued=true
	printerr("GLEN_EARLY_TIP_PROBE "+JSON.stringify({"class":tag,"seen":Game.v18().get("tips",{}).has("storehouse"),"showing":notify.showing_text(),"queued":queued,"last_text":notify.text_l.text}))

func run(m: Node) -> void:
	main=m
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(8)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	for spec in [["warrior",true,"en",false],["mage",false,"fa",true],["rogue",false,"en",true],["paladin",true,"fa",false]]:
		await breadcrumb_route(spec)
	printerr("GLEN_BREADCRUMB_RESULT "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func breadcrumb_route(spec: Array) -> void:
	var cls: String=spec[0]
	var north: bool=spec[1]
	var lang: String=spec[2]
	var left: bool=spec[3]
	seed(2084)
	Game.new_game(cls)
	Game.Tut.skip()
	main.player.revive()
	Game.set_lang(lang)
	Game.set_setting("left_hand",left)
	get_tree().root.size=Vector2i(854,400) if lang=="fa" else Vector2i(1280,576)
	check("fresh_tip_not_seen_"+cls,not Game.v18().get("tips",{}).has("storehouse"))
	main.goto_map("forest",Vector2(1030,155))
	await frames(45)
	var entered:=await cross_exit(Vector2.RIGHT,GLEN)
	check("real_glen_entry_"+cls,entered)
	if not entered:return
	tip_probe(cls)
	if not await way_glen([Vector2(350,735)],cls):return
	check("real_fork_talk_"+cls,await talk_at("glen_fork") and Game.glen_stage()=="choose")
	var branch: String="north" if north else "south"
	if north:
		if not await way_glen([Vector2(420,450),Vector2(650,300),Vector2(1040,270)],cls):return
		await tap_sneak()
		check("read_witness_in_cover_"+cls,main.player.sneaking and main.world.in_grass(main.player.global_position) and await talk_at("glen_north") and Game.glen_stage()=="north")
		await tap_sneak()
		if not await way_glen([Vector2(1450,300),Vector2(1650,560),Vector2(1740,735)],cls):return
	else:
		if not await way_glen([Vector2(420,1000),Vector2(650,1160),Vector2(1050,1210)],cls):return
		check("read_waystation_"+cls,await talk_at("glen_south") and Game.glen_stage()=="south_search")
		if not await way_glen([Vector2(1140,1203)],cls):return
		check("physical_supply_pickup_"+cls,Game.glen_stage()=="south" and Game.state.get("picked",[]).has("forest_glen:1"))
		if not await way_glen([Vector2(1450,1150),Vector2(1650,890),Vector2(1740,735)],cls):return
	var old_gold:=int(Game.state["gold"])
	var old_potions:=int(Game.state["potions"])
	var opened:=await open_refuge()
	check("real_refuge_talk_"+cls,opened and Game.glen_stage()=="done" and Game.state.get("glen_route")==branch)
	if not opened:return
	var d: Control=main.hud.dialogue
	var story:=str(d.lines[0])
	var storage_name:=Game.t("Stone Sluice Storehouse","انبار آب‌بند سنگی")
	check("visible_dialogue_names_optional_east_and_west_return_"+cls,story.contains(storage_name) and story.contains(Game.t("east","شرق")) and story.contains(Game.t("optional","اختیاری")) and story.contains(Game.t("west","غرب")),story)
	# Fully reveal the native label via the same page-advance handler.
	if not d.typing_done():
		d._block_until=0
		d.advance()
	await frames(3)
	check("breadcrumb_page_fits_dialogue_"+cls,d.visible and d.text_l.text==story and d.text_l.get_minimum_size().y<=d.text_l.size.y+1.0 and get_viewport().get_visible_rect().encloses(d.panel.get_global_rect()),[d.text_l.get_line_count(),d.text_l.get_minimum_size(),d.text_l.size])
	check("choice_reward_unchanged_"+cls,int(Game.state["gold"])==old_gold+(0 if north else 10) and int(Game.state["potions"])==old_potions+(1 if north else 0))
	check("return_compass_still_optional_"+cls,Game.quest_target().get("kind")=="exit" and Game.quest_target().get("pos")==Vector2(10,725))
	await finish_dialogue()
	if not await way_glen([Vector2(1940,725)],cls):return
	var got_storehouse:=await cross_exit(Vector2.RIGHT,STOREHOUSE)
	check("east_breadcrumb_reaches_real_storehouse_"+cls,got_storehouse and main.world.scene_file_path=="res://scenes/maps/shrine_glen_storehouse.tscn" and main.world.shrine!=null and not Game.shrine_done(STOREHOUSE) and Game.glen_stage()=="done")
	if not got_storehouse:return
	check("real_puzzle_available_without_forcing_"+cls,Game.objective().contains(Game.t("Push the heavy stone","سنگ سنگین")))
	if not await walk_to(Vector2(340,457),STOREHOUSE):return
	check("can_leave_puzzle_unsolved_"+cls,await cross_exit(Vector2.DOWN,GLEN) and not Game.shrine_done(STOREHOUSE) and Game.glen_stage()=="done")
	if main.world.key!=GLEN:return
	for p in [Vector2(1740,725),Vector2(1500,725),Vector2(1250,725),Vector2(980,725),Vector2(700,725),Vector2(350,725),Vector2(56,725)]:
		if not await walk_to(p,GLEN):return
	check("west_breadcrumb_returns_to_forest_"+cls,await cross_exit(Vector2.LEFT,"forest") and Game.glen_stage()=="done" and Game.quest_step("q1")=="" and int(Game.state["gold"])==old_gold+(0 if north else 10) and int(Game.state["potions"])==old_potions+(1 if north else 0))
