class_name DivslayerSfxBank
extends Node
## CC0-1.0 SFX bank for Divslayer combat, UI, and quest cues.
## Uses native Godot 4 AudioStreamRandomizer + pooled AudioStreamPlayer nodes
## (zero third-party SoundManager dependency, mobile GL Compatibility safe).

const CC0_SFX_DIR: String = "res://assets/third_party/cc0/sfx/"
const SFX_BUS: String = "SFX"
const FALLBACK_BUS: String = "Master"
const PITCH_MIN: float = 0.94
const PITCH_MAX: float = 1.06
const RANDOM_PITCH_RATIO: float = 1.06
const POOL_SIZE: int = 8

const CUE_TO_CC0_PATH: Dictionary = {
	"sword_swing": CC0_SFX_DIR + "kenney_rpg_drawKnife1.ogg",
	"heavy_slam": CC0_SFX_DIR + "kenney_impact_impactPlate_heavy_000.ogg",
	"fire_breath": CC0_SFX_DIR + "spritepilot_fire_breath.ogg",
	"crit_hit": CC0_SFX_DIR + "kenney_impact_impactMetal_heavy_000.ogg",
	"parry_clang": CC0_SFX_DIR + "kenney_impact_impactMetal_medium_001.ogg",
	"potion_drink": CC0_SFX_DIR + "spritepilot_potion_drink.ogg",
	"quest_start": CC0_SFX_DIR + "spritepilot_quest_start.ogg",
	"quest_complete": CC0_SFX_DIR + "spritepilot_quest_complete.ogg",
	"ui_tap": CC0_SFX_DIR + "kenney_rpg_metalClick.ogg",
}

const CUE_TO_SFX_FALLBACK: Dictionary = {
	"sword_swing": "swing",
	"heavy_slam": "heavy",
	"fire_breath": "nova",
	"crit_hit": "crit",
	"parry_clang": "clank",
	"potion_drink": "potion",
	"quest_start": "quest",
	"quest_complete": "victory",
	"ui_tap": "ui",
}

const CUE_TO_SYNTH_FALLBACK: Dictionary = {
	"quest_complete": "levelup",
}

var _exists_cache: Dictionary = {}
var _stream_cache: Dictionary = {}
var _randomizer_cache: Dictionary = {}
var _player_pool: Array[AudioStreamPlayer] = []
var _next_pool_index: int = 0


func _ready() -> void:
	_ensure_player_pool()


func has_cc0_cue(cue: String) -> bool:
	if not CUE_TO_CC0_PATH.has(cue):
		return false
	var path: String = str(CUE_TO_CC0_PATH[cue])
	if not _exists_cache.has(path):
		_exists_cache[path] = ResourceLoader.exists(path)
	return bool(_exists_cache[path])


func clear_cache() -> void:
	_exists_cache.clear()
	_stream_cache.clear()
	_randomizer_cache.clear()


func play_cue(cue: String, vol_db: float = 0.0) -> bool:
	var randomizer: AudioStreamRandomizer = _get_cached_randomizer(cue)
	if randomizer != null:
		if _play_via_native_pool(randomizer, vol_db):
			return true
	return _play_via_sfx_fallback(cue, vol_db)


func _get_cached_stream(cue: String) -> AudioStream:
	if not has_cc0_cue(cue):
		return null
	var path: String = str(CUE_TO_CC0_PATH[cue])
	if _stream_cache.has(path):
		var cached: Variant = _stream_cache[path]
		if cached is AudioStream:
			return cached as AudioStream
		return null
	var loaded: Resource = ResourceLoader.load(path)
	if loaded is AudioStream:
		_stream_cache[path] = loaded
		return loaded as AudioStream
	_exists_cache[path] = false
	return null


func _get_cached_randomizer(cue: String) -> AudioStreamRandomizer:
	if _randomizer_cache.has(cue):
		return _randomizer_cache[cue] as AudioStreamRandomizer
	var stream: AudioStream = _get_cached_stream(cue)
	if stream == null:
		return null
	var randomizer: AudioStreamRandomizer = AudioStreamRandomizer.new()
	randomizer.random_pitch = RANDOM_PITCH_RATIO
	randomizer.random_volume_offset_db = 0.0
	randomizer.add_stream(0, stream, 1.0)
	_randomizer_cache[cue] = randomizer
	return randomizer


func _ensure_player_pool() -> void:
	if not _player_pool.is_empty():
		return
	for i: int in range(POOL_SIZE):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "SfxPoolPlayer_%d" % i
		add_child(player)
		_player_pool.append(player)


func _resolve_bus_name() -> String:
	if AudioServer.get_bus_index(SFX_BUS) != -1:
		return SFX_BUS
	return FALLBACK_BUS


func _acquire_player() -> AudioStreamPlayer:
	_ensure_player_pool()
	for player: AudioStreamPlayer in _player_pool:
		if is_instance_valid(player) and not player.playing:
			return player
	var stolen: AudioStreamPlayer = _player_pool[_next_pool_index]
	_next_pool_index = (_next_pool_index + 1) % _player_pool.size()
	return stolen


func _play_via_native_pool(stream: AudioStream, vol_db: float) -> bool:
	if not is_inside_tree():
		return false
	var player: AudioStreamPlayer = _acquire_player()
	if player == null:
		return false
	player.stop()
	player.bus = _resolve_bus_name()
	player.stream = stream
	player.volume_db = vol_db
	player.play()
	return true


func _play_via_sfx_fallback(cue: String, vol_db: float) -> bool:
	var sfx: Node = _get_autoload("/root/Sfx")
	if sfx == null or not sfx.has_method("play"):
		return false
	var primary_key: String = str(CUE_TO_SFX_FALLBACK.get(cue, cue))
	var pitch_jitter: float = (PITCH_MAX - PITCH_MIN) * 0.5
	if sfx.has_method("has_sound") and bool(sfx.call("has_sound", primary_key)):
		sfx.call("play", primary_key, vol_db, pitch_jitter)
		return true
	if CUE_TO_SYNTH_FALLBACK.has(cue):
		var synth_key: String = str(CUE_TO_SYNTH_FALLBACK[cue])
		if sfx.has_method("has_sound") and bool(sfx.call("has_sound", synth_key)):
			sfx.call("play", synth_key, vol_db, pitch_jitter)
			return true
	return false


func _get_autoload(node_path: String) -> Node:
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null(node_path)
