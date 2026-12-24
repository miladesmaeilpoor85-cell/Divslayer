extends Node
## Painted dialogue portrait checks: every approved portrait file exists and ships on Android, each speaker shows his
## painting (heroes of the tale by their look), the Alborz Scout intentionally uses his own sprite-face fallback, and the painted face turns
## toward the text in both languages, Jamshid's painting is not tinted twice, and the HUD's own hero portrait is untouched.
##   godot --headless --fixed-fps 60 --path . -- --test res://tests/v28portraittest.gd

const Portrait = preload("res://scripts/ui/portrait.gd")
const Sheets = preload("res://scripts/sheets.gd")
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

func excludes() -> Array:
	var out := []
	for file in ["res://ci/android-qa-export-presets.cfg", "res://ci/android-release-export-presets.cfg", "res://ci/android-release-unsigned-split-presets.cfg"]:
		var cfg := ConfigFile.new()
		var loaded := cfg.load(file) == OK
		check("portrait_export_preset_loads_" + file.get_file(), loaded)
		if not loaded:
			continue
		var android_count := 0
		for sec in cfg.get_sections():
			if sec.ends_with(".options") or str(cfg.get_value(sec, "platform", "")) != "Android":
				continue
			android_count += 1
			for pat in str(cfg.get_value(sec, "exclude_filter", "")).split(","):
				if not pat.strip_edges().is_empty():
					out.append(pat.strip_edges())
		check("portrait_android_presets_present_" + file.get_file(), android_count > 0)
	return out

func run(m: Node) -> void:
	main = m
	await frames(5)
	Game.lang = "fa"

	# ---- the files
	var missing := []
	var left_out := []
	var no_mip := []

	var ex := excludes()
	for k in Portrait.ART:
		var path: String = Portrait.art_path(k)
		if not ResourceLoader.exists(path):
			missing.append(path)
			continue
		for pat in ex:
			if path.trim_prefix("res://").match(pat):
				left_out.append(path)
		var tx: Texture2D = load(path)
		if tx == null or not tx.get_image().has_mipmaps():
			no_mip.append(path)
	check("eleven_approved_painted_portraits", Portrait.ART.size() == 11 and not Portrait.has_art("alborz_scout"), Portrait.ART.size())
	check("portrait_files_exist", missing.is_empty(), missing)
	check("portraits_ship_on_android", left_out.is_empty(), left_out)
	check("raster_portraits_have_mipmaps", no_mip.is_empty(), no_mip)
	check("scout_uses_sprite_face_not_mismatched_painted_portrait", not Portrait.has_art("alborz_scout"))

	# ---- (v0.30) the people of the tale walk the world in their own painted sheets
	var bad_sheets := []
	for k in Game.manifest.get("npcs", {}):
		var nm: Dictionary = Game.manifest["npcs"][k]
		var ext := str(nm.get("extension", "png")).to_lower().trim_prefix(".")
		var sp := "assets/art/Npcs/%s.%s" % [k, ext]
		var ok := ext in ["png", "webp", "jpg", "jpeg", "svg"] and ResourceLoader.exists("res://" + sp)
		for pat in ex:
			if sp.match(pat):
				ok = false
		if ok:
			var tx: Texture2D = load("res://" + sp)
			var cols: Array = nm.get("cols", [])
			var rows: Array = nm.get("rows", [])
			var expected_width: int = int(nm.get("cellW", 0)) * cols.size()
			var expected_height: int = int(nm.get("cellH", 0)) * rows.size()
			ok = tx != null and tx.get_width() == expected_width and tx.get_height() == expected_height
		if not ok:
			bad_sheets.append(k)
	check("villager_sheets_ship", bad_sheets.is_empty() and Game.manifest["npcs"].size() >= 11, bad_sheets)
	# These three authored village NPCs have their own painted sheets.
	# The old World.HERO_NPCS registry was removed when map scenes split.
	var no_own := []
	for id in ["rostam", "siavash", "gordafarid"]:
		if not Game.manifest["npcs"].has(id):
			no_own.append(id)
			continue
		var own: Dictionary = Sheets.character("npcs", id)
		var owned_frames: SpriteFrames = own.get("frames")
		if owned_frames == null or not owned_frames.has_animation("idle_down") or owned_frames.get_frame_count("idle_down") < 1:
			no_own.append(id)
	check("heroes_of_the_tale_have_own_sheets", no_own.is_empty(), no_own)

	# ---- (v0.33) the hero's twelve painted sheets: the wide cell, a colour mask for the looks, nothing cut at the edge
	var bad_heroes := []
	for k in Game.manifest.get("heroes", {}):
		var hm: Dictionary = Game.manifest["heroes"][k]
		var actual: Dictionary = Sheets.character("heroes", k)
		var actual_frames: SpriteFrames = actual.get("frames")
		var tx: Texture2D = null
		if actual_frames and actual_frames.has_animation("idle_down") and actual_frames.get_frame_count("idle_down") > 0:
			var first := actual_frames.get_frame_texture("idle_down", 0) as AtlasTexture
			if first:
				tx = first.atlas
		var ok: bool = int(hm.get("cellW", 0)) == 160 and tx != null and tx.get_width() == 800 and tx.get_height() == 468 \
			and ResourceLoader.exists("res://assets/art/Heroes/%s_mask.png" % k)
		if not ok:
			bad_heroes.append(k)
	check("hero_sheets_painted", bad_heroes.is_empty() and Game.manifest["heroes"].size() == 12, bad_heroes)

	# ---- (v0.34) the 26 common foes are painted Shahnameh foes: each sheet is exactly its manifest's cells (frames along a
	# row, one row a variant), ships on Android, and the foe has a Persian name of its own
	var FOES := ["slime", "skeleton", "archer", "wraith", "bat", "imp", "golem", "mosquito", "toad", "lurker", "iceling",
		"frostknight", "crystalSpider", "icegolem", "cinderhound", "slagbrute", "bellowdrone", "moltencore", "bandit",
		"banditArcher", "frostwolf", "rimewraith", "wyrmling", "serpentguard", "serpentarcher", "serpent"]
	var bad_foes := []
	for k in FOES:
		var em: Dictionary = Game.manifest["enemies"].get(k, {})
		var sp := "assets/art/Enemies/%s.png" % k
		var ok: bool = em.has("cellW") and ResourceLoader.exists("res://" + sp)
		for pat in ex:
			if sp.match(pat):
				ok = false
		if ok:
			var tx: Texture2D = load("res://" + sp)
			ok = tx.get_width() == int(em["cellW"]) * int(em.get("frames", 1)) and tx.get_height() == int(em["cellH"]) * int(em.get("variants", 1))
		Game.lang = "fa"
		if ok:
			ok = Game.enemy_name(k) != Game.enemy_def(k).get("name", k)
		if not ok:
			bad_foes.append(k)
	check("foe_sheets_painted", bad_foes.is_empty(), bad_foes)

	# ---- (v0.35) the green region is painted: its ground from tiled textures (mipmapped, shipped), every object a
	# painted one (g_) whose picture is there and ships on Android
	var TerrainT = load("res://scripts/fx/terrain.gd")
	var bad_land: Array[String] = []
	for mk in ["village", "forest", "camp"]:
		var map_record: Dictionary = Game.map_data(mk)
		var ground_file := str(map_record.get("groundFile", ""))
		if not ground_file.is_empty():
			var ground_path := "res://assets/art/Maps/%s" % ground_file
			if not ResourceLoader.exists(ground_path):
				bad_land.append("%s: missing ground file %s" % [mk, ground_file])
			else:
				var ground_texture := load(ground_path) as Texture2D
				if ground_texture == null or ground_texture.get_width() < 128 or ground_texture.get_height() < 128:
					bad_land.append("%s: invalid ground texture %s" % [mk, ground_file])
				elif mk == "forest":
					if ground_file != "forest_ground_material.webp" or ground_texture.get_size() != Vector2(2200, 1700) or float(map_record.get("groundScale", 0)) != 2.0:
						bad_land.append("forest: material must preserve 2x logical map dimensions")
		elif not TerrainT.has_terrain(mk):
			bad_land.append("%s: no terrain or ground file" % mk)
	check("green_region_painted", bad_land.is_empty(), bad_land)

	# ---- every speaker of the game shows his painted portrait or approved atlas region
	Game.new_game("warrior")
	if main.hud == null:
		main.start_world()
	await frames(10)
	var dl = main.hud.dialogue
	var p = dl.portrait
	var sheets := ["elder", "merchant", "alchemist", "brann", "keeper", "hesk", "smith", "qaren",
		"hero:warrior_endgame:npc_rostam", "hero:paladin_endgame:npc_siavash", "hero:rogue_endgame:npc_gordafarid", "alborz_scout"]
	var wrong := []
	for s in sheets:
		dl.open("x", ["..."], s)
		await frames(2)
		var key := Portrait.art_key(s)
		var user_portrait := Portrait.USER_ART.has(key)
		var wrong_source := false
		if user_portrait:
			var spec: Array = Portrait.USER_ART[key]
			wrong_source = p._tex != Portrait.USER_ART_ATLAS or p._src != Rect2(spec[0], Vector2(192, 192))
		elif key == "alborz_scout":
			var scout_ch: Dictionary = Sheets.character("npcs", key)
			var scout_atlas: AtlasTexture = scout_ch["frames"].get_frame_texture("idle_down", 0)
			var scout_crop_w := minf(scout_atlas.region.size.x, scout_atlas.region.size.y * 120.0 / 156.0) * 0.8
			var scout_crop := Rect2(
				scout_atlas.region.position + Vector2((scout_atlas.region.size.x - scout_crop_w) * 0.5, 0.0),
				Vector2(scout_crop_w, scout_crop_w)
			)
			wrong_source = (
				p._tex != scout_atlas.atlas
				or p._src != scout_crop
				or p.art_facing != 0
			)
		else:
			var want: String = Portrait.art_path(key).trim_prefix("res://")
			wrong_source = p._tex == null or not str(p._tex.resource_path).ends_with(want)
		if (p.art_facing == 0 and key != "alborz_scout") or wrong_source or p.face.material != null:
			wrong.append([s, p.art_facing, p._tex.resource_path if p._tex else null, p._src])
		dl.visible = false
		get_tree().paused = false
	check("every_speaker_has_painted_art_or_matching_sprite_fallback", wrong.is_empty(), wrong)

	# ---- a speaker with no painting (here a hero sheet with no look) keeps his sprite face, not the last painting
	dl.open("x", ["..."], "elder")
	await frames(2)
	dl.open("x", ["..."], "hero:mage_endgame")
	await frames(2)
	check("no_painting_keeps_sprite", p.art_facing == 0 and not str(p._tex.resource_path).ends_with(".webp") and p.face.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE, p._tex.resource_path if p._tex else null)

	# ---- the face turns toward the text: right-facing paintings are mirrored in Persian (portrait on the right)
	Game.lang = "fa"
	dl.open("x", ["..."], "hesk")
	await frames(3)
	var fa_hom: bool = p.mirror
	var right_side_fa: bool = p.get_global_rect().get_center().x > dl.panel.get_global_rect().get_center().x
	dl.open("x", ["..."], "alchemist")
	await frames(3)
	var fa_rud: bool = p.mirror
	Game.lang = "en"
	dl.open("x", ["..."], "hesk")
	await frames(3)
	var en_hom: bool = p.mirror
	var left_side_en: bool = p.get_global_rect().get_center().x < dl.panel.get_global_rect().get_center().x
	dl.open("x", ["..."], "alchemist")
	await frames(3)
	var en_rud: bool = p.mirror
	check("portrait_side_follows_language", right_side_fa and left_side_en, [right_side_fa, left_side_en])
	check("faces_turn_to_text", fa_hom and not fa_rud and not en_hom and en_rud, [fa_hom, fa_rud, en_hom, en_rud])
	Game.lang = "fa"

	# ---- Jamshid's painting is a shade already: no second tint
	dl.open("x", ["..."], "brann")
	await frames(2)
	check("jamshid_painting_not_tinted", p.face.modulate == Color.WHITE, p.face.modulate)

	# ---- the frame fits the panel
	check("portrait_fits_panel", p.size.y <= dl.panel.size.y - 4.0, [p.size, dl.panel.size])

	# ---- the HUD's own hero portrait is still the hero's sprite face
	var hp = main.hud.portrait
	check("hud_portrait_untouched", hp.art_facing == 0 and hp._tex != null and not str(hp._tex.resource_path).ends_with(".webp"), hp._tex.resource_path if hp._tex else null)

	# ---- (v0.31) the end card plays the second take of the main theme, and the region's music comes back after it
	Music.region = "village"
	main.hud.ending.open(3)
	await frames(2)
	var during: String = Music.track_key()
	main.hud.ending.close()
	await frames(2)
	# (v0.31) a region with two takes plays them in turn
	Music._turn["shadowfen"] = false
	var t1: AudioStream = Music._take("shadowfen")
	Music._turn["shadowfen"] = true
	var t2: AudioStream = Music._take("shadowfen")
	Music._turn["shadowfen"] = false
	check("second_take_in_turn", t1 != null and t2 != null and t1 != t2 and str(t2.resource_path).ends_with("shadowfen_2.ogg"), [t1, t2])
	check("ending_has_its_own_music", during == "ending" and Music.track_key() == "village" and Music.has_track("title"), [during, Music.track_key()])

	print("V28PORTRAITTEST_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit()
