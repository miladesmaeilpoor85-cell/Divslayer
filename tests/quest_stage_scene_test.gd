extends Node
## Registry parity and actual shared-map stage activation; existing route
## suites separately cover Talk, quest choices and real movement in depth.
const StageScenes = preload("res://scripts/quest_stage_scene_registry.gd")
var failures := 0
var checks := 0
var main: Node
var hero: Node

func check(label: String, ok: bool, detail: Variant = "") -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + label + " " + str(detail))

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func current_points() -> Dictionary:
	var points := {}
	for node in get_tree().get_nodes_in_group("quest_points"):
		if is_instance_valid(node) and node.get_parent() == main.world.ysort:
			var id := str(node.get_meta("point_id", ""))
			if points.has(id):
				check("no_duplicate_point_" + id, false)
			points[id] = node
	return points

func live_stage(label: String, expected: Array) -> void:
	# Two extra notifications must not create duplicates or replace the map/hero.
	var world: Node = main.world
	var before := current_points()
	Game.stats_changed.emit()
	Game.stats_changed.emit()
	var nodes := current_points()
	var active: Array = []
	for id in nodes:
		var node: Node2D = nodes[id]
		if node.visible:
			active.append(id)
		var point := Game.quest_point_definition(world.key, str(id))
		check(label + "_scene_identity_" + str(id), node.scene_file_path == StageScenes.scene_path(world.key, str(id))
			and node.get_meta("stage_key") == StageScenes.stage_id(point)
			and node.position.is_equal_approx(Vector2(float(point["x"]),float(point["y"])))
			and node.is_in_group("npcs") == node.visible
			and node.get_node("NamePlate").text == Game.t(str(point["title_en"]),str(point["title_fa"]))
			and is_same(node,before[id]))
	active.sort()
	expected.sort()
	check(label + "_active_exact", active == expected, active)
	check(label + "_same_world_and_hero", main.world == world and main.player == hero and get_tree().get_nodes_in_group("player").size() == 1)

func run(m: Node) -> void:
	main = m
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_lang("en")
	for k in ["sound","music","shake"]:
		Game.set_setting(k,false)
	# Both directions of parity: every data point has a unique resource and
	# every registry key appears in data. Instantiate real PackedScenes.
	var keys: Array[String] = []
	var paths: Array[String] = []
	for map_key in Game.quest_point_database():
		for point in Game.quest_points_for_map(str(map_key)):
			var id := str(point["id"])
			keys.append(str(map_key) + "/" + id)
			var node := StageScenes.instantiate_point(str(map_key),point)
			var path := StageScenes.scene_path(str(map_key),id)
			check("authored_" + id, is_instance_valid(node) and path not in paths
				and node.scene_file_path == path and node.stage_map_key == str(map_key)
				and node.stage_point_id == id and node.stage_key == StageScenes.stage_id(point)
				and node.position == Vector2(float(point["x"]),float(point["y"]))
				and node.has_node("QuestGlyph") and node.has_node("NamePlate") and node.has_node("TalkHint"))
			paths.append(path)
			if is_instance_valid(node):
				node.free()
	var registry_keys := StageScenes.SCENES.keys()
	keys.sort()
	registry_keys.sort()
	check("registry_exactly_matches_quest_data", keys == registry_keys, keys)
	main.start_world()
	await frames(5)
	hero = main.player
	hero.invuln = 99999
	# Registry lifecycle fixture: actual controller and points, with direct
	# positioning for metadata/identity only. Separate suites use real touch
	# routes and weigh, choose, purchase and save.
	live_stage("zabol_measures_unstarted",["measure_parcel_a","measure_parcel_b","measure_parcel_c","measure_weight_1","measure_weight_3","measure_weight_5","measure_inspector"])
	var weights := {"A":[1,3],"B":[5],"C":[3,5]}
	for parcel: String in ["A","B","C"]:
		var id := "measure_parcel_"+parcel.to_lower()
		var point := Game.quest_point_definition("village",id)
		hero.global_position=Vector2(float(point["x"]),float(point["y"]))
		Game.quest_point_interact("village",id)
		for weight: int in weights[parcel]:
			var wid := "measure_weight_"+str(weight)
			var wp := Game.quest_point_definition("village",wid)
			hero.global_position=Vector2(float(wp["x"]),float(wp["y"]))
			Game.quest_point_interact("village",wid)
		check("zabol_authored_measure_recorded_"+parcel,Game.measures_record()["measured"].has(parcel))
	hero.global_position=Vector2(450,1150)
	check("zabol_actual_inspector_commit",Game.measures_inspect(1)=="saved")
	live_stage("zabol_measures_audited",["measure_inspector","measure_herb","measure_essence"])
	Game.state["q1"] = "active"
	Game.begin_quest_progress("q1","forest_clues")
	main.goto_map("forest",Vector2(560,470))
	await frames(4)
	live_stage("q1_forest",["forest_wagon","forest_banner","forest_stone"])
	Game.quest_point_interact("forest","forest_wagon")
	live_stage("q1_partial",["forest_banner","forest_stone"])
	Game.quest_point_interact("forest","forest_banner")
	live_stage("q1_two_signs",[])
	main.goto_map("dungeon",Vector2(413,764))
	await frames(4)
	live_stage("q1_crypt",["crypt_inscription","reliquary_latch"])
	Game.quest_point_interact("dungeon","crypt_inscription")
	live_stage("q1_boss_ready",["reliquary_latch"])
	# Scene-registry lifecycle fixture only: the separate native route suites
	# exercise the actual walk, attacks, Talk and checkpoint failure paths.
	hero.global_position=Vector2(150,76)
	var before_q1 := Game.quest_step("q1")
	var before_gold := int(Game.state.get("gold",0))
	check("reliquary_latch_activates_cache",bool(Game.quest_point_interact("dungeon","reliquary_latch").get("advanced",false)))
	await frames(4)
	live_stage("reliquary_open",["reliquary_chest"])
	hero.global_position=Vector2(60,70)
	check("reliquary_cache_consumes_only_optional_marker",bool(Game.quest_point_interact("dungeon","reliquary_chest").get("advanced",false)) and int(Game.state.get("gold",0))==before_gold+20 and Game.quest_step("q1")==before_q1)
	await frames(4)
	live_stage("reliquary_claimed",[])
	# Hom stages inside a single map.
	for n in [1,2,3]:
		Game.state["q%d" % n] = "done"
	Game.state["c2"] = {"step":"shards","shards":{"judgement":true,"frost":false,"memory":true}}
	Game.Ch2.st()["hesk"] = {"met":true,"wolves":0,"wolves_st":"active","wolves_route":"trail","wolf_stage":"tracks","pages":0,"pages_st":"inactive"}
	main.goto_map("frostvale",Vector2(330,800))
	await frames(4)
	live_stage("hom_tracks",["hom_tracks_old","hom_tracks_fresh"])
	Game.Ch2.hesk()["wolf_stage"] = "bank"
	Game.stats_changed.emit()
	live_stage("hom_bank",["hom_bank_cairn"])
	# Deep Grove optional branch: no scene transition when logical step changes.
	Game.state.erase("glen_stage")
	main.goto_map("forest_glen",Vector2(56,725))
	await frames(4)
	live_stage("glen_start",["glen_fork"])
	Game.state["glen_stage"] = "choose"
	Game.stats_changed.emit()
	live_stage("glen_choice",["glen_north","glen_south"])
	Game.state["glen_stage"] = "north"
	Game.stats_changed.emit()
	live_stage("glen_refuge",["glen_refuge"])
	Game.state["glen_stage"] = "done"
	Game.stats_changed.emit()
	live_stage("glen_done",[])
	# Caravan fund perspectives / decision / chosen settlements.
	Game.state.erase("caravan_fund")
	main.goto_map("zabol_caravanserai",Vector2(740,95))
	await frames(4)
	live_stage("caravan_listen",["caravan_merchant","caravan_porter"])
	Game.state["caravan_fund"]={"heard":["merchant","porter"],"choice":"","claimed":false}
	Game.stats_changed.emit()
	live_stage("caravan_decision",["caravan_steward"])
	Game.state["caravan_fund"]["choice"]="provisions"
	Game.stats_changed.emit()
	live_stage("caravan_provisions",["caravan_provisions"])
	Game.state["caravan_fund"]["choice"]="contract"
	Game.stats_changed.emit()
	live_stage("caravan_contract",["caravan_contract"])
	Game.set_lang("fa")
	live_stage("caravan_persian",["caravan_contract"])
	Game.state["caravan_fund"]["claimed"]=true
	Game.stats_changed.emit()
	live_stage("caravan_fund_done_relay_available",["caravan_relay_start"])
	Game.state["caravan_relay"]="done"
	Game.stats_changed.emit()
	live_stage("caravan_relay_done",[])
	check("forty_five_point_scenes_covered", keys.size()==45)
	print("STAGE_SCENE_RESULT ", checks, " checks, failures=", failures)
	get_tree().quit(0 if failures==0 else 1)
