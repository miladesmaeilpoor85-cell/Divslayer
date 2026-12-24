extends Node
## Own the complete title-screen lifetime independently of the active game world.
## The village backdrop is decorative; it must never move a gameplay hero.

signal start_game(cls: String, continue_save: bool)

@onready var backdrop: Node2D = $Backdrop
@onready var menu: Control = $MenuLayer/Menu
@onready var camera: Camera2D = $Backdrop/MenuCamera
var _launching := false

func _ready() -> void:
	backdrop.build("village")
	# Titles and gameplay may share one physics frame during a transition.
	for body: StaticBody2D in backdrop.find_children("*", "StaticBody2D", true, false):
		body.collision_layer = 0
	backdrop.lighting.forced_phase = 3
	backdrop.atmos.calm = true
	backdrop.atmos.set_weather("")
	Music.set_boss(false)
	Music.ambience("wind", false)
	Music.play_region("title")
	camera.limit_right = int(backdrop.size.x)
	camera.limit_bottom = int(backdrop.size.y)
	camera.make_current()
	var tw := camera.create_tween().set_loops()
	tw.tween_property(camera, "position", Vector2(620, 380), 18.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(camera, "position", Vector2(300, 330), 18.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	menu.start_game.connect(_request_start)

func _request_start(cls: String, continue_save: bool) -> void:
	if _launching:
		return
	_launching = true
	start_game.emit(cls, continue_save)

func deactivate() -> void:
	# Leave no visible or interactive title while the root is being freed.
	_launching = true
	process_mode = Node.PROCESS_MODE_DISABLED
	if is_instance_valid(menu):
		menu.hide()
	if is_instance_valid(camera):
		camera.enabled = false
	if is_instance_valid(backdrop):
		backdrop.exits_armed = false
