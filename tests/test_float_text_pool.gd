extends Node
## Headless unit tests for FloatTextPool (Persian BiDi formatting, English passthrough,
## zero-allocation ring buffer reuse, anti-overlap vertical stagger, and clear_all).

const FloatTextPoolScript = preload("res://scripts/fx/float_text_pool.gd")
const LRI: String = "\u2066"
const PDI: String = "\u2069"

var main: Node
var failures: Array[String] = []


func _check(label: String, ok: bool, details: Variant = null) -> void:
	if not ok:
		failures.append(label)
	print(("PASS " if ok else "FAIL ") + label + ("" if details == null else " " + str(details)))


func run(m: Node) -> void:
	main = m
	await get_tree().process_frame

	var crit_fa: String = FloatTextPoolScript.format_combat_text("-145 بحرانی!", true)
	var expected_crit_fa: String = LRI + "-۱۴۵" + PDI + " بحرانی!"
	_check(
		"persian_signed_damage_bidi_isolation",
		crit_fa == expected_crit_fa,
		{"actual": crit_fa, "expected": expected_crit_fa},
	)

	var heal_fa: String = FloatTextPoolScript.format_combat_text("+50", true)
	var expected_heal_fa: String = LRI + "+۵۰" + PDI
	_check(
		"persian_signed_heal_bidi_isolation",
		heal_fa == expected_heal_fa,
		{"actual": heal_fa, "expected": expected_heal_fa},
	)

	var dmg_en: String = FloatTextPoolScript.format_combat_text("-145 CRIT!", false)
	var heal_en: String = FloatTextPoolScript.format_combat_text("+50", false)
	_check(
		"english_passthrough_format",
		dmg_en == "-145 CRIT!" and heal_en == "+50",
		{"dmg": dmg_en, "heal": heal_en},
	)

	var pool := FloatTextPoolScript.new()
	pool.pool_size = 8
	add_child(pool)
	await get_tree().process_frame

	pool.spawn(Vector2(100.0, 100.0), "-145 بحرانی!", Color.RED, true, true)
	var rtl_lbl: Label = pool._labels[0]
	_check(
		"spawn_rtl_label_properties",
		rtl_lbl.visible
			and rtl_lbl.text == expected_crit_fa
			and rtl_lbl.text_direction == Control.TEXT_DIRECTION_RTL
			and rtl_lbl.layout_direction == Control.LAYOUT_DIRECTION_RTL,
		{"text": rtl_lbl.text, "dir": rtl_lbl.text_direction},
	)

	pool.spawn(Vector2(300.0, 100.0), "-145 CRIT!", Color.WHITE, false, false)
	var ltr_lbl: Label = pool._labels[1]
	_check(
		"spawn_english_ltr_passthrough",
		ltr_lbl.visible
			and ltr_lbl.text == "-145 CRIT!"
			and ltr_lbl.text_direction == Control.TEXT_DIRECTION_LTR
			and ltr_lbl.layout_direction == Control.LAYOUT_DIRECTION_LTR,
		{"text": ltr_lbl.text, "dir": ltr_lbl.text_direction},
	)

	pool.clear_all()
	pool._cursor = 0
	var initial_child_count: int = pool.get_child_count()
	var initial_ids: PackedInt64Array = PackedInt64Array()
	for lbl: Label in pool._labels:
		initial_ids.append(lbl.get_instance_id())

	var total_spawns: int = pool.pool_size + 5
	for i: int in range(total_spawns):
		pool.spawn(Vector2(float(i) * 60.0, 180.0), "-%d" % (i + 1), Color.WHITE, false, false)

	var ids_unchanged: bool = pool._labels.size() == initial_ids.size()
	if ids_unchanged:
		for i: int in range(pool._labels.size()):
			if pool._labels[i].get_instance_id() != initial_ids[i]:
				ids_unchanged = false
				break

	_check(
		"zero_allocation_ring_buffer_reuse",
		pool.get_child_count() == initial_child_count
			and initial_child_count == pool.pool_size
			and ids_unchanged
			and pool._active_count == pool.pool_size
			and pool._labels[0].text == "-9",
		{
			"children": pool.get_child_count(),
			"pool_size": pool.pool_size,
			"active_count": pool._active_count,
			"slot0_text": pool._labels[0].text,
		},
	)

	pool.clear_all()
	pool._cursor = 0
	var origin := Vector2(320.0, 200.0)
	pool.spawn(origin, "-42", Color.WHITE, false, true)
	pool.spawn(origin, "-84", Color.YELLOW, false, true)
	var y0: float = pool._base_pos[0].y
	var y1: float = pool._base_pos[1].y
	var label_dy: float = pool._labels[0].position.y - pool._labels[1].position.y
	_check(
		"anti_overlap_vertical_stagger",
		y0 > y1
			and y0 - y1 >= (pool._labels[0].get_minimum_size().y + 8.0) * pool._labels[0].scale.y
			and is_equal_approx(label_dy, y0 - y1),
		{"y0": y0, "y1": y1, "label_dy": label_dy},
	)

	_check("processing_active_before_clear", pool.is_processing())
	pool.clear_all()
	var all_hidden: bool = true
	for lbl: Label in pool._labels:
		if lbl.visible:
			all_hidden = false
			break
	_check(
		"clear_all_hides_labels_and_stops_processing",
		all_hidden and not pool.is_processing() and pool._active_count == 0,
		{
			"all_hidden": all_hidden,
			"is_processing": pool.is_processing(),
			"active_count": pool._active_count,
		},
	)

	pool.queue_free()
	var summary := {
		"suite": "test_float_text_pool",
		"failure_count": failures.size(),
		"failures": failures,
	}
	print("FLOAT_TEXT_POOL_TEST_JSON=" + JSON.stringify(summary))
	get_tree().quit(1 if not failures.is_empty() else 0)
