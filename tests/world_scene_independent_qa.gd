extends "res://tests/forest_glen_route_test.gd"
## Native authored scene acceptance. Run in an empty disposable user:// profile:
## verifies title and all map instances, exact save keys, actual gate transitions,
## and real Touch choice/Continue lifecycle. Combat is intentionally not assessed.
const TITLE := "res://scenes/title_menu.tscn"
const PREFIX := "res://scenes/maps/"
var authored_scene_ids: Dictionary={}
var root_instance_ids: Dictionary={}

func scene_path(key:String)->String:
	return PREFIX+key+".tscn"

func expected_ground(key:String)->String:
	var md:Dictionary=Game.map_data(key)
	return Game.ART+"Maps/"+str(md.get("groundFile",key+"_ground.jpg"))

func expected_entry(key:String)->Vector2:
	var d:Dictionary=Game.map_data(key)["data"]
	var start:Variant=d.get("playerStart")
	if start is Dictionary:return Vector2(float(start["x"])+13.0,float(start["y"])+34.0)
	return Vector2(float(d["w"]),float(d["h"]))*0.5

func expected_scale(key:String)->Vector2:
	return Vector2.ONE/float(Game.map_data(key).get("groundScale",2.0))

func alive_players()->int:
	var count:=0
	for p in get_tree().get_nodes_in_group("player"):
		if is_instance_valid(p) and not p.is_queued_for_deletion():count+=1
	return count

func game_worlds()->int:
	var count:=0
	for n in main.get_children():
		if is_instance_valid(n) and not n.is_queued_for_deletion() and n is Node2D and n.has_method("build") and n.get("key")!=null:count+=1
	return count

func menu_root()->Node:
	if not is_instance_valid(main.menu):return null
	var n:Node=main.menu
	while n!=null and n!=main:
		if n.scene_file_path==TITLE:return n
		n=n.get_parent()
	return null

func assert_title(label:String)->bool:
	var n:Node=menu_root()
	var good:bool=is_instance_valid(n) and is_instance_valid(main.menu_bg) and main.menu_bg.scene_file_path==scene_path("village") and main.menu_bg.get_node_or_null("Ground")!=null and main.world==null and alive_players()==0 and main.menu.is_visible_in_tree()
	check(label,good,[str(n.scene_file_path) if is_instance_valid(n) else "<none>",str(main.menu_bg.scene_file_path) if is_instance_valid(main.menu_bg) else "<none>",alive_players()])
	if is_instance_valid(main.menu_bg):
		check(label+"_backdrop_no_collision",not main.menu_bg.find_children("*","StaticBody2D",true,false).any(func(b):return int(b.collision_layer)!=0))
	return good

func ui_touch(button:Button)->bool:
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:return false
	var p:Vector2=get_tree().root.get_final_transform()*(button.get_global_transform_with_canvas()*(button.size/2.0))
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=3
		ev.position=p
		ev.pressed=down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await get_tree().process_frame
		await get_tree().process_frame
	return true

func menu_button(name:String)->Button:
	if not is_instance_valid(main.menu):return null
	return main.menu.find_child(name,true,false) as Button

func safe_feet(key:String)->Vector2:
	var d:Dictionary=Game.map_data(key).get("data",{})
	var s:Variant=d.get("playerStart")
	if s is Dictionary:return Vector2(float(s["x"])+13.0,float(s["y"])+34.0)
	var pos:Dictionary={"forest":Vector2(53,334),"dungeon":Vector2(470,725),"forest_glen":Vector2(56,725),"emberforge":Vector2(70,600),"peaks":Vector2(470,800),"sanctum":Vector2(60,420),"shadowfen":Vector2(100,400),"trial":Vector2(340,460)}
	return pos.get(key,Vector2(float(d.get("w",800))/2.0,float(d.get("h",600))/2.0))

func assert_world(key:String,label:String,pid:int)->bool:
	if not is_instance_valid(main.world) or main.world.key!=key:
		check(label+"_map",false)
		return false
	var w:Node=main.world
	var d:Dictionary=Game.map_data(key)["data"]
	var g:Sprite2D=w.get_node_or_null("Ground")
	var count:=0
	for n in w.get_children():
		if n.name=="Ground":count+=1
	var disk:Variant=Game.read_game_save(Game.SAVE_PATH)
	var ok=w.scene_file_path==scene_path(key) and str(w.get("scene_map_key"))==key and str(w.get("scene_data_path"))=="res://data/Maps/"+key+".json" and w.size==Vector2(float(d["w"]),float(d["h"])) and count==1 and is_instance_valid(g) and g.texture!=null and g.texture.resource_path==expected_ground(key) and g.owner==w and is_instance_valid(w.get_node_or_null("EntryFeet")) and w.get_node("EntryFeet").owner==w and w.get_node("EntryFeet").position==expected_entry(key) and g.scale==expected_scale(key) and main.player.get_instance_id()==pid and main.player.get_parent()==w.ysort and alive_players()==1 and Game.state["map"]==key and disk is Dictionary and str(disk["state"]["map"])==key
	check(label,ok,[w.scene_file_path,w.get("scene_map_key"),w.get("scene_data_path"),w.size,g.texture.resource_path if is_instance_valid(g) and g.texture!=null else "",alive_players(),Game.state["map"]])
	root_instance_ids[key]=w.get_instance_id()
	return ok

func inspect_authored()->void:
	var paths:Dictionary={}
	for k in Game.world_graph().keys():
		var key:String=str(k)
		var path:=scene_path(key)
		var exists:=ResourceLoader.exists(path,"PackedScene")
		check("packed_resource_"+key,exists)
		if not exists:continue
		var ps:PackedScene=load(path)
		var node:Node=ps.instantiate()
		var g:Sprite2D=node.get_node_or_null("Ground")
		var valid:bool=node.scene_file_path==path and str(node.get("scene_map_key"))==key and str(node.get("scene_data_path"))=="res://data/Maps/"+key+".json" and is_instance_valid(g) and g.texture!=null and g.texture.resource_path==expected_ground(key) and g.owner==node and is_instance_valid(node.get_node_or_null("EntryFeet")) and node.get_node("EntryFeet").owner==node and node.get_node("EntryFeet").position==expected_entry(key) and g.scale==expected_scale(key)
		check("authored_ground_"+key,valid,[node.scene_file_path,g.texture.resource_path if is_instance_valid(g) and g.texture!=null else ""])
		paths[node.scene_file_path]=true
		authored_scene_ids[key]=node.get_instance_id()
		node.free()
	check("registered_26_unique_scene_resources",Game.world_graph().size()==26 and paths.size()==26,paths.size())

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	get_tree().root.size=Vector2i(1280,576)
	if Game.has_save():
		check("fresh_disposable_profile",false)
		get_tree().quit(2)
		return
	Game.set_lang("en")
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	await inspect_authored()
	main.show_menu()
	await frames(30)
	var title:Node=menu_root()
	var backdrop:Node=main.menu_bg
	assert_title("real_title_before_new")
	check("native_new_game_button",await ui_touch(menu_button("NewGame")))
	await frames(8)
	check("class_selection_scene_is_same_title",is_instance_valid(title) and menu_root()==title and is_instance_valid(menu_button("Begin")))
	check("native_begin",await ui_touch(menu_button("Begin")))
	await frames(20)
	if not is_instance_valid(main.player):
		check("player_created_by_native_begin",false)
		get_tree().quit(1)
		return
	Game.Tut.skip()
	var pid:int=main.player.get_instance_id()
	check("title_backdrop_teardown",not is_instance_valid(title) and not is_instance_valid(backdrop) and main.menu==null and main.menu_bg==null and alive_players()==1)
	assert_world("village","playable_village_from_title",pid)
	# Exercise the authored scene factory through the real Main.goto_map for all
	# 26 keys. This isolates loading/scene identity; later checks use actual gates.
	var keys:Array=Game.world_graph().keys()
	keys.sort()
	for key_raw in keys:
		var key:String=str(key_raw)
		var before:Node=main.world
		main.player.invuln=99999.0
		main.goto_map(key,safe_feet(key))
		await frames(6)
		assert_world(key,"runtime_map_scene_"+key,pid)
		check("old_instance_retired_"+key,not is_instance_valid(before) and alive_players()==1 and game_worlds()==1)
	var unique_instances:Dictionary={}
	for iid in root_instance_ids.values():unique_instances[iid]=true
	check("all_26_runtime_scene_instances",root_instance_ids.size()==26 and unique_instances.size()==26)
	# Returning to the exact same map must rebuild a new root, preserving player
	# identity and stable signal counts (no abandoned-world subscriptions).
	main.goto_map("zabol_caravanserai",Vector2(740,95))
	await frames(10)
	var old:Node=main.world
	var stats_count:int=Game.stats_changed.get_connections().size()
	var found_count:int=Game.item_found.get_connections().size()
	main.goto_map("village",Vector2(740,575))
	await frames(10)
	main.goto_map("zabol_caravanserai",Vector2(740,95))
	await frames(10)
	check("fresh_same_map_root_and_signal_counts",not is_instance_valid(old) and main.world.scene_file_path==scene_path("zabol_caravanserai") and Game.stats_changed.get_connections().size()==stats_count and Game.item_found.get_connections().size()==found_count and main.player.get_instance_id()==pid,[stats_count,Game.stats_changed.get_connections().size(),found_count,Game.item_found.get_connections().size()])
	# Unknown registry keys must not destroy player or valid loaded scene.
	old=main.world
	var old_save:String=str(Game.state["map"])
	main.goto_map("nonexistent_scene_acceptance_only",Vector2(0,0))
	await frames(4)
	check("unknown_key_keeps_valid_world",main.world==old and main.player.get_instance_id()==pid and str(Game.state["map"])==old_save)
	await gates_and_reload(pid)
	printerr("WORLD_SCENE_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func gates_and_reload(pid:int)->void:
	main.goto_map("village",Vector2(840,325))
	await frames(40)
	Game.elder_lines() # Seed historical Q1 start independent of the scene migration.
	var q_before:String=Game.quest_step("q1")
	check("real_village_forest_gate",await cross_exit(Vector2.RIGHT,"forest") and main.world.scene_file_path==scene_path("forest") and main.player.get_instance_id()==pid and Game.quest_step("q1")==q_before)
	main.goto_map("forest",Vector2(1030,155))
	await frames(45)
	check("real_forest_glen_gate",await cross_exit(Vector2.RIGHT,"forest_glen") and main.world.scene_file_path==scene_path("forest_glen") and main.player.get_instance_id()==pid)
	if main.world.key!="forest_glen":return
	check("glen_real_fork_talk",await walk_to(Vector2(350,735),"forest_glen",600) and await talk_at("glen_fork") and Game.glen_stage()=="choose")
	check("glen_walk_back",await walk_to(Vector2(56,725),"forest_glen",600))
	check("glen_real_return",await cross_exit(Vector2.LEFT,"forest") and main.world.scene_file_path==scene_path("forest") and Game.glen_stage()=="choose" and main.player.get_instance_id()==pid)
	# A legacy save already carrying two signs must still unlock the native gate.
	Game.quest_point_interact("forest","forest_banner")
	Game.quest_point_interact("forest","forest_wagon")
	check("q1_ready_with_two_signs",Game.quest_step("q1")=="crypt_entry" and Game.q1_crypt_open())
	main.goto_map("forest",Vector2(560,127))
	await frames(45)
	check("real_crypt_gate_with_legacy_q1",await cross_exit(Vector2.UP,"dungeon") and main.world.scene_file_path==scene_path("dungeon") and Game.quest_step("q1")=="crypt_inscription" and live_arzhang_count()==0 and Game.glen_stage()=="choose")
	main.goto_map("dungeon",Vector2(870,95))
	await frames(45)
	check("real_optional_gallery_gate",await cross_exit(Vector2.UP,"shrine_crypt_lightgallery") and main.world.scene_file_path==scene_path("shrine_crypt_lightgallery") and main.player.get_instance_id()==pid)
	if main.world.key!="shrine_crypt_lightgallery":return
	var feet:Vector2=main.player.global_position
	await reload_title("gallery",feet,"shrine_crypt_lightgallery")
	if main.world.key!="shrine_crypt_lightgallery":return
	var new_pid:int=main.player.get_instance_id()
	check("gallery_return_after_continue",await cross_exit(Vector2.LEFT,"dungeon") and main.world.scene_file_path==scene_path("dungeon") and main.player.get_instance_id()==new_pid and Game.quest_step("q1")=="crypt_inscription")
	# Older map key persists in the on-disk save, not a filepath or renamed node.
	main.goto_map("forest_glen",Vector2(350,735))
	await frames(8)
	await reload_title("glen",main.player.global_position,"forest_glen")
	if not is_instance_valid(main.player):return
	await recover_unknown_legacy_key()

func reload_title(label:String,feet:Vector2,key:String)->void:
	var old:Node=main.world
	var old_player:Node=main.player
	var stats_count:int=Game.stats_changed.get_connections().size()
	var lang_count:int=Game.lang_changed.get_connections().size()
	main.hud.quit_to_title.emit()
	await frames(20)
	assert_title("title_after_quit_"+label)
	check("old_player_world_freed_"+label,not is_instance_valid(old_player) and not is_instance_valid(old))
	var saved:Variant=Game.read_game_save(Game.SAVE_PATH)
	check("disk_legacy_key_"+label,saved is Dictionary and str(saved["state"]["map"])==key and str(saved["state"]["map"]).begins_with("res://")==false)
	var title:Node=menu_root()
	var backdrop:Node=main.menu_bg
	check("native_continue_"+label,await ui_touch(menu_button("Continue")))
	await frames(10)
	if not is_instance_valid(main.player) or not is_instance_valid(main.world):
		check("continued_world_exists_"+label,false)
		return
	check("continue_exact_scene_feet_state_"+label,main.world.scene_file_path==scene_path(key) and main.world.key==key and main.player.global_position.distance_to(feet)<0.1 and Game.quest_step("q1")=="crypt_inscription" and Game.glen_stage()=="choose" and alive_players()==1 and not is_instance_valid(title) and not is_instance_valid(backdrop),[main.world.scene_file_path,main.player.global_position,feet,Game.quest_step("q1"),Game.glen_stage()])
	check("continue_signal_counts_"+label,Game.stats_changed.get_connections().size()==stats_count and Game.lang_changed.get_connections().size()==lang_count,[stats_count,Game.stats_changed.get_connections().size(),lang_count,Game.lang_changed.get_connections().size()])

func recover_unknown_legacy_key()->void:
	var gold:int=int(Game.state["gold"])
	main.hud.quit_to_title.emit()
	await frames(20)
	Game.state["map"]="nonexistent_old_saved_map"
	Game.state["x"]=23.0
	Game.state["y"]=42.0
	check("write_invalid_legacy_location_fixture",Game.try_save_game())
	check("continue_invalid_legacy_location",await ui_touch(menu_button("Continue")))
	await frames(10)
	check("unknown_saved_map_recovers_without_progress_loss",is_instance_valid(main.world) and main.world.key=="village" and main.world.scene_file_path==scene_path("village") and int(Game.state["gold"])==gold and Game.quest_step("q1")=="crypt_inscription" and Game.glen_stage()=="choose" and alive_players()==1 and str(Game.state["map"])=="village")
