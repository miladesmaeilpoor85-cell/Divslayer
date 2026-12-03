extends Node
## UI checks:  godot --headless --fixed-fps 60 --path . -- --test res://tests/uitest.gd
## Theme reaches every control, icons render, the title flow (new game, class pick, continue), the pause
## menu and its settings (language, sound, UI size), save & quit, dialogue typing, shop states,
## the message queue, map fades, touch targets and the talk button — driven by real input events.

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

func click(c: Control) -> void:
	var p := c.get_global_rect().get_center()
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = p
		ev.global_position = p
		ev.pressed = down
		get_viewport().push_input(ev, true)
		await frames(2)

func touch(i: int, pos: Vector2, down: bool, canceled := false) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = i
	ev.position = pos
	ev.pressed = down
	ev.canceled = canceled
	get_viewport().push_input(ev, true)

func key_tap(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().physics_frame
	await get_tree().physics_frame

func run(m: Node) -> void:
	main = m
	await get_tree().process_frame
	Game.lang = "fa"
	Game.set_setting("ui", 1)
	Game.set_setting("sound", true)

	# ---- the kit
	var b := Button.new()
	add_child(b)
	var sb = b.get_theme_stylebox("normal")
	check("theme_reaches_controls", sb is StyleBoxFlat and sb.border_color.is_equal_approx(UI.GOLD_DIM), sb)
	b.queue_free()
	var ic: Texture2D = UI.icon("sword", 48)
	check("icons_render", ic != null and ic.get_width() == 48 and UI.icon("sword", 48) == ic)
	check("fonts_loaded", UI.font_body != null and UI.font_bold != null and UI.font_display_en != null)

	# ---- title: new game -> pick a class -> begin
	Game.new_game("warrior")
	Game.save_game()
	main.show_menu()
	await frames(10)
	var cont: Control = main.menu.find_child("Continue", true, false)
	check("title_offers_continue", cont != null and cont.visible)
	var window := get_tree().root
	var window_size := window.size
	if DisplayServer.get_name() == "headless":
		window.size = Vector2i(960, 432)
		await frames(4)
	await click(main.menu.find_child("NewGame", true, false))
	await frames(4)
	var card: Control = main.menu.find_child("Card_paladin", true, false)
	check("class_cards_shown", card != null)
	var overflowing := []
	for class_id in Game.HEROES:
		var class_card: Control = main.menu.find_child("Card_" + class_id, true, false)
		for row in class_card.get_child(0).get_children():
			if row.visible and not class_card.get_global_rect().grow(0.5).encloses(row.get_global_rect()):
				overflowing.append(class_id)
				break
	check("class_card_content_stays_inside_the_cards", overflowing.is_empty(), overflowing)
	await click(card)
	if DisplayServer.get_name() == "headless":
		window.size = window_size
	await frames(4)
	await click(main.menu.find_child("Begin", true, false))
	await frames(30)
	check("new_game_with_picked_class", Game.cls == "paladin" and main.hud != null and main.menu == null and main.menu_bg == null, Game.cls)
	for k in Game.BOSS_CFG:
		Game.v18()["seen"][k] = true
	var hud: Node = main.hud

	# ---- HUD reflects the hero
	Game.state["gold"] = 777
	Game.stats_changed.emit()
	await frames(2)
	check("hud_gold_chip", hud.gold_chip.get_node("Value").text == Game.num(777))
	main.player.apply_status("poison", 5.0, 1.0)
	await frames(3)
	check("status_chip_shown", hud.status_row.get_child_count() == 1)
	Game.hp = Game.max_hp() * 0.15
	Game.stats_changed.emit()
	await frames(60)
	check("low_health_vignette", hud.vignette.modulate.a > 0.2, hud.vignette.modulate.a)
	Game.hp = Game.max_hp()
	main.player.statuses.clear()

	# ---- touch targets are thumb-sized (>= 44 px in the 854-wide layout)
	var bs: Dictionary = hud.pad.buttons()
	var small := []
	for k in bs:
		if float(bs[k]["r"]) * 2.0 < 44.0:
			small.append(k)
	check("touch_targets_44px", small.is_empty() and hud.menu_btn.size.x >= 44.0, small)

	# Expanded touch tolerance must never guess between neighbouring action buttons.
	var hit_test_buttons := {
		"skill2": {"pos": Vector2(120, 172), "r": 29.0},
		"ult": {"pos": Vector2(196, 178), "r": 31.0},
	}
	var hit_gap: Vector2 = (hit_test_buttons["skill2"]["pos"] + hit_test_buttons["ult"]["pos"]) * 0.5
	check("touch_exact_target_wins", hud.pad._button_at(hit_test_buttons["ult"]["pos"], hit_test_buttons) == "ult")
	check("touch_ambiguous_gap_ignores_mistap", hud.pad._button_at(hit_gap, hit_test_buttons) == "")
	check("touch_single_near_edge_keeps_tolerance", hud.pad._button_at(Vector2(150, 172), hit_test_buttons) == "skill2")
	check("touch_spell_labels_compact_persian",
		hud.pad._compact_spell_label("icelance") == "یخ"
		and hud.pad._compact_spell_label("firewall") == "دیوار")
	Game.lang = "en"
	check("touch_spell_labels_compact_english",
		hud.pad._compact_spell_label("icelance") == "Ice"
		and hud.pad._compact_spell_label("firewall") == "Wall")
	Game.lang = "fa"
	check("touch_special_labels_compact",
		hud.pad._compact_button_label("shove", "Fire-walk") == "گذر از آتش"
		and hud.pad._compact_button_label("ult", "Farr Smite") == "فرّه")

	# Interrupting a held attack must cancel the charge, not release it as a heavy strike.
	var touch_player = main.player
	touch_player.atk_cd = 0.0
	touch_player.attacking = 0.0
	touch_player.hold_attack = true
	touch_player.charging = true
	touch_player.charge = 0.8
	touch_player.charge_fx.visible = true
	touch_player.joy = Vector2(0.5, 0.0)
	hud.pad.release_all()
	check("release_all_cancels_charge_without_heavy_hit",
		not touch_player.hold_attack and not touch_player.charging and is_zero_approx(touch_player.charge)
		and not touch_player.charge_fx.visible and touch_player.joy == Vector2.ZERO
		and is_zero_approx(touch_player.atk_cd),
		[touch_player.hold_attack, touch_player.charging, touch_player.charge, touch_player.atk_cd])

	var pad: Control = hud.pad
	var attack_center: Vector2 = pad.get_global_transform_with_canvas() * pad.buttons()["attack"]["pos"]
	var stick_center: Vector2 = pad.get_global_transform_with_canvas() * Vector2(100, 260)
	touch(1, stick_center, true)
	touch(2, attack_center, true)
	check("multitouch_attack_and_stick_both_captured", pad.joy_id == 1 and touch_player.hold_attack)
	touch_player.charge = 1.0
	var swings: int = touch_player.swings
	touch(2, attack_center, false, true)
	check("canceled_touch_does_not_release_heavy", touch_player.swings == swings and not touch_player.charging
		and not touch_player.hold_attack and pad.joy_id == 1)
	touch(2, attack_center, true)
	touch_player.joy = Vector2.RIGHT
	pad.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check("focus_loss_releases_touch_ownership", pad.joy_id == -1 and pad.held.is_empty()
		and touch_player.joy == Vector2.ZERO and not touch_player.hold_attack and not touch_player.hold_block)
	touch(3, stick_center, true)
	check("new_touch_can_move_after_focus_returns", pad.joy_id == 3)
	pad.release_all()

	Game.state["scrolls"] = {"regen": 2}
	touch_player.dodge_cd = 0.0
	var rolls: int = touch_player.rolls_n
	await key_tap(KEY_V)
	check("dodge_key_does_not_spend_scroll", touch_player.rolls_n == rolls + 1 and Game.scroll_count("regen") == 2)
	await key_tap(KEY_B)
	check("scroll_key_spends_only_one_scroll", touch_player.rolls_n == rolls + 1 and Game.scroll_count("regen") == 1)
	Game.state.erase("scrolls")

	# ---- pause menu through the menu button, settings
	await click(hud.menu_btn)
	await frames(4)
	check("menu_button_pauses", hud.pause.visible and get_tree().paused)
	hud.pause._show("settings")
	await frames(2)
	Game.set_setting("ui", 2)
	await frames(2)
	check("ui_size_large", is_equal_approx(hud.root.scale.x, 1.15), hud.root.scale)
	Game.set_setting("ui", 1)
	Game.set_setting("sound", false)
	check("sound_off_mutes", Sfx.muted)
	Game.set_setting("sound", true)
	hud.pause._set_lang("en")
	await frames(2)
	check("language_switch_updates_hud", Game.lang == "en" and hud.name_l.text == "Oathbearer", hud.name_l.text)
	hud.pause._set_lang("fa")
	hud.pause.close()
	await frames(2)
	check("resume_unpauses", not get_tree().paused and not hud.pause.visible)
	# (v0.24, playtest) the whole menu column fits — "Save & quit" is never cut off at the foot
	var fits := {}
	for ui in [1, 2]:
		Game.set_setting("ui", ui)
		await frames(2)
		hud.pause.open()
		await frames(4)
		var nv: Control = hud.pause.nav
		fits[ui] = [int(nv.size.y), int(nv.get_parent().size.y)]
		hud.pause.close()
		await frames(2)
	Game.set_setting("ui", 1)
	check("pause_menu_fits", fits[1][0] <= fits[1][1] + 1 and fits[2][0] <= fits[2][1] + 1, fits)

	# ---- v0.5: the minimap opens the map; the hero sheet draws the gear; the new settings exist
	await click(hud.minimap)
	await frames(4)
	check("minimap_tap_opens_map", hud.pause.visible and hud.pause.tab == "map" and hud.pause.body.get_child_count() >= 3, hud.pause.tab)
	hud.pause._show("hero")
	await frames(3)
	var icons: Array = hud.pause.body.find_children("*", "Control", true, false).filter(func(c): return c.get_script() == preload("res://scripts/ui/item_icon.gd"))
	check("hero_sheet_item_pictures", icons.size() >= 3, icons.size())
	hud.pause._show("settings")
	await frames(3)
	var texts := []
	for l in hud.pause.body.find_children("*", "Label", true, false):
		texts.append(l.text)
	var want := ["دوربین", "گرافیک", "روشنایی", "موسیقی", "لرزش گوشی", "کنترل چپ‌دست"]
	var missing: Array = want.filter(func(w): return not w in texts)
	check("new_settings_listed", missing.is_empty(), missing)
	Game.set_setting("left_hand", true)
	var mirrored: Dictionary = hud.pad.buttons()
	check("left_hand_setting_moves_action_buttons_left", mirrored["attack"]["pos"].x < hud.pad.size.x * 0.5)
	Game.set_setting("left_hand", false)
	hud.pause.close()
	await frames(2)

	# ---- talk button near a villager opens the dialogue; typing then paging
	var elder = null
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.get_meta("id") == "elder":
			elder = n
	main.player.global_position = elder.global_position + Vector2(30, 6)
	await frames(30)
	var tb: Dictionary = hud.pad.buttons()
	check("talk_button_appears", tb.has("talk"))
	if tb.has("talk"):
		touch(3, hud.pad.get_global_transform_with_canvas() * tb["talk"]["pos"], true)
		await frames(3)
		touch(3, hud.pad.get_global_transform_with_canvas() * tb["talk"]["pos"], false)
		await frames(3)
	var dl: Control = hud.dialogue
	check("talk_opens_dialogue", dl.visible and get_tree().paused)
	await frames(2)
	var typing: bool = not dl.typing_done()
	dl._block_until = 0
	dl.advance()
	var full: bool = dl.typing_done()
	var page0: int = dl.idx
	dl._block_until = 0
	dl.advance()
	check("tap_completes_then_pages", typing and full and dl.idx == page0 + 1, [typing, full, dl.idx])
	while dl.visible:
		dl._block_until = 0
		dl.advance()
		await frames(1)

	# ---- shop: the whole ladder with states; a locked tier cannot be bought
	Game.state["gold"] = 500
	hud.shop.open("merchant")
	await frames(3)
	var cat: Array = Game.shop_catalog("merchant")
	var states := {}
	for it in cat:
		states[it["id"]] = it["state"]
	check("shop_catalog_states", states.get("weapon_1") == "owned" and states.get("weapon_2") == "next" and states.get("weapon_3") == "locked", states)
	var w3 := {}
	for it in cat:
		if it["id"] == "weapon_3":
			w3 = it
	check("locked_tier_not_sold", Game.buy("merchant", w3) == "" and int(Game.state["gold"]) == 500)
	check("shop_cards_built", hud.shop.grid.get_child_count() == cat.size())
	await click(hud.shop.close_btn)
	await frames(2)
	check("shop_close_button", not hud.shop.visible and not get_tree().paused)

	# ---- messages queue instead of piling up; a new map clears them
	hud.toast("one")
	hud.toast("two")
	hud.toast("three")
	await frames(4)
	check("messages_queue", hud.notify.showing_text() == "one" and hud.notify.queue.size() == 2)
	main.goto_map("forest", Vector2(560, 470))
	await frames(3)
	check("messages_cleared_on_new_map", hud.notify.queue.is_empty())

	# ---- walking through an exit fades out and back in
	main.goto_map("village", Vector2(433, 524))
	await frames(40)
	var ex: Rect2
	for a in get_tree().get_nodes_in_group("exits"):
		if a.get_meta("to") == "forest":
			ex = a.get_meta("rect")
	main.player.global_position = ex.get_center() + Vector2(0, 17)
	await frames(6)
	var dark: float = hud.fade.modulate.a
	await frames(60)
	check("map_change_fades", dark > 0.1 and hud.fade.modulate.a < 0.05 and main.world.key == "forest", [dark, main.world.key])

	# ---- save & quit to the title, then continue
	Game.state["gold"] = 4321
	hud.open_pause()
	await frames(2)
	hud.pause._quit()
	await frames(10)
	check("quit_to_title", main.menu != null and main.hud == null and main.menu_bg != null and not get_tree().paused)
	await click(main.menu.find_child("Continue", true, false))
	await frames(30)
	check("continue_restores", main.hud != null and int(Game.state["gold"]) == 4321 and main.world.key == "forest")

	# A death must not debit the purse until the player chooses to respawn.
	Game.state["gold"] = 14
	Game.fight = {}
	main.player.dead = true
	main._on_died()
	await frames(70)
	check("death_panel_keeps_gold_before_choice",
		main.hud.death.visible and int(Game.state["gold"]) == 14,
		{"visible": main.hud.death.visible, "gold": Game.state["gold"]})
	main.hud.death._on_respawn()
	await frames(8)
	check("respawn_applies_gold_penalty_once",
		main.world.key == "village" and int(Game.state["gold"]) == 12,
		{"map": main.world.key, "gold": Game.state["gold"]})

	# A boss rematch waives the pending loss instead of refunding an amount never deducted.
	Game.state["gold"] = 14
	main._lost = 2
	Game.fight = {"type": "boss", "map": "forest", "feet": Vector2(500, 500),
		"potions": int(Game.state.get("potions", 0)), "retries": 0}
	main._rematch()
	await frames(8)
	check("boss_rematch_does_not_change_gold", int(Game.state["gold"]) == 14, Game.state["gold"])

	print("UITEST_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit()
