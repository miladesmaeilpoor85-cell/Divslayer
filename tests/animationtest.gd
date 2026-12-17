extends Node
## Regression tests for all production character sheets and metadata-driven multi-frame attacks.

const Sheets = preload("res://scripts/sheets.gd")
const PlayerCombat = preload("res://scripts/player.gd")
const ClassCardArt = preload("res://scripts/ui/class_card_art.gd")
const ClassShowcase = preload("res://scripts/ui/class_showcase.gd")
const USER_CLASS_ATLAS: Texture2D = preload("res://assets/art/ClassCards/class_motion_atlas.webp")
const USER_PORTRAIT_ATLAS: Texture2D = preload("res://assets/art/Portraits/character_portraits_2026.webp")
const Portrait = preload("res://scripts/ui/portrait.gd")
var results := {}
var fails: Array = []

func check(label: String, ok: bool, info = null) -> void:
	results[label] = ok if info == null else {"ok": ok, "info": info}
	if not ok:
		fails.append(label)
	printerr(("PASS " if ok else "FAIL ") + label + ("" if info == null else "  " + str(info)))

func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func make_test_sheet(columns: int) -> Texture2D:
	var cell_w := 16
	var cell_h := 12
	var image := Image.create(cell_w * columns, cell_h * 3, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for row in range(3):
		for column in range(columns):
			image.fill_rect(Rect2i(column * cell_w, row * cell_h, cell_w, cell_h), Color(1, 1, 1, 1))
	return ImageTexture.create_from_image(image)

func run(_main: Node) -> void:
	await get_tree().process_frame

	# User-supplied 2026 art: verify the imported WebP atlases, four six-pose card
	# clips and the story portraits wired to the supplied turnaround artwork.
	check("user_class_motion_atlas_imported", USER_CLASS_ATLAS != null
		and USER_CLASS_ATLAS.get_width() == 384 and USER_CLASS_ATLAS.get_height() == 384)
	for calling in ["warrior", "mage", "rogue", "paladin"]:
		var card_frames: Array[Texture2D] = ClassCardArt.frames_for(calling)
		check("user_%s_class_card_has_six_motion_frames" % calling, card_frames.size() == 6)
		if card_frames.size() == 6:
			var first_frame := card_frames[0] as AtlasTexture
			var last_frame := card_frames[5] as AtlasTexture
			check("user_%s_class_card_frames_have_expected_cell_size" % calling,
				first_frame != null and first_frame.get_size() == Vector2(96, 64)
				and last_frame != null and last_frame.get_size() == Vector2(96, 64))
	check("user_story_portrait_atlas_imported", USER_PORTRAIT_ATLAS != null
		and USER_PORTRAIT_ATLAS.get_width() == 384 and USER_PORTRAIT_ATLAS.get_height() == 384)
	for actor in ["npc_rostam", "npc_siavash", "npc_gordafarid", "alchemist"]:
		check("user_story_portrait_%s_is_registered" % actor, Portrait.has_art(actor))
	# The in-game Hero folio reuses the same class illustrations. Verify that
	# each calling advances through a short crossfade rather than a hard swap.
	for calling in ["warrior", "mage", "rogue", "paladin"]:
		var showcase := ClassShowcase.new()
		showcase.name = "HeroFolio_%s" % calling
		_main.add_child(showcase)
		showcase.set_calling(calling)
		var initial_texture: Texture2D = showcase.texture
		var overlay := showcase.get_node_or_null("FrameBlendOverlay") as TextureRect
		check("hero_folio_%s_has_class_art" % calling, showcase.visible and initial_texture != null)
		check("hero_folio_%s_has_blend_overlay" % calling, overlay != null)
		showcase._process(0.2)
		var calling_frames: Array[Texture2D] = ClassCardArt.frames_for(calling)
		var next_texture: Texture2D = calling_frames[1] if calling_frames.size() == 6 else null
		check("hero_folio_%s_starts_a_soft_frame_blend" % calling,
			showcase.texture == initial_texture and overlay != null and overlay.texture == next_texture
			and overlay.modulate.a > 0.0 and overlay.modulate.a < 1.0)
		showcase._process(0.1)
		check("hero_folio_%s_finishes_the_frame_blend" % calling,
			showcase.texture == next_texture and overlay != null and overlay.texture == null)
		showcase.free()

	# Mage Starter's casting visual is a separate front-only one-shot; it must not
	# alter the three-direction walk/idle/attack sheet.
	var mage_cast_front := Sheets.mage_starter_cast_front_frames()
	check("mage_starter_cast_front_atlas_loaded", mage_cast_front != null)
	if mage_cast_front != null:
		check("mage_starter_cast_front_has_twelve_frames",
			mage_cast_front.has_animation("cast_front")
			and mage_cast_front.get_frame_count("cast_front") == 12)
		check("mage_starter_cast_front_uses_eight_fps_one_shot",
			is_equal_approx(mage_cast_front.get_animation_speed("cast_front"), 8.0)
			and not mage_cast_front.get_animation_loop("cast_front"))
		var mage_cast_first := mage_cast_front.get_frame_texture("cast_front", 0) as AtlasTexture
		var mage_cast_last := mage_cast_front.get_frame_texture("cast_front", 11) as AtlasTexture
		check("mage_starter_cast_front_cells_are_160x285",
			mage_cast_first != null and mage_cast_first.get_size() == Vector2(160, 285)
			and mage_cast_last != null and mage_cast_last.get_size() == Vector2(160, 285))
	check("mage_starter_cast_front_feet_pivot_is_centered",
		Sheets.mage_starter_cast_front_offset() == Vector2(-80, -270))

	var hero_manifest: Dictionary = Game.manifest.get("heroes", {})
	var hero_names: Array = hero_manifest.keys()
	hero_names.sort()
	check("all_twelve_hero_looks_are_registered", hero_names.size() == 12, hero_names.size())
	for raw_name in hero_names:
		var sheet_name := str(raw_name)
		var hero: Dictionary = Sheets.character("heroes", sheet_name)
		var hero_frames: SpriteFrames = hero.get("frames")
		check(sheet_name + "_sheet_loaded", hero_frames != null)
		if hero_frames == null:
			continue
		var expected_attack_frames := int(hero_manifest[sheet_name].get("attackFrames", 1))
		for direction in ["down", "up", "side"]:
			var walk: String = "walk_" + str(direction)
			var idle: String = "idle_" + str(direction)
			var attack: String = "attack_" + str(direction)
			check(sheet_name + "_" + direction + "_walk_has_four_frames",
				hero_frames.has_animation(walk) and hero_frames.get_frame_count(walk) == 4)
			check(sheet_name + "_" + direction + "_idle_has_one_frame",
				hero_frames.has_animation(idle) and hero_frames.get_frame_count(idle) == 1)
			check(sheet_name + "_" + direction + "_attack_matches_manifest",
				hero_frames.has_animation(attack) and hero_frames.get_frame_count(attack) == expected_attack_frames)
			check(sheet_name + "_" + direction + "_attack_is_one_shot",
				hero_frames.has_animation(attack) and not hero_frames.get_animation_loop(attack))

	# Production candidate: Warrior Starter uses 4 individual PNG frames per direction.
	var warrior_meta: Dictionary = hero_manifest.get("warrior_starter", {})
	var warrior_file_rows: Array = warrior_meta.get("attackFrameFiles", [])
	check("warrior_starter_attack_frame_files_have_three_direction_rows",
		warrior_file_rows.size() == 3)
	check("warrior_starter_attack_frame_files_have_four_frames_each",
		warrior_file_rows.size() == 3 and warrior_file_rows.all(func(row): return row.size() == 4))
	var warrior_entry: Dictionary = Sheets.character("heroes", "warrior_starter")
	var warrior_frames: SpriteFrames = warrior_entry.get("frames")
	for direction in ["down", "up", "side"]:
		var clip: String = "attack_" + str(direction)
		check("warrior_starter_" + direction + "_frames_are_individual_160x156_textures",
			warrior_frames.get_frame_count(clip) == 4
			and (warrior_frames.get_frame_texture(clip, 0) as Texture2D).get_width() == 160
			and (warrior_frames.get_frame_texture(clip, 0) as Texture2D).get_height() == 156)
	check("warrior_starter_contact_frame_matches_24_fps_timing",
		is_equal_approx(Sheets.animation_impact_time(warrior_frames, "attack_down", 2), 2.0 / 24.0))

	# Future format A: four walk columns followed by four attack columns in one atlas.
	var embedded_meta := {
		"cellW": 16,
		"cellH": 12,
		"cols": ["walk0", "walk1", "walk2", "walk3", "attack0", "attack1", "attack2", "attack3"],
		"walkFps": 9.0,
		"attackFps": 24.0,
	}
	var embedded := Sheets.character_frames(make_test_sheet(8), embedded_meta)
	for direction in ["down", "up", "side"]:
		var attack: String = "attack_" + str(direction)
		var walk: String = "walk_" + str(direction)
		check("embedded_" + direction + "_attack_has_four_frames", embedded.get_frame_count(attack) == 4)
		check("embedded_" + direction + "_attack_is_one_shot", not embedded.get_animation_loop(attack))
		check("embedded_" + direction + "_walk_is_unchanged", embedded.get_frame_count(walk) == 4)
	var first_embedded := embedded.get_frame_texture("attack_up", 0) as AtlasTexture
	var last_embedded := embedded.get_frame_texture("attack_up", 3) as AtlasTexture
	check("embedded_attack_columns_keep_atlas_order",
		first_embedded.region.position == Vector2(64, 12) and last_embedded.region.position == Vector2(112, 12))

	# Future format B: keep the walk atlas unchanged and register a separate attack atlas.
	var separate_meta := {
		"cellW": 16,
		"cellH": 12,
		"cols": ["walk0", "walk1", "walk2", "walk3", "attack"],
		"attackFrames": 4,
		"walkFps": 9.0,
		"attackFps": 24.0,
	}
	var separate := Sheets.character_frames(make_test_sheet(5), separate_meta, make_test_sheet(4))
	for direction in ["down", "up", "side"]:
		var attack: String = "attack_" + str(direction)
		var walk: String = "walk_" + str(direction)
		check("separate_" + direction + "_attack_has_four_frames", separate.get_frame_count(attack) == 4)
		check("separate_" + direction + "_attack_is_one_shot", not separate.get_animation_loop(attack))
		check("separate_" + direction + "_walk_is_unchanged", separate.get_frame_count(walk) == 4)
	var first_separate := separate.get_frame_texture("attack_side", 0) as AtlasTexture
	var last_separate := separate.get_frame_texture("attack_side", 3) as AtlasTexture
	check("separate_attack_atlas_row_and_order",
		first_separate.region.position == Vector2(0, 24) and last_separate.region.position == Vector2(48, 24))
	check("separate_attack_uses_configured_speed",
		is_equal_approx(separate.get_animation_speed("attack_down"), 24.0))

	# The attack pose remains visible for at least the legacy gameplay window,
	# but a longer future multi-frame clip is allowed to finish.
	var legacy_attack_frames := SpriteFrames.new()
	legacy_attack_frames.add_animation("attack_down")
	legacy_attack_frames.set_animation_speed("attack_down", 24.0)
	legacy_attack_frames.add_frame("attack_down", separate.get_frame_texture("attack_down", 0))
	check("single_frame_attack_keeps_legacy_minimum",
		is_equal_approx(Sheets.animation_duration(legacy_attack_frames, "attack_down", 0.16), 0.16))
	check("four_frame_attack_duration_matches_clip_length",
		is_equal_approx(Sheets.animation_duration(embedded, "attack_up", 0.16), 4.0 / 24.0))
	check("heavy_attack_keeps_legacy_minimum_for_short_clip",
		is_equal_approx(Sheets.animation_duration(embedded, "attack_up", 0.26), 0.26))
	check("animation_duration_respects_playback_scale",
		is_equal_approx(Sheets.animation_duration(embedded, "attack_up", 0.0, 2.0), 2.0 / 24.0))
	check("missing_animation_uses_safe_minimum",
		is_equal_approx(Sheets.animation_duration(embedded, "missing", 0.16), 0.16))

	# Impact-frame scheduling uses zero-based frame indices and the runtime clip speed.
	check("impact_frame_zero_is_immediate",
		is_equal_approx(Sheets.animation_impact_time(embedded, "attack_down", 0), 0.0))
	check("impact_frame_two_matches_attack_fps",
		is_equal_approx(Sheets.animation_impact_time(embedded, "attack_down", 2), 2.0 / 24.0))
	check("impact_frame_respects_playback_scale",
		is_equal_approx(Sheets.animation_impact_time(embedded, "attack_down", 2, 2.0), 2.0 / 48.0))
	check("negative_impact_frame_clamps_to_start",
		is_equal_approx(Sheets.animation_impact_time(embedded, "attack_down", -1), 0.0))
	check("oversized_impact_frame_clamps_to_last_frame",
		is_equal_approx(Sheets.animation_impact_time(embedded, "attack_down", 99), 3.0 / 24.0))
	check("missing_impact_animation_fails_safe",
		is_equal_approx(Sheets.animation_impact_time(embedded, "missing", 2), 0.0))

	# Directional hitboxes must extend forward while retaining the player's body.
	var combat_body := Rect2(100.0, 100.0, 26.0, 34.0)
	check("hitbox_down_extends_forward",
		PlayerCombat.swing_box_for(combat_body, "down", 20.0) == Rect2(96.0, 96.0, 34.0, 58.0))
	check("hitbox_up_extends_forward",
		PlayerCombat.swing_box_for(combat_body, "up", 20.0) == Rect2(96.0, 80.0, 34.0, 58.0))
	check("hitbox_left_extends_forward",
		PlayerCombat.swing_box_for(combat_body, "left", 26.0) == Rect2(74.0, 96.0, 56.0, 42.0))
	check("hitbox_right_extends_forward",
		PlayerCombat.swing_box_for(combat_body, "right", 26.0) == Rect2(96.0, 96.0, 56.0, 42.0))
	check("zero_reach_hitbox_still_covers_player_body",
		PlayerCombat.swing_box_for(combat_body, "down", 0.0) == combat_body.grow(4.0))
	check("negative_reach_is_clamped_to_zero",
		PlayerCombat.swing_box_for(combat_body, "down", -12.0) == combat_body.grow(4.0))

	# Short attack inputs survive the end of a cooldown or delayed contact, but never
	# auto-fire after death, blocking or an ultimate has taken control.
	check("attack_buffer_accepts_input_during_pending_contact",
		PlayerCombat.should_buffer_attack_input(false, false, false, 0.10, true))
	check("attack_buffer_accepts_input_during_remaining_cooldown",
		PlayerCombat.should_buffer_attack_input(false, false, false, 0.12, false))
	check("attack_buffer_does_not_queue_when_attack_is_ready",
		not PlayerCombat.should_buffer_attack_input(false, false, false, 0.0, false))
	check("attack_buffer_does_not_queue_after_death",
		not PlayerCombat.should_buffer_attack_input(true, false, false, 0.12, true))
	check("attack_buffer_does_not_queue_while_blocking",
		not PlayerCombat.should_buffer_attack_input(false, true, false, 0.12, true))
	check("attack_buffer_does_not_queue_during_ultimate",
		not PlayerCombat.should_buffer_attack_input(false, false, true, 0.12, true))
	check("attack_buffer_rejects_zero_or_negative_window",
		not PlayerCombat.should_buffer_attack_input(false, false, false, 0.12, false, 0.0))
	check("attack_buffer_keeps_heavy_hold_until_release",
		PlayerCombat.buffer_time_after_release(0.001, true) == PlayerCombat.ATTACK_BUFFER_WINDOW)
	check("attack_buffer_does_not_extend_light_tap_on_release",
		is_equal_approx(PlayerCombat.buffer_time_after_release(0.12, false), 0.12))
	check("attack_buffer_does_not_create_new_buffer_after_expiry",
		is_equal_approx(PlayerCombat.buffer_time_after_release(0.0, true), 0.0))
	check("attack_buffer_uses_calibrated_window",
		is_equal_approx(PlayerCombat.ATTACK_BUFFER_WINDOW, 0.15))

	check("attack_buffer_flushes_after_cooldown_and_contact_clear",
		PlayerCombat.can_release_buffered_attack(0.01, 0.0, false, false, false, false))
	check("attack_buffer_waits_for_cooldown",
		not PlayerCombat.can_release_buffered_attack(0.10, 0.01, false, false, false, false))
	check("attack_buffer_waits_for_delayed_contact",
		not PlayerCombat.can_release_buffered_attack(0.10, 0.0, true, false, false, false))
	check("attack_buffer_expires_without_auto_fire",
		not PlayerCombat.can_release_buffered_attack(0.0, 0.0, false, false, false, false))
	check("attack_buffer_is_cleared_on_death",
		not PlayerCombat.can_release_buffered_attack(0.10, 0.0, false, true, false, false))
	check("attack_buffer_is_cleared_on_block",
		not PlayerCombat.can_release_buffered_attack(0.10, 0.0, false, false, true, false))
	check("attack_buffer_is_cleared_on_ultimate",
		not PlayerCombat.can_release_buffered_attack(0.10, 0.0, false, false, false, true))
	check("attack_charge_cancels_when_scene_tree_pauses",
		PlayerCombat.should_cancel_attack_charge_on_notification(NOTIFICATION_PAUSED))
	check("attack_charge_cancels_when_android_app_pauses",
		PlayerCombat.should_cancel_attack_charge_on_notification(NOTIFICATION_APPLICATION_PAUSED))
	check("attack_charge_cancels_when_application_loses_focus",
		PlayerCombat.should_cancel_attack_charge_on_notification(NOTIFICATION_APPLICATION_FOCUS_OUT))
	check("attack_charge_is_not_cancelled_when_application_regains_focus",
		not PlayerCombat.should_cancel_attack_charge_on_notification(NOTIFICATION_APPLICATION_FOCUS_IN))


	# Direction changes must preserve normalized gait phase instead of snapping
	# the next facing's walk clip back to its first contact pose.
	var direction_player = PlayerCombat.new()
	direction_player.anim = AnimatedSprite2D.new()
	direction_player.body = Node2D.new()
	var direction_frames := SpriteFrames.new()
	direction_frames.remove_animation("default")
	var walk_texture := make_test_sheet(4)
	for clip in ["walk_down", "walk_up"]:
		direction_frames.add_animation(clip)
		direction_frames.set_animation_speed(clip, 9.0)
		direction_frames.set_animation_loop(clip, true)
		for frame_index in 4:
			direction_frames.add_frame(clip, walk_texture)
	direction_frames.add_animation("walk_side")
	direction_frames.set_animation_speed("walk_side", 9.0)
	direction_frames.set_animation_loop("walk_side", true)
	for frame_index in 3:
		direction_frames.add_frame("walk_side", walk_texture)
	direction_frames.add_animation("idle_down")
	direction_frames.add_frame("idle_down", walk_texture)
	direction_frames.add_animation("idle_side")
	direction_frames.add_frame("idle_side", walk_texture)
	direction_player.anim.sprite_frames = direction_frames
	direction_player.anim.play("walk_down")
	direction_player.anim.set_frame_and_progress(2, 0.5)
	direction_player.facing = "right"
	direction_player._animate(Vector2.RIGHT)
	check("walk_direction_change_preserves_normalized_phase_when_frame_counts_differ",
		direction_player.anim.animation == "walk_side"
		and direction_player.anim.frame == 1
		and is_equal_approx(direction_player.anim.frame_progress, 0.875),
		{"animation": direction_player.anim.animation, "frame": direction_player.anim.frame,
		"progress": direction_player.anim.frame_progress})
	direction_player.facing = "down"
	direction_player._animate(Vector2.DOWN)
	check("walk_direction_change_preserves_phase_when_returning_to_four_frame_clip",
		direction_player.anim.animation == "walk_down"
		and direction_player.anim.frame == 2
		and is_equal_approx(direction_player.anim.frame_progress, 0.5),
		{"animation": direction_player.anim.animation, "frame": direction_player.anim.frame,
		"progress": direction_player.anim.frame_progress})
	direction_player._animate(Vector2.ZERO)
	check("walk_to_idle_transition_still_starts_idle_normally",
		direction_player.anim.animation == "idle_down" and direction_player.anim.frame == 0)
	direction_player.anim.free()
	direction_player.free()

	# Validate every enemy atlas and each declared variant, then release the cache.
	var enemy_manifest: Dictionary = Game.manifest.get("enemies", {})
	var expected_enemy_sheets := 0
	var checked_enemy_sheets := 0
	for enemy_key in enemy_manifest.keys():
		var meta: Dictionary = enemy_manifest[enemy_key]
		if not meta.has("cellW"):
			continue # Wisp is drawn procedurally and intentionally has no sprite sheet.
		expected_enemy_sheets += 1
		var enemy: Dictionary = Sheets.enemy(str(enemy_key))
		var enemy_frames: SpriteFrames = enemy.get("frames")
		check(str(enemy_key) + "_enemy_sheet_loaded", enemy_frames != null)
		if enemy_frames == null:
			continue
		var frame_count := int(meta.get("frames", 1))
		var variants := int(meta.get("variants", 1))
		for variant in range(variants):
			var animation := "v%d" % variant
			var valid := enemy_frames.has_animation(animation)
			if valid:
				valid = enemy_frames.get_frame_count(animation) == frame_count
				var texture := enemy_frames.get_frame_texture(animation, 0) as AtlasTexture
				valid = valid and texture != null and texture.atlas != null
			check(str(enemy_key) + "_" + animation + "_matches_manifest", valid)
		checked_enemy_sheets += 1
	check("all_enemy_sprite_sheets_checked", checked_enemy_sheets == expected_enemy_sheets,
		{"checked": checked_enemy_sheets, "expected": expected_enemy_sheets})
	Sheets.forget_enemies()

	# Exercise the mobile multi-touch interruption path with each real Player class.
	# Holding Attack during cooldown queues a heavy-capable input; Dodge must cancel
	# it before the later finger-up event can dispatch attack_release().
	Game.testing = true
	for calling in ["warrior", "mage", "rogue", "paladin"]:
		Game.new_game(calling)
		if _main.player == null:
			_main.start_world()
			await frames(5)
		_main.goto_map("trial", Vector2(450.0, 520.0))
		await frames(5)

		var buffer_hero: Node = _main.player
		buffer_hero.dead = false
		buffer_hero.stamina = 100.0
		buffer_hero.dodge_cd = 0.0
		buffer_hero.blocking = false
		buffer_hero.caster.cds.clear()
		buffer_hero.caster.roar_t = 0.0
		buffer_hero.caster.spin_t = 0.0
		buffer_hero.caster.dance = {}
		buffer_hero.cancel_attack_charge()
		buffer_hero._cancel_pending_attack()
		buffer_hero.atk_cd = 0.20
		var swings_before_dodge: int = buffer_hero.swings
		buffer_hero.hold_attack = true
		buffer_hero.attack_press()
		buffer_hero.charge = buffer_hero.HEAVY_AT
		var attack_was_queued: bool = buffer_hero.charging and buffer_hero._attack_buffer_time > 0.0
		var cooldown_before_dodge: float = buffer_hero.atk_cd
		buffer_hero.dodge()
		buffer_hero.hold_attack = false
		buffer_hero.attack_release()
		check("runtime_%s_attack_input_queues_during_cooldown" % calling, attack_was_queued)
		check("runtime_%s_dodge_cancels_held_and_buffered_attack" % calling,
			not buffer_hero.charging and not buffer_hero.hold_attack
			and is_zero_approx(buffer_hero.charge)
			and is_zero_approx(buffer_hero._attack_buffer_time)
			and is_equal_approx(buffer_hero.atk_cd, cooldown_before_dodge)
			and buffer_hero.swings == swings_before_dodge,
			{"charging": buffer_hero.charging, "hold_attack": buffer_hero.hold_attack,
			"charge": buffer_hero.charge, "buffer": buffer_hero._attack_buffer_time,
			"cooldown_before": cooldown_before_dodge, "cooldown_after": buffer_hero.atk_cd,
			"swings_before": swings_before_dodge, "swings_after": buffer_hero.swings})
		check("runtime_%s_dodge_still_executes_after_cancelling_attack" % calling, buffer_hero.dodge_cd > 0.0)
		buffer_hero.cancel_attack_charge()
		buffer_hero._cancel_pending_attack()

		# Verify the queued tap actually dispatches and damages a real enemy after the
		# cooldown clears. The previous assertions only proved that the buffer was
		# accepted and that Dodge cancels it; this covers the successful gameplay path.
		for old_enemy in get_tree().get_nodes_in_group("enemies"):
			old_enemy.remove_from_group("enemies")
			old_enemy.queue_free()
		await frames(2)
		buffer_hero.dead = false
		buffer_hero.blocking = false
		buffer_hero.facing = "right"
		buffer_hero.atk_cd = 0.18
		buffer_hero.attacking = 0.0
		buffer_hero.combo_t = 0.0
		buffer_hero.cancel_attack_charge()
		buffer_hero._cancel_pending_attack()
		var buffer_target: Node = _main.world.spawn_enemy(
			"skeleton", buffer_hero.global_position + Vector2(30.0, 0.0)
		)
		buffer_target.spd = 0.0
		buffer_target.dmg = 0.0
		buffer_target.hit_cd = 9999.0
		buffer_target.calm = 99.0
		var target_hp_before: float = buffer_target.hp
		var swings_before_flush: int = buffer_hero.swings
		# A tap with 0.18 s left is now outside the 0.15 s buffer. It must not
		# trigger a late hit on the same real target used by the positive case.
		buffer_hero.attack_press()
		buffer_hero.attack_release()
		await frames(24)
		check("runtime_%s_early_buffered_light_tap_expires_without_hitting" % calling,
			is_zero_approx(buffer_hero._attack_buffer_time)
			and buffer_hero.swings == swings_before_flush
			and is_equal_approx(buffer_target.hp, target_hp_before),
			{"swings_before": swings_before_flush, "swings_after": buffer_hero.swings,
			"target_hp_before": target_hp_before, "target_hp_after": buffer_target.hp})
		buffer_hero.atk_cd = 0.10
		buffer_hero.attack_press()
		var light_tap_queued: bool = (
			buffer_hero.charging and buffer_hero._attack_buffer_time > 0.0
		)
		buffer_hero.attack_release()
		check("runtime_%s_light_tap_queues_during_cooldown" % calling,
			light_tap_queued and not buffer_hero.charging)
		await frames(24)
		check("runtime_%s_buffered_light_tap_dispatches_and_hits" % calling,
			buffer_hero._attack_buffer_time == 0.0
			and buffer_hero.swings == swings_before_flush + 1
			and buffer_target.hp < target_hp_before,
			{
				"buffer_remaining": buffer_hero._attack_buffer_time,
				"swings_before": swings_before_flush,
				"swings_after": buffer_hero.swings,
				"target_hp_before": target_hp_before,
				"target_hp_after": buffer_target.hp
			}
		)
		buffer_hero.cancel_attack_charge()
		buffer_hero._cancel_pending_attack()
		for old_enemy in get_tree().get_nodes_in_group("enemies"):
			old_enemy.remove_from_group("enemies")
			old_enemy.queue_free()
		await frames(1)
	Game.testing = false

	print("ANIMATIONTEST_JSON " + JSON.stringify({"fails": fails, "results": results}))
	get_tree().quit(1 if not fails.is_empty() else 0)
