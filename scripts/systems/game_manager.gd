extends Node

class_name GameManager

## BOULDER QUEST - Ana Oyun Yöneticisi
## Oyun durumu, seviye geçişleri, skor, can, patlayıcı yönetimi

signal game_started(level_id: int)
signal game_paused()
signal game_resumed()
signal game_over(victory: bool, stats: Dictionary)
signal level_completed(level_id: int, stats: Dictionary)
signal player_died()
signal player_respawned()
signal score_changed(new_score: int)
signal lives_changed(new_lives: int)
signal bombs_changed(new_bombs: int)
signal diamonds_changed(collected: int, required: int)
signal time_changed(remaining: float)
signal chain_depth_changed(depth: int)

enum GameState {
	MAIN_MENU,
	PLAYING,
	PAUSED,
	LEVEL_COMPLETE,
	GAME_OVER,
	LEVEL_TRANSITION
}

@export_group("Game Configuration")
@export var max_lives: int = 3
@export var start_bombs: int = 3
@export var base_time_per_level: float = 300.0
@export var time_bonus_per_diamond: float = 5.0
@export var score_per_diamond: int = 100
@export var score_per_rare_diamond: int = 500
@export var score_per_bonus_diamond: int = 1000
@export var score_per_secret_diamond: int = 2000
@export var score_per_enemy_kill: int = 200
@export var score_time_bonus_multiplier: float = 10.0

@export_group("Difficulty Scaling")
@export var enemy_speed_multiplier_per_level: float = 1.02
@export var time_reduction_per_level: float = 2.0
@export var diamond_requirement_increase_per_level: int = 1

var current_state: GameState = GameState.MAIN_MENU
var current_level_id: int = 1
var score: int = 0
var lives: int = 3
var bombs: int = 3
var diamonds_collected: int = 0
var diamonds_required: int = 0
var level_start_time: float = 0.0
var level_elapsed_time: float = 0.0
var total_play_time: float = 0.0

var _level_data: Dictionary = {}
var _is_processing_level_end: bool = false
var _player: Node = null
var _input_connected: bool = false
var _current_chain_depth: int = 0

func _ready() -> void:
	initialize_game()
	_setup_signal_connections()
	print("[GameManager] Initialized")

func _setup_signal_connections() -> void:
	# LevelManager sinyalleri
	LevelManager.level_loaded.connect(_on_level_loaded)
	LevelManager.level_unloaded.connect(_on_level_unloaded)
	
	# InputManager sinyalleri (Player'a yönlendirilecek)
	InputManager.move_input.connect(_on_move_input)
	InputManager.action_dig_pressed.connect(_on_dig_pressed)
	InputManager.action_bomb_pressed.connect(_on_bomb_pressed)
	InputManager.action_pause_pressed.connect(_on_pause_pressed)
	
	# PhysicsManager sinyalleri
	PhysicsManager.stone_hit_entity.connect(_on_stone_hit_entity)
	PhysicsManager.stone_fell.connect(_on_stone_fell)
	PhysicsManager.explosion_occurred.connect(_on_physics_explosion)
	
	# ExplosionManager sinyalleri
	ExplosionManager.bomb_exploded.connect(_on_bomb_exploded)
	ExplosionManager.chain_explosion.connect(_on_chain_explosion)
	ExplosionManager.chain_ended.connect(_on_chain_ended)
	
	_input_connected = true

func _on_level_loaded(level_data: Dictionary) -> void:
	diamonds_required = level_data.get("diamonds_required", get_required_diamonds(current_level_id))
	diamonds_collected = 0
	diamonds_changed.emit(diamonds_collected, diamonds_required)
	
	# Oyuncuyu başlangıç pozisyonuna yerleştir
	call_deferred("_spawn_player", level_data)

func _spawn_player(level_data: Dictionary) -> void:
	var player_start = level_data.get("player_start", Vector2i(1, 1))
	
	# Player node'unu bul
	_player = get_tree().get_first_node_in_group("player")
	if not _player:
		print("[GameManager] ERROR: Player not found in group!")
		return
	
	_player.set_grid_position(player_start)
	_player.activate()
	
	# Player sinyallerini bağla
	_player.moved.connect(_on_player_moved)
	_player.dug.connect(_on_player_dug)
	_player.diamond_collected.connect(_on_diamond_collected)
	_player.bomb_placed.connect(_on_bomb_placed)
	_player.hurt.connect(_on_player_hurt)
	_player.died.connect(_on_player_died)

func _on_level_unloaded() -> void:
	if _player:
		_player.deactivate()
		_player.moved.disconnect(_on_player_moved)
		_player.dug.disconnect(_on_player_dug)
		_player.diamond_collected.disconnect(_on_diamond_collected)
		_player.bomb_placed.disconnect(_on_bomb_placed)
		_player.hurt.disconnect(_on_player_hurt)
		_player.died.disconnect(_on_player_died)
	_player = null

func _on_move_input(direction: Vector2i) -> void:
	if current_state == GameState.PLAYING && _player && _player.has_method("try_move"):
		_player.try_move(direction)

func _on_dig_pressed() -> void:
	if current_state == GameState.PLAYING && _player && _player.has_method("try_dig"):
		var player_pos = _player.get_grid_position()
		var target_pos = player_pos + _get_last_move_direction()
		_player.try_dig(target_pos)

func _on_bomb_pressed() -> void:
	if current_state == GameState.PLAYING && _player && _player.has_method("place_bomb"):
		_player.place_bomb()

func _on_pause_pressed() -> void:
	if current_state == GameState.PLAYING:
		pause_game()
	elif current_state == GameState.PAUSED:
		resume_game()

func _get_last_move_direction() -> Vector2i:
	if _player && _player.has_method("get_last_move_direction"):
		return _player.get_last_move_direction()
	return Vector2i(0, 1)

func _on_player_moved(new_position: Vector2i) -> void:
    pass  # Gerekirse ek mantık eklenebilir

func _on_player_dug(position: Vector2i, tile_type: int) -> void:
    pass  # Kazma sesi Player'da çalınıyor

func _on_diamond_collected(diamond_type: String) -> void:
	add_diamond(diamond_type)

func _on_bomb_placed(position: Vector2i) -> void:
    pass  # Patlayıcı sesi Player'da çalınıyor

func _on_player_hurt(damage: int) -> void:
    pass  # Can azaltma lose_life() içinde

func _on_player_died() -> void:
	lose_life()

# PhysicsManager sinyal işleyicileri
func _on_stone_hit_entity(position: Vector2i, entity_type: String) -> void:
	match entity_type:
		"player":
			if _player && not _player.is_invincible:
				_player.take_damage(1)
		"enemy":
			var enemy = _get_enemy_at(position)
			if enemy && enemy.has_method("take_damage"):
				enemy.take_damage(1, "stone_crush")
				AudioManager.play_enemy_death()
				add_score(score_per_enemy_kill)

func _on_stone_fell(old_pos: Vector2i, new_pos: Vector2i) -> void:
	# Taş düştü, altındaki varlığı kontrol et
	var entity_below = _check_entity_at(new_pos + Vector2i(0, 1))
	if entity_below:
		_on_stone_hit_entity(new_pos, entity_below)

func _check_entity_at(position: Vector2i) -> String:
	if not _level_manager:
		return ""
	var tile = LevelManager.get_tile(position)
	if tile in [LevelManager.TILE_ENEMY_BASIC, LevelManager.TILE_ENEMY_EXPLOSIVE, LevelManager.TILE_ENEMY_ARMORED, LevelManager.TILE_ENEMY_BOSS]:
		return "enemy"
	if _player && _player.get_grid_position() == position:
		return "player"
	return ""

func _get_enemy_at(position: Vector2i) -> Node:
	var enemies = get_tree().get_nodes_in_group("enemies")
	for e in enemies:
		if e.has_method("get_grid_position") && e.get_grid_position() == position:
			return e
	return null

# ExplosionManager sinyal işleyicileri
func _on_bomb_exploded(position: Vector2i, radius: int, chain_count: int) -> void:
	# Patlayıcı patladı, fizik patlaması tetikle
	PhysicsManager.trigger_explosion(position, radius)
	AudioManager.play_explosion(1.0)

func _on_chain_explosion(start_pos: Vector2i, chain_positions: Array[Vector2i], depth: int) -> void:
	# Zincirleme patlama derinliğini takip et
	_current_chain_depth = depth
	chain_depth_changed.emit(depth)
	
	# Zincirleme patlama - varlıkları etkile
	for pos in chain_positions:
		var entity = _check_entity_at(pos)
		if entity:
			_on_stone_hit_entity(pos, entity)

func _on_chain_ended() -> void:
	# Zincir bitti, derinliği sıfırla
	_current_chain_depth = 0
	chain_depth_changed.emit(0)

func _on_physics_explosion(center: Vector2i, radius: int, affected_tiles: Array[Vector2i], destroyed_diamonds: Array[Dictionary]) -> void:
	# Fizik patlaması - varlıkları etkile
	for pos in affected_tiles:
		var entity = _check_entity_at(pos)
		if entity:
			_on_stone_hit_entity(pos, entity)
	
	# Yok edilen elmaslar için puan ver
	for diamond_info in destroyed_diamonds:
		var diamond_type = diamond_info.get("type", "normal")
		add_diamond(diamond_type)
		AudioManager.play_diamond_collect(diamond_type)

func initialize_game() -> void:
	current_state = GameState.MAIN_MENU
	current_level_id = 1
	score = 0
	lives = max_lives
	bombs = start_bombs
	diamonds_collected = 0
	diamonds_required = 0
	level_start_time = 0.0
	level_elapsed_time = 0.0
	total_play_time = 0.0
	_is_processing_level_end = false

func start_new_game() -> void:
	initialize_game()
	current_state = GameState.PLAYING
	level_start_time = Time.get_ticks_msec() / 1000.0
	game_started.emit(current_level_id)
	LevelManager.load_level(current_level_id)
	UIManager.show_menu("hud")

func continue_game() -> void:
	var save_data = SaveManager.load_game()
	if save_data:
		load_from_save(save_data)
		current_state = GameState.PLAYING
		level_start_time = Time.get_ticks_msec() / 1000.0
		game_started.emit(current_level_id)
		LevelManager.load_level(current_level_id)
		UIManager.show_menu("hud")
	else:
		start_new_game()

func load_from_save(save_data: Dictionary) -> void:
	current_level_id = save_data.get("current_level", 1)
	score = save_data.get("score", 0)
	lives = save_data.get("lives", max_lives)
	bombs = save_data.get("bombs", start_bombs)
	total_play_time = save_data.get("total_play_time", 0.0)
	
	var level_progress = save_data.get("level_progress", {})
	var current_progress = level_progress.get(str(current_level_id), {})
	diamonds_collected = current_progress.get("diamonds_collected", 0)

func pause_game() -> void:
	if current_state == GameState.PLAYING:
		current_state = GameState.PAUSED
		level_elapsed_time = (Time.get_ticks_msec() / 1000.0) - level_start_time
		get_tree().paused = true
		game_paused.emit()

func resume_game() -> void:
	if current_state == GameState.PAUSED:
		current_state = GameState.PLAYING
		level_start_time = (Time.get_ticks_msec() / 1000.0) - level_elapsed_time
		get_tree().paused = false
		game_resumed.emit()

func add_score(points: int) -> void:
	score += points
	score_changed.emit(score)

func add_diamond(diamond_type: String = "normal") -> void:
	diamonds_collected += 1
	var points = match diamond_type:
		"normal": score_per_diamond
		"rare": score_per_rare_diamond
		"bonus": score_per_bonus_diamond
		"secret": score_per_secret_diamond
		_: score_per_diamond
	add_score(points)
	diamonds_changed.emit(diamonds_collected, diamonds_required)
	check_level_completion()

func check_level_completion() -> void:
	if diamonds_collected >= diamonds_required:
		LevelManager.open_exit()
		AudioManager.play_exit_open()

func add_bomb(count: int = 1) -> void:
	bombs += count
	bombs_changed.emit(bombs)

func use_bomb() -> bool:
	if bombs > 0:
		bombs -= 1
		bombs_changed.emit(bombs)
		return true
	return false

func lose_life() -> void:
	lives -= 1
	lives_changed.emit(lives)
	if lives <= 0:
		game_over(false)
	else:
		player_died.emit()
		call_deferred("respawn_player")

func respawn_player() -> void:
	if current_state == GameState.PLAYING && _player:
		player_respawned.emit()
		level_start_time = Time.get_ticks_msec() / 1000.0
		level_elapsed_time = 0.0
		_player.respawn()

func game_over(victory: bool) -> void:
	if _is_processing_level_end:
		return
	_is_processing_level_end = true
	
	current_state = GameState.GAME_OVER
	get_tree().paused = true
	UIManager.hide_menu("hud")
	
	var stats = {
		"score": score,
		"level": current_level_id,
		"diamonds_collected": diamonds_collected,
		"diamonds_required": diamonds_required,
		"time_elapsed": level_elapsed_time,
		"lives_remaining": lives,
		"bombs_remaining": bombs,
		"victory": victory
	}
	
	game_over.emit(victory, stats)
	save_game()

func level_complete() -> void:
	if _is_processing_level_end:
		return
	_is_processing_level_end = true
	
	current_state = GameState.LEVEL_COMPLETE
	level_elapsed_time = (Time.get_ticks_msec() / 1000.0) - level_start_time
	total_play_time += level_elapsed_time
	
	var time_bonus = max(0, int((base_time_per_level - level_elapsed_time) * score_time_bonus_multiplier))
	add_score(time_bonus)
	
	var stats = {
		"score": score,
		"level": current_level_id,
		"diamonds_collected": diamonds_collected,
		"diamonds_required": diamonds_required,
		"time_elapsed": level_elapsed_time,
		"time_bonus": time_bonus,
		"lives_remaining": lives,
		"bombs_remaining": bombs
	}
	
	level_completed.emit(current_level_id, stats)
	
	SaveManager.update_level_progress(current_level_id, {
		"completed": true,
		"score": score,
		"diamonds_collected": diamonds_collected,
		"time_elapsed": level_elapsed_time
	})
	
	if current_level_id < LevelManager.get_total_levels():
		current_level_id += 1
		save_game()
		await get_tree().create_timer(2.0).timeout
		load_next_level()
	else:
		game_over(true)

func load_next_level() -> void:
	_is_processing_level_end = false
	current_state = GameState.LEVEL_TRANSITION
	level_start_time = Time.get_ticks_msec() / 1000.0
	level_elapsed_time = 0.0
	diamonds_collected = 0
	LevelManager.load_level(current_level_id)
	current_state = GameState.PLAYING
	game_started.emit(current_level_id)

func restart_level() -> void:
	_is_processing_level_end = false
	level_start_time = Time.get_ticks_msec() / 1000.0
	level_elapsed_time = 0.0
	diamonds_collected = 0
	LevelManager.reload_current_level()
	current_state = GameState.PLAYING
	game_started.emit(current_level_id)

func return_to_menu() -> void:
	_is_processing_level_end = false
	current_state = GameState.MAIN_MENU
	get_tree().paused = false
	save_game()
	UIManager.hide_menu("hud")

func save_game() -> void:
	var save_data = {
		"current_level": current_level_id,
		"score": score,
		"lives": lives,
		"bombs": bombs,
		"total_play_time": total_play_time,
		"level_progress": SaveManager.get_level_progress()
	}
	SaveManager.save_game(save_data)

func _process(delta: float) -> void:
	if current_state == GameState.PLAYING:
		var current_time = (Time.get_ticks_msec() / 1000.0) - level_start_time + level_elapsed_time
		var level_time_limit = get_level_time_limit(current_level_id)
		var remaining = max(0, level_time_limit - current_time)
		time_changed.emit(remaining)
		
		if remaining <= 0:
			lose_life()

func get_level_time_limit(level_id: int) -> float:
	return max(60.0, base_time_per_level - (level_id - 1) * time_reduction_per_level)

func get_required_diamonds(level_id: int) -> int:
	return 5 + (level_id - 1) * diamond_requirement_increase_per_level

func get_enemy_speed_multiplier(level_id: int) -> float:
	return pow(enemy_speed_multiplier_per_level, level_id - 1)

func is_playing() -> bool:
	return current_state == GameState.PLAYING

func is_paused() -> bool:
	return current_state == GameState.PAUSED

func get_state() -> GameState:
	return current_state

func get_stats() -> Dictionary:
	return {
		"score": score,
		"level": current_level_id,
		"lives": lives,
		"bombs": bombs,
		"diamonds_collected": diamonds_collected,
		"diamonds_required": diamonds_required,
		"time_remaining": max(0, get_level_time_limit(current_level_id) - ((Time.get_ticks_msec() / 1000.0) - level_start_time + level_elapsed_time)),
		"chain_depth": _current_chain_depth
	}