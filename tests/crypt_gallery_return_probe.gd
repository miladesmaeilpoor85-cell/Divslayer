extends "res://tests/arzhang_zal_return_test.gd"

func _follow(next: String) -> Dictionary:
	if main.world.key != "dungeon" or next != "forest":
		return await super._follow(next)
	# Known walkable upper gallery. Fixture starts here only after native
	# victory; observe actual compass + player collision, not human choice.
	var x := float(OS.get_environment("GALLERY_X"))
	main.player.global_position = Vector2(x if x > 0 else 850.0, 340.0)
	var marker := Game.compass_point("dungeon")
	check("keeps_exact_forest_gate_marker_" + Game.lang,
		marker.get("to") == "forest" and marker.get("pos") == Vector2(460.0, 790.0))
	await frames(9)
	var result := await super._follow(next)
	print("GALLERY_NATIVE_ROUTE ", Game.lang, " ", JSON.stringify(result))
	return result
