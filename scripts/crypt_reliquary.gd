extends Node2D
## Restore the existing northwest closet pieces as a playable, optional chamber.
## The authored scene owns actual wall bodies and art. Game owns the checkpoint.
const CAPS := [Rect2(80,0,40,34),Rect2(80,86,40,34),Rect2(0,80,40,40)]
const EAST := Rect2(80,34,40,52)
const SOUTH := Rect2(40,80,40,40)
const LATCH := Vector2(150,76)
const CACHE := Vector2(60,76)
const SAFE := Vector2(150,155)
const GUARD := Vector2(290,170)
var world: Node
var guardian: Node
var opened := false
var claimed := false
var _initialized := false
var _saved_state: Dictionary

func setup(w: Node) -> void:
	world = w
	_saved_state = Game.state
	for r: Rect2 in CAPS:
		world.wall_rects.append(r)
	world.stats["walls"]+=CAPS.size()
	_sync()
	_initialized=true

func spawn_guardian() -> void:
	if claimed or Game.reliquary_state()["guardian_defeated"] or is_instance_valid(guardian):
		return
	guardian=world.spawn_enemy("skeleton",GUARD)
	guardian.reliquary_guardian=true
	guardian.normal_defeat_completed.connect(_guard_defeated.bind(guardian),CONNECT_ONE_SHOT)

func _guard_defeated(foe: Node) -> void:
	if foe!=guardian or not is_instance_valid(foe) or not foe.dead:
		return
	# Unlike an ordinary enemy, this additional guardian has no farmable drop.
	# Its actual defeat is durable even before the artifact is discovered.
	if not Game.reliquary_checkpoint("guardian"):
		# The actual defeat stays true for this live save session. Later normal
		# checkpoint can persist it; no loot or currency has been issued.
		var pending:=Game.reliquary_state()
		pending["guardian_defeated"]=true
		Game.state["crypt_reliquary"]=pending
		world.notice.emit(Game.t("Guardian defeated; save deferred.","نگهبان شکست خورد؛ ذخیره به تعویق افتاد."),"info")
	guardian=null

func _sync() -> void:
	var record:=Game.reliquary_state()
	opened=bool(record["open"])
	claimed=bool(record["claimed"])
	for pair in [[$EastPanel,EAST],[$SouthPanel,SOUTH]]:
		var body: StaticBody2D=pair[0]
		var r: Rect2=pair[1]
		var registered: bool=world.wall_rects.has(r)
		if opened and registered:
			world.wall_rects.erase(r)
			world.stats["walls"]-=1
		elif not opened and not registered:
			world.wall_rects.append(r)
			world.stats["walls"]+=1
		# The body and visual panel share the exact authored rectangle.
		var shape: CollisionShape2D=body.get_node("CollisionShape2D")
		if _initialized:
			shape.set_deferred("disabled",opened)
		else:
			shape.disabled=opened
		body.get_node("PanelArt").visible=not opened
	$EastSill.visible=opened
	$SouthSill.visible=opened
	$EastPlaque.visible=not opened
	$SouthPlaque.visible=not opened
	$ChestClosed.visible=not claimed
	$ChestEmpty.visible=claimed

func hero_ok(hero: Node) -> bool:
	return Game.reliquary_open_available() and is_instance_valid(hero) and not hero.dead and hero.world==world and str(Game.state.get("map",""))=="dungeon"

func strike(hero: Node, impact: Rect2, direction: Vector2, heavy: bool) -> bool:
	# The native forward attack footprint is passed before target-assist merging.
	# A real north-facing charged impact from the southern face is required.
	if not hero_ok(hero) or opened or not heavy or direction.y > -0.5 or hero.global_position.y<120.0 or not impact.intersects(SOUTH):
		return false
	if hero.global_position.x<20.0 or hero.global_position.x>100.0:
		return false
	return _open_panels(hero)

func _open_panels(hero: Node) -> bool:
	if not hero_ok(hero) or opened:
		return false
	if not Game.reliquary_checkpoint("open"):
		world.notice.emit(Game.t("The seal could not be saved. Try again.","گشودن مهر ثبت نشد؛ دوباره تلاش کن."),"lock")
		return false
	_sync()
	world.burst(SOUTH.get_center(),Color8(195,174,126),12,95.0)
	Sfx.play("trap",-5.0)
	world.notice.emit(Game.t("Reliquary opened. Both passages are clear.","گنج‌خانه باز شد؛ هر دو گذرگاه آزادند."),"check")
	Game.stats_changed.emit()
	return true

func talk_latch(hero: Node) -> bool:
	if not hero_ok(hero) or hero.global_position.distance_to(LATCH)>=52.0 or opened:
		return false
	return _open_panels(hero)

func claim_cache(hero: Node) -> bool:
	if not hero_ok(hero) or not opened or claimed or hero.global_position.distance_to(CACHE)>=34.0:
		return false
	# Do not reach through the corner from outside the room.
	if not Rect2(0,0,80,80).encloses(hero.body_rect()):
		return false
	if not Game.reliquary_checkpoint("claim"):
		world.notice.emit(Game.t("The reward could not be saved. Try again.","پاداش ثبت نشد؛ دوباره تلاش کن."),"lock")
		return false
	_sync()
	world.notice.emit(Game.t("Reliquary recovered. +20 gold.","گنج‌خانه بازیابی شد؛ ۲۰ سکهٔ زر."),"check")
	Sfx.play("quest",-6.0)
	Game.stats_changed.emit()
	return true

func recover_feet(feet: Vector2, sz: Vector2) -> Vector2:
	var body:=Rect2(feet-Vector2(sz.x*0.5,sz.y),sz)
	for cap: Rect2 in CAPS:
		if body.intersects(cap):
			return SAFE
	if not opened and (body.intersects(EAST) or body.intersects(SOUTH) or body.intersects(Rect2(0,0,80,80))):
		return SAFE
	return feet

func _physics_process(_dt: float) -> void:
	if not is_same(_saved_state, Game.state):
		_saved_state=Game.state
		_sync()
		var hero:=get_tree().get_first_node_in_group("player")
		if is_instance_valid(hero) and hero.world==world:
			var feet:=recover_feet(hero.global_position,hero.body_rect().size)
			if feet!=hero.global_position:
				hero.global_position=feet
		if Game.reliquary_state()["guardian_defeated"] or claimed:
			if is_instance_valid(guardian) and not guardian.dead:
				guardian.dismiss_arena_summon()
			guardian=null
		Game.stats_changed.emit()
