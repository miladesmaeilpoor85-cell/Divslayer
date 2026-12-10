extends Node
## A controlled final hit on the authored story foe, then fresh title Continue.
## The staged profile reaches the arena without replaying the earlier chapters.
var main: Node
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func check(label: String, ok: bool, detail: Variant = "") -> void:
	failures += 0 if ok else 1
	print(("PASS " if ok else "FAIL ") + label + " " + str(detail))

func boss_in_world(kind: String) -> Node:
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe.world == main.world and foe.type == kind and not foe.dead:
			return foe
	return null

func tap_continue() -> bool:
	var button := main.menu.find_child("Continue", true, false) as Button
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		return false
	var at := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		get_viewport().push_input(ev, true)
		await frames(2)
	return true

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 720)
	Game.set_lang("en" if Game.has_arg("--en") else "fa")
	var king := Game.has_arg("--king")
	var no_victory := Game.has_arg("--no-victory")
	var map := "peaks" if king else "shadowfen"
	var kind := "boss2" if king else "matriarch"
	var n := 2 if king else 3
	var bounty := 60 if king else 80
	var key := "q%d" % n
	var path: String = Game.SAVE_PATH
	if not Game.has_arg("--consume"):
		check("isolated_empty_profile", not FileAccess.file_exists(path))
		Game.new_game("warrior")
		Game.state["map"] = map
		Game.state["x"] = 610
		Game.state["y"] = 430
		Game.set_q(1, "done")
		Game.set_q(2, "active" if king else "done")
		if not king:
			Game.set_q(3, "active")
		Game.state["defeated"] = {"boss": true} if king else {"boss": true, "boss2": true}
		Game.brann_set("anvil")
		main.start_world()
		await frames(8)
		for foe in get_tree().get_nodes_in_group("enemies"):
			if foe.world == main.world and foe.type != kind:
				foe.queue_free()
		var boss := boss_in_world(kind)
		check("authored_story_enemy_present", is_instance_valid(boss))
		if not is_instance_valid(boss):
			get_tree().quit(2)
			return
		var start_gold := int(Game.state.gold)
		if no_victory:
			Game.save_game()
		else:
			if main.hud.intro.on:
				main.hud.intro.finish()
			boss.hp = 1.0
			boss.inv = 0.0
			if not king:
				boss._set_hidden(false)
			boss.hurt(9999.0, false, Vector2.RIGHT)
			check("real_damage_marks_victory", boss.dead and Game.is_defeated(kind) and Game.q(n) == "complete")
		var primary: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		var backup: Variant = JSON.parse_string(FileAccess.get_file_as_string(path + ".bak"))
		check("raw_backup_is_valid", Game._is_usable_hero_save(backup))
		if not Game._is_usable_hero_save(primary) or not Game._is_usable_hero_save(backup):
			get_tree().quit(2)
			return
		var p: Dictionary = primary.state
		var b: Dictionary = backup.state
		print("BACKUP_SHAPE ", map, " ", b.get(key), " defeated=", b.defeated.get(kind), " purse=", b.gold, " primary=", p.gold)
		check("natural_backup_has_coherent_quest_and_purse",
			(bool(b.defeated.get(kind, false)) and b[key] == "complete" and b.gold == p.gold) if not no_victory
			else (not b.defeated.has(kind) and b[key] == "active" and b.gold == start_gold))
		var f := FileAccess.open("user://story-backup-expected.json", FileAccess.WRITE)
		f.store_string(JSON.stringify({"gold":p.gold, "essence":p.get("essence", 0), "relic":Game.Gear.has_relic(str(Game.Gear.relic(kind).uniq))}))
		f.close()
	else:
		var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://story-backup-expected.json"))
		var old := FileAccess.get_file_as_string(path + ".bak")
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string("{\"v\":2,")
		f.close()
		main.show_menu()
		await frames(9)
		var hit := await tap_continue()
		check("fresh_actual_title_continue_uses_backup", hit and is_instance_valid(main.world) and main.world.key == map)
		if not is_instance_valid(main.world):
			get_tree().quit(2)
			return
		await frames(4)
		var now := int(Game.state.gold)
		var alive := is_instance_valid(boss_in_world(kind))
		var aimed: Dictionary = Game.quest_target()
		print("RESTORE ", Game.lang, " ", map, " ", Game.q(n), " ", aimed, " alive=", alive, " purse=", now, " expected=", expected.gold, " missing bounty=", bounty)
		check("continue_reliably_routes_to_next_goal", (not alive and Game.q(n) == "complete" and aimed.get("map") == "village") if not no_victory
			else (alive and Game.q(n) == "active" and aimed.get("map") == map))
		check("continues_preserving_awarded_bounty_essence_and_relic",
			now == int(expected.gold) and Game.essence() == int(expected.essence)
				and Game.Gear.has_relic(str(Game.Gear.relic(kind).uniq)) == bool(expected.relic))
		var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		check("continue_writes_coherent_primary_preserving_previous_backup",
			Game._is_usable_hero_save(disk) and disk.state[key] == Game.q(n) and int(disk.state.gold) == now
				and (no_victory or FileAccess.get_file_as_string(path + ".bak") == old))
		check("reload_does_not_repeat_bounty", Game.load_game() and int(Game.state.gold) == now)
	get_tree().quit(1 if failures else 0)
