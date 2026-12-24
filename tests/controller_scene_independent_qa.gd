extends "res://tests/caravan_fund_independent_qa.gd"
## Independent native controller scene acceptance; disposable profile only.
## Existing full mechanics suites remain the deeper combat/puzzle regressions.
const ROOT := "res://scenes/stages/controllers/"
const CASES:Dictionary={"rostam_training":"training","memory_vault":"vault","damavand_fire_temple":"altars","trial_of_embers":"trial"}

func controller(key:String,label:String)->Node:
	var prop:String=CASES[key]
	var n:Node=main.world.get(prop)
	var count:=0
	for child in main.world.get_children():
		if child.scene_file_path==ROOT+key+".tscn":count+=1
	check(label,is_instance_valid(n) and n.get_parent()==main.world and n.scene_file_path==ROOT+key+".tscn" and n.get("world")==main.world and count==1,[prop,count,n.scene_file_path if is_instance_valid(n) else "none"])
	return n

func exact_name(parent:Node,name:String)->Node:
	var nodes:=parent.find_children(name,"",true,false)
	return nodes[0] if nodes.size()==1 else null

func static_scenes()->void:
	var paths:Dictionary={}
	for key in CASES:
		var path:String=ROOT+key+".tscn"
		var ps:PackedScene=load(path)
		var n:Node=ps.instantiate() if is_instance_valid(ps) else null
		var ok:bool=is_instance_valid(n) and n.scene_file_path==path and n.get_script().resource_path=="res://scripts/"+str(CASES[key])+".gd"
		if ok:
			match key:
				"rostam_training":ok=n.get_node("TrainingPost").owner==n and n.get_node("TrainingPost").position==Vector2(530,236)
				"memory_vault":
					for i in 5:ok=ok and n.get_node("Rimeglass_vault%d"%i).owner==n
					ok=ok and n.get_node("VaultChest/ChestArt").owner==n and n.get_node("VaultChest/ChestArt").texture!=null
				"damavand_fire_temple":
					for i in 3:
						ok=ok and n.get_node("Altar_%d/BrazierArt"%i).owner==n and n.get_node("Altar_%d/BrazierArt"%i).texture!=null and n.get_node("Altar_%d/Flame"%i).owner==n and n.get_node("CarvedRing_%d"%i).owner==n
					ok=ok and n.get_node("TempleChest/ChestArt").texture!=null and n.get_node("TempleChest/Seal").owner==n
				"trial_of_embers":ok=n.get_node("SpawnFallback").owner==n and n.get_node("SpawnFallback").position==Vector2(550,360) and n.get("start_delay")==3.0 and n.get("rest_delay")==5.0
		check("authored_controller_"+key,ok)
		if ok:paths[path]=true
		if is_instance_valid(n):n.free()
	check("four_authored_controller_scene_paths",paths.size()==4)

func tap_pad(id:String,hold:=1)->bool:
	var pad:Control=main.hud.pad
	if not pad.buttons().has(id):return false
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()[id]["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=8;ev.position=pos;ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(hold if down else 2)
	return true

func clear_roamers()->void:
	for foe in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(foe) and foe.world==main.world:foe.queue_free()
	await frames(8)

func start_case(cls:String)->void:
	Game.new_game(cls)
	Game.Tut.skip()
	main.player.revive()
	Game.set_lang("en")
	Game.set_setting("left_hand",false)
	main.player.invuln=99999.0

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():
		check("fresh_disposable_profile",false)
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
	static_scenes()
	await train_case()
	await vault_case()
	await temple_case()
	await trial_case()
	printerr("CONTROLLER_SCENE_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func train_case()->void:
	start_case("warrior")
	Game.Tut.set_step("strike")
	main.goto_map("village",Vector2(530,270))
	await frames(12)
	var n:Node=controller("rostam_training","actual_training_controller")
	if not is_instance_valid(n):return
	var post:Node2D=n.post
	check("real_training_post_one_ysort_node",is_instance_valid(post) and post==exact_name(main.world,"TrainingPost") and post.get_parent()==main.world.ysort and post.position==Vector2(530,236) and post.draw.get_connections().size()==1)
	var hits:int=int(Game.Tut.st().get("hits",0))
	main.player.facing="up"
	check("training_touch_attack",await tap_pad("attack"))
	await frames(55)
	check("training_authored_post_receives_swing",int(Game.Tut.st().get("hits",0))==hits+1 and Game.Tut.step()=="strike")
	var stats_count:int=Game.stats_changed.get_connections().size()
	main.goto_map("forest",Vector2(53,334))
	await frames(12)
	check("training_retires_controller_and_post",not is_instance_valid(n) and not is_instance_valid(post) and main.world.training==null)
	check("training_disk_progress",Game.load_game() and int(Game.Tut.st().get("hits",0))==hits+1)
	main.goto_map("village",Vector2(530,270))
	await frames(12)
	controller("rostam_training","training_new_instance_after_reload")
	check("training_no_duplicate_or_signal_leak",Game.stats_changed.get_connections().size()==stats_count and exact_name(main.world,"TrainingPost")!=null,int(Game.stats_changed.get_connections().size()))

func vault_case()->void:
	start_case("warrior")
	for q in [1,2,3]:Game.set_q(q,"done")
	Game.brann_set("done")
	Game.state["defeated"]={"boss":true,"boss2":true,"matriarch":true,"arbiter":true,"glaciertitan":true}
	Game.Ch2.set_step("shards")
	Game.Ch2.take_shard("judgement")
	Game.Ch2.take_shard("frost")
	Game.Ch2.st()["heart"]="have"
	main.goto_map("sanctum",Vector2(1140,155))
	await frames(10)
	await clear_roamers()
	var v:Node=controller("memory_vault","actual_memory_vault_controller")
	if not is_instance_valid(v):return
	var all:bool=v.cells.size()==5 and v.intact().size()==5
	for c:Dictionary in v.cells:
		var rect:Rect2=c["rect"]
		var node:Node2D=c["node"]
		all=all and node==exact_name(main.world,"Rimeglass_"+str(c["id"])) and node.get_parent()==main.world.ysort and node.position==Vector2(rect.position.x+rect.size.x/2.0,rect.end.y) and node.draw.get_connections().size()==1
	check("vault_five_unique_reparented_cells",all)
	var chest:Node=v.chest["node"]
	check("vault_real_chest_sprite",chest==exact_name(main.world,"VaultChest") and chest.get_parent()==main.world.ysort and chest.get_node("ChestArt").texture!=null)
	var c:Dictionary=v.cells[3]
	var old_cell:Node=c["node"]
	for i in 2:
		main.player.facing="up"
		await tap_pad("attack",32)
		await frames(36)
	var broken:Array=Game.Ch2.st()["vault"].duplicate()
	check("vault_actual_two_heavy_touch_hits",float(c["hp"])<=0.0 and broken.has("vault3") and v.intact().size()==5-broken.size(),[c["hp"],broken])
	main.goto_map("village",Vector2(433,524))
	await frames(12)
	check("vault_controller_props_released",not is_instance_valid(v) and not is_instance_valid(old_cell) and not is_instance_valid(chest) and main.world.vault==null)
	check("vault_broken_cell_saved",Game.load_game() and Game.Ch2.st()["vault"].has("vault3"))
	main.goto_map("sanctum",Vector2(1140,155))
	await frames(12)
	v=controller("memory_vault","vault_reinstantiated")
	var restored:bool=is_instance_valid(v) and v.intact().size()==5-broken.size() and exact_name(main.world,"Rimeglass_vault3")!=null and not v.is_open()
	for restored_cell:Dictionary in v.cells:
		var was_broken:bool=broken.has(restored_cell["id"])
		restored=restored and (float(restored_cell["hp"])<=0.0)==was_broken and is_instance_valid(restored_cell["body"])!=was_broken
	check("vault_saved_cell_geometry_restored",restored,broken)

func temple_case()->void:
	start_case("warrior")
	Game.state["level"]=15;Game.state["weapon"]=6;Game.state["armor"]=5
	for q in [1,2,3]:Game.set_q(q,"done")
	Game.brann_set("done")
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("jewels")
	Game.boss_defeated("kondrow")
	main.goto_map("damavand",Vector2(1060,803))
	await frames(10)
	await clear_roamers()
	var a:Node=controller("damavand_fire_temple","actual_fire_temple_controller")
	if not is_instance_valid(a):return
	var all:bool=a.altars.size()==3
	var i:=0
	for spec:Dictionary in a.altars:
		var flame:Node=spec["node"]
		var altar:Node=flame.get_parent()
		var ring:Node=spec["ring"]
		all=all and altar==exact_name(main.world,"Altar_%d"%i) and altar.get_parent()==main.world.ysort and altar.position==spec["pos"] and altar.get_node("BrazierArt").texture!=null and ring==exact_name(main.world,"CarvedRing_%d"%i) and ring.get_parent()==main.world and ring.z_index==-1 and flame.draw.get_connections().size()==1
		i+=1
	check("temple_three_altar_scene_parts_unique_depth",all)
	var chest:Node=a.chest["node"]
	check("temple_authored_chest_art_and_seal",chest==exact_name(main.world,"TempleChest") and chest.get_parent()==main.world.ysort and chest.get_node("ChestArt").texture!=null and chest.get_node("Seal")==a.chest["seal"])
	main.player.facing="up"
	await tap_pad("attack",32)
	await frames(34)
	check("temple_actual_heavy_touch_lights_only_first",a.lit_count()==1 and not a.solved and not a.is_open(),a.lit_count())
	main.goto_map("village",Vector2(433,524))
	await frames(12)
	check("temple_retires_props_and_controller",not is_instance_valid(a) and not is_instance_valid(chest) and main.world.altars==null)
	main.goto_map("damavand",Vector2(1060,803))
	await frames(12)
	a=controller("damavand_fire_temple","temple_reinstantiated")
	check("temple_unsolved_timed_flame_resets_no_duplicate",is_instance_valid(a) and a.lit_count()==0 and not a.is_open() and exact_name(main.world,"Altar_0")!=null)

func trial_case()->void:
	start_case("warrior")
	Game.set_q(1,"done") # post-Chapter I fixture permits the real gate
	main.goto_map("village",Vector2(433,524))
	await frames(12)
	var gate:Node
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.get_meta("id","")=="arena":gate=n;break
	check("trial_real_village_gate_exists",is_instance_valid(gate))
	if not is_instance_valid(gate):return
	main.goto_map("village",gate.global_position+Vector2(0,36))
	await frames(45)
	check("trial_native_talk_choice",await tap_pad("talk") and main.hud.dialogue.choosing())
	if not main.hud.dialogue.choosing():return
	check("trial_native_choice_enters",await press_choice(0))
	await frames(45)
	if main.world.key!="trial":
		check("trial_scene_loaded",false)
		return
	var tr:Node=controller("trial_of_embers","actual_trial_controller")
	if not is_instance_valid(tr):return
	check("trial_scene_marker_and_timing",tr.spawn_fallback==tr.get_node("SpawnFallback") and tr.spawn_fallback.owner==tr and tr.spawn_fallback.position==Vector2(550,360) and tr.start_delay==3.0 and tr.rest_delay==5.0 and tr.active)
	main.player.invuln=99999.0
	for i in 220:
		if tr.wave==1 and tr.mode=="fighting":break
		await frames(1)
	check("trial_native_countdown_spawns_first_wave",tr.active and tr.wave==1 and tr.mode=="fighting" and tr.foes.size()==4)
	var runs:int=int(Game.trial().get("runs",0))
	check("trial_actual_south_exit",await cross_exit(Vector2.DOWN,"village"))
	check("trial_controller_released_once_and_run_settled",not is_instance_valid(tr) and main.world.trial==null and int(Game.trial().get("runs",0))==runs+1,[runs,Game.trial().get("runs",0)])
