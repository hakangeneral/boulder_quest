extends Node

class_name AudioManager

## BOULDER QUEST - Ses Yöneticisi
## Müzik ve ses efektleri, havuz tabanlı oynatma, karışım kontrolü

signal music_changed(track_name: String)
signal volume_changed(bus: String, volume: float)

@export_group("Audio Bus Names")
@export var bus_master: String = "Master"
@export var bus_music: String = "Music"
@export var bus_sfx: String = "SFX"
@export var bus_ui: String = "UI"
@export var bus_ambience: String = "Ambience"

@export_group("Audio Streams")
@export var music_tracks: Array[AudioStream] = []
@export var sfx_dig: AudioStream = null
@export var sfx_diamond_collect: AudioStream = null
@export var sfx_stone_fall: AudioStream = null
@export var sfx_stone_roll: AudioStream = null
@export var sfx_explosion: AudioStream = null
@export var sfx_enemy_move: AudioStream = null
@export var sfx_enemy_death: AudioStream = null
@export var sfx_player_hurt: AudioStream = null
@export var sfx_player_death: AudioStream = null
@export var sfx_level_complete: AudioStream = null
@export var sfx_game_over: AudioStream = null
@export var sfx_button_click: AudioStream = null
@export var sfx_button_hover: AudioStream = null
@export var sfx_bomb_place: AudioStream = null
@export var sfx_bomb_tick: AudioStream = null
@export var sfx_exit_open: AudioStream = null
@export var sfx_key_collect: AudioStream = null
@export var sfx_door_open: AudioStream = null
@export var sfx_wall_hit: AudioStream = null

var _sfx_pool: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer = null
var _current_music: String = ""
var _music_fade_tween: Tween = null
var _sfx_pool_size: int = 16

func _ready() -> void:
	_setup_audio_buses()
	_create_music_player()
	_create_sfx_pool()
	_apply_saved_volumes()
	print("[AudioManager] Initialized")

func _setup_audio_buses() -> void:
	var audio_server = AudioServer
	
	if audio_server.get_bus_index(bus_master) == -1:
		audio_server.add_bus(audio_server.get_bus_count())
		audio_server.set_bus_name(audio_server.get_bus_count() - 1, bus_master)
	
	for bus_name in [bus_music, bus_sfx, bus_ui, bus_ambience]:
		if audio_server.get_bus_index(bus_name) == -1:
			var idx = audio_server.get_bus_count()
			audio_server.add_bus(idx)
			audio_server.set_bus_name(idx, bus_name)
			audio_server.set_bus_send(idx, audio_server.get_bus_index(bus_master), true)

func _create_music_player() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = bus_music
	_music_player.autoplay = false
	add_child(_music_player)

func _create_sfx_pool() -> void:
	for i in range(_sfx_pool_size):
		var player = AudioStreamPlayer.new()
		player.name = "SFXPlayer_" + str(i)
		player.bus = bus_sfx
		player.autoplay = false
		_sfx_pool.append(player)
		add_child(player)

func _apply_saved_volumes() -> void:
	set_bus_volume(bus_master, SaveManager.get_setting("master_volume", 1.0))
	set_bus_volume(bus_music, SaveManager.get_setting("music_volume", 0.7))
	set_bus_volume(bus_sfx, SaveManager.get_setting("sfx_volume", 0.8))

func play_music(track_name: String, fade_time: float = 1.0, loop: bool = true) -> void:
	var track_index = _find_music_track(track_name)
	if track_index == -1:
		push_warning("[AudioManager] Music track not found: ", track_name)
		return
	
	if _current_music == track_name and _music_player.playing:
		return
	
	if _music_fade_tween and _music_fade_tween.is_valid():
		_music_fade_tween.kill()
	
	if _music_player.playing:
		_music_fade_tween = create_tween()
		_music_fade_tween.tween_property(_music_player, "volume_db", -80.0, fade_time * 0.5)
		_music_fade_tween.tween_callback(_switch_music.bind(track_index, loop, fade_time * 0.5))
	else:
		_switch_music(track_index, loop, fade_time)

func _switch_music(track_index: int, loop: bool, fade_in_time: float) -> void:
	_music_player.stream = music_tracks[track_index]
	_music_player.volume_db = -80.0
	_music_player.play()
	
	_current_music = _get_track_name(track_index)
	
	var tween = create_tween()
	tween.tween_property(_music_player, "volume_db", 0.0, fade_in_time)
	music_changed.emit(_current_music)

func _get_track_name(index: int) -> String:
	return "Track_" + str(index)

func _find_music_track(name: String) -> int:
	for i in range(music_tracks.size()):
		if music_tracks[i].get_meta("name", "Track_" + str(i)) == name:
			return i
	return -1

func stop_music(fade_time: float = 1.0) -> void:
	if _music_fade_tween and _music_fade_tween.is_valid():
		_music_fade_tween.kill()
	
	if _music_player.playing:
		_music_fade_tween = create_tween()
		_music_fade_tween.tween_property(_music_player, "volume_db", -80.0, fade_time)
		_music_fade_tween.tween_callback(_music_player.stop.bind())
		_current_music = ""

func pause_music() -> void:
	_music_player.set_pause(true)

func resume_music() -> void:
	_music_player.set_pause(false)

func play_sfx(sfx_name: String, position: Vector2 = Vector2(0, 0), volume_db: float = 0.0, pitch_scale: float = 1.0) -> AudioStreamPlayer:
	var stream = _get_sfx_stream(sfx_name)
	if not stream:
		push_warning("[AudioManager] SFX not found: ", sfx_name)
		return null
	
	var player = _get_free_sfx_player()
	if not player:
		player = _sfx_pool[0]
	
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()
	
	return player

func _get_sfx_stream(name: String) -> AudioStream:
	match name:
		"dig": return sfx_dig
		"diamond_collect": return sfx_diamond_collect
		"stone_fall": return sfx_stone_fall
		"stone_roll": return sfx_stone_roll
		"explosion": return sfx_explosion
		"enemy_move": return sfx_enemy_move
		"enemy_death": return sfx_enemy_death
		"player_hurt": return sfx_player_hurt
		"player_death": return sfx_player_death
		"level_complete": return sfx_level_complete
		"game_over": return sfx_game_over
		"button_click": return sfx_button_click
		"button_hover": return sfx_button_hover
		"bomb_place": return sfx_bomb_place
		"bomb_tick": return sfx_bomb_tick
		"exit_open": return sfx_exit_open
		"key_collect": return sfx_key_collect
		"door_open": return sfx_door_open
		"wall_hit": return sfx_wall_hit
		_: return null

func _get_free_sfx_player() -> AudioStreamPlayer:
	for player in _sfx_pool:
		if not player.playing:
			return player
	return null

func play_sfx_at_node(sfx_name: String, node: Node, volume_db: float = 0.0) -> void:
	if node:
		play_sfx(sfx_name, node.global_position, volume_db)

func set_bus_volume(bus_name: String, volume: float) -> void:
	var bus_index = AudioServer.get_bus_index(bus_name)
	if bus_index != -1:
		var db = linear_to_db(volume)
		AudioServer.set_bus_volume_db(bus_index, db)
		volume_changed.emit(bus_name, volume)

func get_bus_volume(bus_name: String) -> float:
	var bus_index = AudioServer.get_bus_index(bus_name)
	if bus_index != -1:
		return db_to_linear(AudioServer.get_bus_volume_db(bus_index))
	return 1.0

func set_master_volume(volume: float) -> void:
	set_bus_volume(bus_master, volume)
	SaveManager.set_setting("master_volume", volume)

func set_music_volume(volume: float) -> void:
	set_bus_volume(bus_music, volume)
	SaveManager.set_setting("music_volume", volume)

func set_sfx_volume(volume: float) -> void:
	set_bus_volume(bus_sfx, volume)
	SaveManager.set_setting("sfx_volume", volume)

func linear_to_db(linear: float) -> float:
	if linear <= 0.0:
		return -80.0
	return 20.0 * log10(linear)

func db_to_linear(db: float) -> float:
	return pow(10.0, db / 20.0)

func play_dig_sound() -> void:
	play_sfx("dig", Vector2(0, 0), -3.0, randf_range(0.9, 1.1))

func play_diamond_collect(diamond_type: String = "normal") -> void:
	var pitch = match diamond_type:
		"normal": 1.0
		"rare": 1.2
		"bonus": 1.4
		"secret": 1.6
		_: 1.0
	play_sfx("diamond_collect", Vector2(0, 0), 0.0, pitch)

func play_stone_fall() -> void:
	play_sfx("stone_fall", Vector2(0, 0), -6.0, randf_range(0.8, 1.0))

func play_stone_roll() -> void:
	play_sfx("stone_roll", Vector2(0, 0), -6.0, randf_range(0.9, 1.1))

func play_explosion(intensity: float = 1.0) -> void:
	play_sfx("explosion", Vector2(0, 0), lerp(-12.0, 0.0, intensity))

func play_enemy_move() -> void:
	play_sfx("enemy_move", Vector2(0, 0), -12.0, randf_range(0.9, 1.1))

func play_enemy_death() -> void:
	play_sfx("enemy_death", Vector2(0, 0), -3.0, randf_range(0.8, 1.0))

func play_player_hurt() -> void:
	play_sfx("player_hurt", Vector2(0, 0), 0.0)

func play_player_death() -> void:
	play_sfx("player_death", Vector2(0, 0), 0.0)

func play_level_complete() -> void:
	play_sfx("level_complete", Vector2(0, 0), 3.0)

func play_game_over() -> void:
	play_sfx("game_over", Vector2(0, 0), 0.0)

func play_button_click() -> void:
	play_sfx("button_click", Vector2(0, 0), -3.0)

func play_button_hover() -> void:
	play_sfx("button_hover", Vector2(0, 0), -12.0)

func play_bomb_place() -> void:
	play_sfx("bomb_place", Vector2(0, 0), -3.0)

func play_bomb_tick() -> void:
	play_sfx("bomb_tick", Vector2(0, 0), -6.0)

func play_exit_open() -> void:
	play_sfx("exit_open", Vector2(0, 0), 0.0)

func play_key_collect() -> void:
	play_sfx("key_collect", Vector2(0, 0), 0.0)

func play_door_open() -> void:
	play_sfx("door_open", Vector2(0, 0), 0.0)

func play_wall_hit() -> void:
	play_sfx("wall_hit", Vector2(0, 0), -6.0)