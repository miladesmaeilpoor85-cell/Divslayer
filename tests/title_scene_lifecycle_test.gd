extends "res://tests/new_hero_backup_test.gd"
## Real menu controls, PackedScene identity and lifecycle with the exact native flow.
func find_label_button(text: String, root: Node) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree() and not b.disabled:
			return b
	return null

func tap_button(b: Button) -> bool:
	if not is_instance_valid(b):
		return false
	var at := b.get_global_transform_with_canvas() * (b.size * 0.5)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		get_viewport().push_input(ev, true)
		await frames(2)
	return true

func title_ok() -> bool:
	if not is_instance_valid(main.title_scene): return false
	var title: Node=main.title_scene
	return title.scene_file_path=="res://scenes/title_menu.tscn" and get_tree().get_nodes_in_group("title_menu_scene").size()==1 \
		and title.is_ancestor_of(main.menu) and title.is_ancestor_of(main.menu_bg) and main.menu_bg.scene_file_path=="res://scenes/maps/village.tscn" and main.menu_bg.key=="village" \
		and main.menu.is_visible_in_tree() and title.camera.is_current() and main.world==null \
		and get_tree().get_nodes_in_group("player").is_empty()

func run(m: Node) -> void:
	main=m
	get_tree().root.size=Vector2i(1280,576)
	Game.set_lang("en")
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	check("fresh_profile",not Game.has_save())
	main.show_menu()
	await frames(8)
	check("actual_packed_title_scene",title_ok())
	if not title_ok():
		get_tree().quit(1)
		return
	check("title_has_no_continue_without_save",main.menu.find_child("Continue",true,false)==null)
	check("title_backdrop_is_non_solid",main.menu_bg.find_children("*","StaticBody2D",true,false).all(func(b):return b.collision_layer==0))
	var first: Node=main.title_scene
	main.show_menu()
	await frames(5)
	check("replacement_title_is_unique",title_ok() and not is_instance_valid(first))
	check("settings_button",await tap_button(find_label_button("Settings",main.menu)))
	await frames(5)
	check("settings_view_keeps_same_scene",title_ok() and main.menu.view=="settings")
	var sound_row: Control=null
	for label in main.menu.find_children("*","Label",true,false):
		if label.text=="Sound":
			sound_row=label.get_parent()
			break
	check("actual_setting_button",is_instance_valid(sound_row) and await tap_button(find_label_button("On",sound_row)))
	await frames(4)
	check("setting_saved",bool(Game.settings.get("sound",false)))
	check("settings_back",main.menu.back())
	await frames(4)
	check("actual_language_button",await tap_button(find_label_button("فارسی",main.menu)))
	await frames(5)
	check("rtl_rebuild_in_same_title",title_ok() and Game.lang=="fa" and main.menu.layout_direction==Control.LAYOUT_DIRECTION_RTL)
	check("class_selection_new_game",await click("NewGame"))
	await frames(5)
	check("class_page_and_four_cards",main.menu.view=="classes" and main.menu.find_child("Card_warrior",true,false)!=null and main.menu.find_child("Card_mage",true,false)!=null and main.menu.find_child("Card_rogue",true,false)!=null and main.menu.find_child("Card_paladin",true,false)!=null)
	check("real_class_select",await click("Card_rogue"))
	await frames(4)
	check("selected_class",main.menu.picked=="rogue")
	var departing: Node=main.title_scene
	check("real_begin",await click("Begin"))
	await frames(10)
	check("single_gameplay_after_begin",main.menu==null and main.title_scene==null and not is_instance_valid(departing) and get_tree().get_nodes_in_group("title_menu_scene").is_empty() and get_tree().get_nodes_in_group("player").size()==1 and main.world.key=="village" and Game.cls=="rogue")
	Game.Tut.skip()
	main.player.joy=Vector2.RIGHT
	for i in 12:
		await get_tree().physics_frame
	main.player.joy=Vector2.ZERO
	await frames(3)
	var saved_feet: Vector2=main.player.global_position
	main.hud.open_pause()
	await frames(3)
	check("actual_pause_save_quit",await tap_button(find_label_button(Game.t("Save & quit","ذخیره و خروج"),main.hud.pause.nav)))
	await frames(10)
	check("new_title_back_after_pause",title_ok() and main.menu.find_child("Continue",true,false)!=null)
	check("saved_rogue_persists",Game.read_game_save(Game.SAVE_PATH).get("cls")=="rogue")
	check("continue_real_click",await click("Continue"))
	await frames(10)
	check("single_gameplay_after_continue",main.menu==null and main.title_scene==null and get_tree().get_nodes_in_group("title_menu_scene").is_empty() and get_tree().get_nodes_in_group("player").size()==1 and Game.cls=="rogue" and main.player.global_position.distance_to(saved_feet)<0.1 and Game.lang=="fa" and Game.settings.get("sound",false))
	get_tree().quit(0 if failures==0 else 1)
