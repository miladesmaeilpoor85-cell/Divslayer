extends Node
## Confirm these are the real live controllers, not unused scene resources.
## Existing tutorial/vault/altar/trial suites exercise their gameplay.
var failures := 0
var checks := 0
var main: Node
var hero: Node

func check(label: String, ok: bool, detail: Variant = "") -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + label + " " + str(detail))

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func verify_controller(node: Node, file: String) -> void:
	var path := "res://scenes/stages/controllers/" + file + ".tscn"
	var count := 0
	for child in main.world.get_children():
		if child.scene_file_path == path:
			count += 1
	check(file + "_live_root", is_instance_valid(node) and node.scene_file_path == path and node.get_parent() == main.world and count == 1)
	check(file + "_same_hero", main.player == hero and hero.get_parent() == main.world.ysort and get_tree().get_nodes_in_group("player").size() == 1)

func verify_training() -> void:
	var training: Node = main.world.training
	verify_controller(training, "rostam_training")
	check("training_reuses_real_post", training.post == main.world.ysort.get_node_or_null("TrainingPost")
		and training.post.position == Vector2(530,236)
		and training._post_feet == Vector2(530,236)
		and training.rect == Rect2(514,184,32,54))
	# Existing strike engine uses the authored post's actual hit rectangle.
	Game.Tut.start()
	training.strike(training.rect, Vector2.RIGHT, false)
	check("training_authored_post_strike", int(Game.Tut.st().get("hits", 0)) == 1)
	Game.Tut.skip()

func run(m: Node) -> void:
	main = m
	Game.new_game("warrior")
	for k in ["sound","music","shake"]:
		Game.set_setting(k,false)
	main.start_world()
	await frames(5)
	hero = main.player
	hero.invuln = 99999
	verify_training()
	# Existing memory wall HP and saved broken cells remain owned by Game.
	main.goto_map("sanctum",Vector2(317,462))
	await frames(4)
	var vault: Node = main.world.vault
	verify_controller(vault,"memory_vault")
	var data := Game.map_data("sanctum")
	var expected: Array = data.get("v16objs", []).filter(func(o): return o.get("t") == "icewall" and str(o.get("id","")).begins_with("vault"))
	check("vault_all_five_real_cells", vault.cells.size() == expected.size() and expected.size() == 5)
	for i in expected.size():
		var p: Dictionary = expected[i]
		var c: Dictionary = vault.cells[i]
		var r := Rect2(float(p.x),float(p.y),float(p.w),float(p.h))
		var feet := Vector2(r.position.x + r.size.x * 0.5,r.end.y)
		check("vault_authored_" + str(p.id), str(c.id)==p.id and c.rect==r and c.node.position==feet
			and c.node == main.world.ysort.get_node_or_null("Rimeglass_" + str(p.id))
			and is_instance_valid(c.body) and main.world.wall_rects.has(r))
	var chest: Node2D = vault.chest["node"]
	var spr := chest.get_node_or_null("ChestArt") as Sprite2D
	check("vault_authored_chest", chest==main.world.ysort.get_node_or_null("VaultChest") and chest.position==Vector2(1143,68)
		and spr!=null and spr.texture.resource_path=="res://assets/art/Items/chest.png" and is_equal_approx(spr.scale.x,34.0/96.0))
	# Fire altar scenes own real sprites, flame/seal nodes and map-sorted rings.
	main.goto_map("damavand",Vector2(600,485))
	await frames(4)
	var altar: Node = main.world.altars
	verify_controller(altar,"damavand_fire_temple")
	var ch3: Dictionary = Game.map_data("damavand").get("ch3",{})
	check("altar_three_authored", altar.altars.size() == 3)
	for i in altar.altars.size():
		var a: Dictionary = altar.altars[i]
		var n: Node2D = main.world.ysort.get_node("Altar_%d" % i)
		var feet := Game._v(ch3["altars"][i])
		var art := n.get_node_or_null("BrazierArt") as Sprite2D
		check("altar_scene_piece_%d" % i, n.position==feet and a.node==n.get_node("Flame")
			and a.ring==main.world.get_node("CarvedRing_%d" % i) and a.ring.position==feet
			and a.ring.z_index == -1 and a.node.z_index==1 and art!=null
			and art.texture.resource_path=="res://assets/art/MapObjects/brazier_61.png")
	var temple: Node2D = altar.chest["node"]
	check("altar_authored_chest_and_seal", temple.position == Game._v(ch3["chest"]) and temple==main.world.ysort.get_node("TempleChest")
		and altar.chest["seal"] == temple.get_node("Seal") and temple.get_node("ChestArt").texture.resource_path=="res://assets/art/Items/chest.png")
	# Trial begins through its actual Scene _ready; same countdown and rest values.
	main.goto_map("trial",Vector2(550,650))
	await frames(3)
	var trial: Node = main.world.trial
	verify_controller(trial,"trial_of_embers")
	check("trial_authored_timing_and_spawn", trial.start_delay==3.0 and trial.rest_delay==5.0
		and trial.spawn_fallback==trial.get_node("SpawnFallback") and trial.spawn_fallback.position==Vector2(550,360)
		and trial.active and trial.mode=="countdown" and trial.timer>0.0 and trial.timer<=trial.start_delay)
	trial.finish_for_voluntary_exit()
	main.goto_map("village",Vector2(433,524))
	await frames(5)
	check("previous_trial_released", not is_instance_valid(trial))
	verify_training()
	print("CONTROLLER_SCENE_RESULT ",checks," checks, failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
