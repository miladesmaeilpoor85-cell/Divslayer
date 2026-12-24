extends Node2D
## Story ridge closes while the actual local King is engaged. A prepared
## spring permits one native armour vent per live encounter, not a reward.
const GATES: Array[Rect2]=[Rect2(1150,160,30,260),Rect2(1150,720,30,130)]
const VALVE:=Vector2(820,190)
var world: Node
var gates: Array[StaticBody2D]=[]
var closed:=false
var used:=false
var king:Node

func setup(w:Node)->void:
	world=w
	z_index=2
	for r in GATES:
		var body:=StaticBody2D.new()
		body.collision_layer=0
		body.collision_mask=0
		var cs:=CollisionShape2D.new()
		var shape:=RectangleShape2D.new()
		shape.size=r.size
		cs.shape=shape
		cs.position=r.get_center()
		body.add_child(cs)
		add_child(body)
		gates.append(body)
	world.boss_engaged.connect(_engaged)
	world.boss_victory.connect(_victory)

func _engaged(b:Node)->void:
	if b.type=="boss2" and b.world==world:
		king=b
		_set_closed(true)

func _victory(b:Node)->void:
	if b==king:
		_set_closed(false)

func _set_closed(value:bool)->void:
	if closed==value:return
	closed=value
	for i in GATES.size():
		if value:
			world.wall_rects.append(GATES[i])
		else:
			world.wall_rects.erase(GATES[i])
		gates[i].set_deferred("collision_layer",1 if value else 0)
	queue_redraw()

func _draw()->void:
	if not closed:return
	for r in GATES:
		draw_rect(r,Color(0.13,0.10,0.09,0.96))
		draw_rect(r,Color(0.72,0.46,0.25),false,3)
		for y in range(int(r.position.y)+8,int(r.end.y),16):
			draw_line(Vector2(r.position.x,float(y)),Vector2(r.end.x,float(y)),Color(0.61,0.38,0.21),4)

func release_water(hero:Node)->Dictionary:
	var result:Dictionary={"advanced":false}
	if used:
		result["text"]=Game.t("Water spent for this fight.","آب این نبرد مصرف شده است.")
	elif not Game.peaks_quench_charged() or not is_instance_valid(hero) or hero.dead or hero.world!=world or hero.global_position.distance_to(VALVE)>=52.0:
		result["text"]=Game.t("Open the cold spring first.","ابتدا چشمهٔ سرد را بگشا.")
	elif not is_instance_valid(king) or king.dead or not king.engaged or king.global_position.distance_to(VALVE)>140.0:
		result["text"]=Game.t("Draw the King nearer to the valve.","شاه را به شیر نزدیک‌تر کن.")
	elif not king.release_cold_water():
		result["text"]=Game.t("His armour is already cool. Wait.","زره او هم‌اکنون سرد است؛ صبر کن.")
	else:
		used=true
		world.burst(king.center(),Color(0.63,0.85,1.0),24,120.0)
		result["advanced"]=true
		result["text"]=Game.t("Cold water! Strike while his armour is open.","آب سرد! تا زره‌اش باز است ضربه بزن.")
	return result
