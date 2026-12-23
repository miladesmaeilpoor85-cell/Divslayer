extends "res://tests/forest_glen_route_test.gd"
## Permanent in-world clue for a previously completed Glen save: real
## route, no rewritten quest state or new Talk interaction.
const GLEN := "forest_glen"
const STORE := "shrine_glen_storehouse"
const SIGN := "res://scenes/stages/deep_grove/storehouse_trail_marker.tscn"

func state_digest() -> Array:
	return [Game.glen_stage(), Game.state.get("glen_route", ""), Game.quest_step("q1"),
		int(Game.state["gold"]), int(Game.state["potions"]), Game.shrine_done(STORE)]

func marker() -> Node2D:
	return main.world.get_node_or_null("StorehouseTrailMarker") as Node2D

func canvas_rect(c: Control) -> Rect2:
	var xf := c.get_global_transform_with_canvas()
	return Rect2(xf * Vector2.ZERO, xf * c.size - xf * Vector2.ZERO)

func stable_sign(tag: String) -> void:
	var sign := marker()
	check("scene_exact_" + tag, sign != null and sign.scene_file_path == SIGN and sign.get_parent() == main.world
		and sign.position == Vector2(1775, 690) and sign.is_visible_in_tree())
	if sign == null:
		return
	var post := sign.get_node("SignPost") as Sprite2D
	check("reused_actual_art_" + tag, post.texture.resource_path == "res://assets/art/MapObjects/g_sign.png"
		and post.is_visible_in_tree() and post.owner == sign)
	check("no_interaction_or_collision_" + tag, not sign.is_in_group("npcs") and not sign.is_in_group("quest_points")
		and sign.find_children("*", "CollisionObject2D", true, false).is_empty())
	var art_rect := Rect2(sign.position + post.position - post.texture.get_size() * post.scale * 0.5,
		post.texture.get_size() * post.scale)
	check("art_clear_of_walls_" + tag, not main.world.wall_hit(art_rect))
	var duplicate_count := 0
	for n in main.world.get_children():
		if n.scene_file_path == SIGN:
			duplicate_count += 1
	check("one_actual_sign_" + tag, duplicate_count == 1)

func inspect_locale(lang: String, tag: String) -> void:
	var sign := marker()
	if sign == null:
		return
	Game.set_lang(lang)
	await frames(5)
	var panel := sign.get_node("RoutePlaque") as PanelContainer
	var east := sign.get_node("RoutePlaque/Routes/East/Caption") as Label
	var west := sign.get_node("RoutePlaque/Routes/West/Caption") as Label
	var ea := sign.get_node("RoutePlaque/Routes/East/Arrow") as Control
	var wa := sign.get_node("RoutePlaque/Routes/West/Arrow") as Control
	check("localized_actual_text_" + tag, east.text == Game.t("Stone Sluice Storehouse (optional)", "انبار آب‌بند سنگی (اختیاری)")
		and west.text == Game.t("Forest return", "بازگشت به جنگل") and east.is_visible_in_tree() and west.is_visible_in_tree())
	check("directions_fixed_in_locale_" + tag, ea.position.x > east.position.x and wa.position.x < west.position.x)
	check("native_text_fits_" + tag, east.get_minimum_size().x <= east.size.x + 0.5 and west.get_minimum_size().x <= west.size.x + 0.5
		and east.get_minimum_size().y <= east.size.y + 0.5 and west.get_minimum_size().y <= west.size.y + 0.5
		and absf(panel.position.x + panel.size.x * 0.5) <= 1.0, [panel.position, panel.size, east.size, east.get_minimum_size(), west.size])
	for control in [panel, east, west, ea, wa]:
		check("touch_passthrough_" + tag + "_" + control.name + str(control.get_parent().name), control.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	var r := canvas_rect(panel)
	check("plaque_visible_with_camera_" + tag, get_viewport().get_visible_rect().encloses(r), [r, get_viewport().get_visible_rect()])
	var mm: Control = main.hud.minimap
	var quest: Control = main.hud.quest_l
	check("plaque_clear_of_minimap_" + tag, not mm.is_visible_in_tree() or not r.intersects(canvas_rect(mm)), [r, canvas_rect(mm)])
	check("plaque_clear_of_objective_" + tag, not quest.is_visible_in_tree() or not r.intersects(canvas_rect(quest)), [r,canvas_rect(quest)])


func run(m: Node) -> void:
	main = m
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(8)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_setting("fx", 0)
	# Fresh players see the same route marker; the optional branch has
	# not yet activated the refuge dialog or marked its reward complete.
	main.goto_map(GLEN, Vector2(1740, 725))
	await frames(12)
	stable_sign("fresh")
	check("fresh_progress_unmodified", Game.glen_stage() == "" and not Game.quest_point_available(GLEN, "glen_refuge"))
	# Reproduce the old saved player who already completed the refuge and
	# the obsolete tip flag has been consumed. Use actual Save/Quit/Continue.
	Game.state["glen_stage"] = "done"
	Game.state["glen_route"] = "north"
	Game.v18()["tips"]["storehouse"] = true
	main.goto_map("forest", Vector2(1030, 155))
	await frames(45)
	var before := state_digest()
	main._quit_to_title()
	await frames(10)
	check("legacy_done_save", Game.load_game() and Game.state["map"] == "forest" and Game.glen_stage() == "done"
		and Game.v18()["tips"].get("storehouse", false))
	main._on_start("", true)
	await frames(45)
	check("old_save_real_continue", main.world.key == "forest" and state_digest() == before)
	var hero: Node = main.player
	check("real_east_glen_entry", await cross_exit(Vector2.RIGHT, GLEN))
	if main.world.key != GLEN:
		get_tree().quit(1)
		return
	stable_sign("old_save")
	check("completed_refuge_does_not_respawn", not Game.quest_point_available(GLEN, "glen_refuge"))
	var first_sign: WeakRef = weakref(marker())
	for p in [Vector2(350,725),Vector2(700,725),Vector2(980,725),Vector2(1250,725),Vector2(1500,725),Vector2(1740,725)]:
		if not await walk_to(p,GLEN):
			check("arrival_stall", false, [p,main.player.global_position])
			get_tree().quit(1)
			return
	await frames(45)
	for spec in [[Vector2i(854,400),"fa",0,0],[Vector2i(854,400),"en",1,1],[Vector2i(854,400),"fa",2,2],[Vector2i(854,400),"en",2,2],[Vector2i(1280,576),"en",2,2],[Vector2i(1280,576),"fa",1,1]]:
		get_tree().root.size = spec[0]
		Game.set_setting("cam", spec[2])
		Game.set_setting("ui", spec[3])
		await frames(35)
		await inspect_locale(spec[1], str(spec[0]) + spec[1] + str(spec[2]) + "ui" + str(spec[3]))
	check("stable_old_save_progress", state_digest() == before and main.player == hero)
	if not await walk_to(Vector2(1940,725), GLEN):
		check("east_walk_stalled", false)
		get_tree().quit(1)
		return
	check("real_east_storehouse_entry", await cross_exit(Vector2.RIGHT, STORE) and main.world.shrine != null)
	if main.world.key != STORE:
		get_tree().quit(1)
		return
	check("no_old_marker_retained", first_sign.get_ref() == null and marker() == null)
	check("storehouse_still_optional", not Game.shrine_done(STORE) and Game.glen_stage() == "done")
	if not await walk_to(Vector2(340,457),STORE):
		check("storehouse_return_stalled", false)
		get_tree().quit(1)
		return
	check("real_return_from_storehouse", await cross_exit(Vector2.DOWN, GLEN))
	if main.world.key != GLEN:
		get_tree().quit(1)
		return
	stable_sign("returned")
	check("same_hero_and_legacy_reward_state", main.player == hero and state_digest() == before)
	for p in [Vector2(1740,725),Vector2(1500,725),Vector2(1250,725),Vector2(980,725),Vector2(700,725),Vector2(350,725),Vector2(56,725)]:
		if not await walk_to(p,GLEN):
			check("west_walk_stalled", false, p)
			get_tree().quit(1)
			return
	check("west_direction_returns_to_forest", await cross_exit(Vector2.LEFT,"forest") and state_digest() == before)
	printerr("GLEN_TRAIL_MARKER_RESULT " + JSON.stringify({"fails": fails,"checks": results.size()}))
	get_tree().quit(0 if fails.is_empty() else 1)
