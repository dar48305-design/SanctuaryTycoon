extends Node

## Optional runtime loader for private local_assets/ (sprites + SFX) with safe placeholder fallback.

signal mute_changed(is_muted: bool)

const SEARCH_ROOTS: Array[String] = [
	"user://local_assets/",
	"res://local_assets/"
]
const SFX_POOL_SIZE := 4

var is_muted: bool = false

var _texture_cache: Dictionary = {}
var _missing_textures: Dictionary = {}
var _sfx_cache: Dictionary = {}
var _missing_sfx: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0


func _ready() -> void:
	for i in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer_%d" % i
		add_child(player)
		_sfx_players.append(player)


func get_texture(rel_path: String) -> Texture2D:
	if rel_path.is_empty() or _missing_textures.has(rel_path):
		return null
	if _texture_cache.has(rel_path):
		return _texture_cache[rel_path] as Texture2D

	var resolved := _find_existing_path(rel_path)
	if resolved.is_empty():
		_missing_textures[rel_path] = true
		return null

	var abs_path := ProjectSettings.globalize_path(resolved)
	var img := Image.load_from_file(abs_path)
	if img == null or img.is_empty():
		_missing_textures[rel_path] = true
		return null

	var tex := ImageTexture.create_from_image(img)
	_texture_cache[rel_path] = tex
	return tex


func get_sfx_stream(sfx_name: String) -> AudioStream:
	if sfx_name.is_empty() or _missing_sfx.has(sfx_name):
		return null
	if _sfx_cache.has(sfx_name):
		return _sfx_cache[sfx_name] as AudioStream

	var ogg_path := _find_existing_path("audio/%s.ogg" % sfx_name)
	if not ogg_path.is_empty():
		var abs_ogg := ProjectSettings.globalize_path(ogg_path)
		var ogg_stream := AudioStreamOggVorbis.load_from_file(abs_ogg)
		if ogg_stream != null:
			_sfx_cache[sfx_name] = ogg_stream
			return ogg_stream

	var mp3_path := _find_existing_path("audio/%s.mp3" % sfx_name)
	if not mp3_path.is_empty():
		var bytes := FileAccess.get_file_as_bytes(mp3_path)
		if not bytes.is_empty():
			var mp3_stream := AudioStreamMP3.new()
			mp3_stream.data = bytes
			_sfx_cache[sfx_name] = mp3_stream
			return mp3_stream

	_missing_sfx[sfx_name] = true
	return null


func play_sfx(sfx_name: String, volume_db: float = -4.0) -> void:
	if is_muted or _sfx_players.is_empty():
		return
	var stream := get_sfx_stream(sfx_name)
	if stream == null:
		return
	var player: AudioStreamPlayer = _sfx_players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _sfx_players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.play()


func set_muted(muted: bool) -> void:
	if is_muted == muted:
		return
	is_muted = muted
	mute_changed.emit(is_muted)


func toggle_muted() -> bool:
	set_muted(not is_muted)
	return is_muted


func clear_cache() -> void:
	_texture_cache.clear()
	_missing_textures.clear()
	_sfx_cache.clear()
	_missing_sfx.clear()


func _find_existing_path(rel_path: String) -> String:
	for root in SEARCH_ROOTS:
		var candidate := root + rel_path
		if FileAccess.file_exists(candidate):
			return candidate
	return ""
