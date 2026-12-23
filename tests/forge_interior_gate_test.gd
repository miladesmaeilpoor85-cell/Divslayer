extends Node
## Interior door must not behave like an exterior map-edge when movement
## or combat sweeps a hero through it. Test uses actual player/World.
var main:Node
var failures:=0
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
func check(label:String,ok:bool,v:Variant="")->void:
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label+" "+str(v))
func run(m:Node)->void:
	main=m
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_q(1,"done")
	Game.set_q(2,"active")
	Game.brann_set("anvil")
	Game.state["defeated"]={"boss":true}
	main.start_world()
	await frames(5)
	main.goto_map("peaks",Vector2(855,835))
	await frames(45)
	var w:Node=main.world
	var live_imp:Node
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world==w and e.type=="imp" and e.global_position.x<950 and e.global_position.x>780:live_imp=e
	check("normal_imp_present",is_instance_valid(live_imp) and not live_imp.dead)
	var overlapped:=false
	for i in 45:
		if main.switching or main.world!=w:break
		var goal:=Vector2(935,798)
		var d:Vector2=goal-main.player.global_position
		if d.length()<4.0:break
		main.player.joy=d.normalized()
		if Rect2(880,790,110,16).intersects(main.player.body_rect()):overlapped=true
		await frames(1)
	main.player.joy=Vector2.ZERO
	await frames(66)
	check("walk_and_idle_overlap_does_not_transition",overlapped and main.world==w and not main.switching,[overlapped,main.world.key,main.player.global_position])
	if main.world!=w:
		get_tree().quit(1)
		return
	var rolls_before:int=main.player.rolls_n
	var swings_before:int=main.player.swings
	main.player.attack_press()
	main.player.attack_release()
	await frames(24)
	main.player.joy=Vector2.UP
	main.player.request_dodge()
	await frames(20)
	main.player.joy=Vector2.ZERO
	check("normal_attack_and_roll_do_not_force_entry",main.world==w and not main.switching and main.player.swings>swings_before and main.player.rolls_n>rolls_before,[main.player.swings,main.player.rolls_n])
	var far_before:Vector2=main.player.global_position
	w.enter_forge(main.player,w.forge_entrance)
	check("remote_enter_refused",main.world==w and not main.switching and main.player.global_position==far_before)
	for i in 70:
		var offset:Vector2=Vector2(935,798)-main.player.global_position
		if offset.length()<4.0:break
		main.player.joy=offset.normalized()
		await frames(1)
	main.player.joy=Vector2.ZERO
	await frames(8)
	var near:Node=main.player.near_npc
	check("real_contextual_door_near",is_instance_valid(near) and near.get_meta("id","")=="forge_entrance",near)
	if not is_instance_valid(near):get_tree().quit(1);return
	var spec:Dictionary=main.hud.pad.buttons().get("talk",{})
	check("native_button_displays_enter",spec.get("label","")==Game.t("Enter","ورود"))
	Game.set_lang("fa")
	check("native_enter_label_fa",main.hud.pad.buttons()["talk"]["label"]=="ورود" and main.hud.pad._talk_target_label(near)=="آهنگرخانهٔ اخگر")
	Game.set_lang("en")
	var pos:Vector2=main.hud.pad.get_global_transform_with_canvas()*spec["pos"]
	var down:=InputEventScreenTouch.new()
	down.index=8
	down.position=pos
	down.pressed=true
	get_viewport().push_input(down,true)
	await frames(1)
	var up:=InputEventScreenTouch.new()
	up.index=8
	up.position=pos
	up.pressed=false
	get_viewport().push_input(up,true)
	await frames(1)
	await frames(66)
	check("actual_touch_enters_once",main.world.key=="emberforge" and Game.state["map"]=="emberforge" and Game.brann_key())
	if main.world.key=="emberforge":
		await frames(40)
		main.player.joy=Vector2.LEFT
		for i in 45:
			if main.switching:break
			await frames(1)
		main.player.joy=Vector2.ZERO
		await frames(70)
	check("old_forge_return_automatic_no_bounce",main.world.key=="peaks" and not main.switching and main.player.global_position.distance_to(Vector2(935,854))<10.0,main.player.global_position)
	get_tree().quit(1 if failures else 0)
