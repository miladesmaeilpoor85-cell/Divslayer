extends "res://tests/playtest.gd"
## Staged map-entry survey. Use zal_journey.gd separately for fresh-save progression.
const STOPS := {
	"village":[420,490], "forest":[40,300], "camp":[87,38], "dungeon":[400,730],
	"peaks":[560,856], "shadowfen":[1080,520], "emberforge":[30,500],
	"sanctum":[52,523], "frostvale":[30,506], "wyrmhollow":[637,50],
	"damavand":[34,626], "zahhakcave":[600,60], "alborz":[1260,520],
	"alborz_eyrie":[48,550], "trial":[550,640],
	"shrine_shadows":[327,443], "shrine_embers":[327,443], "shrine_weight":[327,443],
	"shrine_fuse":[327,443], "shrine_tides":[327,443], "shrine_light":[327,443], "shrine_echoes":[327,443]
}

func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	out = _arg("--out", "user://tour")
	DirAccess.make_dir_recursive_absolute(out.path_join("shots"))
	log_f = FileAccess.open(out.path_join("log.txt"), FileAccess.WRITE)
	if Game.has_save():
		printerr("Needs an empty test profile")
		get_tree().quit(2)
		return
	seed(705)
	Game.set_lang("fa")
	var render := DisplayServer.get_name() != "headless"
	main.show_menu()
	await frames(32)
	if render:
		await shot("title")
	await _step({"do":"tap_text", "text":"بازی تازه"})
	await frames(10)
	if render:
		await shot("classes")
	var rows := []
	for key in STOPS:
		var chapter := "act1"
		if key in ["peaks","shadowfen","emberforge"]:
			chapter = "act2"
		elif key in ["sanctum","frostvale","wyrmhollow"]:
			chapter = "ch2"
		elif key in ["damavand","zahhakcave"]:
			chapter = "ch3"
		elif key in ["alborz","alborz_eyrie"]:
			chapter = "endgame"
		get_tree().paused = false
		preset(chapter,"warrior")
		await frames(5)
		var point: Array = STOPS[key]
		# Map JSON stores sprite origins. World._exit converts them to feet.
		var feet := Vector2(point[0],point[1])
		if key not in ["village","trial"]:
			feet += Vector2(13,34)
		main.goto_map(key, feet)
		await frames(55)
		var origin: Vector2 = main.player.global_position
		var hp0 := Game.hp
		if not get_tree().paused:
			await stick(main.world.size * 0.5 - origin)
			await frames(18)
			await stick(Vector2.ZERO)
		await frames(24)
		var hidden := []
		if main.switching or main.hud.fade.modulate.a > 0.01:
			hidden.append("transition")
		for id in ["hp_bar","st_bar","mp_bar","gold_chip"]:
			var c: Control = main.hud.get(id)
			if not c.is_visible_in_tree() or not get_viewport().get_visible_rect().intersects(c.get_global_rect()):
				hidden.append(id)
		var row := {"target":key,"actual":main.world.key,"preset":chapter,"track":Music.playing,
			"hidden":hidden,"distance":roundi(origin.distance_to(main.player.global_position)),
			"hp_loss":hp0-Game.hp,"state":state(),"visible":_texts()}
		rows.append(row)
		_log("VISIT %s -> %s move=%d hidden=%s music=%s paused=%s" % [key,main.world.key,row.distance,hidden,Music.playing,get_tree().paused])
		if render:
			await shot(key)
	var report := FileAccess.open(out.path_join("tour.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify(rows,"  "))
	report.close()
	_finish()
