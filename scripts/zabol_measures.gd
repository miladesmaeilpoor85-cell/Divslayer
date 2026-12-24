extends Node2D
## An actual shared-city scale. The parcel mass never appears until the
## player physically balances it using the three separate brass weights.
const PARCELS := {"A":Vector2(300,875),"B":Vector2(450,825),"C":Vector2(600,875)}
const LABELS := {"A":4,"B":6,"C":8}
const MASSES := {"A":4,"B":5,"C":8}
const WEIGHTS := {1:Vector2(320,970),3:Vector2(450,995),5:Vector2(580,970)}
const INSPECTOR := Vector2(450,1150)
const SCALE_APPROACH := Vector2(450,940)
const CRATE=preload("res://assets/art/MapObjects/g_crate.png")
var world: Node
var selected := ""
var weight_selected: Array[int]=[]
var _saved_state: Dictionary
var _readout: Label
var _display: Node2D

func setup(w: Node) -> void:
	world=w
	_saved_state=Game.state
	_display=$ScaleDisplay
	_readout=$Readout
	_readout.add_theme_font_override("font",UI.font_bold)
	_readout.add_theme_stylebox_override("normal",UI.box(Color(0.05,0.04,0.02,0.86),Color(0.78,0.62,0.32),1,5,4))
	_display.draw.connect(_draw_scale)
	Game.lang_changed.connect(refresh)
	Game.stats_changed.connect(refresh)
	refresh()

func hero_valid(hero: Node) -> bool:
	return is_instance_valid(hero) and not hero.dead and hero.world==world and str(Game.state.get("map",""))=="village" and Game.measures_available()

func active() -> bool:
	var hero:=get_tree().get_first_node_in_group("player")
	return hero_valid(hero) and hero.global_position.y>=720.0 and selected!="" and not Game.measures_record()["audited"]

func target() -> Dictionary:
	var record:=Game.measures_record()
	var feet:=SCALE_APPROACH
	if record["measured"].size()==3:
		feet=INSPECTOR
	elif selected!="" and record["measured"].has(selected):
		for id in ["A","B","C"]:
			if not record["measured"].has(id):
				feet=PARCELS[id]
				break
	return {"map":"village","pos":feet,"kind":"npc","guide_feet":feet,"measures_activity":true}

func weight_sum() -> int:
	var total:=0
	for weight in weight_selected:total+=weight
	return total

func balance_state() -> String:
	if selected=="":return "empty"
	var total:=weight_sum()
	if total==int(MASSES[selected]):return "balanced"
	return "lighter" if total<int(MASSES[selected]) else "heavier"

func parcel_name(id: String) -> String:
	return Game.t(id,{"A":"الف","B":"ب","C":"پ"}.get(id,id))

func choose_parcel(id: String,hero: Node) -> bool:
	if not hero_valid(hero) or not PARCELS.has(id) or hero.global_position.distance_to(PARCELS[id])>=52.0:
		return false
	selected=id
	weight_selected.clear()
	refresh()
	world.notice.emit(Game.t("Parcel %s: labelled %d. Use the brass weights until level." % [id,LABELS[id]],"بستهٔ %s: برچسب %s. وزنه‌ها را تنظیم کن تا ترازو متعادل شود." % [parcel_name(id),Game.num(LABELS[id])]),"info")
	return true

func toggle_weight(weight: int,hero: Node) -> bool:
	if not hero_valid(hero) or not WEIGHTS.has(weight) or hero.global_position.distance_to(WEIGHTS[weight])>=52.0:
		return false
	if selected=="":
		world.notice.emit(Game.t("Select a parcel first.","ابتدا یک بسته انتخاب کن."),"lock")
		return false
	if weight_selected.has(weight):
		weight_selected.erase(weight)
	else:
		weight_selected.append(weight)
	weight_selected.sort()
	if balance_state()=="balanced":
		var ok:=Game.measures_record_balance(self,hero,weight)
		world.notice.emit(Game.t("Balanced: parcel %s measures %d." % [selected,weight_sum()],"متعادل: وزن بستهٔ %s برابر %s است." % [parcel_name(selected),Game.num(weight_sum())]) if ok else Game.t("Balance reached, but the record could not be saved. Toggle again or reselect.","ترازو متعادل شد، اما ثبت نشد؛ وزنه را دوباره تغییر بده یا بسته را انتخاب کن."),"check" if ok else "lock")
		if ok:Sfx.play("quest",-6.0)
	else:
		world.notice.emit(Game.t("Weights: %d — too light." % weight_sum(),"وزنه‌ها: %s — سبک‌تر." % Game.num(weight_sum())) if balance_state()=="lighter" else Game.t("Weights: %d — too heavy." % weight_sum(),"وزنه‌ها: %s — سنگین‌تر." % Game.num(weight_sum())),"info")
	refresh()
	return true

func audit_done() -> void:
	selected=""
	weight_selected.clear()
	refresh()

func refresh() -> void:
	if not is_instance_valid(_readout):return
	var record:=Game.measures_record()
	if selected=="":
		_readout.text=Game.t("Audit complete" if record["audited"] else "Choose parcel", "ممیزی تکمیل شد" if record["audited"] else "بسته را انتخاب کن")
	else:
		var state_text:=Game.t("Level","متعادل") if balance_state()=="balanced" else (Game.t("Light","سبک") if balance_state()=="lighter" else Game.t("Heavy","سنگین"))
		_readout.text=Game.t("%s · %d · %s" % [selected,weight_sum(),state_text],"%s · %s · %s" % [parcel_name(selected),Game.num(weight_sum()),state_text])
	_readout.reset_size()
	_readout.position=Vector2(450-_readout.size.x*0.5,910)
	_display.queue_redraw()
	queue_redraw()

func _physics_process(_dt: float) -> void:
	if not is_same(_saved_state, Game.state):
		_saved_state=Game.state
		selected=""
		weight_selected.clear()
		refresh()
		Game.stats_changed.emit()

func layout_scale(blockers: Array[Rect2],safe: Rect2) -> Array[Rect2]:
	var obstacles:Array[Rect2]=[]
	var forbidden:=blockers.duplicate()
	# The actual readout and beam occupy a compact central physical station;
	# nearby questpoint labels are then fitted around their projected bounds.
	var beam:Rect2=_display.get_global_transform_with_canvas()*Rect2(-50,-22,100,54)
	if safe.intersects(beam):obstacles.append(beam)
	forbidden.append_array(obstacles)
	var preferred:=Vector2(450-_readout.size.x*0.5,910)
	var found:=false
	for delta:Vector2 in [Vector2.ZERO,Vector2(-24,0),Vector2(24,0),Vector2(0,18),Vector2(-40,16),Vector2(40,16)]:
		_readout.position=preferred+delta
		var r:Rect2=_readout.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,_readout.size)
		if not safe.encloses(r):continue
		var overlap:=false
		for b:Rect2 in forbidden:
			if b.intersects(r):
				overlap=true
				break
		if not overlap:
			found=true
			obstacles.append(r)
			break
	_readout.visible=found
	return obstacles

func beam_angle() -> float:
	return -0.20 if balance_state()=="lighter" else (0.20 if balance_state()=="heavier" else 0.0)

func _draw_scale() -> void:
	var ink:=Color8(233,186,100,250)
	var shade:=Color8(48,34,26,255)
	var line_color:=Color8(147,232,169,255) if balance_state()=="balanced" else ink
	var angle:=beam_angle()
	var left:=Vector2(-38,0).rotated(angle)
	var right:=Vector2(38,0).rotated(angle)
	_display.draw_rect(Rect2(-4,-2,8,28),shade)
	_display.draw_rect(Rect2(-2,-2,4,26),ink)
	_display.draw_line(Vector2(-16,26),Vector2(16,26),shade,6,true)
	_display.draw_line(left,right,shade,7,true)
	_display.draw_line(left,right,line_color,3,true)
	_display.draw_circle(Vector2.ZERO,6,shade)
	_display.draw_circle(Vector2.ZERO,3,line_color)
	for end:Vector2 in [left,right]:
		_display.draw_line(end,end+Vector2(-12,18),ink,1.8,true)
		_display.draw_line(end,end+Vector2(12,18),ink,1.8,true)
		_display.draw_line(end+Vector2(-13,18),end+Vector2(13,18),shade,5,true)
		_display.draw_line(end+Vector2(-13,17),end+Vector2(13,17),ink,2,true)
	if selected!="":
		# A sealed parcel never reveals its actual mass by artwork size.
		_display.draw_texture_rect(CRATE,Rect2(left+Vector2(-14,-7),Vector2(28,24)),false)
	var cursor:float=right.x-10
	for weight:int in weight_selected:
		var height:float=4.0+weight*1.1
		_display.draw_rect(Rect2(cursor,right.y+16-height,6,height),ink)
		_display.draw_rect(Rect2(cursor,right.y+16-height,6,height),shade,false,1)
		cursor+=7

func _draw() -> void:
	if not is_instance_valid(world):return
	var record:=Game.measures_record()
	var ink:=Color8(219,180,102,205)
	var green:=Color8(156,237,172,225)
	# Exact solid cabinet footprint from the map's authored collider.
	var cabinet:=Rect2(405,850,90,50)
	draw_rect(cabinet,Color8(71,44,31,255))
	draw_rect(cabinet.grow(-3),Color8(126,83,45,255))
	for x in [423,441,459,477]:
		draw_line(Vector2(x,854),Vector2(x,896),Color8(84,53,35),2)
	draw_rect(cabinet,Color8(203,156,76),false,2)
	draw_line(Vector2(408,895),Vector2(492,895),Color8(43,27,19),4)
	for id:String in PARCELS:
		var p:Vector2=PARCELS[id]
		var col:=green if record["measured"].has(id) else ink
		draw_arc(p,21,0,TAU,32,col,3 if selected==id else 1.5,true)
		if selected!=id:
			draw_texture_rect(CRATE,Rect2(p+Vector2(-14,-25),Vector2(28,24)),false)
		if record["measured"].has(id):
			draw_line(p+Vector2(-5,5),p+Vector2(0,10),col,2,true)
			draw_line(p+Vector2(0,10),p+Vector2(8,1),col,2,true)
	for weight:int in WEIGHTS:
		var p:Vector2=WEIGHTS[weight]
		if weight_selected.has(weight):
			draw_circle(p,19,Color8(168,222,143,40))
			draw_arc(p,19,0,TAU,32,green,3,true)
		else:
			draw_arc(p,19,0,TAU,32,ink,1.5,true)
			var h:float=8+weight*1.6
			draw_rect(Rect2(p+Vector2(-7,-h),Vector2(14,h)),ink)
			draw_rect(Rect2(p+Vector2(-7,-h),Vector2(14,h)),Color8(67,44,29),false,1)
