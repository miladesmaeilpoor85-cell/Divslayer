extends "res://tests/memory_vault_route_test.gd"
## Real chest pickup in the parent fixture, then follow the live compass
## from the pickup feet; no teleport to the NPC or preset ice state.

func done() -> void:
	if not fails.is_empty() or main.world.key!="sanctum" or Game.Ch2.step()!="forge":
		super.done()
		return
	await return_to_sorush()
	super.done()

func return_to_sorush() -> void:
	var p:Node=main.player
	var w:Node=main.world
	var arrow:Node2D=w.fx.overlay.get_node("Compass")
	var initial:Vector2=p.global_position
	var gold:int=Game.state.gold
	var greater:int=Game.state.greater
	var ice:=0
	var freeze:=0
	var steps:=0
	var path:Array[Vector2]=[]
	var adjacent:=false
	for i in 560:
		if i%50==0:
			path.push_back(p.global_position)
		if is_instance_valid(p.near_npc) and p.near_npc.get_meta("id")=="keeper":
			adjacent=true
			break
		p.joy=Vector2.from_angle(arrow.rotation)
		if w.on_ice(p.body_rect()):
			ice+=1
		if p.statuses.has("freeze"):
			freeze+=1
		steps+=1
		await frames(1)
	p.joy=Vector2.ZERO
	check("real_vault_pickup_to_sorush_avoids_ice_without_new_obstruction",adjacent and ice==0 and freeze==0 and initial.y<110.,[initial,p.global_position,ice,freeze,steps,path])
	if not adjacent:return
	var pad:Control=main.hud.pad
	var button:Dictionary=pad.buttons().get("talk",{})
	if button.is_empty():
		check("real_sorush_reached_by_following_compass",false)
		return
	touch(4,button["pos"],true)
	await frames(1)
	touch(4,button["pos"],false)
	await frames(2)
	check("real_sorush_reached_by_following_compass",main.hud.dialogue.visible)
	var d=main.hud.dialogue
	for i in 12:
		if not d.visible:break
		d.skip_typing()
		d._block_until=0
		d.advance()
	await frames(2)
	check("no_changed_pin_or_duplicate_rewards_or_extra_charges",Game.Ch2.step()=="descend" and Game.Ch2.door_open()
		and Game.Ch2.shards_have()==3 and int(Game.state.gold)==gold and int(Game.state.greater)==greater
		and Game.compass_point("sanctum").get("to")=="wyrmhollow")
