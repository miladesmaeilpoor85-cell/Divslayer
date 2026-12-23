extends Node
## Developer diagnostic: CPU-side native headless timing only. Not a GPU or Android FPS benchmark.
## Set DIVSLAYER_SHADOWFEN_PERF_ZONE=nursery for the new district; the old-zone
## sample is comparable before/after when the same seed and environment are used.
var main: Node

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func run(m: Node) -> void:
	main = m
	seed(20261223)
	Game.new_game("paladin")
	Game.Tut.skip()
	Game.state["level"] = 6
	Game.set_q(1,"done")
	Game.set_q(2,"done")
	Game.set_q(3,"active")
	Game.state["defeated"] = {"boss":true,"boss2":true}
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	main.start_world()
	await frames(10)
	var nursery := OS.get_environment("DIVSLAYER_SHADOWFEN_PERF_ZONE") == "nursery"
	var location := Vector2(340,1510) if nursery else Vector2(1000,600)
	main.goto_map("shadowfen",location)
	await frames(60)
	if not is_instance_valid(main.world) or main.world.key != "shadowfen" or (nursery and main.world.size.y <= 1000):
		printerr("PERF_FIXTURE_UNAVAILABLE")
		get_tree().quit(2)
		return
	main.world.atmos.forced = "fog"
	main.world.atmos.set_weather("fog")
	Game.state["day_t"] = 0.87
	var sample: Array[int] = []
	var max_nodes := 0
	var max_enemies := 0
	var max_particles := 0
	var hero: Node = main.player
	for i in 300:
		hero.invuln = 9999.0
		var start := Time.get_ticks_usec()
		await get_tree().process_frame
		sample.append(Time.get_ticks_usec()-start)
		if i % 30 == 0:
			max_nodes = maxi(max_nodes,int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
			max_enemies = maxi(max_enemies,get_tree().get_nodes_in_group("enemies").size())
			var particles := 0
			for e in main.world.find_children("*","CPUParticles2D",true,false):
				if e.emitting: particles += e.amount
			max_particles = maxi(max_particles,particles)
	sample.sort()
	print("SHADOWFEN_HEADLESS_PERF "+JSON.stringify({"zone":"nursery" if nursery else "old","samples":sample.size(),"width":main.world.size.x,"height":main.world.size.y,"median_us":sample[150],"p95_us":sample[285],"max_us":sample.back(),"max_nodes":max_nodes,"max_enemies":max_enemies,"max_particles":max_particles}))
	get_tree().quit(0)
