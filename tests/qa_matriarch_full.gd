extends "res://tests/bosstest.gd"
## Continuous automated fight; no test HP/ATK overrides and no auto-revival.
## Keeps native hazards and boss-spawned adds. Comparisons start at the same arena checkpoint.

func run(m: Node) -> void:
	main = m
	get_tree().root.size = Vector2i(1280, 576)
	Game.new_game("warrior")
	Game.set_lang("fa")
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	Game.set_setting("shake", false)
	main.start_world()
	await frames(5)
	var selected := int(OS.get_environment("MATRIARCH_SEED"))
	for n: int in ([selected] if selected > 0 else [31, 57, 91]):
		seed(n)
		var data := await play_once(n)
		print("MATRIARCH_FULL " + JSON.stringify(data))
	get_tree().quit()

func play_once(n: int) -> Dictionary:
	var b: Node = await arena("matriarch", false, false)
	var p: Node = main.player
	var bfx: Node = main.world.bossfx
	var st := {"pots0": int(Game.state["potions"]), "dodges": 0, "lp": p.global_position,
		"stuck": 0.0, "side": 0.0, "sv": Vector2.ZERO, "pt": 0.0}
	var t_sim := 0.0
	var prev_hp := Game.hp
	var overlap_frames := 0
	var overlap_pressure_frames := 0
	var overlap_hits := 0
	var hits := {}
	var first_tongue_cue := {}
	var dazed_action_seen := false
	var intro_seen := false
	var active := true
	var low_hp := Game.hp
	var trace := []
	var last_trace := ""
	var start := {"max_hp": Game.max_hp(), "attack": Game.atk(), "defense": Game.defense(),
		"potions": int(Game.state["potions"]), "boss_hp": b.max_hp}
	while t_sim < 240.0:
		await frames(1)
		if p.dead or not is_instance_valid(b) or b.dead:
			break
		if get_tree().paused:
			if main.hud.intro.on:
				intro_seen = true
				main.hud.intro.finish()
			elif main.hud.dialogue.visible:
				main.hud.dialogue._block_until = 0
				main.hud.dialogue.advance()
			else:
				active = false
				break
			continue
		t_sim += 1.0 / 60.0
		low_hp = minf(low_hp, Game.hp)
		var warn := []
		for cue in bfx.tele:
			if cue.get("en") == b and not cue.get("done", false):
				warn.append(cue["src"])
		var tip: String = main.hud.notify.showing_text()
		var action: String = main.hud.boss_ui.action_l.text if main.hud.boss_ui.action_l.visible else ""
		if b.dazed > 0.0 and action == Game.t("Strike while she is dazed", "تا گیج است، ضربه بزن"):
			dazed_action_seen = true
		if first_tongue_cue.is_empty():
			for cue in bfx.tele:
				if cue.get("en") == b and cue.get("src") == "tongue" and cue["t"] < 0.65 and bfx.in_lane(cue):
					first_tongue_cue = {"time": snapped(t_sim, 0.01), "dazed": b.dazed > 0.0,
						"tip": tip, "action": action}
					break
		var pool_live: bool = not bfx.pools.is_empty()
		var adds_live: bool = main.world.count_arena("bogegg") > 0
		for e in get_tree().get_nodes_in_group("enemies"):
			if e != b and e.world == main.world and not e.dead:
				adds_live = true
				break
		if pool_live and not warn.is_empty():
			overlap_frames += 1
			if adds_live:
				overlap_pressure_frames += 1
		var signature := "%s/%s/%s" % [str(warn), pool_live, adds_live]
		if signature != last_trace and pool_live and (not warn.is_empty() or adds_live) and trace.size() < 24:
			trace.append([snapped(t_sim, 0.01), b.ph, warn.duplicate(), adds_live])
		last_trace = signature
		var capture := OS.get_environment("MATRIARCH_FULL_SHOT")
		if capture != "" and DisplayServer.get_name() != "headless":
			if pool_live and adds_live and not warn.is_empty() and not FileAccess.file_exists(capture):
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(capture)
		if Game.hp < prev_hp:
			var key := str(warn) if not warn.is_empty() else str(b.last_move)
			hits[key] = int(hits.get(key, 0)) + 1
			if pool_live and not warn.is_empty():
				overlap_hits += 1
		prev_hp = Game.hp
		if fmod(t_sim, 0.1) < 1.0 / 60.0:
			_bot_step(b, p, bfx, st, t_sim)
	p.joy = Vector2.ZERO
	var won: bool = is_instance_valid(b) and b.dead and not p.dead
	var after := {"won": won, "died": p.dead, "time": snapped(t_sim, 0.01),
		"boss_percent": snapped(100.0 * b.hp / b.max_hp, 0.01) if is_instance_valid(b) else 0,
		"hero_hp": Game.hp, "lowest": low_hp, "potions": int(Game.state["potions"]),
		"phase": b.ph if is_instance_valid(b) else -1, "moves": b.moves.duplicate(),
		"phase_at": b.phase_at.duplicate(), "boss_damage": bfx.dmg_by.duplicate(),
		"overlap_s": snapped(overlap_frames / 60.0, 0.01), "overlap_with_adds_s": snapped(overlap_pressure_frames / 60.0, 0.01),
		"hits_while_overlap": overlap_hits, "observed_hit_counts": hits,
		"quest": Game.q(3), "intro": intro_seen, "unblocked": active, "trace": trace, "dodges": st["dodges"],
		"remaining_effects": [bfx.pools.size(), bfx.tele.size(), bfx.shots.size()]}
	if get_tree().paused:
		if main.hud.intro.on:
			main.hud.intro.finish()
		elif main.hud.dialogue.visible:
			for i in 12:
				if not main.hud.dialogue.visible:
					break
				main.hud.dialogue.skip_typing()
				main.hud.dialogue._block_until = 0
				main.hud.dialogue.advance()
				await get_tree().process_frame
	after["first_tongue_cue"] = first_tongue_cue
	after["dazed_action_seen"] = dazed_action_seen
	var reward := {}
	if won:
		var g0 := int(Game.state.get("gold", 0))
		main.goto_map("village", Vector2(430, 365))
		await frames(9)
		var opened := await zal_touch()
		var g1 := int(Game.state.get("gold", 0))
		var saved := Game.load_game() and Game.q(3) == "done"
		var reopens := await zal_touch()
		reward = {"opened": opened, "gold": g1 - g0, "persisted": saved,
			"reopens": reopens, "duplicate": int(Game.state.get("gold", 0)) - g1}
	return {"seed": n, "start": start, "stop": after, "reward": reward}

func zal_touch() -> bool:
	var zal: Node2D
	for node in get_tree().get_nodes_in_group("npcs"):
		if node.get_meta("id", "") == "elder" and main.world.is_ancestor_of(node):
			zal = node
	if not is_instance_valid(zal):
		return false
	main.player.global_position = zal.global_position + Vector2(0, 24)
	await frames(8)
	var pad: Control = main.hud.pad
	var button: Dictionary = pad.buttons().get("talk", {})
	if button.is_empty() or main.player.near_npc != zal:
		return false
	var pos: Vector2 = pad.get_global_transform_with_canvas() * button["pos"]
	for down in [true, false]:
		var evt := InputEventScreenTouch.new()
		evt.index = 4
		evt.position = pos
		evt.pressed = down
		get_viewport().push_input(evt, true)
		await get_tree().process_frame
	var dlg: Control = main.hud.dialogue
	if not dlg.visible:
		return false
	for i in 16:
		if not dlg.visible:
			break
		dlg.skip_typing()
		dlg._block_until = 0
		dlg.advance()
		await get_tree().process_frame
	return not dlg.visible
