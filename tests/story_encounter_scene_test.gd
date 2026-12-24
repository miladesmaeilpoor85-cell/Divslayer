extends Node
## Native story actors use their own scene position, unchanged stats and gates.
const REG = preload("res://scripts/story_encounter_registry.gd")
var failures := 0
var main: Node

func check(name: String, ok: bool, detail := "") -> void:
	if not ok: failures += 1
	print(("PASS " if ok else "FAIL ") + name + " " + str(detail))

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func live() -> Array:
	var out: Array=[]
	for b in get_tree().get_nodes_in_group("bosses"):
		if is_instance_valid(b) and b.world==main.world and not b.dead and not b.is_queued_for_deletion(): out.append(b)
	return out

func types() -> Array:
	var out: Array=[]
	for b in live():out.append(b.type)
	out.sort()
	return out

func old_feet(key: String,t: String) -> Vector2:
	for dat: Dictionary in Game.map_data(key)["data"]["enemySpawns"]:
		if dat["type"]==t:
			var d: Dictionary=Game.enemy_def(t)
			return Vector2(float(dat["x"])+float(d["w"])*0.5,float(dat["y"])+float(d["h"]))
	return Vector2.INF

func verify_actor(key: String,t: String) -> bool:
	var found: Array=live().filter(func(b):return b.type==t)
	if found.size()!=1:return false
	var b: Node=found[0]
	var want: Dictionary=Game.enemy_stats(t,key)
	return b.scene_file_path==REG.scene_path(key,t) and b.scene_encounter_map==key and b.scene_encounter_type==t and b.get_parent()==main.world.ysort and b.home==old_feet(key,t) and b.max_hp==float(want["hp"]) and b.dmg==float(want["dmg"]) and b.box==Vector2(float(want["w"]),float(want["h"])) and b.xp==int(want["xp"]) and b.gold==int(want["gold"]) and b.get_child_count()>0

func enter(key: String) -> void:
	main.player.revive()
	main.player.invuln=99999.0 # Fixture only, no claim of played battles.
	main.goto_map(key,Vector2(70,80))
	if main.hud.intro.on:main.hud.intro.finish()
	await frames(3)
	if main.hud.intro.on:main.hud.intro.finish()

func run(m: Node) -> void:
	main=m
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	main.start_world()
	await frames(4)
	for k in Game.BOSS_CFG: Game.v18()["seen"][k]=true
	var distinct: Dictionary={}
	for k: String in REG.SCENES:
		var pair:=k.split(":")
		var n:=REG.instantiate_encounter(pair[0],pair[1])
		check("authored_actor_"+k,is_instance_valid(n) and n.position==old_feet(pair[0],pair[1]) and n.scene_file_path==REG.scene_path(pair[0],pair[1]))
		if is_instance_valid(n):
			distinct[n.scene_file_path]=true
			n.free()
	check("twelve_distinct_story_actor_scenes",distinct.size()==12)
	Game.set_q(1,"active")
	Game.begin_quest_progress("q1","crypt_inscription")
	await enter("dungeon")
	check("arzhang_locked_until_inscription",types().is_empty())
	# A live test deliberately corrupts only the loaded old JSON spawn, not
	# the Scene resource. The real Q1 unlock must honor the Scene transform.
	main.world.data["enemySpawns"] = main.world.data["enemySpawns"].duplicate(true)
	for dat: Dictionary in main.world.data["enemySpawns"]:
		if dat["type"]=="boss":
			dat["x"]=-999.0
	Game.begin_quest_progress("q1","boss_ready")
	main.world._ensure_q1_boss()
	main.world._ensure_q1_boss()
	check("arzhang_uses_scene_and_no_duplicate",types()==["boss"] and verify_actor("dungeon","boss"))
	Game.state["defeated"]={"boss":true}
	await enter("dungeon")
	check("defeated_arzhang_not_recreated",types().is_empty())

	for stage in ["none","anvil","anvil_done","ignarok","ignarok_done","done"]:
		Game.state["brann"]=stage
		Game.state["defeated"]={}
		await enter("emberforge")
		var expected: Array=["anvilward"] if stage=="anvil" else (["ignarok"] if stage=="ignarok" else [])
		check("forge_only_live_stage_"+stage,types()==expected,str(types()))
		if not expected.is_empty():
			check("forge_scene_stats_"+stage,verify_actor("emberforge",expected[0]))
			check("forge_saved_stage_"+stage,Game.load_game() and Game.brann()==stage and Game.state["map"]=="emberforge")
	Game.state["brann"]="anvil"
	Game.state["defeated"]={"anvilward":true}
	await enter("emberforge")
	check("legacy_forge_defeat_catches_up_without_boss",types().is_empty() and Game.brann()=="anvil_done")
	Game.state["defeated"]={"ignarok":true}
	Game.state["brann"]="ignarok"
	await enter("emberforge")
	check("legacy_final_forge_defeat_catches_up",types().is_empty() and Game.brann()=="ignarok_done")

	Game.state["defeated"]={}
	Game.set_q(3,"not_started")
	await enter("shadowfen")
	check("bog_optional_boss_only_until_hunt",types()==["toadking"] and verify_actor("shadowfen","toadking"))
	Game.set_q(3,"active")
	await enter("shadowfen")
	check("bog_hunt_adds_only_assigned_boss",types()==["matriarch","toadking"] and verify_actor("shadowfen","matriarch") and verify_actor("shadowfen","toadking"))
	Game.state["ng"]=1
	Game.set_setting("diff","hard")
	for pair in [["peaks","boss2"],["sanctum","arbiter"],["frostvale","glaciertitan"],["wyrmhollow","ancientwyrm"],["damavand","kondrow"],["zahhakcave","zahhak"],["alborz_eyrie","alborzwarden"]]:
		await enter(pair[0])
		check("live_story_actor_ng_hard_"+pair[1],types()==[pair[1]] and verify_actor(pair[0],pair[1]),str(types()))
		Game.state["defeated"][pair[1]]=true
		await enter(pair[0])
		check("defeated_scene_not_recreated_"+pair[1],types().is_empty(),str(types()))
	Game.state["defeated"]={}
	Game.rehearsal=true
	Game.set_q(1,"active")
	Game.begin_quest_progress("q1","crypt_inscription")
	await enter("dungeon")
	check("practice_does_not_instantiate_story_actor",types()==["boss"] and live()[0].scene_file_path.is_empty())
	Game.rehearsal=false
	get_tree().quit(0 if failures==0 else 1)
