extends "res://tests/questpointtest.gd"
## Direct scene presentation probes; the separate traversal fixtures cover physical routes.
const Atlas = preload("res://scripts/ui/world_map.gd")
const AtmosScript = preload("res://scripts/fx/atmos.gd")
const LightingScript = preload("res://scripts/fx/lighting.gd")
const SfxScript = preload("res://scripts/sfx.gd")
const KEY := "shadowfen_reedward"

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
	main.goto_map(KEY, Vector2(100, 500))
	await frames(12)
	check("real_reedward_map", main.world.key == KEY and main.world.size == Vector2(1200, 1000))
	check("swamp_parent_atlas_anchor", Atlas.region_of(KEY) == "shadowfen" and Atlas.marker_region({"map": KEY}) == "shadowfen" and Atlas.visited("shadowfen"))
	check("water_ambience_only_in_basin", Music._amb_want.get("water", false) and not Music._amb_want.get("cave", false) and not Music._amb_want.get("crypt_cave", false))
	check("same_score_as_shadowfen", Music.has_track(Music.track_key()) and Music._track(Music.track_key()) == Music._track("shadowfen"), Music.track_key())
	check("swamp_footstep_and_dust", SfxScript.GROUND.get(KEY) == SfxScript.GROUND.get("shadowfen") and main.player._footstep_dust_color() == Color(0.44, 0.68, 0.43, 0.52))
	check("readable_light_budget", LightingScript.AMBIENT[KEY][0] < LightingScript.AMBIENT["shadowfen"][0] and not AtmosScript.WEATHER.has(KEY))
	check("native_air_spores", main.world.atmos.emitters.has("spores") and main.world.atmos.emitters.has("fireflies"))
	for i in 4:
		main.world.atmos._roll()
		check("no_unpredictable_fog_%d" % i, main.world.atmos.weather == "")
	for locale in ["en", "fa"]:
		Game.set_lang(locale)
		await frames(3)
		check("localized_map_title_" + locale, Game.map_title(KEY) == ("آبگیر نی‌زار" if locale == "fa" else "Reedward Basin"))
		main.hud.open_pause("map")
		await get_tree().process_frame
		await get_tree().process_frame
		var atlas: Control = null
		for n in main.hud.pause.body.find_children("*", "Control", true, false):
			if n.get_script() == Atlas:
				atlas = n
				break
		check("native_world_map_parent_" + locale, is_instance_valid(atlas) and atlas.here == "shadowfen" and atlas.LAYOUT.has("shadowfen"))
		check("native_local_map_title_" + locale, main.hud.pause.body.get_child_count() > 0 and main.hud.pause.body.get_child(0).get_child_count() > 1 and main.hud.pause.body.get_child(0).get_child(1).text == Game.map_title(KEY))
		main.hud.pause.close()
		await frames(3)
	main.goto_map("village", Game.ZABOL_RESPAWN)
	await frames(12)
	check("water_stops_on_other_region", not Music._amb_want.get("water", true) and Music.region == "village")
	printerr("REEDWARD_PRESENTATION_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(0 if fails.is_empty() else 1)
