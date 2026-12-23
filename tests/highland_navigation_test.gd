extends "res://tests/questpointtest.gd"
## Direct checkpoint fixtures exercise the real walking controller and local
## compass arrows; full combat/settlement is covered by separate native tests.
const CompassScript = preload("res://scripts/fx/compass.gd")
const KEY := "alborz_highland"

func follow_until(destination: Vector2, leave_map := false) -> Dictionary:
	var slides := 0
	var slide_details := []
	var taken := 0
	for i in 1800:
		if leave_map and main.switching:
			main.player.joy = Vector2.ZERO
			await frames(48)
			return {"ok":main.world.key=="alborz","slides":slides,"frames":taken,"details":slide_details}
		if main.world.key != KEY:
			main.player.joy = Vector2.ZERO
			return {"ok": leave_map and main.world.key == "alborz", "slides":slides, "frames":taken,"details":slide_details}
		var feet: Vector2 = main.player.global_position
		if not leave_map and feet.distance_to(destination) < 43.0:
			main.player.joy = Vector2.ZERO
			return {"ok":true, "slides":slides, "frames":taken}
		var target := Game.compass_point(KEY)
		if target.is_empty():
			main.player.joy = Vector2.ZERO
			return {"ok":false,"slides":slides,"frames":taken}
		var guide := CompassScript.guidance_position(KEY, feet, target)
		var dir := guide - (feet - Vector2(0,CompassScript.HERO_ARROW_RISE))
		main.player.joy = dir.normalized()
		await frames(1)
		taken += 1
		if main.world.key == KEY and not main.switching and main.player.get_slide_collision_count() > 0:
			slides += 1
			var hit = main.player.get_slide_collision(0)
			slide_details.append([main.player.global_position,hit.get_normal(),str(hit.get_collider())])
	main.player.joy=Vector2.ZERO
	return {"ok":false,"slides":slides,"frames":taken,"feet":main.player.global_position}

func run(m: Node) -> void:
	main=m
	Game.new_game("warrior")
	Game.Tut.skip()
	# A completed side-area save necessarily has the parent chapter gate open.
	for q in [1,2,3]: Game.set_q(q,"done")
	Game.brann_set("done")
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("done")
	Game.Ch4.set_step("rescue")
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	main.start_world()
	await frames(10)
	# Saved completed checkpoint: direct exit bearing intersects the ridge.
	Game.state["highland_route"]="west"
	Game.state["highland_done"]=true
	main.goto_map(KEY,Vector2(1000,150))
	await frames(42)
	var target := Game.compass_point(KEY)
	check("real_completed_exit_target", target.get("pos")==Vector2(1000,1485) and target.get("exit",false))
	check("direct_return_blocked_guidance_detours", CompassScript.guidance_position(KEY,main.player.global_position,target)!=target.get("pos"))
	var ret := await follow_until(Vector2(1000,1485),true)
	check("actual_compass_return_no_collisions", ret["ok"] and ret["slides"]==0,ret)
	# Re-enter an already selected but unfinished west route at the fork;
	# the closest direct bearing crosses a cover wall.
	Game.state["highland_done"]=false
	Game.state["highland_route"]="west"
	main.goto_map(KEY,Vector2(1000,1120))
	await frames(42)
	target=Game.compass_point(KEY)
	check("selected_west_retry_target",target.get("pos")==Vector2(520,740))
	var west := await follow_until(Vector2(520,740))
	check("actual_west_compass_approach_no_collisions",west["ok"] and west["slides"]==0,west)
	# Moving targets across the ridge must not accumulate unbounded BFS maps.
	for i in 24:
		CompassScript.guidance_position(KEY,Vector2(1000,150),{"pos":Vector2(800.0+i*16.0,1260),"kind":"boss"})
	check("moving_target_cache_bounded",CompassScript._highland_routes.size()<=CompassScript.HIGHLAND_CACHE_LIMIT and CompassScript._highland_route_order.size()==CompassScript._highland_routes.size(),CompassScript._highland_routes.size())
	check("actual_grid_wall_routes_present",CompassScript._highland_nodes.size()>500 and CompassScript._highland_walls.size()==main.world.wall_rects.size()-4,[CompassScript._highland_nodes.size(),CompassScript._highland_walls.size(),main.world.wall_rects.size()])
	printerr("HIGHLAND_NAV_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)
