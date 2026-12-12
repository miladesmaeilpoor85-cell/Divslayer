extends "res://tests/questpointtest.gd"
## Use the real Forge vent geometry and damage clock. Stage only feet and time.
func run(m: Node) -> void:
	main = m
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	main.start_world()
	await frames(5)
	check("no_key_no_diversion", not Game.route_water("north"))
	for channel in ["", "north", "south"]:
		Game.new_game("warrior")
		Game.Tut.skip()
		Game.brann_set("anvil")
		if not channel.is_empty():
			check(channel + "_saved", Game.route_water(channel) and Game.load_game())
			check(channel + "_locked", not Game.route_water("south" if channel == "north" else "north"))
		main.goto_map("emberforge", Vector2(70, 520))
		await frames(3)
		var layer: Node = main.world.hazard_layer
		check(channel + "_vent_count", layer.vents.size() == 6)
		for vent in layer.vents:
			var r: Rect2 = vent.rect
			var cooled: bool = (channel == "north" and r.position.y == 240) or (channel == "south" and r.position.y == 860)
			main.player.global_position = r.get_center() + Vector2(0, 17)
			main.player.invuln = 0.0
			main.player.clear_statuses()
			Game.hp = Game.max_hp()
			layer.lava_t = float(vent.period) * 0.75 - float(vent.offset)
			for tick in 32:
				layer._physics_process(1.0 / 60.0)
			var hurt: bool = Game.hp < Game.max_hp() and main.player.statuses.has("burn")
			check("%s_%s" % [channel, r.position], vent.hot != cooled and hurt != cooled
				and (not cooled or (not vent.warn and Game.hp == Game.max_hp() and main.player.statuses.is_empty())), [vent.hot, Game.hp])
		if not channel.is_empty():
			Game.boss_defeated("anvilward")
			check(channel + "_return_line", Game.Story.line("return_" + channel) in Game.brann_lines())
			var gold := int(Game.state.gold)
			Game.brann_step()
			check(channel + "_paid_once", Game.brann_step() == "" and Game.brann() == "ignarok" and int(Game.state.gold) == gold + 350)
			Game.boss_defeated("ignarok")
			Game.brann_step()
			check(channel + "_final_gift", Game.load_game() and Game.brann() == "done" and Game.forge_water() == channel
				and Game.brann_step() == "" and int(Game.state.bonus_talents) == 3)
	main.goto_map("village", Vector2(420, 490))
	Game.start_ng()
	check("new_cycle_clears_water", Game.load_game() and Game.forge_water().is_empty())
	print("FORGE_CHANNELS_JSON ", JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
