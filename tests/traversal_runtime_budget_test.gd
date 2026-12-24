extends Node
## Native CPU-side traversal/compass budget, not GPU or Android FPS.
const Compass = preload("res://scripts/fx/compass.gd")
const MAPS := ["forest", "forest_glen", "zabol_caravanserai", "shadowfen_reedward"]
const SITES := [Vector2(340,385),Vector2(1160,385),Vector2(750,570),Vector2(340,820),Vector2(1160,820),Vector2(740,10),Vector2(750,160)]
var main: Node
var failures := 0
var checks := 0

func check(tag: String, ok: bool, detail: Variant = "") -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + tag + " " + str(detail))

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func click_menu(name: String) -> bool:
	if not is_instance_valid(main.menu):
		return false
	var button := main.menu.find_child(name,true,false) as Button
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		return false
	var at := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		get_viewport().push_input(ev,true)
		await get_tree().process_frame
		await get_tree().process_frame
	return true

func begin_new_class(cls: String) -> bool:
	if not await click_menu("NewGame"):
		return false
	await frames(5)
	if not await click_menu("Card_" + cls):
		return false
	await frames(4)
	if not await click_menu("Begin"):
		return false
	await frames(8)
	return is_instance_valid(main.player) and Game.cls == cls

func live_hero_views(hero: Node) -> Array:
	var result := []
	for child in hero.get_children():
		var script: Script = child.get_script()
		if script != null and script.resource_path == "res://visual3d/actor.gd":
			result.append(child)
	return result

func cpu_summary(samples: Array) -> Dictionary:
	samples.sort()
	return {"count":samples.size(),"min_us":samples[0], "p50_us":samples[int(samples.size()/2)],
		"p95_us":samples[mini(samples.size()-1, floori(samples.size()*0.95))], "max_us":samples.back()}

func sweep_samples() -> Array:
	var samples := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 1222
	for i in 2000:
		var a := Vector2(rng.randf_range(-15,1515),rng.randf_range(-15,1115))
		var b := a + Vector2(rng.randf_range(-85,85),rng.randf_range(-85,85))
		samples.append([a,b,0.0 if i%2==0 else 1.0])
	return samples

func guidance_samples() -> Array:
	var samples := []
	# Shared live caravan pathways, including near-wall detours and all
	# five fund interactions, relay start and north return.
	for local_y in [95,160,270,385,470,570,650,725,820,910,1000]:
		for local_x in range(50,1500,35):
			samples.append(Vector2(float(local_x),float(local_y)))
	return samples

func run(m: Node) -> void:
	main = m
	Game.new_game("warrior")
	Game.Tut.skip()
	for k in ["sound","music","shake"]:
		Game.set_setting(k,false)
	Game.set_setting("fx",0)
	main.start_world()
	await frames(5)
	var hero: Node = main.player
	hero.invuln = 99999
	var transition: Dictionary = {}
	var object_samples: Array = []
	var resource_samples: Array = []
	var world_nodes: Dictionary = {}
	var first_view: Node = hero.get_node_or_null("Pahlavan3D")
	var first_viewport: SubViewport = first_view.vp if first_view != null else null
	var viewport_count := 0
	for pass_no in 4:
		for key in MAPS:
			var old: WeakRef = weakref(main.world)
			var start := Time.get_ticks_usec()
			main.goto_map(key, main.world.start_feet() if main.world.key==key else Vector2(740,95))
			var elapsed := Time.get_ticks_usec()-start
			await frames(4)
			var nodes: int = main.world.find_children("*","Node",true,false).size()
			var views := live_hero_views(hero)
			check("one_identical_warrior_view_%s_%d" %[key,pass_no], views.size()==1 and views[0]==first_view
				and views[0].vp==first_viewport and first_viewport.get_parent()==first_view,views.size())
			check("one_hero_subviewport_%s_%d" %[key,pass_no], hero.find_children("*","SubViewport",true,false).size()==1)
			var active_viewports: int = main.world.find_children("*","SubViewport",true,false).size()
			viewport_count = maxi(viewport_count,active_viewports)
			if pass_no==0:
				world_nodes[key]=nodes
				transition[key]=[]
			else:
				check("transition_nodes_%s_%d" %[key,pass_no], nodes==world_nodes[key],[nodes,world_nodes[key]])
			transition[key].append(elapsed)
			check("transition_lifecycle_%s_%d" %[key,pass_no], old.get_ref()==null and main.world.key==key
				and main.player==hero and get_tree().get_nodes_in_group("player").size()==1)
		object_samples.append(int(Performance.get_monitor(Performance.OBJECT_COUNT)))
		resource_samples.append(int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)))
	print("TRAVERSAL_BUDGET "+JSON.stringify({"transition_sync_us":transition,"world_descendants":world_nodes,"object_counts":object_samples,"resource_counts":resource_samples,"max_live_world_viewports":viewport_count}))
	# Other classes must keep the original 2D sprite; native title
	# Continue/new hero transitions dispose old visuals and don't attach
	# the warrior's studio to a different class. The same hero survives
	# each map change in every class.
	Game.set_lang("en")
	get_tree().root.size=Vector2i(1280,720)
	for cls in ["mage","rogue","paladin"]:
		main._quit_to_title()
		await frames(8)
		check("menu_new_class_"+cls, await begin_new_class(cls))
		if main.player==null:
			get_tree().quit(1)
			return
		Game.Tut.skip()
		await frames(5)
		hero=main.player
		hero.invuln=99999
		for key in MAPS:
			main.goto_map(key,Vector2(740,95))
			await frames(4)
			check("class_visual_isolation_%s_%s" %[cls,key],main.player==hero and live_hero_views(hero).is_empty()
				and hero.anim.self_modulate.a==1.0 and hero.find_children("*","SubViewport",true,false).is_empty())
	# New warrior after the other classes: one real studio, then no duplicate
	# after multiple map re-entries and duplicate deferred callback requests.
	main._quit_to_title()
	await frames(8)
	check("actual_menu_new_warrior",await begin_new_class("warrior"))
	if main.player==null:
		get_tree().quit(1)
		return
	Game.Tut.skip()
	await frames(5)
	hero=main.player
	first_view=hero.get_node_or_null("Pahlavan3D")
	check("fresh_warrior_single_view",is_instance_valid(first_view) and live_hero_views(hero).size()==1)
	VisualPlaytest._dress(weakref(hero))
	VisualPlaytest._dress(weakref(hero))
	check("same_frame_duplicate_requests_idempotent",live_hero_views(hero).size()==1 and live_hero_views(hero)[0]==first_view)
	for key in ["forest","forest_glen","forest"]:
		main.goto_map(key,Vector2(740,95))
		await frames(4)
		check("fresh_warrior_%s_%s" %[key,str(hero.global_position)],live_hero_views(hero).size()==1 and live_hero_views(hero)[0]==first_view)
	var old_hero: WeakRef=weakref(hero)
	var old_studio: WeakRef=weakref(first_view)
	main._quit_to_title()
	await frames(8)
	check("save_quit_frees_hero_and_studio",old_hero.get_ref()==null and old_studio.get_ref()==null)
	check("actual_menu_continue_warrior",await click_menu("Continue"))
	await frames(10)
	hero=main.player
	if hero==null:
		get_tree().quit(1)
		return
	first_view=hero.get_node_or_null("Pahlavan3D")
	check("continue_has_exactly_one_new_hero_studio",Game.cls=="warrior" and main.world.key=="forest"
		and live_hero_views(hero).size()==1 and is_instance_valid(first_view))
	main.goto_map("forest_glen",Vector2(56,725))
	await frames(4)
	check("continued_hero_studio_retained",main.player==hero and live_hero_views(hero).size()==1 and live_hero_views(hero)[0]==first_view)

	# Ensure first route build timing is isolated from the earlier live
	# visits: these static buffers are cleared solely in this QA profile.
	Compass._caravan_walls.clear()
	Compass._caravan_nodes.clear()
	Compass._caravan_links.clear()
	Compass._caravan_routes.clear()
	var t0 := Time.get_ticks_usec()
	Compass._build_caravan_routes()
	var graph_us := Time.get_ticks_usec()-t0
	var positions := guidance_samples()
	var target: Dictionary = {"pos":SITES[0],"kind":"quest_point","exit":false}
	var samples: Array = []
	var digest := 0.0
	for site in SITES:
		target["pos"]=site
		Compass._caravan_guidance(Vector2(740,95),target) # warm each existing reverse field
		for p in positions:
			t0=Time.get_ticks_usec()
			var guide := Compass._caravan_guidance(p,target)
			samples.append(Time.get_ticks_usec()-t0)
			digest += guide.x*0.1+guide.y
	var sweep: Array = []
	var sweep_true := 0
	for row in sweep_samples():
		t0=Time.get_ticks_usec()
		var clear := Compass._caravan_sweep_clear(row[0],row[1],row[2])
		sweep.append(Time.get_ticks_usec()-t0)
		if clear:
			sweep_true += 1
	print("CARAVAN_CPU_BUDGET "+JSON.stringify({"graph_build_us":graph_us,"nodes":Compass._caravan_nodes.size(),
		"routes":Compass._caravan_routes.size(),"wall_count":Compass._caravan_walls.size(),
		"warm_guidance":cpu_summary(samples),"sweeps":cpu_summary(sweep),"guide_digest":digest,"sweep_true":sweep_true}))
	print("TRAVERSAL_RESULT checks=%d failures=%d" %[checks,failures])
	get_tree().quit(0 if failures==0 else 1)
