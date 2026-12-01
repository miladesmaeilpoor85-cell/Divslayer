extends SceneTree
## Isolated smoke test for the pinned Vu Scatter 2D Lite add-on.
## This does not open a Divslayer map or modify production files.

const LayerScript = preload("res://addons/vu_scatter_2d/nodes/scatter_layer_2d.gd")
const ItemScript = preload("res://addons/vu_scatter_2d/resources/scatter_item.gd")
const PaletteScript = preload("res://addons/vu_scatter_2d/resources/scatter_palette.gd")
const Placer = preload("res://addons/vu_scatter_2d/core/placer.gd")
const Sampler = preload("res://addons/vu_scatter_2d/core/sampler.gd")

func _initialize() -> void:
    call_deferred("_run")

func _fail(message: String) -> void:
    push_error("VU_SCATTER_PILOT_FAILED: " + message)
    quit(1)

func _run() -> void:
    var texture := load("res://tests/fixture.svg") as Texture2D
    if texture == null or texture.get_width() != 64 or texture.get_height() != 64:
        _fail("fixture SVG did not import as a 64x64 Texture2D")
        return

    var item = ItemScript.new()
    item.texture = texture
    item.enabled = true

    var palette = PaletteScript.new()
    palette.scale_min = 1.0
    palette.scale_max = 1.0
    palette.rotation_range_deg = 0.0
    palette.min_spacing = 18.0
    palette.density = 4.0

    var rng := RandomNumberGenerator.new()
    rng.seed = 73421

    var layer = LayerScript.new()
    layer.palette = palette
    root.add_child(layer)

    var placed: Node2D = Placer.build(item, palette, rng, Vector2(120.0, 80.0))
    if placed == null or not placed is Sprite2D:
        _fail("Placer.build did not return a Sprite2D for a texture item")
        return
    if placed.position != Vector2(120.0, 80.0):
        _fail("placed node position did not match the requested map-space position")
        return
    if not placed.has_meta("vu_scatter"):
        _fail("placed node is missing the vu_scatter source metadata")
        return
    if str(placed.get_meta("vu_scatter")) != "res://tests/fixture.svg":
        _fail("placed node source metadata is not the selected texture resource")
        return

    layer.add_child(placed)
    if layer.get_painted_props().size() != 1:
        _fail("ScatterLayer2D did not enumerate its painted child")
        return
    if not LayerScript.is_painted(placed):
        _fail("ScatterLayer2D.is_painted rejected a valid Placer output")
        return

    var sampler = Sampler.new(32.0)
    var anchor := Node2D.new()
    anchor.position = Vector2(50.0, 50.0)
    sampler.insert(anchor)
    if not sampler.has_within(Vector2(51.0, 51.0), 8.0):
        _fail("spatial hash missed a nearby existing prop")
        return
    sampler.remove(anchor)
    if sampler.has_within(Vector2(51.0, 51.0), 8.0):
        _fail("spatial hash still reported a removed prop")
        return

    var points: PackedVector2Array = sampler.sample(rng, Vector2(100.0, 100.0), 64.0, 48, 14.0)
    if points.is_empty():
        _fail("sampler returned no points for a non-empty brush request")
        return
    for i in points.size():
        if points[i].distance_to(Vector2(100.0, 100.0)) > 64.001:
            _fail("sampler returned a point outside the brush radius")
            return
        for j in range(i + 1, points.size()):
            if points[i].distance_to(points[j]) < 13.999:
                _fail("sampler violated minimum spacing between returned points")
                return

    print("VU_SCATTER_PILOT_PASSED: editor classes, Placer output, source metadata, layer enumeration and spatial sampler")
    quit(0)
