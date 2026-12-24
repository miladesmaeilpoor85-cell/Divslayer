extends Node2D
## A local optional ritual after the actual Toll settlement. No campaign objective or combat rewards.
const CONSOLE := Vector2(600,220)
const RING := Vector2(600,406)
const STANCE := Vector2(600,440)
const DISC := Vector2(730,420)
const BOLT_SOURCE := Vector2(730,260)
const COVER := Vector2(210,450)
const COLD := Rect2(400,555,108,50)
const WEST := Vector2(270,580)
const EAST := Vector2(950,550)
var world: Node
var phase := "idle"
var route := ""
var token := 0
var effigy: Node
var _lasso_origin := Vector2.ZERO
var _lasso_contact := false
var _cast := false
var _cold_started := false
var _cold_seen := false
var _last_feet := Vector2.ZERO
var _bolt_timer := 0.0
var _bolt_live := false
var _stones: Array[String] = []
var _saved_state: Dictionary

func setup(w: Node) -> void:
	world = w
	_saved_state = Game.state
	phase = "done" if Game.roadward_claimed() else "idle"
	z_index = -2
	_sync_floor()
	queue_redraw()

func available() -> bool:
	return Game.roadward_open() and is_instance_valid(world) and not world.rush

func hero_ok(hero: Node) -> bool:
	return available() and is_instance_valid(hero) and hero.world == world and not hero.dead

func _notice(en: String, fa: String, icon := "info") -> void:
	world.notice.emit(Game.t(en,fa),icon)

func _clear_attempt() -> void:
	token += 1
	_bolt_live = false
	_bolt_timer = 0.0
	if is_instance_valid(effigy) and not effigy.dead:
		effigy.dismiss_arena_summon()
	effigy = null
	_lasso_contact = false
	_cast = false
	_cold_started = false
	_cold_seen = false
	_stones.clear()
	route = ""

func reset_attempt() -> void:
	_clear_attempt()
	phase = "done" if Game.roadward_claimed() else "idle"
	_sync_floor()
	queue_redraw()
	Game.stats_changed.emit()

func begin(choice: int) -> bool:
	var hero := get_tree().get_first_node_in_group("player")
	if not hero_ok(hero) or phase in ["solved","done"] or hero.global_position.distance_to(CONSOLE) >= 52.0:
		return false
	reset_attempt()
	if choice == 2:
		return true
	if choice == 1:
		phase = "fallback"
		_notice("Ground both stones, then return to the console.","هر دو سنگ را استوار کن و به نشان بازگرد.")
	elif choice == 0:
		phase = "trial"
		route = Game.cls
		match route:
			"warrior":
				_spawn_effigy(Vector2(600,270),true)
				_notice("Stand at the lower mark. Pull the effigy into the ring with Lasso.","روی نشان پایین بایست؛ با کمند پیکر را به حلقه بکش.")
			"mage":
				_notice("Stand on the disc; cast Simorgh's Feather before the ritual bolt arrives.","روی دایره بایست؛ پیش از رسیدن پرتابه پر سیمرغ را به‌کار ببر.")
			"rogue":
				_spawn_effigy(Vector2(340,500),false)
				_notice("Sneak in the western grass, then hit the sentinel with Khadang Arrow.","در علف غرب پنهان شو و با تیر خدنگ به نگهبان بزن.")
			"paladin":
				_notice("On the west bank, cast Fire-walk and cross the entire frost strip east.","در کنارهٔ غربی گذر از آتش را به‌کار ببر و از تمام نوار یخ به شرق بگذر.")
			_:
				reset_attempt()
				return false
	else:
		return false
	_sync_floor()
	queue_redraw()
	Game.stats_changed.emit()
	return true

func _spawn_effigy(feet: Vector2, binding: bool) -> void:
	effigy = world.spawn_enemy("bandit",feet)
	effigy.roadward_effigy = true
	effigy.set_meta("roadward_token",token)
	effigy.parley = binding
	effigy.spd = 0.0

func mark_done() -> void:
	_clear_attempt()
	phase = "done"
	_sync_floor()
	queue_redraw()
	Game.stats_changed.emit()

func _solve() -> void:
	if phase not in ["trial","fallback"]:
		return
	_clear_attempt()
	phase = "solved"
	_sync_floor()
	queue_redraw()
	_notice("Road-ward secured. Return to the console to claim your reward.","نشان نگهبانی استوار شد؛ برای دریافت پاداش به نشان بازگرد.","check")
	Sfx.play("quest",-6.0)
	Game.stats_changed.emit()

func stone_available(id: String) -> bool:
	return phase=="fallback" and id in ["roadward_west","roadward_east"] and not _stones.has(id)

func ground_stone(id: String, hero: Node) -> bool:
	var feet := WEST if id=="roadward_west" else EAST
	if not hero_ok(hero) or not stone_available(id) or hero.global_position.distance_to(feet)>=52.0:
		return false
	_stones.append(id)
	if _stones.size()==2:
		_solve()
	else:
		_notice("One stone grounded. Find the other.","یک سنگ استوار شد؛ سنگ دیگر را پیدا کن.","check")
		queue_redraw()
		Game.stats_changed.emit()
	return true

func on_signature(hero: Node, id: String) -> void:
	if not hero_ok(hero) or phase!="trial":
		return
	if route=="paladin" and id=="fire" and hero.fire_t>0.0:
		_cast = true
		_cold_started = hero.body_rect().end.x <= COLD.position.x and absf(hero.global_position.y-590.0)<14.0
		_last_feet = hero.global_position
		_cold_seen = false
	elif route=="mage" and id=="ward" and hero.ward_t>0.0:
		_cast = true

func on_lasso_contact(hero: Node, target: Node) -> void:
	if phase=="trial" and route=="warrior" and hero_ok(hero) and target==effigy and is_instance_valid(target) and int(target.get_meta("roadward_token",-1))==token:
		_lasso_contact = hero.global_position.distance_to(STANCE)<35.0
		_lasso_origin = target.global_position

func arrow_context(hero: Node, hidden: bool) -> Dictionary:
	if phase=="trial" and route=="rogue" and hero_ok(hero) and hidden and world.in_grass(hero.global_position) and is_instance_valid(effigy) and not effigy.dead and not effigy.alert:
		return {"roadward_token":token,"roadward_hidden":true}
	return {}

func accepts_arrow(hero: Node, n: int) -> bool:
	return hero_ok(hero) and phase=="trial" and route=="rogue" and token==n

func on_arrow_hit(enemy: Node, shot: Dictionary) -> void:
	if phase=="trial" and route=="rogue" and enemy==effigy and int(shot.get("roadward_token",-1))==token and bool(shot.get("roadward_hidden",false)):
		_solve()

func accepts_ritual_bolt(hero: Node, n: int) -> bool:
	return hero_ok(hero) and bolt_valid(n)

func bolt_valid(n: int) -> bool:
	return available() and phase=="trial" and route=="mage" and token==n and _bolt_live

func on_ritual_bolt_hit(hero: Node, n: int, ward_before: float, hp_before: float) -> void:
	if not bolt_valid(n):
		return
	_bolt_live = false
	_bolt_timer = 0.0
	if hero_ok(hero) and _cast and hero.global_position.distance_to(DISC)<32.0 and ward_before>0.0 and hero.ward_t<=0.0 and is_equal_approx(Game.hp,hp_before):
		_solve()
	else:
		_notice("The bolt was not absorbed by the feather. Try again.","پرتابه با پر سیمرغ جذب نشد؛ دوباره تلاش کن.")
		queue_redraw()

func on_ritual_bolt_miss(n: int) -> void:
	if bolt_valid(n):
		_bolt_live = false
		_bolt_timer = 0.0

func hazard_hits(body: Rect2, _dt: float) -> Array:
	if phase=="trial" and route=="paladin" and COLD.intersects(body):
		return ["ice"]
	return []

func on_ice(body: Rect2) -> bool:
	return phase=="trial" and route=="paladin" and COLD.intersects(body)

func _physics_process(dt: float) -> void:
	if not is_same(_saved_state, Game.state):
		_saved_state = Game.state
		reset_attempt()
	if not available():
		if phase not in ["idle","done"]:
			reset_attempt()
		return
	if phase!="trial":
		return
	var hero := get_tree().get_first_node_in_group("player")
	if not hero_ok(hero):
		reset_attempt()
		return
	match route:
		"warrior":
			if is_instance_valid(effigy) and not effigy.dead:
				if _lasso_contact and effigy.est.has("stun") and effigy.global_position.distance_to(RING)<36.0 and effigy.global_position.distance_to(_lasso_origin)>60.0:
					_solve()
			else:
				reset_attempt()
		"rogue":
			if not is_instance_valid(effigy) or effigy.dead:
				reset_attempt()
				_notice("The sentinel must be hit by a hidden Khadang arrow. Try again at the console.","نگهبان تنها با تیر خدنگ از نهان استوار می‌شود؛ از نشان دوباره تلاش کن.")
		"mage":
			if _bolt_live:
				return
			if hero.global_position.distance_to(DISC)<28.0:
				_bolt_timer += dt
				if _bolt_timer>=1.0:
					_bolt_live = true
					_bolt_timer=0.0
					world.bossfx.roadward_bolt(BOLT_SOURCE,DISC,token)
			else:
				_bolt_timer=0.0
		"paladin":
			var body: Rect2=hero.body_rect()
			if hero.fire_t<=0.0 or hero.statuses.has("freeze"):
				_cast=false
				_cold_started=false
				_cold_seen=false
			if _cast and _cold_started and (absf(hero.global_position.y-590.0)>=20.0 or hero.global_position.distance_to(_last_feet)>45.0):
				_cold_started=false
			_last_feet=hero.global_position
			if _cast and _cold_started:
				if COLD.intersects(body):
					_cold_seen=true
				if body.position.x>=COLD.end.x and _cold_seen and hero.fire_t>0.0 and not hero.statuses.has("freeze"):
					_solve()
	queue_redraw()

func _sync_floor() -> void:
	var open := available()
	$ConsoleFloor.visible=open
	$WarriorFloor.visible=open and phase=="trial" and route=="warrior"
	$MageFloor.visible=open and phase=="trial" and route=="mage"
	$RogueFloor.visible=open and phase=="trial" and route=="rogue"
	$PaladinFloor.visible=open and phase=="trial" and route=="paladin"
	$StoneWestFloor.visible=open and phase=="fallback"
	$StoneEastFloor.visible=open and phase=="fallback"

func _draw() -> void:
	if not is_instance_valid(world) or not available():
		return
	var ink := Color8(223,186,107,225)
	var green := Color8(151,236,163,235)
	draw_arc(CONSOLE,24,0,TAU,48,green if phase in ["solved","done"] else ink,3,true)
	if phase in ["solved","done"]:
		draw_circle(CONSOLE,11,green)
		draw_line(CONSOLE+Vector2(-7,0),CONSOLE+Vector2(-1,6),Color8(25,65,41),3,true)
		draw_line(CONSOLE+Vector2(-1,6),CONSOLE+Vector2(7,-7),Color8(25,65,41),3,true)
	elif phase=="fallback":
		for row in [["roadward_west",WEST],["roadward_east",EAST]]:
			draw_arc(row[1],24,0,TAU,32,green if _stones.has(row[0]) else ink,3,true)
	elif phase=="trial":
		match route:
			"warrior":
				draw_circle(RING,36,Color8(196,166,90,35))
				draw_arc(RING,36,0,TAU,48,ink,3,true)
				draw_arc(STANCE,15,0,TAU,24,Color8(243,239,205,180),2,true)
			"mage":
				draw_circle(DISC,28,Color8(120,186,246,40))
				draw_arc(DISC,28,0,TAU,32,Color8(145,219,240),3,true)
				if not _bolt_live and _bolt_timer>0.0:
					draw_line(BOLT_SOURCE,DISC,Color8(249,194,88,150),2,true)
					draw_arc(BOLT_SOURCE,12,0,TAU*minf(1.0,_bolt_timer),24,ink,3,true)
			"rogue":
				draw_arc(COVER,16,0,TAU,32,green,2,true)
			"paladin":
				draw_rect(COLD,Color8(104,186,222,125))
				draw_rect(COLD,Color8(197,235,255,225),false,2)
				for x in range(406,505,14):
					draw_line(Vector2(x,557),Vector2(x+8,603),Color8(218,244,255,200),2,true)
