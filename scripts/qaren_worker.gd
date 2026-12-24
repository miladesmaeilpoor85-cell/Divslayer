extends CharacterBody2D
## Noncombat civilian: the actual body collides with authored terrain only.
const Fx = preload("res://scripts/fx/fx.gd")
var direction := "down"

func setup(w: Node) -> void:
	Fx.shadow_for(self,26,34,0.3)
	var th := $TalkHint as Node2D
	th.draw.connect(w._draw_talk_hint.bind(th))
	w._talk_hints.append(th)
	$NewsMarker.draw.connect(w._draw_marker.bind($NewsMarker))
	var label:Label=$WorkerName
	label.add_theme_font_override("font",UI.font_bold)
	label.add_theme_stylebox_override("normal",UI.box(Color(0.06,0.04,0.03,0.55),Color(UI.GOLD,0.35),1,7,6))
	Game.lang_changed.connect(_relabel)
	_relabel()
	label.visible=false
	animate(Vector2.ZERO)

func _relabel() -> void:
	var label:Label=$WorkerName
	label.text=Game.t("Worker","کارگر")
	label.reset_size()
	label.position=Vector2(-label.size.x*0.5,-66.0)

func body_rect() -> Rect2:
	return Rect2(global_position-Vector2(13,34),Vector2(26,34))

func animate(motion: Vector2) -> void:
	var moving:=motion.length()>0.5
	var sprite: AnimatedSprite2D=$CharacterSprite
	if moving:
		if absf(motion.x)>absf(motion.y):
			direction="side"
			sprite.flip_h=motion.x<0.0
		else:
			direction="up" if motion.y<0.0 else "down"
			sprite.flip_h=false
	var clip:=("walk_" if moving else "idle_")+direction
	if sprite.animation!=clip or not sprite.is_playing():
		sprite.play(clip)

func walk_step(target: Vector2,dt: float) -> void:
	var to:=target-global_position
	velocity=to.normalized()*minf(72.0,to.length()/maxf(dt,0.0001))
	move_and_slide()
	animate(get_real_velocity())

func wait_here() -> void:
	velocity=Vector2.ZERO
	animate(Vector2.ZERO)

func show_mode(mode: String) -> void:
	$NewsMarker.visible=mode=="waiting"
	$WorkerName.visible=mode=="waiting"
	if mode=="delivered" and is_in_group("npcs"):
		remove_from_group("npcs")
	elif mode!="delivered" and not is_in_group("npcs"):
		add_to_group("npcs")
