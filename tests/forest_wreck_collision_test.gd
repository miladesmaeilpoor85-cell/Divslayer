extends "res://tests/questpointtest.gd"
## Real forest chassis collision and scope-limited legacy Continue recovery.
## Run with a fresh disposable user profile.

const CART := Rect2(757,461,71,45)
const LEGACY := Vector2(807,490)
const CLEAR := Vector2(784,560)

func body_at(feet: Vector2) -> Rect2:
	return Rect2(feet-Vector2(13,34),Vector2(26,34))

func saved_feet() -> Vector2:
	var checkpoint = Game.read_game_save(Game.SAVE_PATH)
	if typeof(checkpoint) != TYPE_DICTIONARY:
		return Vector2.INF
	var state: Dictionary=checkpoint["state"]
	return Vector2(float(state["x"]),float(state["y"]))

func _walk_wagon(label: String) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world==main.world:
			e.queue_free()
	await frames(24)
	var compass: Node2D=main.world.fx.overlay.get_node("Compass")
	var contacts:=0
	var reached:=false
	for i in 320:
		var n: Node=main.player.near_npc
		if is_instance_valid(n) and n.get_meta("point_id","")=="forest_wagon":
			reached=true
			break
		main.player.joy=Vector2.from_angle(compass.rotation)
		await frames(1)
		contacts+=int(main.player.get_slide_collision_count()>0)
	main.player.joy=Vector2.ZERO
	check(label,reached and contacts==0,[reached,contacts,main.player.global_position])

func run(m: Node) -> void:
	main=m
	await frames(1)
	check("isolated_empty_profile",not Game.has_save())
	Game.new_game("mage")
	Game.Tut.skip()
	Game.set_lang("en")
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.elder_lines()
	Game.quest_point_interact("forest","forest_banner")
	Game.state["map"]="forest"
	Game.state["x"]=LEGACY.x
	Game.state["y"]=LEGACY.y
	Game.state["gold"]=73
	Game.state["potions"]=2
	Game.hp=17.0
	Game.mp=7.0
	check("old_position_was_inside_new_chassis",body_at(LEGACY).intersects(CART))
	check("legacy_disk_save_written",Game.try_save_game() and saved_feet()==LEGACY)
	# Exercise the exact Continue route, not a direct state migration helper.
	main._on_start("",true)
	await frames(3)
	var resolved: Vector2=main.player.global_position
	var old_blockers:=0
	for wall: Rect2 in main.world.wall_rects:
		if wall!=CART and body_at(LEGACY).intersects(wall):
			old_blockers+=1
	check("legacy_origin_clear_before_new_chassis",old_blockers==0,old_blockers)
	check("continue_recovered_only_blocked_location",main.world.key=="forest" and resolved!=LEGACY and resolved.distance_to(LEGACY)<=72.0 and not main.world.wall_hit(body_at(resolved)),resolved)
	check("corrected_position_persisted",saved_feet().is_equal_approx(resolved),[saved_feet(),resolved])
	check("quest_and_hero_state_preserved",Game.cls=="mage" and Game.hp==17.0 and int(Game.state["gold"])==73 and int(Game.state["potions"])==2 and Game.quest_collection("q1","forest_clues")==["banner"] and not Game.q1_crypt_open())
	var sprite: Sprite2D=null
	for n in main.world.ysort.get_children():
		if n is Sprite2D and n.texture!=null and n.texture.resource_path.ends_with("/forest_caravan_wreck_preview.png"):
			sprite=n
	check("chassis_shape_matches_shifted_sprite",main.world.wall_rects.has(CART) and main.world.stats["walls"]==7 and is_instance_valid(sprite) and sprite.position==Vector2(807,520))
	var checked:=0
	var bad:=0
	var max_shift:=0.0
	if main.world.has_method("resolve_arrival_feet"):
		# Every sampled point whose full hero body overlaps new chassis must
		# move onto nearby clear floor. Adjacent old walls count when finding it.
		for x in range(742,844,2):
			for y in range(460,542,2):
				var start:=Vector2(x,y)
				if not body_at(start).intersects(CART):
					continue
				var finish: Vector2=main.world.resolve_arrival_feet(start,Vector2(26,34))
				checked+=1
				max_shift=maxf(max_shift,finish.distance_to(start))
				if finish==start or main.world.wall_hit(body_at(finish)) or finish.distance_to(start)>72.0:
					bad+=1
		check("all_overlapping_sampled_saves_recover_nearby",checked>1000 and bad==0,[checked,bad,max_shift])
		var unrelated:=Vector2(220,190)
		check("unrelated_old_wall_is_not_silently_remapped",main.world.resolve_arrival_feet(unrelated,Vector2(26,34))==unrelated)
		check("clear_anchor_and_grazing_boundary_untouched",main.world.resolve_arrival_feet(CLEAR,Vector2(26,34))==CLEAR and main.world.resolve_arrival_feet(Vector2(744,520),Vector2(26,34))==Vector2(744,520))
	else:
		check("all_overlapping_sampled_saves_recover_nearby",false)
		check("unrelated_old_wall_is_not_silently_remapped",false)
		check("clear_anchor_and_grazing_boundary_untouched",false)
	# A formerly clear save can recover east or north of the chassis. The
	# unchanged quest must still guide out, not point into the new blocker.
	await _walk_wagon("recovered_east_compass_reaches_wagon")
	main.goto_map("forest",Vector2(807,472))
	await frames(3)
	check("north_recovery_on_clear_ground",main.player.global_position.y<461.0 and not main.world.wall_hit(main.player.body_rect()),main.player.global_position)
	await _walk_wagon("recovered_north_compass_reaches_wagon")
	# Persist a clear anchor, return to title, then actual Continue again.
	main.goto_map("forest",CLEAR)
	await frames(3)
	main._quit_to_title()
	await frames(6)
	main._on_start("",true)
	await frames(3)
	check("clear_continue_remains_exact",main.player.global_position.is_equal_approx(CLEAR) and saved_feet().is_equal_approx(CLEAR),main.player.global_position)
	# Walk against the body through actual CharacterBody2D movement.
	main.goto_map("forest",Vector2(738,520))
	await frames(4)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.world==main.world:
			e.queue_free()
	await frames(3)
	main.player.invuln=99999.0
	main.player.joy=Vector2.RIGHT
	await frames(35)
	main.player.joy=Vector2.ZERO
	var stopped: Vector2=main.player.global_position
	check("real_rightward_walk_hits_chassis",stopped.x>739.0 and stopped.x<=744.05 and absf(stopped.y-520.0)<0.2 and main.player.get_slide_collision_count()>0,stopped)
	main.player.joy=Vector2.DOWN
	for i in 45:
		if main.player.global_position.y>=545.0:
			break
		await frames(1)
	main.player.joy=Vector2.RIGHT
	for i in 95:
		if main.player.global_position.x>=855.0:
			break
		await frames(1)
	main.player.joy=Vector2.ZERO
	check("real_detour_round_south_chassis",main.player.global_position.x>=855.0 and main.player.global_position.y>=545.0 and main.player.global_position.y<550.0 and not main.world.wall_hit(main.player.body_rect()),main.player.global_position)
	get_tree().quit(0 if fails.is_empty() else 1)
