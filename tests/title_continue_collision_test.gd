extends Node
## A saved Frostvale position south of the village bottom wall was correct
## until the first physics tick after Continue. Use the real title button.

const FEET := Vector2(443.1765, 862.1041)
var failures := 0

func check(label: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + label, " ", detail)

func run(main: Node) -> void:
	get_tree().root.size = Vector2i(1280, 576)
	if Game.has_save():
		check("fresh_profile", false)
		get_tree().quit(2)
		return
	for locale: String in ["fa", "en"]:
		Game.set_lang(locale)
		Game.new_game("warrior")
		Game.Tut.skip()
		for k: String in ["sound", "music", "shake"]:
			Game.set_setting(k, false)
		for n in [1, 2, 3]:
			Game.state["q%d" % n] = "done"
		Game.state["c2"] = {"step": "shards", "shards": {"judgement": true, "frost": false, "memory": true}}
		Game.Ch2.st()["hesk"] = {"met": true, "wolves": 0, "wolves_st": "active",
			"wolves_route": "trail", "wolf_stage": "bank", "pages": 0, "pages_st": "inactive"}
		Game.state["map"] = "frostvale"
		Game.state["x"] = FEET.x
		Game.state["y"] = FEET.y
		Game.save_game()
		if not is_instance_valid(main.menu):
			main.show_menu()
		for i in 10:
			await get_tree().physics_frame
		var title_ground: Sprite2D = main.menu_bg.get_node("Ground")
		check("title_backdrop_built_" + locale, is_instance_valid(title_ground) and title_ground.texture != null)
		var cont := main.menu.find_child("Continue", true, false) as Button
		check("continue_visible_" + locale, is_instance_valid(cont) and cont.is_visible_in_tree())
		if not is_instance_valid(cont):
			get_tree().quit(1)
			return
		var at := cont.get_global_transform_with_canvas() * (cont.size * 0.5)
		for down: bool in [true, false]:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.pressed = down
			mouse.position = at
			mouse.global_position = at
			get_viewport().push_input(mouse, true)
			if down:
				await get_tree().physics_frame
		check("continue_opens_saved_world_" + locale, is_instance_valid(main.player) and main.menu == null
			and main.world.key == "frostvale")
		if not is_instance_valid(main.player):
			get_tree().quit(1)
			return
		var immediate: Vector2 = main.player.global_position
		check("disk_feet_correct_before_physics_" + locale, immediate.distance_to(FEET) < 0.01, immediate)
		for i in 10:
			await get_tree().physics_frame
		var landed: Vector2 = main.player.global_position
		check("idle_continue_keeps_saved_feet_" + locale, landed.distance_to(FEET) < 0.01, [immediate, landed])
		check("resume_preserves_optional_bank_stage_" + locale, Game.Ch2.hesk()["wolf_stage"] == "bank"
			and Game.quest_point_available("frostvale", "hom_bank_cairn")
			and not Game.quest_point_available("frostvale", "hom_tracks_fresh"))
		check("playable_walls_stay_solid_" + locale,
			main.world.find_children("*", "StaticBody2D", true, false)
				.any(func(body: StaticBody2D): return body.collision_layer == main.world.WALL_LAYER))
		if locale == "fa":
			main.hud.quit_to_title.emit()
	get_tree().quit(0 if failures == 0 else 1)
