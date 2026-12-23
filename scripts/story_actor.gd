extends Node2D
## Presentation of a real map-authored NPC. Game/Main remain the sole
## authority for dialogue, availability, quests, choices, rewards and saves.
const Fx = preload("res://scripts/fx/fx.gd")

@export var actor_map_key := ""
@export var actor_id := ""
@export var actor_look := ""
@export var actor_name_en := ""

func prepare_actor(map_key: String, actor: Dictionary) -> bool:
	var expected_id := str(actor.get("id", ""))
	var expected_feet := Vector2(float(actor["x"]) + float(actor.get("w", 26)) * 0.5,
		float(actor["y"]) + float(actor.get("h", 34)))
	if actor_map_key != map_key or actor_id != expected_id or actor_look != str(actor.get("look", expected_id)) 			or actor_name_en != str(actor.get("_en", actor.get("name", expected_id))) or position != expected_feet 			or str(get_meta("id", "")) != actor_id or str(get_meta("name_en", "")) != actor_name_en:
		return false
	var spr := get_node_or_null("CharacterSprite") as AnimatedSprite2D
	var label := get_node_or_null("NamePlate") as Label
	var hint := get_node_or_null("TalkHint") as Node2D
	if spr == null or spr.sprite_frames == null or not spr.sprite_frames.has_animation("idle_down") or label == null or hint == null:
		return false
	# Scene owns the painted sprite, frames, name and cue nodes. The
	# common runtime theme and language settings remain live.
	add_to_group("npcs")
	Fx.shadow_for(self, 26, 34, 0.34)
	label.text = Game.t(actor_name_en)
	label.add_theme_font_override("font", UI.font_bold)
	label.add_theme_stylebox_override("normal", UI.box(Color(0.06, 0.04, 0.03, 0.55), Color(UI.GOLD, 0.35), 1, 7, 6))
	label.reset_size()
	label.position = Vector2(-label.size.x * 0.5, -66 - float(get_meta("lift", 0.0)))
	return true
