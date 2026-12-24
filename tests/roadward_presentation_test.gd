extends "res://tests/questpointtest.gd"
## Scene visibility/geometry fixture only; real signature and Talk input
## are exercised by the independent Road-Ward native route tests.
const KEY := "camp"
const MARKS := {
	"ConsoleFloor":[Vector2(600,220),Rect2(0,0,84,64)],
	"WarriorFloor":[Vector2(600,355),Rect2(88,0,112,224)],
	"MageFloor":[Vector2(730,340),Rect2(204,0,96,224)],
	"RogueFloor":[Vector2(340,500),Rect2(304,0,56,48)],
	"PaladinFloor":[Vector2(454,575),Rect2(304,52,224,80)],
	"StoneWestFloor":[Vector2(270,580),Rect2(304,136,56,48)],
	"StoneEastFloor":[Vector2(950,550),Rect2(304,136,56,48)],
}
const BRANCH := {"warrior":"WarriorFloor","mage":"MageFloor","rogue":"RogueFloor","paladin":"PaladinFloor"}

func marks_visible(ctl: Node) -> Array:
	var result: Array=[]
	for id in MARKS:
		var s: Sprite2D=ctl.get_node(id)
		if s.is_visible_in_tree():
			result.append(id)
	result.sort()
	return result

func run(m: Node) -> void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	main.start_world()
	await frames(10)
	main.goto_map(KEY,Vector2(610,220))
	await frames(30)
	check("pre_toll_no_authored_rite",not is_instance_valid(main.world.roadward) and not Game.roadward_open())
	for cls in BRANCH:
		Game.new_game(cls)
		Game.Tut.skip()
		Game.toll_set("done","ghost")
		main.player.revive()
		Game.set_lang("fa" if cls in ["warrior","paladin"] else "en")
		main.goto_map(KEY,Vector2(600,220))
		await frames(36)
		var ctl: Node=main.world.roadward
		check("actual_roadward_controller_"+cls,is_instance_valid(ctl) and ctl.scene_file_path=="res://scenes/stages/controllers/roadward.tscn" and ctl.phase=="idle")
		if not is_instance_valid(ctl):
			continue
		var mvalid:=true
		for id in MARKS:
			var n:=ctl.get_node_or_null(id) as Sprite2D
			mvalid=mvalid and n!=null and n.owner==ctl and n.position==MARKS[id][0] and n.region_enabled and n.region_rect==MARKS[id][1] and n.texture!=null and n.texture.get_size()==Vector2(544,232) and n.texture.resource_path=="res://assets/art/Maps/roadward-floor-atlas.svg" and n.centered and n.z_index==-8 and not n.z_as_relative
		check("scene_owned_atlas_geometry_"+cls,mvalid)
		check("idle_console_only_"+cls,marks_visible(ctl)==["ConsoleFloor"],marks_visible(ctl))
		var campaign:=Game.quest_target()
		var old_gold:=int(Game.state.get("gold",0))
		check("real_choice_activates_branch_"+cls,Game.roadward_choose(0))
		await frames(4)
		check("only_selected_branch_visible_"+cls,marks_visible(ctl)==["ConsoleFloor",BRANCH[cls]],marks_visible(ctl))
		check("camp_native_grass_preserved_"+cls,main.world.in_grass(Vector2(210,450)))
		var cold:=Rect2(Vector2(440,575),Vector2(26,34))
		check("cold_strip_only_paladin_"+cls,main.world.on_ice(cold)==(cls=="paladin"))
		check("choice_does_not_replace_campaign_"+cls,Game.quest_target()==campaign and main.world.camp_foes().is_empty() and int(Game.state.get("gold",0))==old_gold)
		check("fallback_choice_same_console_"+cls,Game.roadward_choose(1))
		await frames(4)
		check("fallback_art_only_"+cls,marks_visible(ctl)==["ConsoleFloor","StoneEastFloor","StoneWestFloor"],marks_visible(ctl))
		check("no_fake_cold_in_fallback_"+cls,not main.world.on_ice(cold))
		check("cancel_removes_ritual_elements_"+cls,Game.roadward_choose(2))
		await frames(4)
		check("cancel_only_console_"+cls,marks_visible(ctl)==["ConsoleFloor"] and not is_instance_valid(ctl.effigy) and ctl.phase=="idle")
		Game.state["roadward_claimed"]=true
		main.goto_map(KEY,Vector2(600,220))
		await frames(30)
		ctl=main.world.roadward
		check("claimed_scene_only_console_"+cls,is_instance_valid(ctl) and ctl.phase=="done" and marks_visible(ctl)==["ConsoleFloor"] and not Game.quest_point_available(KEY,"roadward_console"))
	printerr("ROADWARD_PRESENTATION_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)
