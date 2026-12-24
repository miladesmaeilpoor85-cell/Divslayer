extends Node
## Owns the live expedition review dialogue while Hom's map remains mounted.
## Chapter2's existing saved record and reward settlement stay authoritative.
var main: Node
var world: Node

func _active() -> bool:
	return is_instance_valid(main) and is_instance_valid(world) and not world.is_queued_for_deletion() \
		and main.world == world and is_instance_valid(main.hud) and Game.Ch2.expedition_review_pending()

func show_review() -> void:
	if not _active():
		return
	var dialogue: Control = main.hud.dialogue
	if dialogue.chosen.is_connected(_pick_review):
		dialogue.chosen.disconnect(_pick_review)
	dialogue.choose(Game.Ch2.line("hesk"), Game.Ch2.line("h_case_prompt"), Game.Ch2.expedition_options(), "hesk")
	dialogue.chosen.connect(_pick_review, CONNECT_ONE_SHOT)

func _pick_review(i: int) -> void:
	if not _active():
		return
	var C = Game.Ch2
	var who: String = C.line("hesk")
	var dialogue: Control = main.hud.dialogue
	match i:
		0, 2:
			dialogue.open(who, [C.line("h_case_road_hint" if i == 0 else "h_case_treasure_hint")], "hesk")
			dialogue.finished.connect(show_review, CONNECT_ONE_SHOT)
		1:
			if C.expedition_solve():
				main._talk_hesk(who)
		3:
			dialogue.open(C.line("page_title"), C.page_lines(1) + C.page_lines(2) + C.page_lines(3),
				"", PackedInt32Array([1, 2, 3]))
			dialogue.finished.connect(show_review, CONNECT_ONE_SHOT)
		4:
			main.hud.shop.open("hesk")  # Deferred, not declined; Hom still has news.
