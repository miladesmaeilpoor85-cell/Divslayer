extends Node

const Gear = preload("res://scripts/gear.gd")
var failed:= 0

func frames() -> void:
	for i in 3:
		await get_tree().process_frame

func check(tag: String, ok: bool, value) -> void:
	print("%s %s %s" %["PASS" if ok else "FAIL", tag, value])
	failed += int(not ok)

func has_label(node: Node, wanted: String) -> bool:
	if node is Label and node.text == wanted:
		return true
	for child in node.get_children():
		if has_label(child, wanted):
			return true
	return false

func tap(pos: Vector2) -> void:
	for down in [true, false]:
		var ev:= InputEventScreenTouch.new()
		ev.index = 0
		ev.position = pos
		ev.pressed = down
		get_viewport().push_input(ev, true)
		await get_tree().process_frame

func combat_text(main: Node) -> String:
	var layer: Node = main.world.fx.texts if main.world.fx and main.world.fx.texts else main.world
	for child in layer.get_children().duplicate():
		if child.get_script() == preload("res://scripts/float_text.gd"):
			var txt: String = child.get_child(0).text
			child.queue_free()
			if txt.begins_with("+"):
				return txt
	return ""

func quote(n: int) -> String:
	return Game.t("Up to %d HP" % n, "تا %s جان" % Game.num(n))

func run(main: Node) -> void:
	get_tree().root.size = Vector2i(1280, 576)
	await frames()
	for lang in ["en", "fa"]:
		Game.lang = lang
		Game.new_game("warrior")
		Game.state.herbs = 3
		Game.state.essence = 1
		main.start_world()
		await frames()
		var shop: Control = main.hud.shop
		var stock: int = Game.state.potions
		shop.open("merchant")
		await frames()
		check(lang + "_shop_28", has_label(shop.grid.get_child(0), quote(28)), quote(28))
		check(lang + "_mana_unchanged", has_label(shop.grid.get_child(1), Game.t("+10 MP", "+۱۰ مانا")), "mana")
		await tap(shop.grid.get_child(0).get_global_rect().get_center())
		check(lang + "_buy_exact", Game.state.gold == 32 and Game.state.potions == stock + 1, [Game.state.gold, Game.state.potions])
		shop.close()
		await frames()
		shop.open("hesk")
		await frames()
		check(lang + "_hom_28", has_label(shop.grid.get_child(0), quote(28)), quote(28))
		check(lang + "_hom_greater_cap", has_label(shop.grid.get_child(2), quote(40)), quote(40))
		shop.close()
		await frames()
		var craft: Control = main.hud.craft
		craft.open()
		await frames()
		check(lang + "_craft_28", has_label(craft.list.get_child(0), quote(28)), quote(28))
		check(lang + "_craft_greater_cap", has_label(craft.list.get_child(2), quote(40)), quote(40))
		var brew: Button = craft.find_child("Brew_hp_potion", true, false)
		await tap(brew.get_global_rect().get_center())
		check(lang + "_brew_exact", Game.state.gold == 29 and Game.herbs() == 2 and Game.state.potions == stock + 2, [Game.state.gold, Game.herbs(), Game.state.potions])
		craft.close()
		await frames()
		var pad: Control = main.hud.pad
		var target: Vector2 = pad.get_global_transform_with_canvas() * Vector2(pad.buttons()["potion"].pos)
		Game.hp = 5
		await tap(target)
		var floating:= combat_text(main)
		check(lang + "_ordinary_uncapped", Game.hp == 33 and Game.state.potions == stock + 1 and floating == Game.num("+28"), [Game.hp, Game.state.potions, floating])
		await frames()
		Game.hp = 39
		await tap(target)
		floating = combat_text(main)
		check(lang + "_ordinary_capped", Game.hp == 40 and Game.state.potions == stock and floating == Game.num("+1"), [Game.hp, Game.state.potions, floating])
		await frames()
		await tap(target)
		floating = combat_text(main)
		check(lang + "_full_no_use", Game.hp == 40 and Game.state.potions == stock and floating == "", [Game.hp, Game.state.potions, floating])
		Game.hp = 39.5
		await tap(target)
		floating = combat_text(main)
		check(lang + "_fractional_capped", Game.hp == 40 and Game.state.potions == stock - 1 and floating == "+" + Game.dec(0.5), [Game.hp, Game.state.potions, floating])
		await frames()
		Game.hp = 10
		Game.state.greater = 1
		Game.state.potions = 0
		await tap(target)
		floating = combat_text(main)
		check(lang + "_greater_fallback_cap", Game.hp == 40 and Game.state.greater == 0 and floating == Game.num("+30"), [Game.hp, Game.state.greater, floating])
		await frames()
		Game.state.level = 21
		Game.state.potions = 1
		Game.state.greater = 1
		Game.hp = 80
		await tap(target)
		floating = combat_text(main)
		check(lang + "_greater_preferred_uncapped", Game.hp == 190 and Game.state.greater == 0 and Game.state.potions == 1 and floating == Game.num("+110"), [Game.hp, Game.state.greater, Game.state.potions, floating])
		await frames()
		check(lang + "_scaled_quotes", Game.craft_desc(Game.recipe("hp_potion")) == quote(60) and Game.craft_desc(Game.recipe("greater_hp")) == quote(110), [Game.craft_desc(Game.recipe("hp_potion")), Game.craft_desc(Game.recipe("greater_hp"))])
		await frames()
		Game.state.potions = 1
		Game.hp = 199.99
		await tap(target)
		floating = combat_text(main)
		check(lang + "_tiny_capped", Game.hp == 200 and Game.state.potions == 0 and floating == "+<" + Game.dec(0.1), [Game.hp, Game.state.potions, floating])
		await frames()
		Gear.eq()["belt"] = { "stat": { "key": "potionBonus", "val": 5}}
		Game.state.potions = 1
		Game.hp = 50
		await tap(target)
		floating = combat_text(main)
		check(lang + "_gear_bonus_preserved", Game.hp == 115 and Game.craft_desc(Game.recipe("hp_potion")) == quote(65) and floating == Game.num("+65"), [Game.hp, floating])
	get_tree().quit(1 if failed else 0)
