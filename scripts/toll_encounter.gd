extends Node
## One actual Thornwood Toll encounter. Existing Game.toll() remains the only persistent record.
const Toll = preload("res://scripts/toll.gd")
const Fx = preload("res://scripts/fx/fx.gd")
const PICKUPS := {
	"strongbox": preload("res://scenes/stages/thornwood_toll/strongbox.tscn"),
	"ledger": preload("res://scenes/stages/thornwood_toll/ledger.tscn"),
}
@export var parley_radius := 190.0
var world: Node
var camp_noticed := false
var parleying := false
var truce := false

func setup(w: Node) -> void:
	world = w
	for it in world._arr(world.data.get("items")):
		var kind := str(it.get("type", ""))
		if kind == "strongbox" and Game.toll_st() != "active":
			continue
		if kind == "ledger" and bool(Game.toll().get("ledger", false)):
			continue
		_spawn_pickup(kind, it)
	# A committed fight survives leaving and re-entering the camp; restore hostility, not another parley.
	var how := str(Game.toll().get("how", ""))
	var fight_started := bool(Game.toll().get("fight_started", false))
	if fight_started:
		camp_noticed = true
		raise_alarm()
	elif Game.toll_st() in ["active", "box"] and bool(Game.toll().get("truce", false)):
		# The paid-for safe passage still holds while carrying the box.
		_set_truce(true)
	if how == "dragon" or how == "fight" or Game.is_defeated("captain") or Game.toll_st() == "done":
		scatter(false)
	if Game.toll_st() == "done":
		world.tip("camp_abandoned", Toll.line("abandoned"), Toll.line("abandoned"))
	elif Game.toll_st() == "active":
		world.tip("camp_danger", Toll.line("low_level"), Toll.line("low_level"))


func _spawn_pickup(kind: String, it: Dictionary) -> void:
	if not PICKUPS.has(kind):
		push_error("Unknown Thornwood Toll pickup: " + kind)
		return
	var node := (PICKUPS[kind] as PackedScene).instantiate() as Node2D
	var expected := Vector2(float(it["x"]) + float(it.get("w", 24)) * 0.5, float(it["y"]) + float(it.get("h", 20)))
	if node.position != expected or str(node.get_meta("id", "")) != kind:
		push_error("Thornwood Toll pickup scene/data mismatch: " + kind)
		node.free()
		return
	node.add_to_group("npcs")
	Fx.shadow_for(node, 26, 14, 0.3)
	var nm: String = Game.t("Sindokht's strongbox", "صندوقچهٔ سیندخت") if kind == "strongbox" else Toll.line("ledger_title")
	node.set_meta("name_en", nm)
	var th := node.get_node("TalkHint") as Node2D
	th.draw.connect(world._draw_talk_hint.bind(th))
	world._talk_hints.append(th)
	world.ysort.add_child(node)
	world.stats["npcs"] += 1


func noticed() -> void:
	camp_noticed = true
	if Game.toll_st() == "active" and not truce and not parleying and not bool(Game.toll().get("fight_started", false)) and world.varga() != null and str(Game.toll().get("how", "")) == "":
		_start_parley()


func _set_truce(on: bool) -> void:
	truce = on
	for e in world.camp_foes():
		e.parley = on

func tick() -> void:
	if parleying or truce or bool(Game.toll().get("fight_started", false)) or Game.toll_st() != "active" or str(Game.toll().get("how", "")) != "":
		return
	var v = world.varga()
	var p = get_tree().get_first_node_in_group("player")
	if v != null and p != null and p.world == world and not p.dead and v.global_position.distance_to(p.global_position) < parley_radius:
		camp_noticed = true
		_start_parley()

func _start_parley() -> void:
	parleying = true
	_set_truce(true)
	world.parley_started.emit()

## the player picked an answer: the main scene applies it and calls this to settle the camp
func parley_done(how: String) -> void:
	parleying = false
	if how == "fight":
		_set_truce(false)
		for e in world.camp_foes():
			e.alert = true
			e.rally = true
	elif how == "dragon":
		scatter(true)
	else:
		Game.toll()["truce"] = true     # the deal holds
		_set_truce(true)

func truce_broken() -> void:
	if not truce:
		return
	truce = false
	Game.toll()["truce"] = false
	var st := Game.toll_st()
	if st == "active":
		Game.toll()["how"] = ""
	if st in ["active", "box"]:
		# Persist violence, but keep the resolved strongbox method after pickup.
		Game.toll()["fight_started"] = true
		Game.save_game()
	for e in world.camp_foes():
		e.parley = false
		e.alert = true
		e.rally = true
	world.float_text(get_tree().get_first_node_in_group("player").global_position + Vector2(0, -60), Toll.line("thief"), Color(1, 0.55, 0.45))

## the hero lifted the box in plain sight (not a deal, not a ghost): the whole camp turns on him
func raise_alarm() -> void:
	_set_truce(false)
	for e in world.camp_foes():
		e.alert = true
		e.rally = true

## the camp empties: the bandits run off and fade away
func scatter(animated := true) -> void:
	_set_truce(false)
	for e in world.camp_foes():
		e.parley = false
		e.dead = true
		e.remove_from_group("enemies")
		var tw: Tween = e.create_tween()
		tw.tween_property(e, "modulate:a", 0.0, 0.8 if animated else 0.01)
		tw.tween_callback(e.queue_free)
	if animated:
		world.float_text(get_tree().get_first_node_in_group("player").global_position + Vector2(0, -60), Toll.line("run"), Color(1, 0.9, 0.6))
