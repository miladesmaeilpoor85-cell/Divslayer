extends Node
## Native layout of real production choice strings. Safe insets are injected
## on desktop headless to model Android landscape cutouts.
var main:Node
var failures:=0
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
func check(label:String,ok:bool,info:Variant=null)->void:
	if not ok:failures+=1
	printerr(("PASS " if ok else "FAIL ")+label+" "+str(info))
func run(m:Node)->void:
	main=m
	process_mode=Node.PROCESS_MODE_ALWAYS
	if Game.has_save():
		check("fresh_disposable_profile",false)
		get_tree().quit(2)
		return
	Game.new_game("warrior");Game.Tut.skip();main.start_world();await frames(12)
	for k in ["sound","music","shake"]:Game.set_setting(k,false)
	Game.set_setting("fx",0);get_tree().root.size=Vector2i(854,400)
	for spec in [["warrior","en",false],["mage","fa",true],["rogue","en",true],["paladin","fa",false]]:
		Game.new_game(spec[0]);Game.Tut.skip();main.player.revive();Game.set_lang(spec[1]);Game.set_setting("left_hand",spec[2]);Game.set_setting("ui",2)
		Game.state["c2"]={"step":"shards","shards":{"judgement":false,"frost":false,"memory":false}}
		await frames(5)
		var vp:Rect2=get_viewport().get_visible_rect()
		for inset in [Vector2(45,12),Vector2(85,20)]:
			seed(123)
			var safe:=Rect2(vp.position+inset,vp.size-inset*2)
			main.hud._layout_inset(safe,Game.ui_scale())
			await frames(5)
			var d:Control=main.hud.dialogue
			main._keeper_menu(Game.t("Sorush","سروش"))
			await frames(12)
			var tag:String=spec[0]+"_"+spec[1]+"_"+str(int(inset.x))
			inspect(tag+"_keeper",safe,d)
			if int(inset.x)==45:
				# An Android navigation-bar/cutout change can alter only height,
				# moving the bottom-anchored panel without resizing its contents.
				var height_inset:=Rect2(safe.position+Vector2(0,10),safe.size-Vector2(0,20))
				main.hud._layout_inset(height_inset,Game.ui_scale())
				await frames(6)
				check(tag+"_height_only_choice_tab_attached",is_equal_approx(d.name_tab.position.y,d.panel.position.y-d.name_tab.size.y*0.6) and d._choice_scroll.get_global_rect().end.y<=d.name_tab.get_global_rect().position.y+0.5,[d.panel.position,d.name_tab.position,d.name_tab.size])
				main.hud._layout_inset(safe,Game.ui_scale())
				await frames(6)
			await scroll_if_needed(d,tag+"_keeper")
			await click_option(d,2,tag+"_keeper_leave")
			main._ng_confirm()
			await frames(12)
			inspect(tag+"_ng",safe,d)
			await scroll_if_needed(d,tag+"_ng")
			await click_option(d,1,tag+"_ng_cancel")
			main._open_board(Game.t("Gordafarid","گردآفرید"))
			await frames(12)
			inspect(tag+"_board",safe,d)
			await scroll_if_needed(d,tag+"_board")
			var exact_long_prompt:String=d.lines[0]
			await click_option(d,d._choice_box.get_child_count()-1,tag+"_board_leave")
			await inspect_page_transition(d,safe,tag,exact_long_prompt)
	get_tree().quit(1 if failures else 0)

func inspect(tag:String,safe:Rect2,d:Control)->void:
	var panel:Rect2=d.panel.get_global_rect()
	var text_box:Rect2=d.text_l.get_global_rect()
	var name_box:Rect2=d.name_tab.get_global_rect()
	var scroll:Rect2=d._choice_scroll.get_global_rect()
	check(tag+"_prompt_safe",safe.grow(0.5).encloses(panel) and safe.grow(0.5).encloses(text_box) and safe.grow(0.5).encloses(name_box),[safe,panel,text_box,name_box,d.lines[0]])
	check(tag+"_scroll_safe_and_accessible",safe.grow(0.5).encloses(scroll) and scroll.size.y>=40.0*Game.ui_scale() and not scroll.intersects(name_box),[scroll,name_box])
	var width_ok:=true
	var rows:Array=[]
	for b in d._choice_box.get_children():
		var r:Rect2=b.get_global_rect()
		width_ok=width_ok and r.position.x>=scroll.position.x-1 and r.end.x<=scroll.end.x+1
		rows.append([b.text,r,b.get_combined_minimum_size()])
	check(tag+"_all_rows_fit_width",width_ok,[scroll,rows])
	check(tag+"_full_text_and_expected_direction",d.text_l.visible_characters==-1 and d.text_l.text==d.lines[0] and d.text_l.text_direction==(Control.TEXT_DIRECTION_RTL if Game.lang=="fa" else Control.TEXT_DIRECTION_LTR))
	if d.text_l.has_method("get_visible_line_count"):
		check(tag+"_all_prompt_lines_visible",d.text_l.get_visible_line_count()==d.text_l.get_line_count(),[d.text_l.get_visible_line_count(),d.text_l.get_line_count()])
func native_page_tap(d:Control)->void:
	OS.delay_msec(maxi(0,int(d._block_until)-Time.get_ticks_msec()+2))
	var pos:Vector2=d.text_l.get_global_rect().get_center()
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=6;ev.position=pos;ev.pressed=down
		get_viewport().push_input(ev,true)
		await frames(1)

func inspect_page_transition(d:Control,safe:Rect2,tag:String,long_prompt:String)->void:
	var short_prompt:=Game.t("Three contracts. Finish one, another appears.","سه قرارداد. یکی را تمام کن، یکی دیگر می‌آید.")
	d.open(Game.t("Gordafarid","گردآفرید"),[long_prompt,short_prompt],"hero:rogue_endgame:npc_gordafarid")
	await frames(10)
	var long_rect:Rect2=d.panel.get_global_rect()
	check(tag+"_ordinary_long_page_safe",safe.grow(0.5).encloses(long_rect),long_rect)
	await native_page_tap(d)
	await frames(8)
	long_rect=d.panel.get_global_rect()
	check(tag+"_ordinary_reveal_keeps_page",d.visible and d.idx==0 and d.typing_done(),d.idx)
	check(tag+"_fully_revealed_page_and_all_lines_safe",safe.grow(0.5).encloses(long_rect) and safe.grow(0.5).encloses(d.text_l.get_global_rect()) and d.text_l.get_visible_line_count()==d.text_l.get_line_count(),[long_rect,d.text_l.get_global_rect(),d.text_l.get_visible_line_count(),d.text_l.get_line_count()])
	await native_page_tap(d)
	await frames(8)
	var short_rect:Rect2=d.panel.get_global_rect()
	check(tag+"_ordinary_next_page_fits_and_shrinks",d.visible and d.idx==1 and d.text_l.text==short_prompt and safe.grow(0.5).encloses(short_rect) and short_rect.size.y<=long_rect.size.y and short_rect.end.y<=safe.end.y-10 and (long_rect.size.y<=132.0*Game.ui_scale()+1.0 or short_rect.size.y<long_rect.size.y),[long_rect,short_rect,d.idx])
	# The name and page arrow must follow a panel moved by a changed inset.
	var new_safe:=Rect2(safe.position+Vector2(0,8),safe.size-Vector2(0,16))
	main.hud._layout_inset(new_safe,Game.ui_scale())
	await frames(8)
	check(tag+"_visible_page_resize_stays_safe",new_safe.grow(0.5).encloses(d.panel.get_global_rect()) and new_safe.grow(0.5).encloses(d.name_tab.get_global_rect()) and is_equal_approx(d.name_tab.position.y,d.panel.position.y-d.name_tab.size.y*0.6),[new_safe,d.panel.get_global_rect(),d.name_tab.get_global_rect()])
	await native_page_tap(d)
	if d.visible:await native_page_tap(d)
	check(tag+"_ordinary_native_finish",not d.visible and not get_tree().paused)
	if d.visible:
		d.visible=false;get_tree().paused=false
	main.hud._layout_inset(safe,Game.ui_scale())
	await frames(3)

func scroll_if_needed(d:Control,tag:String)->void:
	var sc:ScrollContainer=d._choice_scroll
	if not sc.get_v_scroll_bar().visible:
		return
	sc.scroll_vertical=0
	await frames(3)
	var pos:Vector2=sc.get_global_transform_with_canvas()*(sc.size*Vector2(0.5,0.82))
	var to:Vector2=sc.get_global_transform_with_canvas()*(sc.size*Vector2(0.5,0.15))
	var tf:=get_tree().root.get_final_transform()
	var down:=InputEventScreenTouch.new()
	down.index=9;down.position=tf*pos;down.pressed=true
	Input.parse_input_event(down);Input.flush_buffered_events()
	await get_tree().process_frame
	for i in range(1,7):
		var ev:=InputEventScreenDrag.new()
		ev.index=9;ev.position=tf*pos.lerp(to,float(i)/6.0)
		Input.parse_input_event(ev);Input.flush_buffered_events()
		await get_tree().process_frame
	var up:=InputEventScreenTouch.new()
	up.index=9;up.position=tf*to;up.pressed=false
	Input.parse_input_event(up);Input.flush_buffered_events()
	await frames(3)
	check(tag+"_native_scroll_does_not_choose",d.choosing() and d.visible and sc.scroll_vertical>0,[sc.scroll_vertical,sc.get_v_scroll_bar().max_value])
	# A completed drag must not trigger the row beneath its release.
	check(tag+"_no_lingering_scroll_finger",d._choice_finger==-1)
func click_option(d:Control,index:int,tag:String)->void:
	if not d.choosing():
		check(tag,false,"not choosing");return
	var b:Button=d._choice_box.get_child(index)
	var chosen_indices:Array=[]
	d.chosen.connect(func(i:int):chosen_indices.append(i),CONNECT_ONE_SHOT)
	d._choice_scroll.ensure_control_visible(b)
	await frames(3)
	OS.delay_msec(maxi(0,int(d._block_until)-Time.get_ticks_msec()+2))
	var p:Vector2=get_tree().root.get_final_transform()*(b.get_global_transform_with_canvas()*(b.size/2.0))
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=3;ev.position=p;ev.pressed=down
		Input.parse_input_event(ev);Input.flush_buffered_events()
		await get_tree().process_frame
		await get_tree().process_frame
	check(tag,not d.visible and chosen_indices==[index],[d.choosing(),p,b.get_global_rect(),chosen_indices,index])
	if d.visible:
		# Clean up the disposable fixture only; never count bypass as success.
		d._block_until=0;d._pick(index)
		await frames(2)
