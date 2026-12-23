extends Node2D
const Egg=preload("res://scripts/shadowfen_brood_egg.gd")
const BRIDGE:=Rect2(420,1090,100,340)
const GATES:Array[Rect2]=[Rect2(370,1000,95,26),Rect2(995,1000,160,26)]
const CENTRES:Dictionary={"west":Vector2(340,1530),"east":Vector2(850,1570)}
const EGGS:Dictionary={"west":[Vector2(305,1490),Vector2(375,1490)],"east":[Vector2(815,1530),Vector2(885,1530)]}
var world:Node
var egg_nodes:Dictionary={}
var child_nodes:Dictionary={}
var resolved:Dictionary={}
var activated:Dictionary={}
var bridge_body:StaticBody2D
var gate_bodies:Array[StaticBody2D]=[]
var bridge_open:=false
var closed:=false
var gate_art:Node2D
var sorceress:Node

func setup(w:Node)->void:
	world=w
	z_index=-7
	bridge_body=_body(BRIDGE)
	world.wall_rects.append(BRIDGE)
	bridge_body.collision_layer=1
	for r in GATES:gate_bodies.append(_body(r))
	gate_art=Node2D.new()
	gate_art.z_index=9
	gate_art.draw.connect(_draw_gates)
	add_child(gate_art)
	world.boss_engaged.connect(_engaged)
	world.boss_victory.connect(_victory)
	sync_record()
	var rec:=Game.shadowfen_brood_record()
	if Game.shadowfen_brood_open() and not rec["restored"]:
		for s:String in CENTRES:
			if not rec[s]:_make_site(s)

func _body(r:Rect2)->StaticBody2D:
	var b:=StaticBody2D.new()
	b.collision_layer=0
	b.collision_mask=0
	var c:=CollisionShape2D.new()
	var shape:=RectangleShape2D.new()
	shape.size=r.size
	c.shape=shape
	c.position=r.get_center()
	b.add_child(c)
	add_child(b)
	return b

func sync_record()->void:
	var opened:bool=Game.shadowfen_brood_record()["restored"]
	if opened==bridge_open:return
	bridge_open=opened
	if bridge_open:world.wall_rects.erase(BRIDGE)
	else:world.wall_rects.append(BRIDGE)
	bridge_body.set_deferred("collision_layer",0 if bridge_open else 1)
	queue_redraw()

func _make_site(site:String)->void:
	activated[site]=false
	egg_nodes[site]=[]
	child_nodes[site]=[null,null]
	resolved[site]=[false,false]
	for i in 2:
		var e:=Egg.new()
		e.nursery=self
		e.site=site
		e.slot=i
		e.shadowfen_brood_foe=true
		e.setup("bogegg",world.key,EGGS[site][i],world)
		world.ysort.add_child(e)
		e.remove_from_group("arena")
		e.configure({"hp":maxf(28.0,Game.atk()*2.4),"hatch":7.0,"col":Color8(168,192,112)})
		egg_nodes[site].append(e)

func activate_site(site:String)->void:
	if closed or bool(activated.get(site,true)):return
	activated[site]=true
	for e in egg_nodes[site]:
		if is_instance_valid(e) and not e.dead:e.active=true

func _physics_process(_dt:float)->void:
	var p:=get_tree().get_first_node_in_group("player")
	if not is_instance_valid(p) or p.dead or p.world!=world or closed:return
	for site:String in egg_nodes:
		if not activated[site] and p.global_position.distance_to(CENTRES[site])<=170.0:
			activate_site(site)

func egg_destroyed(site:String,slot:int,egg:Node)->void:
	if not egg_nodes.has(site) or egg_nodes[site][slot]!=egg or resolved[site][slot]:return
	resolved[site][slot]=true
	_site_finished(site)

func hatch_child(site:String,slot:int,egg:Node)->void:
	if not egg_nodes.has(site) or egg_nodes[site][slot]!=egg or resolved[site][slot] or is_instance_valid(child_nodes[site][slot]):return
	var child:Node=world.spawn_enemy("mosquito" if slot==0 else "toad",egg.global_position)
	child.shadowfen_brood_foe=true
	child_nodes[site][slot]=child
	child.normal_defeat_completed.connect(_child_defeated.bind(site,slot,child))

func _child_defeated(site:String,slot:int,child:Node)->void:
	if not child_nodes.has(site) or child_nodes[site][slot]!=child or not child.dead:return
	resolved[site][slot]=true
	_site_finished(site)

func site_cleared(site:String)->bool:
	return bool(Game.shadowfen_brood_record().get(site,false)) or (resolved.has(site) and resolved[site][0] and resolved[site][1])

func _site_finished(site:String)->void:
	if site_cleared(site):
		world.notice.emit(Game.t("Nest clear. Inspect the offering.","آشیانه پاک شد؛ نذر را بررسی کن."),"check")

func _engaged(b:Node)->void:
	if b.type=="matriarch" and b.world==world:
		sorceress=b
		_set_closed(true)

func _victory(b:Node)->void:
	if b==sorceress:_set_closed(false)

func _set_closed(value:bool)->void:
	if closed==value:return
	closed=value
	for i in GATES.size():
		if value:world.wall_rects.append(GATES[i])
		else:world.wall_rects.erase(GATES[i])
		gate_bodies[i].set_deferred("collision_layer",1 if value else 0)
	gate_art.queue_redraw()

func _draw_gates()->void:
	if not closed:return
	for r in GATES:
		gate_art.draw_rect(r,Color(0.13,0.22,0.15,0.97))
		for x in range(int(r.position.x)+4,int(r.end.x),12):
			gate_art.draw_line(Vector2(x,r.position.y),Vector2(x,r.end.y),Color(0.47,0.64,0.37),5)

func _draw()->void:
	if not bridge_open:return
	draw_rect(BRIDGE,Color(0.32,0.22,0.13))
	for y in range(int(BRIDGE.position.y),int(BRIDGE.end.y),14):
		draw_rect(Rect2(BRIDGE.position.x+3,y+1,BRIDGE.size.x-6,12),Color(0.57,0.40,0.22).darkened(0.03*float(y%5)))
		draw_line(Vector2(BRIDGE.position.x+8,y+7),Vector2(BRIDGE.end.x-8,y+7),Color(0.42,0.28,0.16),1)
