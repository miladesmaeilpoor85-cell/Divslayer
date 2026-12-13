extends "res://tests/potion_feedback_test.gd"
## Real touch, opening purse, saved receipt and a failed checkpoint.

func run(main: Node) -> void:
	get_tree().root.size = Vector2i(854, 400)
	await frames()
	for lang in ["en", "fa"]:
		Game.set_lang(lang)
		Game.new_game("warrior")
		main.start_world()
		await frames()
		var shop: Control = main.hud.shop
		shop.open("merchant")
		await frames()
		var offer := shop.find_child("StarterBundle", true, false) as Button
		check(lang + "_starter_offer", offer != null and offer.is_visible_in_tree(), offer)
		if offer == null:
			shop.close()
			continue
		var point := offer.get_global_rect().get_center()
		var stock: int = Game.state.potions
		var mana: int = Game.state.mana_potions
		check(lang + "_price", Game.num(10) in offer.text and Game.num(14) in offer.text
			and Game.t("Mana", "مانا") in offer.text and offer.size.x >= offer.get_minimum_size().x, offer.text)
		var tmp := Game.SAVE_PATH + ".tmp"
		if DirAccess.make_dir_absolute(tmp) == OK:
			await tap(point)
			DirAccess.remove_absolute(tmp)
			check(lang + "_rollback", Game.state.gold == 40 and Game.state.potions == stock
				and Game.state.mana_potions == mana and not Game.state.has("starter_bundle"), shop.info_l.text)
		else:
			check(lang + "_blocked_save_fixture", false, tmp)
		await tap(point)
		await frames()
		check(lang + "_purchase", Game.state.gold == 30 and Game.state.potions == stock + 1
			and Game.state.mana_potions == mana + 1 and offer.disabled, shop.info_l.text)
		await tap(point)
		offer.pressed.emit()
		check(lang + "_stale_press", Game.state.gold == 30 and Game.state.potions == stock + 1, Game.state.gold)
		shop.close()
		var loaded := Game.load_game()
		shop.open("merchant")
		await frames()
		check(lang + "_resume", loaded and not offer.visible and Game.state.gold == 30
			and Game.state.potions == stock + 1 and Game.state.mana_potions == mana + 1, Game.state.gold)
		shop.close()
		Game.new_game("paladin")
		Game.toll_set("done")
		Game.state.gold = 7
		shop.open("merchant")
		await frames()
		check(lang + "_discounted_gap", offer.visible and offer.disabled and Game.num(8) in offer.text
			and Game.num(11) in offer.text, offer.text)
		shop.close()
		Game.state.gold = 8
		shop.open("merchant")
		await frames()
		await tap(offer.get_global_rect().get_center())
		check(lang + "_discounted_price", Game.state.gold == 0 and offer.disabled, Game.state.gold)
		shop.close()
		Game.new_game("rogue")
		shop.open("hesk")
		check(lang + "_other_vendor", not offer.visible, shop.vendor)
		shop.close()
		Game.set_q(1, "done")
		shop.open("merchant")
		check(lang + "_finished", not offer.visible, Game.q(1))
		shop.close()
		await frames()
	print("SHOP_ECONOMY failures=", failed)
	get_tree().quit(1 if failed else 0)
