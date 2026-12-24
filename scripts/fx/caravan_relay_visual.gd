extends Node2D
## Visual-only cargo. Its origin is the physical interact/carry feet anchor.
## The controller owns interaction distance, move state, save state and visibility.
## No collision shape; no interaction or reward is created by this prefab.

var mode := "source"
var variant := "provisions"

func _ready() -> void:
	$Body/SealGlyph.draw.connect(_draw_glyph)
	_apply_mode()
	_apply_variant()

func set_mode(value: String) -> void:
	mode = value
	if is_node_ready():
		_apply_mode()

## Provision grain-mark vs repair wheel-mark; no color-only distinction.
func set_variant(value: String) -> void:
	variant = value
	if is_node_ready():
		_apply_variant()

func _apply_mode() -> void:
	var body: Node2D = $Body
	body.visible = mode != "inactive"
	body.position = Vector2(0, -38) if mode == "carried" else Vector2.ZERO
	body.scale = Vector2.ONE * (0.80 if mode == "carried" else 1.0)
	# Held cargo is visually above its owner while stationary crates y-sort normally.
	body.z_index = 1 if mode == "carried" else 0
	queue_redraw()

func _apply_variant() -> void:
	var repair := variant == "contract" or variant == "repair"
	$Body/SealCloth.color = Color8(40, 100, 89) if repair else Color8(144, 64, 42)
	$Body/SealGlyph.queue_redraw()

func _draw() -> void:
	if mode == "carried" or mode == "inactive":
		return
	# A subdued, actual crate-sized shadow only; not a larger fake collider.
	draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, 16.0, Color(0.13, 0.10, 0.08, 0.22))
	draw_set_transform(Vector2.ZERO)

func _draw_glyph() -> void:
	var seal: Node2D = $Body/SealGlyph
	var ink := Color8(245, 221, 175)
	if variant == "contract" or variant == "repair":
		seal.draw_arc(Vector2.ZERO, 3.1, 0.0, TAU, 18, ink, 0.9, true)
		seal.draw_line(Vector2(-2.8, 0), Vector2(2.8, 0), ink, 0.8, true)
		seal.draw_line(Vector2(0, -2.8), Vector2(0, 2.8), ink, 0.8, true)
	else:
		# Three strokes on the tied sack tag: a wheat/food mark.
		seal.draw_line(Vector2(0, -3.2), Vector2(0, 3.1), ink, 0.85, true)
		for y in [-1.4, 0.4]:
			seal.draw_line(Vector2(0, y), Vector2(-2.6, y - 1.4), ink, 0.8, true)
			seal.draw_line(Vector2(0, y), Vector2(2.6, y - 1.4), ink, 0.8, true)
