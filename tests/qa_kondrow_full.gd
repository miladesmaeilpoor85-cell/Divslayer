extends "res://tests/kavian_damavand_route_test.gd"
## Real road from Kavian, followed by isolated, single-life Kondrow combat.

var in_combat := false

func done() -> void:
	if in_combat or not fails.is_empty():
		super.done()

func run(m: Node) -> void:
	await super.run(m)
	if not fails.is_empty():
		return
	in_combat = true
	await verify_kondrow()

func verify_kondrow() -> void:
	seed(int(OS.get_environment("KONDROW_SEED")) if OS.has_environment("KONDROW_SEED") else 31)
	Game.state["potions"] = 5
	var p: Node = main.player
	var b: Node
	for en in get_tree().get_nodes_in_group("enemies"):
		if en.world == main.world:
			if en.type == "kondrow":
				b = en
			else:
				en.queue_free()
	await frames(24)
	if not is_instance_valid(b):
		check("kondrow_story_spawn", false)
		done()
		return
	var anchor: Vector2 = b.global_position
	var initial_hp: float = Game.hp
	var arrow: Node2D = main.world.fx.overlay.get_node("Compass")
	var before_moves := {}
	var moved := 0.0
	var before_hp := 0.0
	var dwell := 0
	var bfx: Node = main.world.bossfx
	for i in 950:
		if b.engaged or p.dead:
			break
		before_moves = b.moves.duplicate()
		before_hp = initial_hp - Game.hp
		moved = maxf(moved, anchor.distance_to(b.global_position))
		var gap: float = (p.global_position + Vector2(0, -17)).distance_to(b.center())
		if gap <= 365.0 and gap > 260.0 and dwell < 125:
			dwell += 1
			p.joy = Vector2.ZERO
		else:
			p.joy = Vector2.from_angle(arrow.rotation)
		await frames(1)
	p.joy = Vector2.ZERO
	check("kondrow_compass_reaches_real_fight", b.engaged and not p.dead, [p.global_position, b.global_position, dwell])
	check("kondrow_no_attack_before_engagement", before_moves.is_empty() and before_hp == 0.0 and moved < 1.0 and dwell == 125,
		[before_moves, before_hp, moved, dwell])
	if not b.engaged or p.dead:
		done()
		return
	await frames(3)
	var before := {"hp": Game.hp, "attack": Game.atk(), "defense": Game.defense(), "boss_hp": b.max_hp, "initial_boss_hp": b.hp}
	var st := {"pt": 0.0, "dodges": 0, "lp": p.global_position, "stuck": 0.0, "side": 0.0, "sv": Vector2.ZERO}
	# Stay at approach range long enough to see the opening charge, rather
	# than immediately closing to melee and skipping its trigger distance.
	for i in 150:
		if b.moves.has("charge") or p.dead:
			break
		await frames(1)
	check("kondrow_starts_charge_only_with_active_fight", b.moves.has("charge")
		and Game.fight.get("type") == "kondrow", b.moves)
	var t := 0.0
	var low: float = Game.hp
	for i in 60 * 160:
		if p.dead or b.dead or get_tree().paused:
			break
		t += 1.0 / 60.0
		low = minf(low, Game.hp)
		if i % 6 == 0:
			_bot_step(b, p, bfx, st, t)
		await frames(1)
	p.joy = Vector2.ZERO
	var won: bool = b.dead and not p.dead
	check("kondrow_full_health_single_life_victory", won and before["initial_boss_hp"] == before["boss_hp"] and b.moves.has("charge") and b.moves.has("volley"),
		[before, snapped(t, 0.01), low, Game.hp, b.hp, b.phase_at, b.moves, bfx.dmg_by, st["dodges"]])
	if won:
		check("kondrow_victory_grants_one_jewel_and_targets_temple", Game.Ch3.jewels_have() == 1
			and bool(Game.Ch3.st()["jewels"]["kondrow"]) and Game.Ch3.next_jewel() == "temple" and Game.Ch3.step() == "jewels"
			and Game.compass_point("damavand").get("pos") == Vector2(1145, 830) and not Game.Ch3.gate_open())
		check("kondrow_victory_clears_live_boss_effects", not bfx.busy() and bfx.laters.is_empty())
		check("kondrow_first_jewel_persists_after_reload", Game.load_game() and Game.is_defeated("kondrow")
			and Game.Ch3.jewels_have() == 1 and Game.Ch3.next_jewel() == "temple" and not Game.Ch3.gate_open())
	if won and fails.is_empty() and OS.get_environment("KONDROW_VERIFY_TEMPLE") == "1":
		var temple := preload("res://tests/damavand_temple_route_test.gd").new()
		add_child(temple)
		temple.main = main
		await temple.verify_temple()
		return
	done()
