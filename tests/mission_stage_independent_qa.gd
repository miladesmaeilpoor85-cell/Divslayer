extends "res://tests/caravan_fund_independent_qa.gd"
## Runs on a disposable profile only. Independent native stage-scene audit:
## all 16 real packed scene roots active in actual quest states, ordinary
## touch actions, depth/position/localization, disk persistence and teardown.
const REG=preload("res://scripts/quest_stage_scene_registry.gd")
const GROUPS:Dictionary={"forest":"q1_forest_clues","dungeon":"q1_crypt_inscription","frostvale":"hom_wolf_trail","forest_glen":"deep_grove","zabol_caravanserai":"caravan_fund"}
var seen_active:Dictionary={}
var seen_packed:Dictionary={}
var seen_hidden:Dictionary={}
var first_instance:Dictionary={}
var serial:=0

func expected_path(map_key:String,id:String)->String:
	if id in ["reliquary_latch","reliquary_chest"]:return "res://scenes/stages/reliquary/"+id+".tscn"
	if id=="caravan_relay_start":return "res://scenes/stages/caravan_relay/caravan_relay_start.tscn"
	return "res://scenes/stages/"+str(GROUPS.get(map_key,""))+"/"+id+".tscn"

func own_children(n:Node)->bool:
	for k in ["QuestGlyph","NamePlate","TalkHint"]:
		var child:Node=n.get_node_or_null(k)
		if not is_instance_valid(child) or child.owner!=n or child.get_parent()!=n:return false
	return n.get_node("QuestGlyph") is Node2D and n.get_node("NamePlate") is Label and n.get_node("TalkHint") is Node2D

func static_audit()->void:
	var paths:Dictionary={}
	for map_key in GROUPS:
		for point:Dictionary in Game.quest_points_for_map(map_key):
			var id:String=str(point["id"])
			var path:String=expected_path(map_key,id)
			var packed:PackedScene=load(path)
			var n:Node2D=packed.instantiate() if is_instance_valid(packed) else null
			var good:bool=is_instance_valid(n) and n.scene_file_path==path and REG.scene_path(map_key,id)==path and n.stage_map_key==map_key and n.stage_point_id==id and n.stage_key==REG.stage_id(point) and n.stage_kind==point["kind"] and n.position==Vector2(float(point["x"]),float(point["y"])) and own_children(n) and n.get_node("NamePlate").text==point["title_en"] and n.get_node("QuestGlyph").position==Vector2(0,-18) and n.get_node("TalkHint").position==Vector2(0,-48)
			check("authored_scene_"+id,good,path)
			if good:seen_packed[id]=path;paths[path]=true
			if is_instance_valid(n):n.free()
	check("19_unique_authored_paths",paths.size()==19 and seen_packed.size()==19,paths.size())

func live_node(id:String)->Node:
	for n in get_tree().get_nodes_in_group("quest_points"):
		if is_instance_valid(n) and n.get_parent()==main.world.ysort and n.get_meta("point_id","")==id:return n
	return null

func observe(label:String,renew:=false)->void:
	var key:String=main.world.key
	if not GROUPS.has(key):return
	serial+=1
	var counts:Dictionary={}
	var active:Array=[]
	var hidden:Array=[]
	var ok:=true
	var old_signal:int=Game.stats_changed.get_connections().size()
	var old_lang_signal:int=Game.lang_changed.get_connections().size()
	var world_id:String=str(main.world.get_instance_id())
	if renew:
		# Idempotence under repeated refresh. A scene must not duplicate itself
		# or attach a fresh signal connection on every HUD/quest refresh.
		for i in 3:Game.stats_changed.emit()
	for n in get_tree().get_nodes_in_group("quest_points"):
		if not is_instance_valid(n):continue
		if not main.world.ysort.is_ancestor_of(n):
			ok=false # stale component from a prior world
			continue
		var id:String=str(n.get_meta("point_id",""))
		counts[id]=int(counts.get(id,0))+1
		ok=ok and n.get_parent()==main.world.ysort
	for point:Dictionary in Game.quest_points_for_map(key):
		var id:String=str(point["id"])
		var available:bool=Game.quest_point_available(key,id)
		var n:Node=live_node(id)
		ok=ok and int(counts.get(id,0))<=1
		if available:
			active.append(id)
			if not is_instance_valid(n):
				ok=false
				continue
			var title:String=Game.t(str(point["title_en"]),str(point["title_fa"]))
			var good:bool=n.scene_file_path==expected_path(key,id) and n.get("stage_map_key")==key and n.get("stage_point_id")==id and n.get("stage_key")==REG.stage_id(point) and n.get("stage_kind")==point["kind"] and n.position==Vector2(float(point["x"]),float(point["y"])) and own_children(n) and n.visible and n.is_in_group("npcs") and n.get_meta("map_key","")==key and n.get_meta("stage_key","")==REG.stage_id(point) and n.get_node("NamePlate").text==title and main.hud.pad._talk_target_label(n)==title and n.get_node("QuestGlyph").draw.get_connections().size()==1 and n.get_node("TalkHint").draw.get_connections().size()==1
			ok=ok and good
			if good:
				seen_active[id]=n.scene_file_path
				var instance_key:String=world_id+"/"+id
				if first_instance.has(instance_key):ok=ok and first_instance[instance_key]==n.get_instance_id()
				else:first_instance[instance_key]=n.get_instance_id()
		elif is_instance_valid(n):
			hidden.append(id)
			ok=ok and not n.visible and not n.is_in_group("npcs") and n.scene_file_path==expected_path(key,id) and own_children(n)
			var instance_key:String=world_id+"/"+id
			ok=ok and first_instance.has(instance_key) and first_instance.get(instance_key,0)==n.get_instance_id()
			seen_hidden[id]=true
	check("live_"+str(serial)+"_"+label,ok and Game.stats_changed.get_connections().size()==old_signal and Game.lang_changed.get_connections().size()==old_lang_signal,{"map":key,"active":active,"hidden":hidden,"count":counts})

func open_talk(id:String)->bool:
	observe("before_touch_"+id,true)
	var target:Node=main.player.near_npc
	var is_stage:=is_instance_valid(target) and str(target.get_meta("point_id",""))==id
	if is_stage:
		var point:Dictionary=Game.quest_point_definition(main.world.key,id)
		check("touch_title_"+str(serial)+"_"+id,main.hud.pad._talk_target_label(target)==Game.t(str(point["title_en"]),str(point["title_fa"])) and target.scene_file_path==expected_path(main.world.key,id))
	var shown:=await super.open_talk(id)
	observe("after_touch_"+id,true)
	return shown

func press_choice(index:int,cancel_touch:=false)->bool:
	var pressed:=await super.press_choice(index,cancel_touch)
	observe("after_choice_"+str(index),true)
	return pressed

func clear_roamers()->void:
	for foe in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(foe) and foe.world==main.world:foe.queue_free()
	await frames(6)

func steps(points:Array,key:String,label:String)->bool:
	for p:Vector2 in points:
		if not await walk_to(p,key,700):
			check("walk_"+label,false,main.player.global_position)
			return false
	return true

func talk_named(id:String)->bool:
	var n:Node=main.player.near_npc
	if not is_instance_valid(n) or str(n.get_meta("id",""))!=id:return false
	var pad:Control=main.hud.pad
	if not pad.buttons().has("talk"):return false
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["talk"]["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=8;ev.position=pos;ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(2)
	var opened:bool=main.hud.dialogue.visible
	await finish_dialogue()
	return opened

func start_case(cls:String,lang:String)->void:
	Game.new_game(cls)
	Game.Tut.skip()
	main.player.revive()
	Game.set_lang(lang)
	Game.set_setting("left_hand",lang=="en")
	main.player.invuln=99999.0 # only architecture/interaction, not combat balance

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():
		check("fresh_disposable_user_profile",false)
		get_tree().quit(2)
		return
	get_tree().root.size=Vector2i(1280,576)
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(10)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	Game.set_setting("compass",1)
	static_audit()
	await q1_route()
	await glen_route()
	await hom_route()
	await scenario("warrior") # real caravan provisions choice + persistence/failure
	await scenario("mage") # different branch, actual contract marker activated
	check("all_19_components_activated",seen_active.size()==19,seen_active)
	check("consumed_markers_hidden_and_noninteractable",seen_hidden.size()==18 and not seen_hidden.has("caravan_relay_start"),seen_hidden.keys())
	printerr("MISSION_STAGE_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results,"seen_active":seen_active}))
	get_tree().quit(0 if fails.is_empty() else 1)

func tap_reliquary_marker()->void:
	var pad:Control=main.hud.pad
	if not pad.buttons().has("talk"):return
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["talk"]["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=8
		ev.position=pos
		ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(2)

func q1_route()->void:
	start_case("warrior","fa")
	main.goto_map("forest",Vector2(740,580))
	await frames(40)
	observe("forest_before_q1")
	check("q1_initial_no_stage_nodes",main.world.stats["quest_points"]==0)
	Game.elder_lines() # explicit legacy quest start fixture; native stage Talk follows.
	Game.stats_changed.emit()
	await clear_roamers()
	observe("all_three_forest_clues_live",true)
	check("forest_three_scene_nodes",main.world.stats["quest_points"]==3)
	var wagon:Node=live_node("forest_wagon")
	if not await steps([Vector2(740,580)],"forest","wagon"):return
	check("first_q1_real_touch",await read("forest_wagon") and Game.quest_collection("q1","forest_clues")==["wagon"])
	observe("wagon_consumed_retained",true)
	check("first_marker_not_stale_npc",is_instance_valid(wagon) and not wagon.visible and not wagon.is_in_group("npcs"))
	var count_old:int=Game.lang_changed.get_connections().size()
	Game.set_lang("en")
	await frames(4)
	observe("forest_relabel_english",true)
	Game.set_lang("fa")
	await frames(4)
	observe("forest_relabel_persian",true)
	check("locale_toggles_no_new_signal",Game.lang_changed.get_connections().size()==count_old)
	if not await steps([Vector2(700,500),Vector2(560,500),Vector2(560,300),Vector2(445,250)],"forest","banner"):return
	check("second_q1_real_touch",await read("forest_banner") and Game.q1_crypt_open() and Game.quest_step("q1")=="crypt_entry")
	observe("two_clues_hide_all",true)
	check("q1_disk_preserves_legacy_keys",Game.load_game() and Game.quest_collection("q1","forest_clues").size()==2 and Game.quest_step("q1")=="crypt_entry")
	main.goto_map("forest",Vector2(560,127))
	await frames(45)
	observe("forest_reloaded_after_clues")
	check("consumed_wagon_destroyed_on_scene_rebuild",not is_instance_valid(wagon) and main.world.stats["quest_points"]==0)
	check("actual_crypt_entry",await cross_exit(Vector2.UP,"dungeon") and Game.quest_step("q1")=="crypt_inscription")
	if main.world.key!="dungeon":return
	await clear_roamers()
	observe("crypt_inscription_activated",true)
	# New optional stage must actually be observed, consumed and retired;
	# keep canonical inscription advancement separate from its reward.
	# Architecture fixture already removed roamers and is invulnerable.
	if not await steps([Vector2(413,700),Vector2(160,690),Vector2(160,450),Vector2(140,170),Vector2(150,76)],"dungeon","reliquary_latch"):return
	observe("reliquary_latch_live",true)
	var latch:=live_node("reliquary_latch")
	check("native_reliquary_latch_interaction",is_instance_valid(latch) and main.player.near_npc==latch)
	if is_instance_valid(latch):await tap_reliquary_marker()
	await frames(8)
	observe("reliquary_latch_consumed",true)
	if not await steps([Vector2(60,76)],"dungeon","reliquary_chest"):return
	observe("reliquary_cache_live",true)
	var cache:=live_node("reliquary_chest")
	check("native_reliquary_cache_interaction",is_instance_valid(cache) and main.player.near_npc==cache)
	if is_instance_valid(cache):await tap_reliquary_marker()
	await frames(8)
	observe("reliquary_cache_consumed",true)
	check("reliquary_optional_no_q1_advance",Game.reliquary_state()["claimed"] and Game.quest_step("q1")=="crypt_inscription")
	if not await steps([Vector2(150,76),Vector2(140,170),Vector2(340,170),Vector2(340,400),Vector2(550,500)],"dungeon","reliquary_return"):return
	var compass:Node2D=main.world.fx.overlay.get_node("Compass")
	for i in 500:
		if main.player.near_npc==live_node("crypt_inscription"):break
		main.player.joy=Vector2.from_angle(compass.rotation)
		await frames(1)
	main.player.joy=Vector2.ZERO
	check("real_inscription_touch_unseals_boss",await read("crypt_inscription") and Game.quest_step("q1")=="boss_ready" and live_arzhang_count()==1)
	observe("inscription_retired",true)
	check("inscription_disk_state",Game.load_game() and Game.quest_step("q1")=="boss_ready")
	main.goto_map("village",Vector2(740,575))
	await frames(10)

func glen_route()->void:
	start_case("paladin","en")
	main.goto_map("forest",Vector2(1030,155))
	await frames(45)
	check("glen_real_gate",await cross_exit(Vector2.RIGHT,"forest_glen"))
	if main.world.key!="forest_glen":return
	observe("glen_fork_only",true)
	if not await steps([Vector2(350,735)],"forest_glen","glen_fork"):return
	check("glen_actual_fork",await read("glen_fork") and Game.glen_stage()=="choose")
	observe("glen_both_branch_scenes",true)
	if not await steps([Vector2(420,1000),Vector2(650,1160),Vector2(1050,1210)],"forest_glen","glen_south"):return
	check("glen_actual_south_marker",await read("glen_south") and Game.glen_stage()=="south_search")
	observe("glen_supply_task_no_refuge_yet",true)
	if not await steps([Vector2(1140,1203)],"forest_glen","glen_supply"):return
	check("glen_actual_pickup",Game.glen_stage()=="south" and Game.state["picked"].has("forest_glen:1"))
	observe("glen_refuge_activated_after_pickup",true)
	if not await steps([Vector2(1450,1150),Vector2(1650,890),Vector2(1740,735)],"forest_glen","glen_refuge"):return
	var gold:int=int(Game.state["gold"])
	check("glen_actual_refuge",await read("glen_refuge") and Game.glen_stage()=="done" and int(Game.state["gold"])==gold+10)
	observe("glen_consumed_all",true)
	check("glen_saved_state",Game.load_game() and Game.glen_stage()=="done" and int(Game.state["gold"])==gold+10)
	main.goto_map("forest",Vector2(1030,155))
	await frames(45)
	check("glen_reentry_no_earned_markers",await cross_exit(Vector2.RIGHT,"forest_glen") and main.world.stats["quest_points"]==0)
	observe("glen_after_saved_reentry",true)

func hom_route()->void:
	start_case("warrior","fa")
	for n in [1,2,3]:Game.state["q%d"%n]="done"
	Game.state["c2"]={"step":"shards","shards":{"judgement":true,"frost":false,"memory":true}}
	main.goto_map("sanctum",Vector2(1140,517))
	await frames(30)
	await clear_roamers()
	check("hom_real_vale_gate",await cross_exit(Vector2.RIGHT,"frostvale"))
	if main.world.key!="frostvale":return
	await clear_roamers()
	observe("hom_locked_before_offer",true)
	if not await steps([Vector2(89,625),Vector2(148,658),Vector2(152,830),Vector2(273,858)],"frostvale","hom_hesk"):return
	var goal:Dictionary=Game.quest_target()
	check("hom_actual_offer",await talk_named("hesk") and Game.Ch2.wolf_uses_trail())
	main.hud.shop.close()
	observe("hom_both_tracks_live",true)
	if not await steps([Vector2(326,858),Vector2(328,704)],"frostvale","hom_old"):return
	check("hom_actual_old_no_advance",await read("hom_tracks_old") and Game.Ch2.hesk()["wolf_stage"]=="tracks")
	observe("hom_wrong_track_retains_both",true)
	if not await steps([Vector2(326,858),Vector2(426,863),Vector2(448,862)],"frostvale","hom_fresh"):return
	check("hom_actual_fresh",await read("hom_tracks_fresh") and Game.Ch2.hesk()["wolf_stage"]=="bank")
	observe("hom_bank_only",true)
	check("hom_saved_fresh",Game.load_game() and Game.Ch2.hesk()["wolf_stage"]=="bank")
	if not await steps([Vector2(440,899),Vector2(371,902)],"frostvale","hom_bank"):return
	check("hom_actual_bank",await read("hom_bank_cairn") and Game.Ch2.hesk()["wolves_st"]=="ready" and int(Game.Ch2.hesk()["wolves"])==0 and Game.quest_target()==goal)
	observe("hom_fieldwork_complete",true)
	check("hom_saved_bank",Game.load_game() and Game.Ch2.hesk()["wolves_st"]=="ready")
	main.goto_map("village",Vector2(740,575))
	await frames(10)
