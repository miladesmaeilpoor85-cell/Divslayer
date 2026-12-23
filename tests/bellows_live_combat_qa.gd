extends "res://tests/bellows_independent_qa.gd"
## Real standard Forge roamers, no freeze/hp overrides/invulnerability.
## Seed ordinary post-forge equipment/progression; fight only nearby mobs.
var actions:=0
var deaths:Array=[]

func hit_touch(id:String)->bool:
	var pad:Control=main.hud.pad
	if not pad.buttons().has(id):return false
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()[id]["pos"]
	var down:=InputEventScreenTouch.new();down.index=12;down.pressed=true;down.position=pos
	get_viewport().push_input(down,true)
	var ok:bool=pad.held.get(12,"")==id
	await frames(1)
	var up:=InputEventScreenTouch.new();up.index=12;up.pressed=false;up.position=pos
	get_viewport().push_input(up,true);await frames(1)
	if ok:actions+=1
	return ok

func nearest_local()->Node:
	var closest:Node=null
	var dist:=INF
	for n in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(n) or n.dead or n.world!=main.world:continue
		# Fight any approaching mob and those within machinery courtyard.
		if n.global_position.distance_to(Vector2(620,770))>330 and n.global_position.distance_to(main.player.global_position)>160:continue
		var d:float=n.center().distance_to(main.player.pc())
		if d<dist:dist=d;closest=n
	return closest

func real_clear()->bool:
	var p:Node=main.player
	var start_hits:int=p.hits_landed
	var cd:=0
	joystick_touch(true)
	for i in 2400:
		if p.dead or get_tree().paused:break
		var n:=nearest_local()
		if not is_instance_valid(n):break
		var d:Vector2=n.center()-p.pc()
		var move:=d.normalized() if d.length()>43 else Vector2.ZERO
		if p.get_slide_collision_count()>0 and d.length()>65:
			var normal:Vector2=p.get_slide_collision(0).get_normal()
			var t:=normal.orthogonal();move=t if t.dot(d)>0 else -t
		joystick_drag(move)
		if d.length()<70 and cd<=0 and p.atk_cd<=0:
			await hit_touch("attack");cd=10
		if Game.hp<Game.max_hp()*0.32 and potions()>0 and i%60==0:await hit_touch("potion")
		cd-=1;await frames(1)
	joystick_touch(false);await frames(5)
	check("real_live_fight",not p.dead and nearest_local()==null and deaths.size()>0 and p.hits_landed>start_hits and actions>0,[deaths,p.hits_landed-start_hits,actions,p.damage_taken,Game.hp,Game.max_hp(),p.global_position])
	return not p.dead and nearest_local()==null

func run(m:Node)->void:
	main=m;process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():check("fresh_profile",false);get_tree().quit(2);return
	Game.new_game("paladin");Game.Tut.skip();main.start_world();await frames(10)
	for k in ["sound","music","shake"]:Game.set_setting(k,false)
	Game.set_setting("fx",0);Game.set_setting("ui",1)
	seed(1271)
	Game.state["level"]=20;Game.state["weapon"]=6;Game.state["armor"]=5;Game.state["potions"]=5
	Game.set_q(1,"done");Game.set_q(2,"done");Game.set_q(3,"active")
	Game.state["brann"]="done";Game.state["defeated"]={"boss":true,"boss2":true,"anvilward":true,"ignarok":true}
	Game.state["obsidian"]=9;main.player.revive()
	main.goto_map(FORGE,Vector2(620,800));await frames(5)
	var original:=[]
	for n in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(n) or n.world!=main.world:continue
		original.append(n.type)
		var t:String=n.type
		n.normal_defeat_completed.connect(func():deaths.append(t),CONNECT_ONE_SHOT)
	check("authored_mobs_live",original.has("bellowdrone") and original.has("slagbrute"),original)
	if await real_clear():
		var start_obs:=obsidian()
		var complete:=true
		for step in [[A,[3,3,0]],[B,[3,2,1]],[A,[2,3,1]],[B,[2,2,2]]]:
			if not await operation(step[0],step[1],"live_"+str(heat())):
				complete=false;break
		if complete and await approach(CONSOLE,"live_claim"):
			check("live_reward",await read(CONSOLE) and claimed_bellows() and obsidian()==start_obs+2 and not main.player.dead,[obsidian(),start_obs,Game.hp,deaths])
	check("live_finish",claimed_bellows() and solved_bellows() and not main.player.dead,[heat(),Game.hp,deaths,actions,main.player.damage_taken])
	printerr("BELLOWS_LIVE_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)
