extends "res://tests/questpointtest.gd"
## Direct scene presentation probes (physical traversal is in the Highland fixtures).
const Atlas = preload("res://scripts/ui/world_map.gd")
const AtmosScript = preload("res://scripts/fx/atmos.gd")
const SfxScript = preload("res://scripts/sfx.gd")
const KEY := "alborz_highland"

func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_setting("fx", 1)
	main.start_world()
	await frames(8)
	main.goto_map(KEY, Vector2(1000, 1440))
	await frames(12)
	check("real_highland_map", main.world.key == KEY and main.world.size == Vector2(2000, 1500))
	var g: Sprite2D = main.world.get_node("Ground")
	check("authored_highland_ground_correct_size", g.owner == main.world and g.texture.get_size() * g.scale == Vector2(2000, 1500) and g.z_index == -10)
	check("connected_area_tripled_approximately", Game.world_graph()["alborz"]["w"] == 1400 and Game.world_graph()["alborz"]["h"] == 1100 and Game.world_graph()[KEY]["w"] == 2000 and Game.world_graph()[KEY]["h"] == 1500)
	check("highland_parent_atlas_anchor", Atlas.region_of(KEY) == "alborz" and Atlas.marker_region({"map": KEY}) == "alborz" and Atlas.visited("alborz"))
	check("same_score_as_alborz", Music.has_track(Music.track_key()) and Music._track(Music.track_key()) == Music._track("alborz"), Music.track_key())
	check("existing_wind_ambience_consistent", Music._amb_want.get("alborz_wind", false) == Music.has_ambience_file("alborz_wind") and not Music._amb_want.get("cave", false))
	check("snow_footstep_and_fx", SfxScript.GROUND.get(KEY) == "snow" and main.player._footstep_dust_color() == Color(0.72, 0.86, 1.0, 0.58) and AtmosScript.WEATHER.get(KEY) == "snow" and main.world.atmos.emitters.has("glints"))
	for locale in ["en", "fa"]:
		Game.set_lang(locale)
		await frames(3)
		check("localized_map_title_" + locale, Game.map_title(KEY) == ("دیده‌گاه بلند البرز" if locale == "fa" else "Alborz Highland Watch"))
		main.hud.open_pause("map")
		await get_tree().process_frame
		await get_tree().process_frame
		var atlas: Control = null
		for n in main.hud.pause.body.find_children("*", "Control", true, false):
			if n.get_script() == Atlas:
				atlas = n
				break
		check("native_world_map_parent_" + locale, is_instance_valid(atlas) and atlas.here == "alborz" and atlas.LAYOUT.has("alborz"))
		check("native_local_map_title_" + locale, main.hud.pause.body.get_child_count() > 0 and main.hud.pause.body.get_child(0).get_child_count() > 1 and main.hud.pause.body.get_child(0).get_child(1).text == Game.map_title(KEY))
		main.hud.pause.close()
		await frames(3)
	main.goto_map("village", Game.ZABOL_RESPAWN)
	await frames(12)
	check("wind_stops_on_other_region", not Music._amb_want.get("alborz_wind", true) and Music.region == "village")
	printerr("HIGHLAND_PRESENTATION_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
