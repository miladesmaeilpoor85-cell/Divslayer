extends "res://tests/questpointtest.gd"
## Direct, legal save checkpoints isolate local guidance. The independent
## archive fixture separately proves real ordinary elemental traversal.
const KEY := "shrine_sanctum_icearchive"
const CompassScript = preload("res://scripts/fx/compass.gd")

func follow(to_exit: bool) -> Dictionary:
	var compass: Node2D=main.world.fx.overlay.get_node("Compass")
	var slides:=0
	var steps:=0
	for i in 1800:
		if main.switching or main.world.key != KEY:
			break
		if not to_exit and is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("id","")=="altar":
			break
		if main.player.get_slide_collision_count()>0:
			slides+=1
		main.player.joy=Vector2.from_angle(compass.rotation)
		await frames(1)
		steps+=1
	main.player.joy=Vector2.ZERO
	await frames(48 if to_exit else 5)
	return {"steps":steps,"slides":slides,"feet":main.player.global_position,"map":main.world.key}

func seed_checkpoint(feet: Vector2, claimed: bool) -> void:
	var st:=Game.shrine(KEY)
	st["door"]=true
	st["claimed"]=claimed
	st["archive_safe"]=[feet.x,feet.y]
	st["melted"]=["icewall_1"]
	Game.state["map"]=KEY
	Game.state["x"]=feet.x
	Game.state["y"]=feet.y
	main.goto_map(KEY,feet)
	await frames(42)

func run(m: Node) -> void:
	main=m
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_q(1,"done")
	Game.set_q(2,"active")
	# This legal completed-vault checkpoint is outside all boss fights.
	Game.state["defeated"]={"arbiter":true}
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	Game.set_setting("compass",1)
	main.start_world()
	await frames(10)
	# Behind the legitimate opened plate door, but not yet rewarded.
	await seed_checkpoint(Vector2(1300,1192),false)
	check("opened_checkpoint_in_south_chamber",main.world.key==KEY and main.player.global_position.distance_to(Vector2(1300,1192))<4.0)
	var t:=Game.compass_point(KEY)
	check("altar_target_only_local",t.get("pos")==Vector2(1540,1156) and not t.get("exit",true))
	var altar:=await follow(false)
	check("actual_altar_guidance_without_slides",is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("id","")=="altar" and altar["slides"]==0,altar)
	# The shrine puzzle claim itself is exercised by the independent suites.
	Game.shrine(KEY)["claimed"]=true
	Game.stats_changed.emit()
	await frames(22)
	t=Game.compass_point(KEY)
	check("south_stair_after_claim",t.get("pos")==Vector2(1500,1270) and t.get("exit",false))
	var south:=await follow(true)
	check("actual_south_stair_return_dry",south["map"]=="sanctum" and south["slides"]==0 and main.player.global_position.distance_to(Vector2(725,965))<4.0,south)
	# A claimed archive restored in its north chamber must not point the
	# user through water and the entire dungeon to a far exit.
	await seed_checkpoint(Vector2(550,235),true)
	t=Game.compass_point(KEY)
	check("north_checkpoint_has_no_active_fight",Game.fight.is_empty())
	check("north_stair_after_north_reentry",t.get("pos")==Vector2(900,10) and t.get("exit",false))
	var north:=await follow(true)
	check("actual_north_stair_return_dry",north["map"]=="sanctum" and north["slides"]==0 and main.player.global_position.distance_to(Vector2(725,965))<4.0,north)
	check("compass_bounded_per_map",CompassScript._archive_routes.size()<=3)
	printerr("ICE_ARCHIVE_COMPASS_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)
