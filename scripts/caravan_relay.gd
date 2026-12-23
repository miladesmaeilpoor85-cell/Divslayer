extends Node2D
## Optional physical relay. Stable intent/reward live in Game state; the
## carrying attempt belongs to this map instance (no timed fail or damage).
const CARGO_RADIUS := 28.0
const WEIGH_RADIUS := 35.0
const CARGO_SCENE := "res://scenes/stages/visuals/caravan_relay_visual.tscn"
const PAD_SCENE := "res://scenes/stages/visuals/caravan_relay_pad.tscn"
var world: Node
var phase := ""
var cargo: Node2D
var west_pad: Node2D
var east_pad: Node2D
var weigh_pad: Node2D
var _save_state: Dictionary
var _delivery_blocked := false
var _wrong_pad_seen := false

func setup(w: Node) -> void:
	world = w
	var packed_cargo := load(CARGO_SCENE) as PackedScene
	var packed_pad := load(PAD_SCENE) as PackedScene
	cargo = packed_cargo.instantiate()
	world.ysort.add_child(cargo)
	west_pad = packed_pad.instantiate()
	east_pad = packed_pad.instantiate()
	weigh_pad = packed_pad.instantiate()
	for pad: Node2D in [west_pad, east_pad, weigh_pad]:
		world.add_child(pad)
	west_pad.position = $WestCargo.position
	east_pad.position = $EastCargo.position
	weigh_pad.position = $WeighingPad.position
	_sync_saved()

func source_feet() -> Vector2:
	return $WestCargo.position if Game.caravan_choice() == "provisions" else $EastCargo.position

func destination_feet() -> Vector2:
	return $EastCargo.position if Game.caravan_choice() == "provisions" else $WestCargo.position

func weigh_feet() -> Vector2:
	return $WeighingPad.position

func _sync_saved() -> void:
	_save_state = Game.state
	phase = Game.caravan_relay_state()
	_delivery_blocked = false
	_wrong_pad_seen = false
	_sync_visuals()

func reset_relay() -> void:
	if Game.caravan_relay_state() != "ready": return
	_sync_saved()
	Game.stats_changed.emit()

func _sync_visuals() -> void:
	var source := west_pad if Game.caravan_choice() == "provisions" else east_pad
	var destination := east_pad if Game.caravan_choice() == "provisions" else west_pad
	cargo.set_variant(Game.caravan_choice())
	for pad: Node2D in [west_pad, east_pad, weigh_pad]:
		pad.visible = phase != ""
		pad.set_variant(Game.caravan_choice())
		pad.set_mode("inactive")
	cargo.visible = phase != ""
	match phase:
		"ready":
			cargo.position = source_feet()
			cargo.set_mode("source")
			source.set_mode("source")
		"carrying":
			cargo.set_mode("carried")
			weigh_pad.set_mode("weigh")
		"weighed":
			cargo.set_mode("carried")
			destination.set_mode("destination")
		"done":
			cargo.position = destination_feet()
			cargo.set_mode("delivered")
			destination.set_mode("delivered")
			source.hide()
			weigh_pad.hide()

func _announce(en: String, fa: String, icon := "check") -> void:
	world.notice.emit(Game.t(en, fa), icon)

func _advance(next: String) -> void:
	phase = next
	_sync_visuals()
	Game.stats_changed.emit()

func _physics_process(_dt: float) -> void:
	if not is_instance_valid(world) or world.is_queued_for_deletion() or not is_instance_valid(cargo):
		return
	var stable: String = Game.caravan_relay_state()
	if not is_same(_save_state, Game.state) or (stable != "ready" and phase != stable) or (stable == "ready" and phase not in ["ready", "carrying", "weighed"]):
		_sync_saved()
	if phase in ["", "done"]: return
	var hero := get_tree().get_first_node_in_group("player")
	if not is_instance_valid(hero) or hero.dead or hero.world != world:
		return
	var feet: Vector2 = hero.global_position
	if phase in ["carrying", "weighed"]:
		cargo.global_position = feet + Vector2(0, 0.5)
	var at_destination := feet.distance_to(destination_feet()) < CARGO_RADIUS
	if not at_destination:
		_wrong_pad_seen = false
		_delivery_blocked = false
	match phase:
		"ready":
			if feet.distance_to(source_feet()) < CARGO_RADIUS:
				_advance("carrying")
				_announce("Cargo picked up. Carry it to the weighing pad.", "بار را برداشتی؛ به جایگاه توزین ببر.")
		"carrying":
			if feet.distance_to(weigh_feet()) < WEIGH_RADIUS:
				_advance("weighed")
				_announce("Cargo weighed. Carry it to the marked destination.", "بار توزین شد؛ آن را به مقصد نشانه‌گذاری‌شده ببر.")
			elif at_destination and not _wrong_pad_seen:
				_wrong_pad_seen = true
				_announce("Weigh the cargo first.", "ابتدا بار را توزین کن.", "lock")
		"weighed":
			if at_destination and not _delivery_blocked:
				if Game.claim_caravan_relay(self):
					_advance("done")
					_announce("Cargo delivered! +5 gold", "بار رسید! ۵ سکهٔ زر +")
				else:
					_delivery_blocked = true
					_announce("Could not save delivery. Step off and try again.", "تحویل ثبت نشد؛ از جایگاه دور شو و دوباره بیا.", "lock")
