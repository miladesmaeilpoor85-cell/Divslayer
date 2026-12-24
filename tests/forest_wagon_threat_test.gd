extends "res://tests/questpointtest.gd"
## Keep the easier Broken Caravan clue free of the distant elite's opening rush;
## the optional ash stone remains guarded. Actual live AI, no invulnerability.
func run(m:Node)->void:
	main=m
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(10)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	for cls in ["warrior","mage","rogue","paladin"]:
		for rng in [1223,1225,2048]:
			seed(rng)
			Game.new_game(cls)
			Game.Tut.skip()
			main.player.revive()
			Game.elder_lines()
			main.goto_map("forest",Vector2(760,560))
			await frames(45)
			var hp0:=float(Game.hp)
			var distant_sorcerer_attack:=false
			for i in 600:
				main.player.joy=Vector2.ZERO
				for enemy in get_tree().get_nodes_in_group("enemies"):
					if is_instance_valid(enemy) and enemy.world==main.world and enemy.type=="wraith" and enemy.contact_windup>0.0:
						distant_sorcerer_attack=true
				await frames(1)
				if main.world.key != "forest" or main.switching or Game.hp<=0:break
			# Ordinary roaming boars are intentionally still able to threaten this route.
			check("wagon_no_sorcerer_rush_"+cls+"_"+str(rng),main.world.key=="forest" and not distant_sorcerer_attack,[hp0,Game.hp])
		seed(1223)
		Game.new_game(cls)
		Game.Tut.skip()
		main.player.revive()
		Game.elder_lines()
		main.goto_map("forest",Vector2(950,730))
		await frames(45)
		var hp0:=float(Game.hp)
		var sorcerer_warning:=false
		for i in 150:
			main.player.joy=Vector2.ZERO
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(enemy) and enemy.world==main.world and enemy.type=="wraith" and enemy.contact_windup>0.0:
					sorcerer_warning=true
			await frames(1)
			if main.world.key != "forest" or Game.hp<=0:break
		check("stone_retains_warned_threat_"+cls,sorcerer_warning and Game.hp<hp0,[hp0,Game.hp])
	check("all_expected_checks",results.size()==16)
	printerr("FOREST_WAGON_THREAT_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)
