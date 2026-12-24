extends "res://tests/forest_glen_route_test.gd"
const KEY := "shrine_glen_storehouse"

func tap_talk(id: String) -> bool:
	await frames(3)
	var n: Node=main.player.near_npc
	if not is_instance_valid(n) or n.get_meta("id","")!=id:
		return false
	var pad: Control=main.hud.pad
	var point: Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["talk"]["pos"]
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=5
		e.position=point
		e.pressed=down
		get_viewport().push_input(e,true)
		await frames(3)
	return true

func push_until(dir: Vector2, dest: Vector2i) -> bool:
	for i in 300:
		if main.world.shrine.by_id["b0"]["cell"]==dest:
			main.player.joy=Vector2.ZERO
			await frames(20)
			return main.world.shrine.by_id["b0"]["cell"]==dest
		main.player.joy=dir
		await frames(1)
	main.player.joy=Vector2.ZERO
	return false

func way(points: Array) -> bool:
	for p in points:
		if not await walk_to(p,KEY):
			printerr("STALL " + str(main.player.global_position) + " to " + str(p))
			return false
	return true

func run(m: Node) -> void:
	main=m
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(8)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	for cls in ["warrior","mage","rogue","paladin"]:
		await puzzle(cls)
	check("all_classes_completed",results.size()==104)
	printerr("SLUICE_RESULT " + JSON.stringify({"fails": fails,"results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func puzzle(cls: String) -> void:
	Game.new_game(cls)
	Game.Tut.skip()
	main.player.revive()
	Game.set_lang("fa" if cls in ["mage","paladin"] else "en")
	main.goto_map("forest_glen",Vector2(1940,725))
	await frames(45)
	var entered:=await cross_exit(Vector2.RIGHT,KEY)
	check("entry_"+cls,entered)
	check("local_puzzle_guidance_"+cls,Game.objective().contains(Game.t("Push the heavy stone", "سنگ سنگین")) and preload("res://scripts/ui/world_map.gd").region_of(KEY)=="forest" and preload("res://scripts/ui/world_map.gd").marker_region({"map":KEY})=="forest")
	if not entered:return
	var sh: Node=main.world.shrine
	check("no_combat_"+cls,main.world.stats["enemies"]==0 and not sh.door_open and Game.SHRINE_ORDER.size()==7)
	var old_gold := int(Game.state["gold"])
	var old_count := Game.shrines_done()
	var old_q := Game.q(1)
	check("position_for_deadlock_"+cls,await way([Vector2(420,457),Vector2(420,397)]))
	check("push_deadlock_"+cls,await push_until(Vector2.RIGHT,Vector2i(15,9)))
	check("deadlock_wall_"+cls,sh.ch_at(Vector2i(16,9))=="#")
	# move to reset lever via row 10
	check("lever_reach_"+cls,await way([Vector2(580,477),Vector2(145,477),Vector2(145,437)]))
	check("touch_reset_"+cls,await tap_talk("storehouse_reset"))
	check("block_reset_"+cls,sh.by_id["b0"]["cell"]==Vector2i(11,9))
	if not await way([Vector2(340,457)]):
		check("unsolved_exit_reach_"+cls,false);return
	var left_unsolved:=await cross_exit(Vector2.DOWN,"forest_glen")
	check("unsolved_leave_"+cls,left_unsolved and not Game.shrine_done(KEY) and int(Game.state["gold"])==old_gold)
	if not left_unsolved:return
	var returned_unsolved:=await cross_exit(Vector2.RIGHT,KEY)
	check("unsolved_return_"+cls,returned_unsolved and not main.world.shrine.door_open and main.world.shrine.by_id["b0"]["cell"]==Vector2i(11,9))
	if not returned_unsolved:return
	sh=main.world.shrine
	if not await way([Vector2(340,457),Vector2(500,457),Vector2(500,397)]):
		check("right_of_block_"+cls,false);return
	var moved:=await push_until(Vector2.LEFT,Vector2i(8,9))
	check("three_left_"+cls,moved,main.player.global_position)
	if not moved:return
	if not await way([Vector2(380,437),Vector2(340,437)]):
		check("below_block_"+cls,false);return
	moved=await push_until(Vector2.UP,Vector2i(8,4))
	check("five_up_"+cls,moved,main.player.global_position)
	if not moved:return
	if not await way([Vector2(380,237),Vector2(380,197)]):
		check("right_of_plate_"+cls,false);return
	moved=await push_until(Vector2.LEFT,Vector2i(6,4))
	check("two_left_plate_"+cls,moved and sh.door_open,main.player.global_position)
	if not moved:return
	await frames(30)
	if not await way([Vector2(340,197),Vector2(340,117),Vector2(340,111)]):
		check("altar_reach_"+cls,false);return
	# Force a real filesystem failure in this test's isolated profile only.
	var block_path := ProjectSettings.globalize_path(Game.SAVE_PATH + ".tmp")
	check("blocked_save_setup_"+cls,DirAccess.make_dir_absolute(block_path)==OK)
	check("failed_claim_touch_"+cls,await tap_talk("altar"))
	check("failed_claim_rollback_"+cls,not Game.shrine_done(KEY) and int(Game.state["gold"])==old_gold)
	check("unblock_save_"+cls,DirAccess.remove_absolute(block_path)==OK)
	check("touch_claim_"+cls,await tap_talk("altar"))
	check("reward_once_"+cls,Game.shrine_done(KEY) and int(Game.state["gold"])==old_gold+15 and Game.shrines_done()==old_count and Game.q(1)==old_q and not main.hud.dialogue.choosing())
	check("local_return_guidance_"+cls,Game.objective().contains(Game.t("Return south", "از راه جنوب")))
	check("saved_reward_"+cls,Game.load_game() and Game.shrine_done(KEY) and int(Game.state["gold"])==old_gold+15)
	check("repeat_talk_"+cls,await tap_talk("altar") and int(Game.state["gold"])==old_gold+15)
	if not await way([Vector2(340,197),Vector2(340,297),Vector2(340,457)]):
		check("exit_reach_"+cls,false);return
	var exited:=await cross_exit(Vector2.DOWN,"forest_glen")
	check("return_"+cls,exited and main.player.global_position.distance_to(Vector2(1940,725))<10.0)
	if not exited:return
	check("reentry_"+cls,await cross_exit(Vector2.RIGHT,KEY))
	check("persist_"+cls,main.world.shrine.door_open and Game.shrine_done(KEY) and int(Game.state["gold"])==old_gold+15 and Game.shrines_done()==old_count and Game.glen_stage()=="")
