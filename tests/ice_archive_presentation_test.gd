extends "res://tests/questpointtest.gd"
## Real authored map/presentation. Full elemental traversal is covered by the
## independent native fixture; this does not assert phone rendering or audio.
const Atlas = preload("res://scripts/ui/world_map.gd")
const AtmosScript = preload("res://scripts/fx/atmos.gd")
const LightingScript = preload("res://scripts/fx/lighting.gd")
const ShrineArt = preload("res://scripts/fx/shrine_art.gd")
const KEY := "shrine_sanctum_icearchive"

func run(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",1)
	main.start_world()
	await frames(8)
	main.goto_map(KEY,Vector2(900,95))
	await frames(12)
	check("actual_ice_archive_map",main.world.key==KEY and main.world.size==Vector2(1800,1280))
	var g: Sprite2D = main.world.get_node("Ground")
	check("native_scale_ground",g.owner==main.world and g.texture.get_size()*g.scale==Vector2(1800,1280) and g.z_index==-10 and g.visible)
	check("real_optional_scene",is_instance_valid(main.world.shrine) and main.world.shrine.scene_file_path=="res://scenes/stages/controllers/shrines/"+KEY+".tscn" and Game.optional_shrine(KEY) and KEY not in Game.SHRINE_ORDER)
	check("archive_water_and_ice_data",main.world.shrine.water.size()==18 and main.world.shrine.by_id.has("icewall_0") and main.world.shrine.by_id.has("heat_s3"))
	check("old_and_new_world_graph",Game.world_graph()["sanctum"]["w"]==1200 and Game.world_graph()["sanctum"]["h"]==1000 and Game.world_graph()["sanctum"]["exits"].size()==5 and Game.world_graph()[KEY]["exits"].size()==2 and Game.next_hop("sanctum",KEY)==KEY and Game.next_hop(KEY,"sanctum")=="sanctum")
	check("projected_atlas_parent",Atlas.region_of(KEY)=="sanctum" and Atlas.marker_region({"map":KEY})=="sanctum" and Atlas.visited("sanctum"))
	check("actual_shrine_score_selection",Music.track_key()=="shrine" and Music.has_track("shrine") and Music.region==KEY,Music.track_key())
	check("water_and_cave_ambience_requested",Music._amb_want.get("water",false) and Music._amb_want.get("cave",false) and not Music._amb_want.get("alborz_wind",false))
	check("readable_indoor_preset",Game.indoor(KEY) and not AtmosScript.WEATHER.has(KEY) and main.world.atmos.weather=="" and main.world.atmos.emitters.has("glints") and LightingScript.AMBIENT[KEY][0]<LightingScript.AMBIENT["sanctum"][0])
	check("archive_warning_meter_tracks_actual_fraction",is_equal_approx(ShrineArt.archive_ice_warning_fraction(3.5,3.5),1.0) and is_equal_approx(ShrineArt.archive_ice_warning_fraction(1.75,3.5),0.5) and is_zero_approx(ShrineArt.archive_ice_warning_fraction(0.0,3.5)))
	for locale in ["en","fa"]:
		Game.set_lang(locale)
		await frames(3)
		check("localized_archive_title_"+locale,Game.map_title(KEY)==("بایگانی یخ" if locale=="fa" else "Ice Archive"))
		main.hud.open_pause("map")
		await get_tree().process_frame
		await get_tree().process_frame
		var atlas: Control=null
		for n in main.hud.pause.body.find_children("*","Control",true,false):
			if n.get_script()==Atlas:
				atlas=n
				break
		check("actual_archive_atlas_"+locale,is_instance_valid(atlas) and atlas.here=="sanctum" and atlas.LAYOUT.has("sanctum"))
		check("actual_archive_local_title_"+locale,main.hud.pause.body.get_child_count()>0 and main.hud.pause.body.get_child(0).get_child_count()>1 and main.hud.pause.body.get_child(0).get_child(1).text==Game.map_title(KEY))
		main.hud.pause.close()
		await frames(3)
	main.goto_map("village",Game.ZABOL_RESPAWN)
	await frames(12)
	check("archive_ambience_ends_after_return",not Music._amb_want.get("water",true) and not Music._amb_want.get("cave",true) and Music.region=="village")
	printerr("ICE_ARCHIVE_PRESENTATION_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)
