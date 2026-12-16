extends Node
## A controlled repeat of the real surfacing → tongue transition seen in a full fight.

const Fixture = preload("res://tests/bosstest.gd")
var failures := 0

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(name: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		failures += 1
	print(("%s " % ("PASS" if ok else "FAIL")) + name + " " + str(detail))

func action(main: Node) -> String:
	var label: Label = main.hud.boss_ui.action_l
	return label.text if label.is_visible_in_tree() else ""

func run(main: Node) -> void:
	get_tree().root.size = Vector2i(1280, 576)
	await frames(2)
	Game.new_game("warrior")
	Game.set_setting("fx", 0)
	Game.set_setting("sound", false)
	Game.set_setting("music", false)
	main.start_world()
	await frames(5)
	var setup := Fixture.new()
	add_child(setup)
	setup.main = main
	for locale in ["fa", "en"]:
		Game.set_lang(locale)
		var boss: Node = await setup.arena("matriarch", true, false)
		if not is_instance_valid(boss):
			check("native_boss_exists_" + locale, false)
			get_tree().quit(1)
			return
		var p: Node = main.player
		boss.global_position = Vector2(700, 160)
		p.global_position = Vector2(855, 170)
		await frames(3)
		setup.hold(boss)
		boss.bfx.clear()
		boss._fire_surface({"pos": Vector2(700, 145), "r": 80.0})
		setup.hold(boss)
		await frames(6)
		var counter := Game.t("Strike while she is dazed", "تا گیج است، ضربه بزن")
		var lash := Game.t("Dodge the tongue lash", "از مسیر زبان جاخالی بده")
		check("counter_instruction_matches_the_live_daze_" + locale,
			boss.dazed > 0.0 and action(main) == counter, action(main))
		await frames(105)
		var pos: Vector2 = p.global_position
		var delta: Vector2 = p.pc() - boss.center()
		boss.busy = 0.0
		boss.gcd = 0.0
		boss.cd = {"dive": 10.0, "eggs": 10.0, "tongue": 0.0}
		boss._ai_matriarch(1.0 / 60.0, delta.length(), delta)
		var live: Dictionary = {}
		for cue in boss.bfx.tele:
			if cue.get("en") == boss and cue.get("src") == "tongue":
				live = cue
		await frames(5)
		var toast: String = main.hud.notify.showing_text()
		var old_counter := Game.t("She is dazed after surfacing", "بعد از بیرون آمدن گیج است")
		check("native_tongue_warning_after_daze_takes_priority_" + locale,
			boss.dazed <= 0.0 and not live.is_empty() and boss.bfx.in_lane(live)
			and action(main) == lash and not toast.contains(old_counter),
			[action(main), toast])
		p.global_position = pos + Vector2(0, -80)
		await frames(3)
		check("leaving_tongue_lane_clears_action_while_warning_is_live_" + locale,
			not live.is_empty() and not live.get("done", false) and not boss.bfx.in_lane(live)
			and action(main).is_empty())
		p.global_position = pos
		await frames(3)
		check("returning_to_tongue_lane_restores_action_" + locale, action(main) == lash)
		p.global_position = pos + Vector2(0, -80)
		await frames(48)
		check("finished_warning_leaves_no_stale_action_" + locale, action(main).is_empty())
	get_tree().quit(1 if failures else 0)
