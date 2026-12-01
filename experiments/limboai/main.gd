extends Node2D
## Small visual smoke scene: a BTPlayer uses built-in LimboAI tasks to tick
## a method on the enemy agent. The GDExtension is loaded before its resources.

const LIMBOAI_EXTENSION := "res://addons/limboai/limboai.gdextension"
const CHASER_TREE := "res://ai/player_chaser.tres"
const ENEMY_SCRIPT := "res://ai/approach_player.gd"

var player: Node2D
var enemy: Node2D
var result_label: Label
var initial_distance: float = 0.0
var elapsed: float = 0.0
var pass_reported: bool = false
var fail_reported: bool = false

func _ready() -> void:
	var extension_status: int = GDExtensionManager.load_extension(LIMBOAI_EXTENSION)
	if extension_status not in [0, 2]: # LOAD_STATUS_OK or LOAD_STATUS_ALREADY_LOADED
		push_error("LimboAI GDExtension failed to load; status=%s" % extension_status)
		return
	for native_class in ["BehaviorTree", "BTPlayer", "BTCallMethod", "BTRepeat"]:
		if not ClassDB.class_exists(native_class):
			push_error("LimboAI native class was not registered: " + native_class)
			return
	print("LIMBOAI_EXTENSION_READY loaded=", GDExtensionManager.is_extension_loaded(LIMBOAI_EXTENSION))

	player = Node2D.new()
	player.name = "Player"
	player.position = Vector2(710, 275)
	player.add_to_group("player")
	add_child(player)

	enemy = Node2D.new()
	enemy.name = "LimboAIEnemy"
	enemy.position = Vector2(150, 275)
	enemy.set_script(load(ENEMY_SCRIPT) as Script)
	add_child(enemy)
	initial_distance = enemy.global_position.distance_to(player.global_position)

	# Load this only after extension registration. The tree uses built-in
	# BTRepeat + BTCallMethod nodes, avoiding late-bound custom BTAction scripts.
	var tree: Resource = ResourceLoader.load(CHASER_TREE)
	if tree == null:
		push_error("LimboAI BehaviorTree resource failed to load")
		return

	var bt_instance: Object = ClassDB.instantiate("BTPlayer")
	if not (bt_instance is Node):
		push_error("ClassDB could not instantiate LimboAI BTPlayer")
		return
	var bt_player: Node = bt_instance as Node
	bt_player.name = "BTPlayer"
	bt_player.call("set_scene_root_hint", enemy)
	bt_player.set("behavior_tree", tree)
	enemy.add_child(bt_player)

	var ui := CanvasLayer.new()
	add_child(ui)
	result_label = Label.new()
	result_label.position = Vector2(22, 18)
	result_label.add_theme_font_size_override("font_size", 22)
	result_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.66))
	result_label.text = "LimboAI 1.8.1 — BTPlayer starting"
	ui.add_child(result_label)

	print("LIMBOAI_SMOKE_STARTED initial_distance=", initial_distance)

func _process(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(enemy):
		return
	elapsed += delta
	var distance: float = enemy.global_position.distance_to(player.global_position)
	if result_label:
		result_label.text = "LimboAI 1.8.1  |  BTPlayer: ACTIVE\nEnemy to Player: %d px  |  elapsed: %.1f s" % [roundi(distance), elapsed]
	queue_redraw()

	if distance <= 104.0 and not pass_reported:
		pass_reported = true
		print("LIMBOAI_SMOKE_PASS distance=", distance, " elapsed=", elapsed)
	if elapsed >= 8.0 and not pass_reported and not fail_reported:
		fail_reported = true
		push_error("LIMBOAI_SMOKE_FAIL initial=%s final=%s" % [initial_distance, distance])

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(960, 540)), Color("#101923"))
	for x in range(0, 960, 48):
		draw_line(Vector2(x, 0), Vector2(x, 540), Color(0.17, 0.22, 0.26, 0.45), 1.0)
	for y in range(0, 540, 48):
		draw_line(Vector2(0, y), Vector2(960, y), Color(0.17, 0.22, 0.26, 0.45), 1.0)
	if is_instance_valid(player):
		draw_circle(player.position, 26.0, Color("#56b8d8"))
		draw_arc(player.position, 34.0, 0.0, TAU, 48, Color("#b8e9f4"), 3.0)
	if is_instance_valid(enemy):
		draw_circle(enemy.position, 25.0, Color("#d88b50"))
		draw_arc(enemy.position, 33.0, 0.0, TAU, 48, Color("#f6c28f"), 3.0)
		draw_line(enemy.position, player.position, Color(0.84, 0.64, 0.31, 0.55), 2.0)
