extends Node
## Follow the real west exit and confront the campaign boss only when her hunt is active.
## Legacy saves with an early recorded win must keep it, without a premature reward.

var main: Node
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + name + " " + str(detail))

func foe(type: String) -> Node:
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and node.world == main.world and node.type == type and not node.dead:
			return node
	return null

func walk_west_into_bog() -> void:
	main.goto_map("peaks", Vector2(70, 660))
	for node in get_tree().get_nodes_in_group("enemies"):
		if node.world == main.world:
			node.queue_free()
	await frames(45)
	main.player.joy = Vector2.LEFT
	for i in 90:
		if main.switching or main.world.key != "peaks":
			break
		await frames(1)
	main.player.joy = Vector2.ZERO
	await frames(55)

func zal_talk() -> bool:
	var zal: Node2D
	for node in get_tree().get_nodes_in_group("npcs"):
		if node.get_meta("id", "") == "elder":
			zal = node
	if not is_instance_valid(zal):
		return false
	main.player.global_position = zal.global_position + Vector2(0, 24)
	await frames(7)
	var pad: Control = main.hud.pad
	if main.player.near_npc != zal:
		return false
	var button: Dictionary = pad.buttons().get("talk", {})
	if button.is_empty():
		return false
	var pos: Vector2 = pad.get_global_transform_with_canvas() * button["pos"]
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 4
		event.position = pos
		event.pressed = down
		get_viewport().push_input(event, true)
		await frames(1)
	var dialog: Control = main.hud.dialogue
	if not dialog.visible:
		return false
	for i in 22:
		if not dialog.visible:
			break
		dialog.skip_typing()
		dialog._block_until = 0
		dialog.advance()
		await get_tree().process_frame
	await frames(3)
	return not dialog.visible

func reset_story() -> void:
	Game.new_game("warrior")
	Game.set_lang("fa")
	Game.set_q(1, "done")
	Game.set_q(2, "active")
	Game.state["defeated"] = {"boss": true}
	Game.brann_set("anvil")
	Game.v18()["seen"]["matriarch"] = true
	main.player.revive()

func kill_sorceress(boss: Node) -> void:
	if not is_instance_valid(boss):
		return
	# Actual final-hit and boss defeat dispatch, not a balance test.
	boss.hp = 1.0
	boss.inv = 0.0
	boss.hurt(9999.0, false, Vector2.RIGHT)
	await frames(8)

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	Game.new_game("warrior")
	main.start_world()
	await frames(5)
	reset_story()
	await walk_west_into_bog()
	check("early_optional_bog_remains_accessible", main.world.key == "shadowfen" and is_instance_valid(foe("toadking"))
		and is_instance_valid(foe("mosquito")) and main.world.hazards.size() > 0
		and main.world.stats["exits"] >= 2, main.world.key)
	var premature := foe("matriarch")
	check("the_story_sorceress_does_not_spawn_before_zal_assigns_the_hunt", premature == null)
	if is_instance_valid(premature):
		await kill_sorceress(premature)
	check("early_visit_does_not_complete_sorceress_quest_or_redirect_story",
		Game.q(3) == "not_started" and not Game.is_defeated("matriarch")
			and Game.quest_target().get("map") == "peaks", [Game.q(3), Game.quest_target()])

	# Real old-save shape: early defeat recorded by an earlier release.
	reset_story()
	Game.state["defeated"]["matriarch"] = true
	Game.set_q(3, "complete")
	main.goto_map("village", Vector2(430, 365))
	await frames(7)
	var gold := int(Game.state.get("gold", 0))
	check("legacy_early_win_leaves_king_as_target", Game.quest_target().get("map") == "peaks")
	check("legacy_early_win_does_not_pay_during_king_dialogue", await zal_talk() and Game.q(3) == "complete"
		and int(Game.state.get("gold", 0)) == gold, [Game.q(3), Game.state.get("gold", 0)])
	Game.set_q(2, "complete")
	check("legacy_king_reward_remains_first", await zal_talk() and Game.q(2) == "done"
		and Game.q(3) == "complete" and int(Game.state.get("gold", 0)) == gold + 300)
	check("legacy_sorceress_win_is_not_lost_and_can_be_claimed_once", await zal_talk() and Game.q(3) == "done"
		and Game.is_defeated("matriarch") and int(Game.state.get("gold", 0)) == gold + 800)
	check("legacy_corrected_order_survives_reload", Game.load_game() and Game.q(3) == "done"
		and int(Game.state.get("gold", 0)) == gold + 800)
	check("legacy_reward_cannot_be_claimed_again_after_reload", await zal_talk()
		and Game.q(3) == "done" and int(Game.state.get("gold", 0)) == gold + 800)

	# Current normal route: accept hunt through the real NPC, then reuse the same west road.
	reset_story()
	Game.set_q(2, "done")
	Game.state["defeated"]["boss2"] = true
	main.goto_map("village", Vector2(430, 365))
	await frames(7)
	check("zal_authorizes_the_hunt", await zal_talk() and Game.q(3) == "active"
		and Game.quest_target().get("map") == "shadowfen")
	await walk_west_into_bog()
	var assigned := foe("matriarch")
	check("the_same_west_route_now_spawns_the_story_boss", main.world.key == "shadowfen" and assigned != null)
	await kill_sorceress(assigned)
	check("assigned_hunt_victory_returns_to_zal", Game.q(3) == "complete" and Game.is_defeated("matriarch")
		and Game.quest_target().get("map") == "village")
	get_tree().quit(1 if failures else 0)
