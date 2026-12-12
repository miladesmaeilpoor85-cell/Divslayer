extends "res://tests/shrinetest.gd"
## Inspect the actual floating labels synchronously, before their drift tween.

func messages(text: String) -> Array:
	return main.world.fx.texts.get_children().filter(func(child):
		return child.get_script() == preload("res://scripts/float_text.gd") and child.get_child(0).text == text)

func check_watcher() -> void:
	var sh := await enter("shrine_shadows")
	for how in ["saw", "heard"]:
		main.player.global_position = Vector2(200, 200)
		sh.catch(how)
		var why := Game.t("A Watcher saw you!") if how == "saw" else Game.t("A Watcher heard your steps!")
		var labels := messages(why)
		var start: Vector2 = main.world.start_feet()
		check(how + "_returns_to_start", main.player.global_position == start)
		# Allow horizontal jitter and vertical stacking of successive messages.
		check(how + "_reason_at_restart", labels.size() == 1 and labels[0].position.distance_to(start + Vector2.UP * 52) < 22)

func check_heat(key: String, kind: String, hint: String) -> void:
	var sh := await enter(key)
	still_foes()
	var piece: Dictionary = obj(sh, kind)
	sh.strike(Rect2(-50, -50, 10, 10), Vector2.UP, false)
	check(kind + "_miss_silent", messages(hint).is_empty())
	hit(sh, piece)
	hit(sh, piece)
	check(kind + "_one_cold_hint", messages(hint).size() == 1 and not piece.get("lit", false))
	await frames(130)
	hit(sh, piece)
	check(kind + "_hint_recovers", messages(hint).size() == 1)
	var before := messages(hint).size()
	hit(sh, obj(sh, "source"))
	hit(sh, piece)
	check(kind + "_hot_hit_works", piece["lit"] and messages(hint).size() == before)

func check_stones() -> void:
	var sh := await enter("shrine_weight")
	still_foes()
	var a: Dictionary = sh.by_id["b0"]
	var b: Dictionary = sh.by_id["b1"]
	var lever: Dictionary = obj(sh, "lever")
	var away := Vector2i(7, 7)
	sh._place(a, away, false)
	sh._place(b, a["home"], false)
	var blocked: Vector2 = sh.cell_rect(b["home"]).get_center() + Vector2(0, 12)
	main.player.global_position = blocked
	hit(sh, lever)
	check("hero_blocks_both", a["cell"] == away and b["cell"] == a["home"])
	main.player.global_position = main.world.start_feet()
	var foe: Node = main.world.spawn_enemy("imp", blocked)
	hit(sh, lever)
	check("enemy_blocks_both", a["cell"] == away and b["cell"] == a["home"])
	foe.global_position = Vector2(120, 470)
	sh._place(a, away, false)
	sh._place(b, a["home"], false)
	hit(sh, lever)
	check("one_strike_after_clearing", a["cell"] == a["home"] and b["cell"] == b["home"])
	sh._place(a, b["home"], false)
	sh._place(b, a["home"], false)
	hit(sh, lever)
	check("one_strike_for_cycle", a["cell"] == a["home"] and b["cell"] == b["home"])

func run(m: Node) -> void:
	main = m
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_lang("en" if Game.has_arg("--en") else "fa")
	main.start_world()
	await frames(10)
	await check_watcher()
	await check_heat("shrine_embers", "brazier", Game.t("Strike the eternal flame first.", "اول به شعلهٔ جاودان ضربه بزن."))
	await check_heat("shrine_fuse", "barrel", Game.t("Light the blade at the flame.", "تیغت را با شعله روشن کن."))
	await check_stones()
	await frames(35)
	print("SHRINE_INTERACTIONS_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
