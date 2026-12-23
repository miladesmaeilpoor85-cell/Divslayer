extends Node
## Interior canonical shrine gates use a deliberate contextual action;
## ordinary movement/timing must never auto-enter. Actual old edge returns.
const CASES:Dictionary={"sanctum":"shrine_light","village":"shrine_shadows","forest":"shrine_embers","dungeon":"shrine_weight","peaks":"shrine_fuse","shadowfen":"shrine_tides","emberforge":"shrine_echoes"}
var main:Node
var failures:=0
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
func check(label:String,ok:bool,v:Variant="")->void:
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label+" "+str(v))
func area_to(dest:String)->Node:
	for a in get_tree().get_nodes_in_group("exits"):
		if a.get_parent()==main.world and a.get_meta("to","")==dest:return a
	return null
func tap_enter()->void:
	var spec:Dictionary=main.hud.pad.buttons().get("talk",{})
	if spec.is_empty():return
	var pos:Vector2=main.hud.pad.get_global_transform_with_canvas()*spec["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=8;ev.position=pos;ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(2)
func remove_foes()->void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world==main.world:e.queue_free()
	await frames(3)
func run(m:Node)->void:
	main=m
	Game.new_game("warrior")
	Game.Tut.skip()
	for i in [1,2,3]:Game.set_q(i,"done")
	Game.brann_set("anvil")
	Game.state["level"]=10
	for k in Game.BOSS_CFG: Game.v18()["seen"][k]=true
	Game.state["defeated"]={"boss":true,"boss2":true,"matriarch":true}
	main.start_world()
	await frames(5)
	for parent:String in CASES:
		var dest:String=CASES[parent]
		var ex:Dictionary={}
		for e in Game.map_data(parent)["data"]["exits"]:
			if e["to"]==dest:ex=e
		var center:=Vector2(float(ex["x"])+float(ex["w"])*0.5,float(ex["y"])+float(ex["h"])*0.5)
		main.goto_map(parent,center+Vector2(0,70))
		main.player.revive()
		await frames(45)
		# Geometry cases isolate unrelated ordinary foes, but first live
		# Sanctum case intentionally retains actual population.
		if parent!="sanctum":await remove_foes()
		print("ENTRY_DIAG ",parent," paused=",get_tree().paused," dead=",main.player.dead," hp=",Game.hp," switching=",main.switching," dialogue=",main.hud.dialogue.visible," intro=",main.hud.intro.visible," death=",main.hud.death.visible)
		var old:Node=main.world
		var a:Node=area_to(dest)
		var overlapped:=false
		for i in 45:
			if main.switching or main.world!=old:break
			var offset:Vector2=center-main.player.global_position
			if offset.length()<4.0:break
			main.player.joy=offset.normalized()
			if a.get_meta("rect").intersects(main.player.body_rect()):overlapped=true
			await frames(1)
		main.player.joy=Vector2.ZERO
		await frames(55)
		check(parent+"_movement_idle_gate_not_automatic",overlapped and main.world==old and not main.switching,[overlapped,main.world.key,main.player.global_position])
		if main.world!=old:
			# Negative control on old source proves first live Sanctum result.
			get_tree().quit(1)
			return
		var gate:Node=main.player.near_npc
		check(parent+"_actual_shrine_context",is_instance_valid(gate) and gate.get_meta("id","")=="shrine_entrance" and gate.get_meta("to","")==dest)
		if not is_instance_valid(gate):break
		Game.set_lang("fa" if parent in ["sanctum","village","dungeon"] else "en")
		var spec:Dictionary=main.hud.pad.buttons().get("talk",{})
		check(parent+"_native_enter_label",spec.get("label","")==Game.t("Enter","ورود") and main.hud.pad._talk_target_label(gate)==Game.map_title(dest))
		await tap_enter()
		await frames(66)
		check(parent+"_actual_touch_shrine_arrival",main.world.key==dest and main.world.shrine!=null and main.player.global_position.distance_to(Vector2(340,477))<3,main.player.global_position)
		if main.world.key!=dest:break
		var back:=area_to(parent)
		var expected:Vector2=Vector2.ZERO
		for e in Game.map_data(dest)["data"]["exits"]:
			if e["to"]==parent:expected=Vector2(float(e["spawnX"])+13.0,float(e["spawnY"])+34.0)
		await frames(30)
		main.player.joy=Vector2.DOWN
		for i in 45:
			if main.switching:break
			await frames(1)
		main.player.joy=Vector2.ZERO
		await frames(70)
		check(parent+"_old_automatic_return",main.world.key==parent and main.player.global_position.distance_to(expected)<3,[main.world.key,main.player.global_position,expected])
	get_tree().quit(1 if failures else 0)
