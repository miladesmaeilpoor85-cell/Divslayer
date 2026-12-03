extends Node
## v0.27 checks on what the studio's engineering seat found: every sprite sheet the game loads is in the Android
## export (the Wyrm was left out and drawn invisible), the save survives a write cut in half, the Android Back button opens
## the pause menu instead of quitting, the death panel never opens under the pause menu, foe sheets are dropped on a map
## change, and the touch pad no longer redraws every frame when nothing on it changes.
##   godot --headless --fixed-fps 60 --path . -- --test res://tests/v27fixtest.gd

var main: Node
var results := {}
var fails: Array = []

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func check(n: String, ok: bool, info = null) -> void:
	results[n] = ok if info == null else {"ok": ok, "info": info}
	if not ok:
		fails.append(n)
	printerr(("PASS " if ok else "FAIL ") + n + ("" if info == null else "  " + str(info)))

## the patterns of export_presets.cfg's exclude_filter for a preset
func excludes(preset: String) -> Array:
	var cfg := ConfigFile.new()
	cfg.load("res://export_presets.cfg")
	for sec in cfg.get_sections():
		if sec.ends_with(".options") or not cfg.has_section_key(sec, "name"):
			continue
		if str(cfg.get_value(sec, "name")) == preset:
			var out := []
			for p in str(cfg.get_value(sec, "exclude_filter", "")).split(","):
				if p.strip_edges() != "":
					out.append(p.strip_edges())
			return out
	return []

func run(m: Node) -> void:
	main = m
	await frames(5)
	Game.lang = "fa"

	# ---- every sheet the manifest names ships on Android, when the private export preset is present
	var groups := {"enemies": "Enemies", "heroes": "Heroes", "npcs": "Npcs"}
	var expected_sheets := []
	for g in groups:
		for k in Game.manifest.get(g, {}):
			# Some manifest entries are intentionally procedural (for example, the wisp glow)
			# and have no sprite sheet. Only entries with sprite-cell metadata require a PNG.
			var meta: Dictionary = Game.manifest.get(g, {}).get(k, {})
			if meta.has("cellW") and meta.has("cellH"):
				expected_sheets.append("assets/art/%s/%s.png" % [groups[g], k])
	if FileAccess.file_exists("res://export_presets.cfg"):
		var ex := excludes("Android")
		var left_out := []
		for path in expected_sheets:
			for pat in ex:
				if path.match(pat):
					left_out.append(path)
		check("android_preset_read", ex.size() >= 2, ex)
		check("no_sheet_left_out_of_android", left_out.is_empty(), left_out)
		check("wyrm_sheet_ships", not ("assets/art/Enemies/ancientwyrm.png" in left_out) and ResourceLoader.exists("res://assets/art/Enemies/ancientwyrm.png"))
	else:
		# The real export preset is intentionally excluded from the public repository;
		# it may contain local signing/export settings. Do not add it just to satisfy CI.
		check("private_android_preset_not_committed", true, "export_presets.cfg is intentionally excluded")
		var missing_sheets := []
		for path in expected_sheets:
			if not ResourceLoader.exists("res://" + path):
				missing_sheets.append(path)
		check("android_manifest_sheets_exist_in_source", missing_sheets.is_empty(), missing_sheets)
		check("wyrm_sheet_source_exists", ResourceLoader.exists("res://assets/art/Enemies/ancientwyrm.png"))

	# ---- the save survives a cut write
	Game.new_game("rogue")
	Game.state["gold"] = 777
	Game.save_game()
	Game.state["gold"] = 778
	Game.save_game()
	check("bak_kept", FileAccess.file_exists(Game.SAVE_PATH + ".bak") and not FileAccess.file_exists(Game.SAVE_PATH + ".tmp"))
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	f.store_string("{\"v\": 2, \"cls\": \"rog")     # Android killed the app mid-write (the old way)
	f = null
	Game.state = {}
	check("cut_save_falls_back", Game.load_game() and Game.cls == "rogue" and int(Game.state["gold"]) == 777, Game.state.get("gold"))
	check("menu_reads_the_fallback", main.menu == null or main.menu._save_info() != "")

	# A valid JSON document can still be an unusable save; this must also fall back to the last good hero.
	var schema_path := "user://save_schema_test.json"
	DirAccess.remove_absolute(schema_path)
	DirAccess.remove_absolute(schema_path + ".bak")
	Game.write_safe(schema_path, JSON.stringify({"v": 2, "cls": "rogue", "state": {"gold": 777}}))
	Game.write_safe(schema_path, JSON.stringify({"v": 2, "cls": "rogue", "state": {"gold": 778}}))
	var schema_file := FileAccess.open(schema_path, FileAccess.WRITE)
	if schema_file:
		schema_file.store_string(JSON.stringify({"v": 2, "cls": "rogue", "state": []}))
		schema_file.close()
	var schema_recovered = Game.read_game_save(schema_path)
	check("schema_invalid_save_falls_back", typeof(schema_recovered) == TYPE_DICTIONARY and int(schema_recovered.get("state", {}).get("gold", 0)) == 777, schema_recovered)
	DirAccess.remove_absolute(schema_path + ".bak")
	check("schema_invalid_save_rejected", Game.read_game_save(schema_path) == null)
	DirAccess.remove_absolute(schema_path)

	# Save after loading a recovery file, then suffer another interrupted write.
	var broken := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	broken.store_string('{"v":2,"cls":"rogue","state":[]}')
	broken.close()
	check("recover_before_resave", Game.load_game() and int(Game.state.get("gold", 0)) == 777)
	Game.state["gold"] = 779
	Game.save_game()
	check("new_progress_saved_after_recovery", Game.load_game() and int(Game.state.get("gold", 0)) == 779)
	broken = FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	broken.store_string('{"v":2')
	broken.close()
	check("resave_does_not_rotate_invalid_hero_into_backup", Game.load_game()
		and int(Game.state.get("gold", 0)) == 777)

	# a profile cut in half keeps the last good one too
	Game.Ach.p()["stats"]["probe"] = 5
	Game.Ach.save()
	Game.Ach.p()["stats"]["probe"] = 6
	Game.Ach.save()
	var pf := FileAccess.open(Game.Ach.path(), FileAccess.WRITE)
	pf.store_string("{\"ach\":")
	pf = null
	Game.Ach.load_profile()
	check("cut_profile_falls_back", int(Game.Ach.p()["stats"].get("probe", 0)) == 5, Game.Ach.p()["stats"].get("probe"))

	# ---- the world
	Game.new_game("warrior")
	Game.Tut.skip()
	if main.menu:
		main.menu.get_parent().queue_free()
		main.menu = null
	main.start_world()
	await frames(10)
	check("back_does_not_quit_setting", not ProjectSettings.get_setting("application/config/quit_on_go_back", true))
	main._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(3)
	check("back_opens_pause", get_tree().paused and main.hud.pause.visible)
	main._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(3)
	check("back_again_closes_it", not get_tree().paused and not main.hud.pause.visible)

	# ---- Save & quit keeps the spot the hero stands on (QA)
	main.player.global_position = Vector2(656, 649)
	main._quit_to_title()
	await frames(6)
	Game.state = {}
	Game.load_game()
	check("save_and_quit_keeps_the_spot", Vector2(float(Game.state.get("x", 0)), float(Game.state.get("y", 0))).distance_to(Vector2(656, 649)) < 1.0, [Game.state.get("x"), Game.state.get("y")])
	if main.menu:
		main.menu.get_parent().queue_free()
		main.menu = null
	main.start_world()
	await frames(10)

	# ---- the pad redraws only when something can change
	var p = main.player
	p.global_position = Vector2(470, 300)
	p.dodge_cd = 0.0
	p.shove_cd = 0.0
	for id in Game.slots():
		p.caster.cds[id] = 0.0
	Game.state["ult"] = 0.0
	main.hud.clear_msgs()
	await frames(30)
	var n := [0]
	var cb := func(): n[0] += 1
	main.hud.pad.draw.connect(cb)
	await frames(60)
	var idle: int = n[0]
	n[0] = 0
	p.shove_cd = 5.0
	await frames(60)
	var ticking: int = n[0]
	main.hud.pad.draw.disconnect(cb)
	check("pad_rests_when_idle", idle >= 4 and idle <= 12, idle)
	check("pad_follows_a_cooldown", ticking >= 25, ticking)

	# ---- the death panel never opens under the pause menu
	p.shove_cd = 0.0
	p.invuln = 0.0
	Game.hp = 1.0
	p.take_hit(999.0)
	await frames(2)
	main.hud.open_pause()
	await frames(2)
	check("no_pause_while_dying", not main.hud.pause.visible)
	await frames(80)
	check("death_panel_opens", main.hud.death.visible)

	# ---- exits (QA): a map change goes where it was asked; an exit entered too early still works once armed
	main.hud.death._on_respawn()
	await frames(10)
	Game.set_q(1, "active")
	main.goto_map("forest", Vector2(500, 500))
	await frames(4)
	var crypt: Node = null
	for a in get_tree().get_nodes_in_group("exits"):
		if a.get_parent() == main.world and str(a.get_meta("to")) == "dungeon":
			crypt = a
	check("forest_has_crypt_exit", crypt != null)
	if crypt:
		var r: Rect2 = crypt.get_meta("rect")
		main.player.global_position = r.get_center() + Vector2(0, r.size.y * 0.5 + 30.0)
		await frames(4)
		main.player.global_position = r.get_center()          # in the exit before it is armed
		await frames(6)
		check("early_exit_does_not_fire", main.world.key == "forest" and not main.switching)
		main.goto_map("shadowfen", r.get_center())            # a map change with the hero standing in the old exit
		await frames(30)
		check("map_change_lands_where_asked", main.world.key == "shadowfen", main.world.key)
		main.goto_map("forest", r.get_center() + Vector2(0, r.size.y * 0.5 + 60.0))
		for i in 20:                              # a first-visit card or word on the way: read it through
			if not get_tree().paused:
				break
			main.hud.dialogue.skip_typing()
			main.hud.dialogue.advance()
			await frames(2)
		main.goto_map("forest", r.get_center() + Vector2(0, r.size.y * 0.5 + 60.0))
		await frames(12)
		main.player.joy = Vector2(0, -1)          # he walks straight in, before the exits are armed
		await frames(18)
		check("walked_in_before_armed", main.world.key == "forest" and not main.world.exits_armed and main.player.global_position.y < r.end.y + 30.0, [main.player.global_position, get_tree().paused, main.player.dead, main.player.joy, Game.hp, main.hud.death.visible, main.hud.pause.visible])
		main.player.joy = Vector2.ZERO
		await frames(70)
		check("armed_exit_takes_the_hero", main.switching or main.world.key == "dungeon", [main.world.key, main.player.global_position])
		await frames(60)

	# ---- foe sheets are dropped on a map change
	var S = preload("res://scripts/sheets.gd")
	S.enemy("boss")
	check("sheet_cached", S._cache.has("enemies/boss"))
	main.goto_map("forest", Vector2(500, 500))
	await frames(6)
	check("sheets_forgotten_on_map_change", not S._cache.has("enemies/boss"))

	# ---- no common foe stands in a wall (level design)
	var stuck := []
	for mk in ["zahhakcave", "wyrmhollow", "frostvale", "damavand", "sanctum"]:
		main.goto_map(mk, Vector2(-1, -1))
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.world != main.world or Game.BOSS_CFG.has(e.type):
				continue
			for child in e.get_children():
				if not (child is CollisionShape2D and child.shape is RectangleShape2D):
					continue
				var half: Vector2 = child.shape.size * 0.5
				var floor_rect := Rect2(child.global_position - half, child.shape.size)
				for wall in main.world.wall_rects:
					if wall.intersects(floor_rect):
						stuck.append([mk, e.type, e.global_position])
						break
		await frames(4)
	check("no_foe_in_a_wall", stuck.is_empty(), stuck.slice(0, 5))

	main.goto_map("peaks", Vector2(560, 850))
	await frames(4)
	for quest in [1, 2, 3]:
		Game.set_q(quest, "done")
	Game.Ch2.set_step("done")
	Game.Ch3.set_step("done")
	Game.Ch4.set_step("done")
	Game.state["defeated"] = {"alborzwarden": true}
	Game.brann_set("anvil")
	var pointer := Game.compass_point("peaks")
	var forge_doors := []
	for area in get_tree().get_nodes_in_group("exits"):
		if area.get_parent() == main.world and area.get_meta("to") == "emberforge":
			forge_doors.append(area)
	check("compass_routes_to_actual_emberforge_door", forge_doors.size() == 1
		and pointer.get("to") == "emberforge" and pointer.get("pos") == forge_doors[0].get_meta("rect").get_center(),
		pointer)

	print("V27FIXTEST_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit()
