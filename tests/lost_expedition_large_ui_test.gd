extends "res://tests/lost_expedition_review_test.gd"
## Re-run the same live quest using the Large interface in a landscape mobile-shaped frame.
func run(m: Node) -> void:
	large_choices = true
	await super.run(m)
