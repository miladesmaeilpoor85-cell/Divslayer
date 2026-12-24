extends "res://tests/questpointtest.gd"
## Real AI-selected Pulad furrows, real native Player movement while the
## telegraph is live. Compare actual impact to the exact polygon drawn by
## BossFx (not a screenshot or claim of Android rendering).
const FX = preload("res://scripts/bossfx.gd")

func run(m: Node) -> void:
	main=m
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(5)
	for k in ["sound","music","shake"]:
		Game.set_setting(k,false)
	Game.set_setting("fx",0)
	for cls in ["warrior","mage","rogue","paladin"]:
		for offset in [28.0,36.0]:
			await probe(cls,offset)
	# The previously fixed crosswind and non-contact moving charge retain
	# their exact policy. Other direct hits opt into the same shared shape.
	check("crosswind_unchanged",FX._lane_warning_half_width({"w":42.0,"src":"crosswind"})==29.0)
	check("moving_charge_unchanged",FX._lane_warning_half_width({"w":42.0,"src":"charge"})==21.0)
	print("DIRECT_LANE_RESULT ", JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)

func probe(cls: String, offset: float) -> void:
	var tag := cls+"_"+str(int(offset))
	Game.new_game(cls)
	Game.Tut.skip()
	for q in [1,2,3]:
		Game.state["q%d"%q]="done"
	Game.state["c2"]={"step":"done"}
	Game.brann_set("anvil")
	main.player.revive()
	main.goto_map("emberforge",Vector2(643,590))
	await frames(1)
	for foe in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(foe) and foe.world==main.world and not foe.is_in_group("bosses"):
			foe.queue_free()
	await frames(5)
	var p: Node=main.player
	p.global_position=Vector2(643,710)
	p.joy=Vector2.ZERO
	p.invuln=0.0
	p.dodge_iframes=0.0
	p.ward_t=0.0
	p.statuses.clear()
	Game.hp=Game.max_hp()
	var b: Node=main.world.ysort.get_node_or_null("Enemy_anvilward")
	if not is_instance_valid(b):
		check("native_story_spawn_"+tag,false)
		return
	var lanes: Array=[]
	for i in 110:
		if main.hud.intro.on:
			main.hud.intro.finish()
		lanes=b.bfx.tele.filter(func(t):return t.get("src")=="furrows" and t.get("en")==b and t.get("kind")=="lane")
		if lanes.size()==3:break
		await frames(1)
	if lanes.size()!=3:
		check("ai_native_three_furrows_"+tag,false,[b.moves,b.global_position,p.global_position])
		return
	check("ai_native_three_furrows_"+tag,b.engaged and b.moves.get("furrows",0)==1 and lanes.all(func(t):return is_equal_approx(float(t["total"]),0.9) and float(t["w"])==48.0))
	var lane: Dictionary=lanes[1]
	var a: Vector2=lane["pos"]
	var axis: Vector2=(lane["b"]-a).normalized()
	var along: Vector2=axis.orthogonal()
	# Authored arena is clear around the starting lane center.
	var origin: Vector2=(lane["pos"]+lane["b"])*0.5
	var hp0:=Game.hp
	var no_early_hit:=true
	var impact_pc:Vector2=p.pc()
	var elapsed:=0
	var inside:=false
	for i in 70:
		if bool(lane["done"]) or p.dead:break
		if i>=5:
			p.joy=along if (p.pc()-origin).dot(along)<offset else Vector2.ZERO
		impact_pc=p.pc()
		inside=lanes.any(func(t):return b.bfx.in_lane(t))
		await frames(1)
		if not bool(lane["done"]) and Game.hp<hp0:
			no_early_hit=false
		elapsed+=1
	p.joy=Vector2.ZERO
	var actual_offset:=absf((impact_pc-origin).dot(along))
	var damage:=float(b.bfx.dmg_by.get("furrows",0.0))
	var radius:=FX._lane_warning_half_width(lane)
	var in_paint:=actual_offset<radius
	var cap_ok:=false
	var points: PackedVector2Array=lane.get("warning_outline",PackedVector2Array())
	var span:float=a.distance_to(lane["b"])
	if not points.is_empty():
		var bounds:=Rect2(points[0],Vector2.ZERO)
		for xy in points:bounds=bounds.expand(xy)
		cap_ok=is_equal_approx(bounds.position.x,-32.0) and is_equal_approx(bounds.position.y,-32.0) and is_equal_approx(bounds.end.x,span+32.0) and is_equal_approx(bounds.end.y,32.0)
	check("drawn_capsule_matches_damage_"+tag,radius==32.0 and cap_ok,[radius,points.size()])
	check("native_attack_timing_"+tag,lanes.all(func(t):return t["done"]) and no_early_hit and elapsed>=50 and elapsed<=56 and not p.dead,[elapsed,damage])
	check("native_impact_matches_paint_"+tag,inside==(damage>0.0) and in_paint==inside and actual_offset>=offset-0.1 and actual_offset<offset+4.0,[actual_offset,radius,inside,damage])
	check("unchanged_expected_impact_"+tag,(damage>0.0 and p.statuses.has("burn")) if offset<32.0 else (damage==0.0 and not p.statuses.has("burn")),[actual_offset,damage])
