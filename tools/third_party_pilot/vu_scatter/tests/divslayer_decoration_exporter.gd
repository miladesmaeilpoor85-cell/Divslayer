extends RefCounted
## Strict, decoration-only bridge prototype. It never writes the project's map files.

const ALLOWED_KINDS := ["tree", "pine", "bush", "rock"]

static func export_layer(
    layer: Node2D,
    asset_map: Dictionary,
    object_metadata: Dictionary,
    map_size: Vector2
) -> Dictionary:
    var errors: Array[String] = []
    var objects: Array[Dictionary] = []

    for child in layer.get_children():
        if not child is Node2D or not child.has_meta("vu_scatter"):
            continue
        if not child is Sprite2D:
            errors.append("painted child is not a Sprite2D: " + str(child.name))
            continue

        var source_path := str(child.get_meta("vu_scatter"))
        if source_path.is_empty() or not asset_map.has(source_path):
            errors.append("source path is not in the explicit asset allowlist: " + source_path)
            continue

        var spec: Dictionary = asset_map[source_path]
        var sprite_id := str(spec.get("sprite", ""))
        var kind := str(spec.get("kind", ""))
        if not sprite_id.begins_with("g_") or not sprite_id.is_valid_filename():
            errors.append("sprite id is not an allowed g_ decoration id: " + sprite_id)
            continue
        if not ALLOWED_KINDS.has(kind):
            errors.append("kind is not allowed for this decoration exporter: " + kind)
            continue
        if not object_metadata.has(sprite_id):
            errors.append("sprite id is absent from Divslayer map_object_sprites.json: " + sprite_id)
            continue
        var meta: Variant = object_metadata[sprite_id]
        if not meta is Dictionary:
            errors.append("map-object metadata is not a dictionary: " + sprite_id)
            continue
        var pivot: Variant = meta.get("pivot")
        if not meta.has("w") or not meta.has("h") or not meta.has("logicalW") or not meta.has("logicalH") or not pivot is Array or pivot.size() != 2:
            errors.append("map-object metadata is missing required dimensions or pivot: " + sprite_id)
            continue
        if float(meta["w"]) <= 0.0 or float(meta["h"]) <= 0.0 or float(meta["logicalW"]) <= 0.0 or float(meta["logicalH"]) <= 0.0:
            errors.append("map-object metadata dimensions must be positive: " + sprite_id)
            continue
        if float(pivot[0]) < 0.0 or float(pivot[0]) > 1.0 or float(pivot[1]) < 0.0 or float(pivot[1]) > 1.0:
            errors.append("map-object pivot must be normalized between zero and one: " + sprite_id)
            continue
        if child.texture == null or child.texture.resource_path != source_path:
            errors.append("Sprite2D texture does not match its stored source path: " + source_path)
            continue
        if child.scale.distance_to(Vector2.ONE) > 0.0001 or absf(child.rotation) > 0.0001:
            errors.append("scaled or rotated prop cannot be represented by the current map-object schema: " + sprite_id)
            continue
        if child.flip_h or child.flip_v:
            errors.append("flipped prop cannot be represented by this pilot schema: " + sprite_id)
            continue
        if child.position.x < 0.0 or child.position.y < 0.0 or child.position.x > map_size.x or child.position.y > map_size.y:
            errors.append("prop is outside the declared map dimensions: " + sprite_id)
            continue

        var x := snappedf(child.position.x, 0.001)
        var y := snappedf(child.position.y, 0.001)
        objects.append({
            "sprite": sprite_id,
            "x": x,
            "y": y,
            "sort": y,
            "kind": kind,
            "isWall": false,
            "animated": false,
            "smoke": null
        })

    if not errors.is_empty():
        return {"ok": false, "errors": errors}

    objects.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        if float(a["y"]) != float(b["y"]):
            return float(a["y"]) < float(b["y"])
        if float(a["x"]) != float(b["x"]):
            return float(a["x"]) < float(b["x"])
        return str(a["sprite"]) < str(b["sprite"])
    )
    return {
        "ok": true,
        "payload": {
            "schemaVersion": 1,
            "objects": objects
        }
    }
