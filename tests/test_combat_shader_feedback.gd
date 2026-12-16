extends Node
## Exercises existing shader uniforms using real actors, not rendered pixels.
## Run with a fresh XDG_DATA_HOME and DIVSLAYER_SPRINT6_TEST_ISOLATED=1.

const SHADER_PATH := "res://shaders/divslayer_combat_sprite.gdshader"
var main: Node
var failures: Array[String] = []


func _check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures.append(label)


func _finish() -> void:
	print("COMBAT_SHADER_FEEDBACK_JSON=" + JSON.stringify({"failure_count": failures.size(), "failures": failures}))
	get_tree().quit(0 if failures.is_empty() else 1)


func _frames(n: int) -> void:
	for _i: int in range(n):
		await get_tree().process_frame


func _material(actor: Node) -> ShaderMaterial:
	return actor.anim.material as ShaderMaterial if is_instance_valid(actor) and is_instance_valid(actor.anim) else null


func _param(mat: ShaderMaterial, param: StringName) -> float:
	if mat == null:
		return -1.0
	var value: Variant = mat.get_shader_parameter(param)
	return float(value) if value != null else -1.0


func run(m: Node) -> void:
	main = m
	if OS.get_environment("DIVSLAYER_SPRINT6_TEST_ISOLATED") != "1" or not OS.has_environment("XDG_DATA_HOME") or FileAccess.file_exists(Game.SAVE_PATH):
		_check("fresh_test_profile_required", false)
		_finish()
		return
	Game.new_game("warrior")
	Game.state["level"] = 6
	main.start_world()
	await _frames(8)
	main.goto_map("forest", Vector2(560, 470))
	await _frames(10)
	var enemies: Array[Node] = []
	for actor: Node in get_tree().get_nodes_in_group("enemies"):
		if main.world.is_ancestor_of(actor) and not actor.boss and is_instance_valid(actor.anim):
			enemies.append(actor)
	_check("two_ordinary_animated_enemies", enemies.size() >= 2)
	if enemies.size() < 2:
		_finish()
		return

	var enemy := enemies[0]
	var other := enemies[1]
	var original: Material = enemy.anim.material
	var other_original: Material = other.anim.material
	var original_alpha: float = enemy.anim.modulate.a
	enemy.hurt(1.0, false, Vector2.RIGHT)
	var mat := _material(enemy)
	_check("uses_existing_combat_shader", mat != null and mat.shader != null and mat.shader.resource_path == SHADER_PATH)
	_check("first_hit_applies_full_flash", is_equal_approx(_param(mat, &"flash_amount"), 1.0))
	_check("untouched_neighbor_keeps_material", other.anim.material == other_original)
	enemy._flash(0.055)
	_check("halfway_flash_decays_smoothly", is_equal_approx(_param(mat, &"flash_amount"), 0.5))
	_check("hit_feedback_preserves_sprite_alpha", is_equal_approx(enemy.anim.modulate.a, original_alpha))
	other.hurt(1.0, false, Vector2.RIGHT)
	var other_mat := _material(other)
	_check("hit_uniforms_are_per_enemy", other_mat != null and other_mat != mat and is_equal_approx(_param(other_mat, &"flash_amount"), 1.0))
	enemy._flash(0.055)
	_check("flash_reaches_zero_and_restores_original_material", is_zero_approx(_param(mat, &"flash_amount")) and enemy.anim.material == original)
	_check("clearing_first_flash_does_not_clear_second", is_equal_approx(_param(other_mat, &"flash_amount"), 1.0))

	main.goto_map("peaks", Vector2(560, 700))
	await _frames(10)
	var boss: Node = null
	for actor: Node in get_tree().get_nodes_in_group("bosses"):
		if main.world.is_ancestor_of(actor) and actor.type == "boss2" and is_instance_valid(actor.anim):
			boss = actor
			break
	_check("real_three_phase_colossus", boss != null and (boss.cfg.get("phases", []) as Array).size() >= 2 and boss.ph == 1)
	if boss == null or (boss.cfg.get("phases", []) as Array).size() < 2:
		_finish()
		return
	_check("phase_one_has_no_rage_material", _material(boss) == null)
	var phases: Array = boss.cfg["phases"]
	boss.hp = boss.max_hp * float(phases[0]) - 0.01
	boss._check_phase()
	var boss_mat := _material(boss)
	_check("phase_two_sets_first_rage_strength", boss.ph == 2 and is_equal_approx(_param(boss_mat, &"rage_amount"), 0.45))
	boss._flash(0.20)
	_check("finishing_phase_flash_preserves_rage_and_material", _material(boss) == boss_mat and is_zero_approx(_param(boss_mat, &"flash_amount")) and is_equal_approx(_param(boss_mat, &"rage_amount"), 0.45))
	boss.hp = boss.max_hp * float(phases.back()) - 0.01
	boss._check_phase()
	_check("final_phase_intensifies_same_material", boss.ph == phases.size() + 1 and _material(boss) == boss_mat and is_equal_approx(_param(boss_mat, &"rage_amount"), 0.85))
	boss._flash(0.20)
	_check("final_pulse_survives_flash_decay", is_zero_approx(_param(boss_mat, &"flash_amount")) and is_equal_approx(_param(boss_mat, &"rage_amount"), 0.85))

	main.goto_map("peaks", Vector2(560, 700))
	await _frames(10)
	var fresh := false
	for actor: Node in get_tree().get_nodes_in_group("bosses"):
		if main.world.is_ancestor_of(actor) and actor.type == "boss2":
			fresh = actor.ph == 1 and _material(actor) == null
			break
	_check("new_boss_does_not_inherit_rage_after_map_return", fresh)
	_finish()
