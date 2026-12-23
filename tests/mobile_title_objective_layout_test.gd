extends "res://tests/title_scene_lifecycle_test.gd"
## Real title clicks and native Control geometry. No screenshot claim.
const CLASSES=["warrior","mage","rogue","paladin"]

func _rect(c:Control)->Rect2:
	return c.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,c.size)

func _check_cards(tag:String)->void:
	var footer:Control=main.menu.find_child("Begin",true,false).get_parent()
	var screen:=get_viewport().get_visible_rect()
	for cls in CLASSES:
		var card:Control=main.menu.find_child("Card_"+cls,true,false)
		var content:Control=card.get_child(0)
		var cr:=_rect(card)
		var ok:=screen.grow(0.1).encloses(cr) and not cr.intersects(_rect(footer))
		var all_inside:=true
		var text_inside:=true
		var children:=content.get_children()
		for c in children:
			if c is Control and c.is_visible_in_tree() and c.size.x>0 and c.size.y>0:
				all_inside=all_inside and cr.grow(0.5).encloses(_rect(c)) and not _rect(c).intersects(_rect(footer))
		for c in content.find_children("*","Label",true,false):
			if c.is_visible_in_tree() and not str(c.text).is_empty():
				text_inside=text_inside and cr.grow(0.5).encloses(_rect(c)) and not _rect(c).intersects(_rect(footer))
		# The last two rows are the signature and ultimate, both retained
		# at the established 11px font size, never hidden with clipping.
		var signature:Control=children[children.size()-2]
		var ultimate:Control=children.back()
		var sl:Label=signature.find_children("*","Label",true,false)[0]
		var ul:Label=ultimate.find_children("*","Label",true,false)[0]
		check("card_frame_inside_"+tag+"_"+cls,ok)
		check("all_card_content_inside_"+tag+"_"+cls,all_inside and text_inside)
		check("both_abilities_readable_"+tag+"_"+cls,not sl.text.is_empty() and not ul.text.is_empty() and sl.get_theme_font_size("font_size")>=11 and ul.get_theme_font_size("font_size")>=11 and cr.grow(0.5).encloses(_rect(sl)) and cr.grow(0.5).encloses(_rect(ul)) and not _rect(sl).intersects(_rect(ul)))
		if not all_inside or not text_inside:print("CARD_OVERFLOW ",tag," ",cls," card=",cr," signature=",_rect(sl)," ultimate=",_rect(ul)," footer=",_rect(footer))

func _check_tracker(tag:String, safe:Rect2)->void:
	var h:Node=main.hud
	var quest_rect:=_rect(h.quest)
	var blockers:Array[Rect2]=h.pad.clue_label_blockers()
	for control in [h.minimap,h.sky,h.hero_status,h.menu_btn]:
		if is_instance_valid(control) and control.is_visible_in_tree():blockers.append(_rect(control))
	var clear:=true
	for b in blockers:
		if quest_rect.intersects(b):clear=false
	check("canonical_tracker_visible_"+tag,h.quest.visible and not h.quest_l.text.is_empty() and h.quest_l.text==Game.objective())
	check("canonical_tracker_clear_"+tag,clear and safe.grow(0.3).encloses(quest_rect))
	if not clear:print("HUD_OVERLAP ",tag," quest=",quest_rect," map=",_rect(h.minimap)," sky=",_rect(h.sky)," blockers=",blockers)

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	get_tree().root.size=Vector2i(854,400)
	for locale in ["en","fa"]:
		main.show_menu()
		Game.set_lang(locale)
		await frames(9)
		check("open_classes_"+locale,await click("NewGame"))
		await frames(10)
		_check_cards(locale+"_854")
		for cls in CLASSES:
			check("real_card_select_"+locale+"_"+cls,await click("Card_"+cls))
			await frames(6)
			check("class_choice_"+locale+"_"+cls,main.menu.picked==cls)
		_check_cards(locale+"_selected")
		get_tree().root.size=Vector2i(1280,576)
		await frames(12)
		_check_cards(locale+"_wide")
		get_tree().root.size=Vector2i(854,400)
		await frames(12)
		_check_cards(locale+"_resized")
		check("real_begin_"+locale,await click("Begin"))
		await frames(18)
		check("real_gameplay_"+locale,is_instance_valid(main.world) and main.world.key=="village" and Game.cls=="paladin")
		for os_locale in ["en","fa"]:
			TranslationServer.set_locale(os_locale)
			await frames(8)
			for ix in [0,1,2]:
				for hand in [false,true]:
					Game.set_setting("ui",ix)
					Game.set_setting("left_hand",hand)
					main.hud.apply_layout()
					await frames(12)
					var screen:=get_viewport().get_visible_rect()
					var tag:String=locale+"_"+os_locale+"_"+str(ix)+"_"+str(hand)
					_check_tracker(tag,screen)
			# Asymmetric landscape notch around the same 854x400 geometry.
			Game.set_setting("ui",2)
			var screen:=get_viewport().get_visible_rect()
			var safe:=Rect2(16,6,screen.size.x-36,screen.size.y-14)
			main.hud._layout_inset(safe,Game.ui_scale())
			await frames(12)
			_check_tracker(locale+"_"+os_locale+"_notch",safe)
			main.hud.apply_layout()
		main._quit_to_title()
		await frames(12)
	print("MOBILE_LAYOUT_FAILURES ",failures)
	get_tree().quit(0 if failures==0 else 1)
