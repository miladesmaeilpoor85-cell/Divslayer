extends Node
var failures := 0

func frames() -> void:
	for i in 3:
		await get_tree().process_frame

func check(tag: String, valid: bool, shop: Control) -> void:
	print("%s %s gold=%d armor=%d armed=%s" % ["PASS" if valid else "FAIL",tag,int(Game.state.gold),int(Game.state.armor),shop._armed])
	if not valid:
		failures += 1

func click(c: Control) -> void:
	var p := c.get_global_rect().get_center()
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = p
		ev.global_position = p
		ev.pressed = down
		get_viewport().push_input(ev, true)
		await get_tree().process_frame

func run(main: Node) -> void:
	get_tree().root.size = Vector2i(1280,576)
	await frames()
	for lang in ["en", "fa"]:
		Game.lang = lang
		Game.new_game("rogue")
		Game.state.gold = 60
		main.start_world()
		await frames()
		var shop: Control = main.hud.shop
		shop.open("smith")
		await frames()
		await click(shop.grid.get_child(0) as Button)
		check(lang + "_first_arms", Game.state.gold == 60 and Game.state.armor == 0 and shop._armed == "armor_1", shop)
		var armed_at: int = shop._armed_at
		await click(shop.close_btn)
		check(lang + "_actually_closed", not shop.visible, shop)
		shop.open("smith")
		await frames()
		check(lang + "_within_old_confirm_window", Time.get_ticks_msec() - armed_at <= 4000, shop)
		await click(shop.grid.get_child(0) as Button)
		check(lang + "_reopen_requires_fresh_confirmation", Game.state.gold == 60 and Game.state.armor == 0 and shop._armed == "armor_1", shop)
		await frames()
		if Game.state.armor == 0:
			await click(shop.grid.get_child(0) as Button)
		check(lang + "_same_session_confirmation_spends_exactly_45", Game.state.gold == 15 and Game.state.armor == 1, shop)
		var saved = Game.read_game_save(Game.SAVE_PATH)
		check(lang + "_purse_and_tier_persist", saved is Dictionary and int(saved.state.gold) == 15 and int(saved.state.armor) == 1, shop)
		await click(shop.close_btn)
	get_tree().quit(1 if failures else 0)
