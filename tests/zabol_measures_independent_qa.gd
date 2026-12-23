extends "res://tests/caravan_cargo_independent_qa.gd"
## Real native simulated touch / joystick in expanded Zabol, isolated profile.
## New-game and old campaign checkpoint setup only; transaction success always
## via contextual Talk or actual dialogue buttons, never direct setters.
const ZABOL:="village"
var ctl:Node
const PARCELS:={"a":Vector2(300,875),"b":Vector2(450,825),"c":Vector2(600,875)}
const WEIGHTS:={1:Vector2(320,970),3:Vector2(450,995),5:Vector2(580,970)}
const INSPECT:=Vector2(450,1150)
const HERB:=Vector2(285,1180)
const ESSENCE:=Vector2(615,1180)

func state_m()->Dictionary:return Game.call("measures_record")
func measured()->Dictionary:return state_m().get("measured",{})
func audited()->bool:return bool(state_m().get("audited",false))
func owned()->Array:return [money(),Game.herbs(),Game.essence(),potions(),int(Game.state.get("xp",0))]

func action_tap(id:String,hold_frames:=2)->bool:
	var pad:Control=main.hud.pad
	if not pad.buttons().has(id):return false
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()[id]["pos"]
	var down:=InputEventScreenTouch.new();down.index=8;down.position=pos;down.pressed=true
	get_viewport().push_input(down,true)
	var ok:bool=pad.held.get(8,"")==id
	await frames(hold_frames)
	var up:=InputEventScreenTouch.new();up.index=8;up.position=pos;up.pressed=false
	get_viewport().push_input(up,true);await frames(3)
	return ok

func path(points:Array,label:String,key:=ZABOL)->bool:
	for p:Vector2 in points:
		if not await walk_to(p,key):check(label+"_walk",false,[p,main.player.global_position,main.world.key]);return false
	return true

func bind_measures()->bool:
	ctl=main.world.get("measures")
	return is_instance_valid(ctl)

func nearby(id:String)->bool:
	var n:Node=main.player.near_npc
	return is_instance_valid(n) and (n.get_meta("point_id","")==id or n.get_meta("id","")==id)

func interact(id:String)->bool:
	return nearby(id) and await action_tap("talk")

func run(m:Node)->void:
	main=m;process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():get_tree().quit(2);return
	Game.new_game("warrior");Game.Tut.skip();main.start_world();await frames(12)
	Game.set_setting("sound",false);Game.set_setting("music",false);Game.set_setting("fx",0)
	for cls in ["warrior","mage","rogue","paladin"]:await case(cls)
	await scope_cases()
	printerr("ZABOL_MEASURES_INDEPENDENT_JSON "+JSON.stringify({"fails":fails,"results":results}));get_tree().quit(0 if fails.is_empty() else 1)

func setup(cls:String)->void:
	seed(123)
	Game.new_game(cls);Game.Tut.skip();main.player.revive()
	Game.state["gold"]=19 if cls=="mage" else 100;Game.state["herbs"]=0;Game.state["essence"]=0
	Game.set_lang("fa" if cls in ["warrior","paladin"] else "en");Game.set_setting("left_hand",cls in ["mage","paladin"])
	get_tree().root.size=Vector2i(854,400) if cls in ["warrior","paladin"] else Vector2i(1280,576)

func case(cls:String)->void:
	setup(cls)
	main.goto_map(ZABOL,Vector2(433,524));await frames(45)
	check(cls+"_same_village",main.world.key==ZABOL and main.world.scene_file_path=="res://scenes/maps/village.tscn" and main.world.size==Vector2(900,1350))
	var north:=main.world.get_node_or_null("Ground") as Sprite2D
	var south:=main.world.get_node_or_null("SouthDistrictGround") as Sprite2D
	check(cls+"_dual_ground_authored",is_instance_valid(north) and is_instance_valid(south) and north.owner==main.world and south.owner==main.world and north.texture.resource_path=="res://assets/art/Maps/village_ground.svg" and north.texture.get_size()*north.scale==Vector2(900,650) and south.position==Vector2(0,650) and south.texture.resource_path=="res://assets/art/Maps/zabol_south_ground.webp" and south.texture.get_size()*south.scale==Vector2(900,700))
	check(cls+"_old_spawn_clear",main.player.global_position.distance_to(Vector2(433,524))<3)
	if not await path([Vector2(540,575),Vector2(540,710),Vector2(540,775),Vector2(450,825)],cls+"_south_entry"):return
	check(cls+"_cross_old_boundary_without_portal",main.world.key==ZABOL and main.player.global_position.y>650 and bind_measures())
	if not is_instance_valid(ctl):return
	check(cls+"_authored_controller",ctl.scene_file_path=="res://scenes/stages/controllers/zabol_measures.tscn" and ctl.get_node("ScaleDisplay").owner==ctl and ctl.get_node("Readout").owner==ctl and ctl.z_index==-1 and ctl.get_node("Readout").z_index==4 and not ctl.get_node("Readout").z_as_relative)
	# Cabinet is a real solid, not decorative art: direct movement south from B stops.
	joystick_touch(true);joystick_drag(Vector2.DOWN)
	var slides:=0
	for i in 30:
		await frames(1);slides+=main.player.get_slide_collision_count()
	joystick_touch(false);await frames(3)
	check(cls+"_native_scale_collider",slides>0 and main.player.global_position.y<=850.5 and main.world.wall_hit(Rect2(408,853,84,44)),[main.player.global_position,slides])
	if not await path([Vector2(450,825)],cls+"_scale_detour"):return
	var before:=owned()
	var tmp:String=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
	var quest0:=Game.quest_step("q1")
	# First prove early inspector cannot certify unmeasured parcels.
	if not await path([Vector2(540,825),Vector2(540,935),INSPECT],cls+"_premature_inspector"):return
	await choose_at("measure_inspector",1)
	if main.hud.dialogue.visible:await finish_dialogue()
	check(cls+"_premature_audit_denied",not audited() and measured().is_empty() and owned()==before and Game.measures_stock("herb")==0 and Game.measures_stock("essence")==0 and not Game.state.has("zabol_measures"))
	check(cls+"_distant_weight_rejected",not ctl.toggle_weight(5,main.player) and ctl.weight_selected.is_empty())
	# For each parcel select then walk around the real cabinet to the weight stands.
	for parcel in ["a","b","c"]:
		if not await go_to_parcel(parcel,cls+"_"+parcel):return
		check(cls+"_select_"+parcel,await interact("measure_parcel_"+parcel) and ctl.selected==parcel.to_upper() and ctl.weight_selected.is_empty() and ctl.weight_sum()==0)
		if not await leave_parcel(parcel,cls+"_leave_"+parcel):return
		if cls=="warrior" and parcel=="a":
			if not await path([WEIGHTS[5]],"heavier_probe"):return
			check("heavy_weight_no_measurement",await interact("measure_weight_5") and ctl.weight_sum()==5 and ctl.balance_state()=="heavier" and ctl.beam_angle()>0.0 and not measured().has("A"))
			check("native_remove_heavy",await interact("measure_weight_5") and ctl.weight_sum()==0 and ctl.balance_state()=="lighter")
		var mass:Array={"a":[1,3],"b":[5],"c":[3,5]}[parcel]
		for weight:int in mass:
			if not await path([WEIGHTS[weight]],cls+"_weight_"+str(weight)):return
			if cls=="warrior" and parcel=="a" and weight==3:
				check("block_balance_save",DirAccess.make_dir_absolute(tmp)==OK)
				check("failed_balance_preserves_record",await interact("measure_weight_3") and ctl.balance_state()=="balanced" and not measured().has("A") and not Game.state.has("zabol_measures"))
				check("unblock_balance_save",DirAccess.remove_absolute(tmp)==OK)
				check("native_balance_retry_toggle_off",await interact("measure_weight_3") and ctl.balance_state()=="lighter")
			check(cls+"_toggle_"+parcel+str(weight),await interact("measure_weight_"+str(weight)))
			if parcel=="a" and weight==1:check(cls+"_light_no_measurement",ctl.balance_state()=="lighter" and ctl.beam_angle()<0.0 and ctl.weight_sum()==1 and not measured().has("A"))
			if main.hud.dialogue.visible:await finish_dialogue()
		check(cls+"_balanced_"+parcel,ctl.balance_state()=="balanced" and is_zero_approx(ctl.beam_angle()) and measured().has(parcel.to_upper()) and int(measured().get(parcel.to_upper(),0))==int({"a":4,"b":5,"c":8}[parcel]),measured())
		if parcel=="a":
			await frames(6)
			var readout:Label=ctl.get_node("Readout")
			var r:Rect2=readout.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,readout.size)
			var blockers:Array[Rect2]=main.hud.pad.clue_label_blockers()
			var overlap:=blockers.any(func(b):return b.intersects(r))
			var safe:=get_viewport().get_visible_rect().grow(-4.0)
			check(cls+"_readable_live_scale",readout.is_visible_in_tree() and safe.encloses(r) and not overlap and readout.text.contains(Game.t("Level","متعادل")) and readout.text.contains(Game.num(4)),[readout.text,r,safe,overlap])
			if cls=="mage":
				check("partial_actual_disk_reload",Game.load_game() and measured()=={"A":4} and not audited() and owned()==before)
				await frames(6)
				check("partial_reload_clears_physical_scale",ctl.selected=="" and ctl.weight_selected.is_empty() and ctl.balance_state()=="empty")
	check(cls+"_no_free_award",owned()==before and not audited() and Game.quest_step("q1")==quest0)
	if not await path([INSPECT],cls+"_audit"):return
	check(cls+"_wrong_label_rejected",await choose_at("measure_inspector",0) and not audited())
	if main.hud.dialogue.visible:await finish_dialogue()
	if cls=="warrior":
		check("block_audit_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_audit_rollback",await choose_at("measure_inspector",1) and not audited() and measured().size()==3 and owned()==before)
		if main.hud.dialogue.visible:await finish_dialogue()
		check("unblock_audit_save",DirAccess.remove_absolute(tmp)==OK)
	check(cls+"_correct_audit",await choose_at("measure_inspector",1) and audited() and owned()==before)
	if main.hud.dialogue.visible:await finish_dialogue()
	check(cls+"_initial_base_stock",Game.measures_stock("herb")==2 and Game.measures_stock("essence")==1 and not Game.quest_point_available(ZABOL,"measure_parcel_a") and not Game.quest_point_available(ZABOL,"measure_weight_1") and Game.quest_point_available(ZABOL,"measure_herb"))
	check(cls+"_distant_purchase_denied",Game.measures_buy("herb")=="denied" and owned()==before)
	check(cls+"_repeat_audit_read_only",await interact("measure_inspector") and main.hud.dialogue.visible and not main.hud.dialogue.choosing())
	if main.hud.dialogue.visible:await finish_dialogue()
	check(cls+"_audit_no_second_award",audited() and owned()==before and Game.measures_stock("herb")==2)
	if not await path([HERB],cls+"_herb"):return
	check(cls+"_cancel_exchange",await choose_at("measure_herb",1) and owned()==before)
	if main.hud.dialogue.visible:await finish_dialogue()
	if cls=="warrior":
		check("actual_canceled_buy_touch",await choose_at("measure_herb",0,true) and owned()==before and main.hud.dialogue.choosing())
		if main.hud.dialogue.choosing():await press_choice(1)
		check(cls+"_block_exchange",DirAccess.make_dir_absolute(tmp)==OK)
		check(cls+"_exchange_rollback",await choose_at("measure_herb",0) and owned()==before)
		if main.hud.dialogue.visible:await finish_dialogue()
		check(cls+"_unblock_exchange",DirAccess.remove_absolute(tmp)==OK)
	for i in 2:
		check(cls+"_buy_herb_"+str(i),await choose_at("measure_herb",0) and Game.herbs()==int(before[1])+i+1 and money()==int(before[0])-6*(i+1))
		if main.hud.dialogue.visible:await finish_dialogue()
	var after_herbs:=owned()
	await choose_at("measure_herb",0)
	if main.hud.dialogue.visible:await finish_dialogue()
	check(cls+"_stock_cap",owned()==after_herbs)
	if not await path([ESSENCE],cls+"_essence"):return
	await choose_at("measure_essence",0)
	if main.hud.dialogue.visible:await finish_dialogue()
	check(cls+"_essence_exact_price_or_insufficient",owned()==after_herbs if cls=="mage" else (Game.essence()==int(before[2])+1 and money()==int(after_herbs[0])-20),owned())
	var bought0:=owned()
	await choose_at("measure_essence",0)
	if main.hud.dialogue.visible:await finish_dialogue()
	check(cls+"_no_oversell",owned()==bought0)
	check(cls+"_disk_state",Game.load_game() and audited() and measured().size()==3 and owned()==bought0)
	if cls=="warrior":
		if not await old_caravan_roundtrip(cls):return
		check(cls+"_old_gate_preserves_audit",audited() and measured().size()==3 and owned()==bought0)
		if not await old_forest_roundtrip(cls):return
	elif cls=="paladin":await milestone_case(bought0)


func go_to_parcel(parcel:String,label:String)->bool:
	match parcel:
		"a":return await path([Vector2(300,935),PARCELS[parcel]],label)
		"b":return await path([Vector2(540,935),Vector2(540,825),PARCELS[parcel]],label)
		"c":return await path([Vector2(600,935),PARCELS[parcel]],label)
	return false

func leave_parcel(parcel:String,label:String)->bool:
	match parcel:
		"a":return await path([Vector2(300,935)],label)
		"b":return await path([Vector2(540,825),Vector2(540,935)],label)
		"c":return await path([Vector2(600,935)],label)
	return false

func choose_at(id:String,index:int,cancel:=false)->bool:
	if not await interact(id) or not main.hud.dialogue.choosing():return false
	if not await press_choice(index,cancel):
		# Disabled purchase remains in choice; close via the actual Leave button.
		if main.hud.dialogue.choosing():await press_choice(main.hud.dialogue._choice_box.get_child_count()-1)
		return false
	await frames(3)
	return true

func old_caravan_roundtrip(label:String)->bool:
	if not await path([Vector2(540,1000),Vector2(540,825),Vector2(540,710),Vector2(540,575),Vector2(740,605)],label+"_old_gate"):return false
	var left:=await cross_exit(Vector2.DOWN,"zabol_caravanserai")
	check(label+"_actual_old_caravan_gate",left and main.player.global_position.distance_to(Vector2(740,95))<3,[main.world.key,main.player.global_position])
	if not left:return false
	var returned:=await cross_exit(Vector2.UP,ZABOL)
	check(label+"_actual_old_caravan_return",returned and main.player.global_position.distance_to(Vector2(740,575))<3,[main.world.key,main.player.global_position])
	if not returned:return false
	if not await path([Vector2(540,575),Vector2(540,710),Vector2(540,825),Vector2(540,935)],label+"_return_south"):return false
	return bind_measures()

func old_forest_roundtrip(label:String)->bool:
	if not await path([Vector2(540,1000),Vector2(540,825),Vector2(540,710),Vector2(540,575),Vector2(540,365),Vector2(470,350)],label+"_zal"):return false
	check(label+"_old_zal_native",await interact("elder") and main.hud.dialogue.visible)
	if main.hud.dialogue.visible:await finish_dialogue()
	check(label+"_old_q1_start",Game.q(1)=="active" and Game.quest_step("q1")=="forest_clues")
	if not await path([Vector2(540,365),Vector2(860,320)],label+"_forest_gate"):return false
	var left:=await cross_exit(Vector2.RIGHT,"forest")
	check(label+"_actual_old_forest_gate",left,[main.world.key,main.player.global_position])
	if not left:return false
	# Ordinary unchanged forest entry, immediate physical west return, no enemy removals.
	var returned:=await cross_exit(Vector2.LEFT,ZABOL)
	check(label+"_actual_old_forest_return",returned,[main.world.key,main.player.global_position])
	return returned

func milestone_case(before:Array)->void:
	# Legacy earned chapter checkpoint, not a simulated campaign fight.
	# Existing chapter flags are legitimate inputs to deterministic stock policy.
	for q in [1,2,3]:Game.set_q(q,"done")
	check("chapter1_new_stock",Game.measures_stock("herb")==2 and Game.measures_stock("essence")==1)
	if not await path([HERB],"chapter1_herb"):return
	check("chapter1_real_purchase",await choose_at("measure_herb",0) and Game.herbs()==int(before[1])+1 and money()==int(before[0])-6 and Game.measures_stock("herb")==1)
	if main.hud.dialogue.visible:await finish_dialogue()
	var after:=owned()
	var st0:=state_m().duplicate(true)
	Game.start_ng()
	check("ng_retains_paid_inventory",Game.herbs()==int(after[1]) and money()==int(after[0]) and audited() and measured().size()==3 and Game.measures_stock("herb")==1 and state_m().get("bought")==st0.get("bought"),state_m())
	main.goto_map(ZABOL,Vector2(433,524));await frames(45)
	check("ng_same_village_resources",bind_measures() and Game.measures_stock("herb")==1 and audited())
	for q in [1,2,3]:Game.set_q(q,"done")
	check("ng_no_repeat_stock_milestone",Game.measures_stock("herb")==1 and Game.measures_stock("essence")==1)
	# The remaining chapter flags are staged as a legacy completion checkpoint.
	Game.Ch2.set_step("done");Game.Ch3.set_step("done");Game.Ch4.set_step("done")
	check("all_chapter_stock_finite",Game.measures_stock("herb")==7 and Game.measures_stock("essence")==4 and state_m().get("milestones").size()==4,state_m())

func scope_cases()->void:
	var owned0:=owned();var record:=state_m().duplicate(true)
	Game.rehearsal=true
	main.goto_map(ZABOL,Vector2(450,1150));await frames(45)
	check("rehearsal_no_measures",not is_instance_valid(main.world.get("measures")) and not Game.quest_point_available(ZABOL,"measure_herb") and owned()==owned0 and state_m()==record)
	Game.rehearsal=false
	Game.Ch2.set_step("done")
	main.goto_map("sanctum",Vector2(613,590));await frames(30)
	main.start_rush()
	for i in 300:
		if main.world.key=="dungeon" and main.world.rush:break
		await frames(1)
	check("actual_rush_no_measures",main.world.key=="dungeon" and main.world.rush and not is_instance_valid(main.world.get("measures")) and not Game.quest_point_available(ZABOL,"measure_herb"))
	if is_instance_valid(main.rush_run):main.rush_run.abort()
	await frames(30)
	main.show_menu();await frames(30)
	check("title_no_measures",is_instance_valid(main.menu_bg) and main.menu_bg.key==ZABOL and not is_instance_valid(main.menu_bg.get("measures")))
