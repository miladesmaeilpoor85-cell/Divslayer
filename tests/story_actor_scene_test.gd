extends Node
## Native PackedScene actor identity, actual authored sprite frame parity,
## localized labels, one hero, actual Talk and old-format save/re-entry.
const Registry = preload("res://scripts/story_actor_registry.gd")
const Sheets = preload("res://scripts/sheets.gd")
var main: Node
var hero: Node
var failures := 0
var checks := 0

func check(label: String, ok: bool, detail: Variant = "") -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + label + " " + str(detail))

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func actor(id: String) -> Node2D:
	for node in get_tree().get_nodes_in_group("npcs"):
		if is_instance_valid(node) and node.get_parent() == main.world.ysort and str(node.get_meta("id", "")) == id:
			return node
	return null

func frame_parity(spr: AnimatedSprite2D, id: String) -> bool:
	var original: Dictionary = Sheets.character("npcs", id)
	var expected: SpriteFrames = original["frames"]
	var actual: SpriteFrames = spr.sprite_frames
	var names := actual.get_animation_names()
	var expected_names := expected.get_animation_names()
	if names != expected_names or not spr.offset.is_equal_approx(original["offset"]):
		return false
	for name in names:
		if actual.get_frame_count(name) != expected.get_frame_count(name) or not is_equal_approx(actual.get_animation_speed(name), expected.get_animation_speed(name)) or actual.get_animation_loop(name) != expected.get_animation_loop(name):
			return false
		for i in actual.get_frame_count(name):
			var a := actual.get_frame_texture(name, i) as AtlasTexture
			var b := expected.get_frame_texture(name, i) as AtlasTexture
			if a == null or b == null or a.atlas.resource_path != b.atlas.resource_path or a.region != b.region or not is_equal_approx(actual.get_frame_duration(name, i), expected.get_frame_duration(name, i)):
				return false
	return true

func live_actors(map_key: String, label: String) -> void:
	var data: Dictionary = Game.map_data(map_key)["data"]
	for n in data.get("npcs", []):
		var id := str(n["id"])
		var node := actor(id)
		var feet := Vector2(float(n["x"]) + float(n.get("w", 26)) * 0.5, float(n["y"]) + float(n.get("h", 34)))
		check(label + "_scene_identity_" + id, is_instance_valid(node) and node.scene_file_path == Registry.scene_path(map_key, id)
			and node.position == feet and node.actor_map_key == map_key and node.actor_id == id and node.actor_look == str(n.get("look", id))
			and node.has_node("NamePlate") and node.has_node("TalkHint") and node.has_node("Shadow"))
		if node == null:
			continue
		var spr := node.get_node("CharacterSprite") as AnimatedSprite2D
		check(label + "_full_frame_parity_" + id, frame_parity(spr, id))
		check(label + "_visual_channels_" + id, spr.scale.is_equal_approx(Vector2.ONE * (1.18 if id == "rostam" else 1.0) / 3.0)
			and spr.modulate.is_equal_approx(Color(0.78, 0.9, 1.0, 0.78) if id == "brann" else Color.WHITE)
			and spr.animation == "idle_down" and not spr.centered and spr.position == Vector2(0, 2))
		var news := id in ["elder", "keeper", "brann", "hesk", "smith", "qaren", "rostam", "alborz_scout"]
		check(label + "_news_and_talk_children_" + id, node.has_node("NewsMarker") == news
			and node.get_node("CharacterSprite").owner == node and node.get_node("TalkHint").owner == node
			and node.get_node("NamePlate").owner == node)
		for lang in ["fa", "en"]:
			Game.set_lang(lang)
			check(label + "_localized_" + lang + "_" + id, node.get_node("NamePlate").text == Game.t(str(n["_en"])))
		var count := 0
		for other in get_tree().get_nodes_in_group("npcs"):
			if is_instance_valid(other) and other.get_meta("id", "") == id:
				count += 1
		check(label + "_unique_" + id, count == 1, count)
	check(label + "_single_hero", main.player == hero and get_tree().get_nodes_in_group("player").size() == 1)

func talk(id: String) -> bool:
	var node := actor(id)
	if node == null:
		return false
	hero.global_position = node.global_position + Vector2(0, 20)
	hero.invuln = 9999
	await frames(5)
	var pad: Control = main.hud.pad
	var button: Dictionary = pad.buttons().get("talk", {})
	if button.is_empty() or hero.near_npc != node:
		return false
	var position: Vector2 = pad.get_global_transform_with_canvas() * button["pos"]
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 4
		event.position = position
		event.pressed = down
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	return main.hud.dialogue.visible

func finish_dialogue() -> void:
	var d = main.hud.dialogue
	var guard := 0
	while d.visible and guard < 20 and not d.choosing():
		d.skip_typing()
		d._block_until = 0
		d.advance()
		guard += 1
	await frames(2)

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.Tut.skip()
	for k in ["sound", "music", "shake"]:
		Game.set_setting(k, false)
	Game.set_lang("en")
	var keys: Array[String] = []
	for key in Game.world_graph().keys():
		for n in Game.map_data(str(key)).get("data", {}).get("npcs", []):
			keys.append(str(key) + "/" + str(n["id"]))
	keys.sort()
	var registry_keys := Registry.SCENES.keys()
	registry_keys.sort()
	check("registry_exactly_matches_npc_data", keys == registry_keys, keys)
	main.start_world()
	await frames(8)
	hero = main.player
	hero.invuln = 9999
	main.goto_map("village", Vector2(443, 354))
	await frames(8)
	live_actors("village", "first")
	check("zal_real_mobile_talk", await talk("elder"))
	await finish_dialogue()
	check("zal_actual_quest_acceptance", Game.q(1) == "active", Game.q(1))
	var saved_q: Variant = Game.state.get("q1")
	Game.save_game()
	var old_zal: WeakRef = weakref(actor("elder"))
	main._quit_to_title()
	await frames(8)
	check("old_actor_freed_on_title", old_zal.get_ref() == null)
	check("saved_legacy_shape_without_actor_keys", Game.load_game() and Game.state["q1"] == saved_q and Game.state["map"] == "village"
		and not Game.state.has("story_actor") and not Game.state.has("actor_scene"))
	main._on_start("", true)
	await frames(8)
	hero = main.player
	hero.invuln = 9999
	live_actors("village", "reloaded")
	# Existing story state machines, not mock setters for the actual acceptance:
	# prime just the preceding story gates, then advance via normal mobile Talk.
	for q in [1, 2, 3]:
		Game.set_q(q, "done")
	Game.brann_set("done")
	Game.Ch2.set_step("keeper")
	for row in [["sanctum", Vector2(613, 554)], ["frostvale", Vector2(296, 882)], ["damavand", Vector2(390, 850)], ["alborz", Vector2(239, 574)]]:
		main.goto_map(row[0], row[1])
		await frames(8)
		hero.invuln = 9999
		live_actors(row[0], "visit")
		match row[0]:
			"sanctum":
				check("sorush_mobile_talk", await talk("keeper"))
				await finish_dialogue()
				check("sorush_advances_real_shard_quest", Game.Ch2.step() == "shards")
			"frostvale":
				check("hom_mobile_talk", await talk("hesk"))
				await finish_dialogue()
				check("hom_accepts_real_optional_quests", Game.Ch2.hesk()["met"] and Game.Ch2.hesk()["wolves_st"] == "active" and Game.Ch2.hesk()["pages_st"] == "active")
				if main.hud.shop.visible:
					main.hud.shop.close()
			"damavand":
				check("qaren_mobile_talk", await talk("qaren"))
				await finish_dialogue()
				check("qaren_accepts_real_guard_quest", Game.Ch3.qaren()["met"] and Game.Ch3.qaren()["st"] == "active")
			"alborz":
				Game.Ch4.set_step("rescue")
				check("scout_mobile_talk", await talk("alborz_scout"))
				await finish_dialogue()
				check("scout_not_rescued_while_guards_alive", Game.Ch4.step() == "rescue")

	main.goto_map("village", Vector2(443, 354))
	await frames(8)
	live_actors("village", "returned")
	check("same_hero_until_end", main.player == hero)
	print("STORY_ACTOR_SCENE_TEST checks=%d failures=%d" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)
