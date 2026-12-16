extends "res://tests/bosstest.gd"
## The OS and game language are independent. Keep the hero readable in live boss UI.

func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	var os_lang := OS.get_environment("HUD_OS_LANG")
	var app_lang := OS.get_environment("HUD_GAME_LANG")
	var shot_dir := OS.get_environment("HUD_PROOF")
	if os_lang.is_empty():
		os_lang = "fa"
	if app_lang.is_empty():
		app_lang = os_lang
	TranslationServer.set_locale(os_lang)
	Game.set_lang(app_lang)
	for s in ["music","sound","shake"]:
		Game.set_setting(s,false)
	Game.set_setting("fx",0)
	get_tree().root.size = Vector2i(2048,921) if shot_dir.is_empty() else Vector2i(1280,576)
	Game.new_game("warrior")
	main.start_world()
	await frames(12)
	var b := await arena("boss",true,false)
	check("real_arzhang_exists",is_instance_valid(b))
	if not is_instance_valid(b):
		get_tree().quit(1)
		return
	var h: Node = main.hud
	var p: Node = main.player
	b.set_physics_process(false)
	b.ph = 2
	b.shield = 3
	b.hp = b.max_hp * 0.3
	h.boss_ui.track(b)
	h.intro.finish()
	h.clear_msgs()
	if h.title_tw:
		h.title_tw.kill()
	h.title.modulate.a = 0.0
	var here: Vector2 = p.pc()
	var lane: Dictionary = b.bfx.lane(here - Vector2(85,0), here + Vector2(85,0), 65.0, 99.0,
		Color.RED, func(_t): pass,b)
	lane["src"] = "charge"
	Game.hp = 26.0
	Game.mp = 7.0
	Game.state.gold = 3450
	p.stamina = 41.0
	h.refresh()
	await frames(10)
	var cases: Array = [Vector2i(2048,921), Vector2i(1280,720)]
	if not shot_dir.is_empty():
		cases = [get_tree().root.size]
	for dim in cases:
		get_tree().root.size = dim
		for ix in [0,1,2]:
			Game.set_setting("ui",ix)
			Game.set_setting("left_hand",ix == 0)
			await frames(12)
			var tag := "%s_%s_%s_%d" % [os_lang,app_lang,str(dim),ix]
			var screen := get_viewport().get_visible_rect()
			var controls: Array = [h.hp_bar,h.mp_bar,h.st_bar,h.gold_chip]
			var rectangles: Array[Rect2] = []
			for v: Control in controls:
				rectangles.append(v.get_global_rect())
			var valid := true
			var clear := true
			for r in rectangles:
				valid = valid and r.has_area() and screen.grow(0.1).encloses(r)
				for other in [h.menu_btn,h.minimap,h.boss_ui.bar]:
					clear = clear and not r.intersects(other.get_global_rect())
			check("four_resource_boxes_visible_"+tag, valid, [screen,rectangles])
			check("hero_stats_dont_overlap_boss_or_map_"+tag, clear,[h.boss_ui.bar.get_global_rect(),rectangles])
			var expected := [Game.num("%d / %d" % [ceil(Game.hp),int(Game.max_hp())]),
				Game.num("%d / %d" % [ceil(Game.mp),int(Game.max_mp())]),
				Game.num("%d / %d" % [ceil(p.stamina),int(Game.max_stamina())])]
			check("each_live_number_and_coins_"+tag, h.hp_bar.text.contains(expected[0])
				and h.mp_bar.text.contains(expected[1]) and h.st_bar.text.contains(expected[2])
				and h.gold_chip.get_node("Value").text == Game.num(3450),
				[h.hp_bar.text,h.mp_bar.text,h.st_bar.text,h.gold_chip.get_node("Value").text,expected])
			var m_mid: float = h.minimap.get_global_rect().get_center().x
			var p_mid: float = h.hp_bar.get_global_rect().get_center().x
			check("minimap_left_still_matches_os_rtl_"+tag, (m_mid < screen.get_center().x) == (os_lang == "fa"))
			check("hero_on_opposite_side_"+tag, (p_mid > screen.get_center().x) == (os_lang == "fa"))
			check("actual_arzhang_warning_stays_visible_"+tag, h.boss_ui.action_l.visible
				and h.boss_ui.action_l.text == Game.t("Move sideways out of the charge lane","به پهلو از مسیر یورش بیرون برو"))
			if not shot_dir.is_empty() and ix == 2:
				await RenderingServer.frame_post_draw
				var im := get_viewport().get_texture().get_image()
				check("actual_render_written_"+tag,im.save_png(shot_dir.path_join("hud-"+os_lang+"-"+app_lang+".png")) == OK,im.get_size())
	# Exercise the same inset geometry as Android, but inject it on desktop.
	# Independent large-UI+left-hand and a stronger asymmetric cutout.
	if h.has_method("_layout_inset"):
		Game.set_setting("ui", 2)
		for hand in [false, true]:
			Game.set_setting("left_hand", hand)
			var vp := get_viewport().get_visible_rect().size
			var inset := Rect2(49, 8, vp.x - 104, vp.y - 18)
			h._layout_inset(inset, Game.ui_scale())
			await frames(3)
			var status: Rect2 = h.hero_status.get_global_rect()
			var bar: Rect2 = h.boss_ui.bar.get_global_rect()
			var minimap: Rect2 = h.minimap.get_global_rect()
			var tag := "%s_%s_%s" % [os_lang, app_lang, hand]
			check("whole_hero_backdrop_inside_simulated_safe_area_" + tag, inset.grow(0.15).encloses(status),[inset,status])
			check("entire_panel_clear_of_boss_and_map_with_asymmetric_inset_" + tag,
				not status.intersects(bar) and not status.intersects(minimap),[status,bar,minimap])
			var blocked := false
			for info in h.pad.buttons().values():
				var centre: Vector2 = h.pad.get_global_transform_with_canvas() * info.pos
				if status.has_point(centre):
					blocked = true
					break
			check("hero_backdrop_does_not_cover_touch_button_centres_" + tag,
				not blocked and h.hero_status.mouse_filter == Control.MOUSE_FILTER_IGNORE)
		h.apply_layout()
	Game.hp = 13
	Game.mp = 2
	Game.state.gold = 3481
	p.stamina = 12
	h.refresh()
	await frames(8)
	check("changed_values_update_without_reopening_hud",h.hp_bar.text.contains(Game.num(13))
		and h.mp_bar.text.contains(Game.num(int(ceil(Game.mp)))) and h.st_bar.text.contains(Game.num(int(ceil(p.stamina))))
		and h.gold_chip.get_node("Value").text == Game.num(3481))
	get_tree().quit(1 if not fails.is_empty() else 0)
