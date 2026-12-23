extends "res://tests/caravan_relay_test.gd"
## Native normal input through the optional Ice Archive. No direct damage,
## freeze, melt or plate calls; deterministic save failure and wet reload.
const ARCHIVE := "shrine_sanctum_icearchive"

func sh() -> Node:
	return main.world.shrine

func walk_ice(ps: Array, tag: String) -> bool:
	for p in ps:
		if not await touch_move(p):
			check("route_blocked_"+tag,false,[p,main.player.global_position,sh()._safe])
			return false
	return true

func strike(dir: Vector2) -> void:
	var p: Node=main.player
	p.joy=dir
	await frames(1)
	p.joy=Vector2.ZERO
	await frames(1)
	var pad: Control=main.hud.pad
	if not pad.buttons().has("attack"):return
	var pos: Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["attack"]["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=8
		ev.position=pos
		ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(2)
	await frames(24)

func talk_meta(id: String, tablet_idx := -1) -> bool:
	var n: Node=main.player.near_npc
	if not is_instance_valid(n) or n.get_meta("id","")!=id or (tablet_idx>=0 and int(n.get_meta("archive_tablet_index",-1))!=tablet_idx):
		return false
	var pad: Control=main.hud.pad
	if not pad.buttons().has("talk"):return false
	var pos: Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["talk"]["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=9
		ev.position=pos
		ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(2)
	if tablet_idx>=0:
		var tabs: Array=Game.shrine_def(ARCHIVE)["tablets"]
		var expected:=Game.t(str(tabs[tablet_idx][0]),str(tabs[tablet_idx][1]))
		var good: bool=main.hud.dialogue.visible and main.hud.dialogue.lines==[expected]
		if main.hud.dialogue.visible:await finish_dialogue()
		return good
	return true

func freeze_north(tag: String) -> bool:
	if not await walk_ice([Vector2(780,225)],tag+"_crystal"):return false
	await strike(Vector2.DOWN)
	check("real_frost_source_"+tag,sh().frost_t>0.0,sh().frost_t)
	if sh().frost_t<=0.0:return false
	if not await walk_ice([Vector2(900,274)],tag+"_bank"):return false
	await strike(Vector2.DOWN)
	check("real_first_cell_frozen_"+tag,sh().water[Vector2i(22,7)]["ice"]>0.0)
	if not await walk_ice([Vector2(900,310)],tag+"_row_one"):return false
	await strike(Vector2.DOWN)
	check("real_second_cell_frozen_"+tag,sh().water[Vector2i(22,8)]["ice"]>0.0)
	return true

func run(m: Node) -> void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(9)
	for k in ["sound","music","shake"]:
		Game.set_setting(k,false)
	Game.set_setting("fx",0)
	for cls in ["warrior","mage","rogue","paladin"]:
		await native_case(cls)
	# After the completed south return, take the genuine parent gate again;
	# it must start at the north stair, not the previous vault checkpoint.
	if main.world.key=="sanctum":
		check("physical_archive_reentry",await touch_move(Vector2(725,1020),ARCHIVE))
		await frames(8)
		if main.world.key==ARCHIVE:
			check("claimed_reentry_at_north_not_forward",main.player.global_position.distance_to(Vector2(900,95))<10.0 and sh().door_open and Game.shrine_done(ARCHIVE) and sh().water[Vector2i(22,7)]["ice"]==0.0 and int(Game.state["gold"])==90)
			check("physical_north_return",await touch_move(Vector2(900,-20),"sanctum") and main.world.key=="sanctum" and main.player.global_position.distance_to(Vector2(725,965))<10.0 and int(Game.state["gold"])==90)
	check("canonical_seven_unchanged",Game.SHRINE_ORDER.size()==7 and ARCHIVE not in Game.SHRINE_ORDER and Game.shrines_done()==0)
	print("ICE_ARCHIVE_RESULT "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func native_case(cls: String) -> void:
	main._quit_to_title()
	await frames(8)
	Game.new_game(cls)
	Game.Tut.skip()
	Game.set_lang("fa" if cls in ["mage","paladin"] else "en")
	Game.set_setting("left_hand",cls in ["rogue","paladin"])
	Game.state["gold"]=70
	Game.state["map"]=ARCHIVE
	Game.state["x"]=900.0
	Game.state["y"]=95.0
	Game.save_game()
	main._on_start("",true)
	await frames(12)
	var p: Node=main.player
	var hp0:=Game.hp
	check("real_controller_and_start_"+cls,main.world.key==ARCHIVE and sh().scene_file_path=="res://scenes/stages/controllers/shrines/shrine_sanctum_icearchive.tscn" and sh().water.size()==18 and p.global_position.distance_to(Vector2(900,95))<2.0)
	check("distant_cache_denied_"+cls,sh().claim().is_empty() and not Game.shrine_done(ARCHIVE))
	if not await walk_ice([Vector2(900,110)],cls+"_tablet1"):return
	check("actual_tablet_one_"+cls,await talk_meta("tablet",0))
	if cls=="warrior":
		if not await walk_ice([Vector2(820,120),Vector2(820,225),Vector2(900,274)],cls+"_dry_block"):return
		p.joy=Vector2.DOWN
		await frames(36)
		p.joy=Vector2.ZERO
		check("unfrozen_first_boundary_no_damage",p.global_position.y<=280.0 and Game.hp==hp0 and sh().archive_dry_feet(sh()._safe))
	if not await freeze_north(cls):return
	if cls=="warrior":
		if not await walk_ice([Vector2(900,334)],cls+"_straddle"):return
		var safe:Vector2=sh()._safe
		check("full_body_two_frozen_rows",p.body_rect().intersects(sh().cell_rect(Vector2i(22,7))) and sh().cell_rect(Vector2i(22,8)).has_point(p.global_position-Vector2(0,4)))
		for i in 900:
			if sh().water[Vector2i(22,7)]["ice"]<=0.0:break
			await frames(1)
		check("real_timed_thaw_full_body_recovery",p.global_position.distance_to(safe)<2.0 and Game.hp==hp0 and sh().water[Vector2i(22,8)]["ice"]>0.0 and sh().archive_dry_feet(p.global_position),[p.global_position,safe,sh().water[Vector2i(22,8)]["ice"]])
		if not await freeze_north(cls+"_retry"):return
		# Save while on frozen cells. Continue must return to the last dry
		# checkpoint instead of landing on now-thawed water.
		var dry:Vector2=sh()._safe
		main._quit_to_title()
		await frames(8)
		main._on_start("",true)
		await frames(12)
		p=main.player
		check("wet_continue_back_to_dry_no_damage",main.world.key==ARCHIVE and p.global_position.distance_to(dry)<2.0 and Game.hp==hp0 and sh().water[Vector2i(22,7)]["ice"]==0.0)
		if not await freeze_north(cls+"_after_continue"):return
	if not await walk_ice([Vector2(900,400)],cls+"_first_south"):return
	check("actual_first_crossing_dry_"+cls,p.global_position.y>=394.0 and sh().archive_dry_feet(p.global_position) and Game.hp==hp0)
	if not await walk_ice([Vector2(900,510),Vector2(530,530),Vector2(500,510)],cls+"_tablet2"):return
	check("actual_tablet_two_"+cls,await talk_meta("tablet",1))
	if not await walk_ice([Vector2(260,540)],cls+"_second_crystal"):return
	await strike(Vector2.DOWN)
	if not await walk_ice([Vector2(400,594)],cls+"_canal2"):return
	await strike(Vector2.DOWN)
	if not await walk_ice([Vector2(400,686)],cls+"_island"):return
	check("actual_dry_refuge_"+cls,sh().archive_dry_feet(p.global_position) and Game.hp==hp0)
	# Intentionally wait out the frost on the island, then use its own crystal.
	if cls=="warrior":
		for i in 600:
			if sh().frost_t<=0.0:break
			await frames(1)
		check("island_recharge_after_expiry",sh().frost_t<=0.0 and sh().archive_dry_feet(p.global_position))
	if not await walk_ice([Vector2(377,686)],cls+"_island_crystal"):return
	await strike(Vector2.LEFT)
	check("actual_island_recharge_"+cls,sh().frost_t>0.0)
	if not await walk_ice([Vector2(400,714)],cls+"_island_edge"):return
	await strike(Vector2.DOWN)
	if not await walk_ice([Vector2(400,805)],cls+"_far_bank"):return
	check("actual_second_crossing_dry_"+cls,Game.hp==hp0 and sh().archive_dry_feet(p.global_position))
	if not await walk_ice([Vector2(400,932),Vector2(1380,915)],cls+"_tablet3"):return
	check("actual_tablet_three_"+cls,await talk_meta("tablet",2))
	if not await walk_ice([Vector2(1220,932),Vector2(1220,943)],cls+"_heat"):return
	await strike(Vector2.DOWN)
	check("actual_flame_source_"+cls,sh().fire_t>0.0 and sh().frost_t==0.0)
	if not await walk_ice([Vector2(1340,994)],cls+"_ice_gate"):return
	if cls=="warrior":
		var tmp:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		check("block_melt_save",DirAccess.make_dir_absolute(tmp)==OK)
		await strike(Vector2.DOWN)
		check("failed_melt_no_collision_open",sh().by_id["icewall_1"]["on"] and sh()._archive_melted_ids().is_empty())
		check("restore_melt_save",DirAccess.remove_absolute(tmp)==OK)
	await strike(Vector2.DOWN)
	check("actual_melt_"+cls,not sh().by_id["icewall_1"]["on"] and "icewall_1" in sh()._archive_melted_ids())
	if not await walk_ice([Vector2(1340,1080),Vector2(1300,1130)],cls+"_through_gate"):return
	if cls=="warrior":
		main._quit_to_title()
		await frames(8)
		main._on_start("",true)
		await frames(12)
		p=main.player
		check("melt_and_far_shore_continue",not sh().by_id["icewall_1"]["on"] and p.global_position.y>1040.0 and Game.hp==hp0)
		var tmp:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		check("block_plate_save",DirAccess.make_dir_absolute(tmp)==OK)
		if not await walk_ice([Vector2(1300,1190)],cls+"_plate_failure"):return
		check("failed_plate_no_door",not sh().door_open and sh()._archive_door_blocked and sh().by_id["door"]["on"])
		check("restore_plate_save",DirAccess.remove_absolute(tmp)==OK)
		await frames(20)
		check("plate_no_auto_save_retry",not sh().door_open)
		if not await walk_ice([Vector2(1300,1130)],cls+"_plate_step_off"):return
	if not await walk_ice([Vector2(1300,1190)],cls+"_plate"):return
	check("actual_plate_opens_door_"+cls,sh().door_open and bool(Game.shrine(ARCHIVE).get("door",false)) and sh().claim().is_empty())
	if not await walk_ice([Vector2(1370,1154),Vector2(1470,1154),Vector2(1500,1156)],cls+"_vault"):return
	if cls=="warrior":
		var tmp:=ProjectSettings.globalize_path(Game.SAVE_PATH+".tmp")
		check("block_cache_save",DirAccess.make_dir_absolute(tmp)==OK)
		check("failed_cache_claim_rollback",await talk_meta("altar") and not Game.shrine_done(ARCHIVE) and int(Game.state["gold"])==70)
		check("restore_cache_save",DirAccess.remove_absolute(tmp)==OK)
	check("actual_cache_once_"+cls,await talk_meta("altar") and Game.shrine_done(ARCHIVE) and int(Game.state["gold"])==90 and sh().claim().is_empty())
	check("no_damage_no_sigil_"+cls,Game.hp==hp0 and Game.shrines_done()==0 and str(Game.shrine(ARCHIVE).get("gift",""))=="")
	if not await walk_ice([Vector2(1500,1190),Vector2(1540,1230)],cls+"_tablet4"):return
	check("actual_tablet_four_"+cls,await talk_meta("tablet",3))
	check("physical_south_return_"+cls,await touch_move(Vector2(1500,1290),"sanctum") and main.world.key=="sanctum" and main.player.global_position.distance_to(Vector2(725,965))<10.0 and int(Game.state["gold"])==90)
