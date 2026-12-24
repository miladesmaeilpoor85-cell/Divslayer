extends Node
## Native mobile Sneak button; actual touch, movement across real authored
## grass boundary, learned labels, both locales and mirrored controls.
var fails := 0
var main: Node

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func check(n: String, ok: bool, d: Variant = "") -> void:
	if not ok: fails += 1
	print(("PASS " if ok else "FAIL ") + n + " " + str(d))

func touch_sneak() -> bool:
	var pad: Control=main.hud.pad
	var p: Vector2=pad.get_global_transform_with_canvas()*pad.buttons()["sneak"]["pos"]
	var touched:=false
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=5
		e.position=p
		e.pressed=down
		get_viewport().push_input(e,true)
		if down: touched=pad.held.get(5,"")=="sneak"
		await frames(2)
	return touched and not pad.held.has(5)

func move_y(y: float) -> bool:
	for i in 100:
		var p: Node=main.player
		if p.global_position.y>=y:
			p.joy=Vector2.ZERO
			await frames(2)
			return true
		p.joy=Vector2.DOWN
		await frames(1)
	main.player.joy=Vector2.ZERO
	return false

func run(m: Node) -> void:
	main=m
	get_tree().root.size=Vector2i(1280,576)
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(5)
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",0)
	for cls in ["warrior","mage","rogue","paladin"]:
		if Game.cls!=cls:
			main._quit_to_title()
			await frames(5)
			main._on_start(cls,false)
			await frames(5)
		Game.Tut.skip()
		main.goto_map("forest_glen",Vector2(1039,220))
		await frames(5)
		var pad: Control=main.hud.pad
		for lang in ["en","fa"]:
			Game.set_lang(lang)
			for left in [false,true]:
				var id: String=cls+"_"+lang+"_"+str(left)
				Game.set_setting("left_hand",left)
				Game.state["day_t"]=0.8 if left else 0.3
				Game.state["level"]=1
				Game.v18()["btn"]={"sneak":0}
				main.player.revive()
				main.player.global_position=Vector2(1039,260)
				await frames(3)
				var normal:=Game.t("Sneak","پنهان")
				var cover:=Game.t("Cover","پوشش")
				var before: Dictionary=pad.buttons()["sneak"]
				check("standing_unlearned_name_"+id,main.world.in_grass(main.player.global_position) and before["label"]==normal and pad.needs_label("sneak"))
				# Test both independent learning rules.
				Game.state["level"]=5 if left else 1
				Game.v18()["btn"]["sneak"]=0 if left else 3
				check("standing_learned_label_hidden_"+id,not pad.needs_label("sneak") and pad.buttons()["sneak"]["label"]==normal)
				main.player.global_position=Vector2(1039,218)
				await frames(3)
				check("touch_sneak_on_"+id,await touch_sneak() and main.player.sneaking and not main.world.in_grass(main.player.global_position))
				var exposed: Dictionary=pad.buttons()["sneak"]
				var exposed_mul: float=main.player.stealth_mul()
				check("learned_active_name_visible_"+id,pad.needs_label("sneak") and exposed["label"]==normal and exposed["col"]==before["col"])
				check("walk_into_actual_grass_"+id,await move_y(258) and main.world.in_grass(main.player.global_position) and main.player.sneaking)
				var covered: Dictionary=pad.buttons()["sneak"]
				check("cover_label_accent_and_same_hit_geometry_"+id,pad.needs_label("sneak") and covered["label"]==cover and covered["col"]!=exposed["col"] and covered["pos"]==before["pos"] and covered["r"]==before["r"])
				check("actual_stealth_ratios_unchanged_"+id,is_equal_approx(exposed_mul,0.36 if left else 0.45) and is_equal_approx(main.player.stealth_mul(),0.216 if left else 0.27))
				var font: Font=UI.font_bold
				var width:=font.get_string_size(cover,HORIZONTAL_ALIGNMENT_LEFT,-1,12 if lang=="fa" else 11).x
				check("cover_name_fits_existing_ring_"+id,width+8.0<2.0*float(covered["r"])*0.92,width)
				check("walk_out_resets_to_sneak_"+id,await move_y(310) and not main.world.in_grass(main.player.global_position) and pad.needs_label("sneak") and pad.buttons()["sneak"]["label"]==normal and pad.buttons()["sneak"]["col"]==exposed["col"])
				check("touch_sneak_off_"+id,await touch_sneak() and not main.player.sneaking and not pad.needs_label("sneak") and is_equal_approx(main.player.stealth_mul(),1.0))
	get_tree().quit(0 if fails==0 else 1)
