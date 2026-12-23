extends Node
## Shop/cauldron labels and actual consumption, not a balance change.
const Gear = preload("res://scripts/gear.gd")
var failures := 0

func check(label: String, ok: bool, data := []) -> void:
	print(("PASS " if ok else "FAIL ") + label + " " + str(data))
	if not ok:
		failures += 1

func labels(root: Node) -> Array[String]:
	var out: Array[String] = []
	if root is Label:
		out.append(root.text)
	for child in root.get_children():
		out.append_array(labels(child))
	return out

func card_label_fits(root: Node, copy: String, container_class: String) -> bool:
	if root is Label and root.text == copy:
		var parent := root.get_parent()
		while parent != null and not parent.is_class(container_class):
			parent = parent.get_parent()
		return parent is Control and parent.get_global_rect().grow(1.0).encloses(root.get_global_rect())
	for child in root.get_children():
		if card_label_fits(child, copy, container_class):
			return true
	return false

func frames() -> void:
	for i in 3:
		await get_tree().process_frame

func run(main: Node) -> void:
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames()
	for locale in ["en", "fa"]:
		Game.lang = locale
		var expected := [
			"Up to 20 HP + 20% max HP (+ gear bonus)",
			"Up to 10 MP + 20% max MP",
			"Up to 50 HP + 30% max HP (+ gear bonus)"
		] if locale == "en" else [
			"تا ۲۰ جان + ۲۰٪ بیشینهٔ جان (+ پاداش تجهیزات)",
			"تا ۱۰ مانا + ۲۰٪ بیشینهٔ مانا",
			"تا ۵۰ جان + ۳۰٪ بیشینهٔ جان (+ پاداش تجهیزات)"
		]
		var shop: Control = main.hud.shop
		shop.open("hesk")
		await frames()
		var displayed := labels(shop.grid)
		for i in 3:
			check(locale + "_shop_value_" + str(i), expected[i] in displayed, displayed)
			check(locale + "_shop_label_fits_" + str(i), card_label_fits(shop.grid, expected[i], "Button"))
		shop.close()
		var craft: Control = main.hud.craft
		craft.open()
		await frames()
		displayed = labels(craft.list)
		for i in 3:
			check(locale + "_brew_value_" + str(i), expected[i] in displayed, displayed)
			check(locale + "_brew_label_fits_" + str(i), card_label_fits(craft.list, expected[i], "PanelContainer"))
		craft.close()
	for cls in ["warrior", "mage", "rogue", "paladin"]:
		for lv in [1, 20]:
			Game.cls = cls
			Game.state["level"] = lv
			for bonus in [0, 5]:
				Game.state["gear"] = {"eq": {}, "bag": []}
				if bonus:
					Gear.eq()["belt"] = {"slot":"belt", "stat":{"key":"potionBonus", "val":bonus}}
				Game.hp = 1.0
				Game.state["potions"] = 1
				Game.state["greater"] = 0
				main.player.drink()
				var fit := minf(Game.max_hp(), 1.0 + 20.0 + floorf(Game.max_hp() * 0.2) + bonus)
				check("health_%s_%d_gear%d" % [cls, lv, bonus], is_equal_approx(Game.hp, fit) and Game.state["potions"] == 0, [Game.hp, fit])
				Game.hp = 1.0
				Game.state["potions"] = 0
				Game.state["greater"] = 1
				main.player.drink()
				fit = minf(Game.max_hp(), 1.0 + 50.0 + floorf(Game.max_hp() * 0.3) + bonus)
				check("greater_%s_%d_gear%d" % [cls, lv, bonus], is_equal_approx(Game.hp, fit) and Game.state["greater"] == 0, [Game.hp, fit])
				Game.mp = 0.0
				Game.state["mana_potions"] = 1
				var consumed: bool = main.player.caster.drink_mana()
				fit = minf(Game.max_mp(), 10.0 + floorf(Game.max_mp() * 0.2))
				check("mana_%s_%d_gear%d" % [cls, lv, bonus], consumed and is_equal_approx(Game.mp, fit) and Game.state["mana_potions"] == 0, [Game.mp, fit])
	print("POTION_VALUE_DESCRIPTION_JSON " + JSON.stringify({"fails": failures}))
	get_tree().quit(1 if failures else 0)
