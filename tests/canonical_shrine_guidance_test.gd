extends "res://tests/shrinetest.gd"
## Local guidance must follow the actual room phase, not erase or change main
## quest progression. Run only with an isolated, empty user:// profile.
const EXPECTED := {
	"shrine_embers": ["braziers", "آتشدان"],
	"shrine_weight": ["plates", "صفحه"],
	"shrine_fuse": ["barrel", "بشکه"],
	"shrine_tides": ["frost", "سرما"],
	"shrine_light": ["mirrors", "آینه"],
	"shrine_echoes": ["mosaic", "موزاییک"],
	"shrine_shadows": ["Sneak", "پنهان‌روی"],
}

func tap_talk()->bool:
	var pad:Control=main.hud.pad
	if not pad.buttons().has("talk"):return false
	var pos:Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["talk"]["pos"]
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=8;ev.position=pos;ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(2)
	return true

func pick_first()->bool:
	var d:Control=main.hud.dialogue
	if not d.choosing() or d._choice_box.get_child_count()==0:return false
	var b:Button=d._choice_box.get_child(0)
	d._choice_scroll.ensure_control_visible(b)
	await get_tree().process_frame
	await get_tree().process_frame
	OS.delay_msec(maxi(0,int(d._block_until)-Time.get_ticks_msec()+2))
	var pos:Vector2=get_tree().root.get_final_transform()*(b.get_global_transform_with_canvas()*(b.size/2.0))
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=3;ev.position=pos;ev.pressed=down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await get_tree().process_frame
		await get_tree().process_frame
	return true

func inspect_hud(tag:String,expected:String)->void:
	var h:Node=main.hud
	# A visible teaching/arrival toast may temporarily cover the local
	# objective rectangle. Assert the live text still updates on the
	# intended phase, then verify the tracker restores naturally without
	# clearing the toast or changing puzzle state.
	var canvas_bounds: Rect2 = h.quest.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, h.quest.size)
	var obscured: bool = h.notify.obscures(canvas_bounds)
	check(tag+"_visibility_matches_toast_geometry", h.quest.visible == (not obscured), [obscured,h.quest.visible])
	check(tag+"_phase_text_even_during_toast", h.quest_l.text.contains(expected) and h.quest_l.text==Game.objective(),h.quest_l.text)
	if obscured:
		for i in 720:
			if h.quest.visible:
				break
			await frames(1)
	var bounds:Rect2=h.quest.get_global_rect()
	var safe:Rect2=get_viewport().get_visible_rect()
	check(tag+"_visible_local_text",h.quest.visible and h.quest_l.text.contains(expected) and h.quest_l.text==Game.objective(),h.quest_l.text)
	check(tag+"_fits_view",safe.grow(0.5).encloses(bounds) and h.quest.mouse_filter==Control.MOUSE_FILTER_IGNORE,bounds)
	check(tag+"_rtl_direction",h.quest_l.text_direction==(Control.TEXT_DIRECTION_RTL if Game.lang=="fa" else Control.TEXT_DIRECTION_LTR))

func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():check("fresh_disposable_profile",false);get_tree().quit(2);return
	get_tree().root.size=Vector2i(1280,576)
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(12)
	for k in ["sound","music","shake"]:Game.set_setting(k,false)
	Game.set_setting("fx",0);Game.set_setting("compass",1)
	Game.set_q(1,"active");Game.set_quest_step("q1","crypt_inscription")
	Game.set_lang("en")
	main.goto_map("dungeon",Vector2(92,696))
	await frames(45)
	var campaign_obj:String=Game.objective()
	var campaign_target:Dictionary=Game.quest_target().duplicate(true)
	check("baseline_campaign_target",campaign_target.get("map")=="dungeon" and campaign_target.get("pos")==Vector2(760,540))
	# Actual gate rather than a direct map transition for the Weight room.
	for n in get_tree().get_nodes_in_group("enemies"):
		if n.world==main.world:n.queue_free()
	await frames(4)
	main.player.joy=Vector2.UP
	for i in 150:
		if main.switching or main.world.key!="dungeon" or (is_instance_valid(main.player.near_npc) and main.player.near_npc.get_meta("id","")=="shrine_entrance"):break
		await frames(1)
	main.player.joy=Vector2.ZERO
	await frames(2)
	await tap_talk()
	await frames(48)
	check("real_weight_gate_entry",main.world.key=="shrine_weight",main.world.key)
	for k:String in ["shrine_weight","shrine_shadows","shrine_embers","shrine_fuse","shrine_tides","shrine_light","shrine_echoes"]:
		if k!="shrine_weight" or main.world.key!=k:
			await enter(k)
		var sh:Node=main.world.shrine
		still_foes()
		main.player.invuln=99999.0
		await frames(25)
		check(k+"_actual_closed",is_instance_valid(sh) and not sh.door_open and Game.quest_step("q1")=="crypt_inscription")
		for lang in ["en","fa"]:
			Game.set_lang(lang);Game.set_setting("ui",2 if lang=="fa" else 0)
			Game.set_setting("left_hand",lang=="fa")
			await frames(5)
			await inspect_hud(k+"_closed_"+lang,EXPECTED[k][1 if lang=="fa" else 0])
		# Suppress story arrow and locked altar indiscriminately for unsolved rooms.
		check(k+"_closed_no_misleading_arrow",Game.quest_target().is_empty() and Game.compass_point(k).is_empty() and not main.world.fx.overlay.get_node("Compass").visible,Game.quest_target())
		if k=="shrine_weight":
			# Solve via the actual push/plate evaluator, no state assignment.
			await stand(Vector2(120,470))
			var b0:Dictionary=sh.by_id["b0"]
			var b1:Dictionary=sh.by_id["b1"]
			var ok:bool=sh.push(b0,Vector2i(1,0))
			for i in 3:ok=ok and sh.push(b0,Vector2i(0,-1))
			ok=ok and sh.push(b1,Vector2i(-1,0))
			for i in 3:ok=ok and sh.push(b1,Vector2i(0,-1))
			check("weight_real_plate_solution",ok and b0.cell==Vector2i(7,4) and b1.cell==Vector2i(9,4))
		else:
			# Isolate guidance phase for other rooms. Full puzzle mechanics are in shrinetest.
			sh.open_door()
		await frames(35)
		check(k+"_open_state",sh.door_open and not Game.shrine_done(k))
		await inspect_hud(k+"_open_fa","راه باز")
		Game.set_lang("en");await frames(6)
		await inspect_hud(k+"_open_en","Door open")
		var cp:Dictionary=Game.compass_point(k)
		check(k+"_open_points_to_local_altar",Game.quest_target().get("map")==k and cp.get("pos")==Vector2(340,70) and not cp.get("exit",true),cp)
		# Actual Talk and sigil click in the real Weight room, others stage gift.
		if k=="shrine_weight":
			await stand(Vector2(340,104),6)
			check("weight_native_altar_talk",main.player.near_npc!=null and main.player.near_npc.get_meta("id","")=="altar" and await tap_talk() and main.hud.dialogue.choosing(),main.player.global_position)
			if main.hud.dialogue.choosing():
				check("weight_claimed_reward_pending_sigil",Game.shrine(k).get("claimed",false) and not Game.shrine_done(k) and Game.objective().contains("Choose your sigil"))
				check("weight_native_sigil_choice",await pick_first())
				await frames(6)
			if not Game.shrine_done(k):
				check("weight_native_claim_done",false)
				# Release any still-open baseline modal before continuing.
				if main.hud.dialogue.choosing():
					main.hud.dialogue._block_until=0
					main.hud.dialogue._pick(0)
			check("weight_native_claim_done",Game.shrine_done(k))
		else:
			Game.take_sigil(k,"vit")
		await frames(36)
		for lang in ["en","fa"]:
			Game.set_lang(lang);await frames(6)
			await inspect_hud(k+"_done_"+lang,Game.t("south","جنوب"))
		cp=Game.compass_point(k)
		check(k+"_done_points_to_actual_exit",cp.get("pos")==Vector2(340,513) and cp.get("exit",false) and cp.get("to")==Game.shrine_def(k).get("parent"),cp)
		check(k+"_campaign_projection_unchanged",Game.quest_step("q1")=="crypt_inscription" and Game.q(1)=="active")
		if k=="shrine_weight":
			# Rebuild from the disk then exit the actual south gate. Position is a
			# staged near-exit setup; the subsequent crossing is native movement.
			check("weight_save_restored",Game.load_game() and Game.shrine_done(k))
			await enter(k);await frames(10)
			check("weight_reentry_completed_guidance",Game.compass_point(k).get("exit",false) and main.hud.quest_l.text.contains("جنوب"))
			await stand(Vector2(340,475))
			main.player.joy=Vector2.DOWN
			for i in 90:
				if main.switching or main.world.key!=k:break
				await frames(1)
			main.player.joy=Vector2.ZERO
			await frames(48)
			Game.set_lang("en")
			await frames(6)
			check("weight_real_exit_restores_campaign_goal",main.world.key=="dungeon" and Game.objective()==campaign_obj and Game.quest_target()==campaign_target and main.hud.quest_l.text==campaign_obj,[main.world.key,Game.objective(),Game.quest_target()])
	# Optional puzzle guidance is unchanged.
	Game.set_lang("en")
	await enter("shrine_glen_storehouse");await frames(10)
	check("optional_storehouse_guidance_unchanged",Game.objective().contains("Push the heavy stone") and Game.compass_point("shrine_glen_storehouse").get("pos")==Vector2(260,180))
	await enter("shrine_crypt_lightgallery");await frames(10)
	check("optional_gallery_guidance_unchanged",Game.objective().contains("Follow the light") and Game.compass_point("shrine_crypt_lightgallery").get("pos")==Vector2(180,915))
	printerr("CANONICAL_SHRINE_GUIDANCE_JSON "+JSON.stringify({"fails":fails,"results":results}))
	get_tree().quit(0 if fails.is_empty() else 1)
