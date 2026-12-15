extends SceneTree
## Isolated smoke test for the pinned Vu Scatter 2D Lite add-on and strict map-object export prototype.
## This does not open a Divslayer map or modify production files.

const LayerScript = preload("res://addons/vu_scatter_2d/nodes/scatter_layer_2d.gd")
const ItemScript = preload("res://addons/vu_scatter_2d/resources/scatter_item.gd")
const PaletteScript = preload("res://addons/vu_scatter_2d/resources/scatter_palette.gd")
const Placer = preload("res://addons/vu_scatter_2d/core/placer.gd")
const Sampler = preload("res://addons/vu_scatter_2d/core/sampler.gd")
const Exporter = preload("res://tests/divslayer_decoration_exporter.gd")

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

    # A narrowly allowlisted, decoration-only export maps a known source to a
    # current Divslayer-style map-object record. No gameplay/physics fields pass through.
    var object_metadata: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/map_object_sprites.json"))
    if not object_metadata is Dictionary or not object_metadata.has("g_oak"):
        _fail("real Divslayer map_object_sprites.json does not expose g_oak")
        return
    var oak_meta: Dictionary = object_metadata["g_oak"]
    if not oak_meta.has("w") or not oak_meta.has("h") or not oak_meta.has("logicalW") or not oak_meta.has("logicalH") or not oak_meta.has("pivot"):
        _fail("g_oak metadata does not match the real world.gd object requirements")
        return
    var asset_map := {
        "res://tests/fixture.svg": {"sprite": "g_oak", "kind": "tree"}
    }
    var export_result: Dictionary = Exporter.export_layer(layer, asset_map, object_metadata, Vector2(900.0, 650.0))
    if not export_result.get("ok", false):
        _fail("valid decoration layer was rejected by the JSON exporter: " + str(export_result.get("errors", [])))
        return
    var payload: Dictionary = export_result["payload"]
    var json_round_trip: Variant = JSON.parse_string(JSON.stringify(payload))
    if not json_round_trip is Dictionary or not json_round_trip.has("objects") or json_round_trip["objects"].size() != 1:
        _fail("exported decoration payload did not survive a JSON round trip")
        return
    var record: Dictionary = json_round_trip["objects"][0]
    var expected_keys := ["animated", "isWall", "kind", "smoke", "sort", "sprite", "x", "y"]
    var actual_keys: Array = record.keys()
    expected_keys.sort()
    actual_keys.sort()
    if actual_keys != expected_keys:
        _fail("exporter emitted unexpected fields: " + str(actual_keys))
        return
    if record["sprite"] != "g_oak" or record["kind"] != "tree" or record["x"] != 120.0 or record["y"] != 80.0 or record["sort"] != 80.0:
        _fail("exported sprite identity or position is incorrect: " + str(record))
        return
    if record["isWall"] != false or record["animated"] != false or record["smoke"] != null:
        _fail("decoration exporter emitted non-decoration gameplay state")
        return

    # Unknown sprite IDs must be rejected against the real project metadata.
    var unknown_map := {
        "res://tests/fixture.svg": {"sprite": "g_not_in_project", "kind": "tree"}
    }
    var unknown_rejected: Dictionary = Exporter.export_layer(layer, unknown_map, object_metadata, Vector2(900.0, 650.0))
    if unknown_rejected.get("ok", true):
        _fail("exporter accepted a sprite ID absent from Divslayer metadata")
        return

    # A transform the existing JSON schema cannot represent must be rejected,
    # never silently approximated.
    placed.scale = Vector2(1.2, 1.2)
    var rejected: Dictionary = Exporter.export_layer(layer, asset_map, object_metadata, Vector2(900.0, 650.0))
    if rejected.get("ok", true):
        _fail("exporter accepted a scaled prop that the current map schema cannot represent")
        return
    placed.scale = Vector2.ONE

    print("VU_SCATTER_PILOT_PASSED: editor classes, Placer, metadata, layer, sampler and strict JSON decoration export")
    quit(0)
