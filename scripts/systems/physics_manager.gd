extends Node

class_name PhysicsManager

## BOULDER QUEST - Fizik Yöneticisi
## Taş yerçekimi, yuvarlanma, çarpışma ve deterministik simülasyon

signal stone_fell(position: Vector2i, new_position: Vector2i)
signal stone_rolled(position: Vector2i, new_position: Vector2i, direction: Vector2i)
signal stone_hit_entity(position: Vector2i, entity_type: String)
signal explosion_occurred(center: Vector2i, radius: int, affected_tiles: Array[Vector2i], destroyed_diamonds: Array[Dictionary])

@export var gravity_tick_interval: float = 0.15
@export var roll_check_interval: float = 0.1
@export var max_stones_per_tick: int = 50

var _gravity_timer: float = 0.0
var _roll_timer: float = 0.0
var _pending_stones: Array[Vector2i] = []
var _processing_gravity: bool = false
var _level_manager: LevelManager = null

func _ready() -> void:
	_level_manager = LevelManager
	print("[PhysicsManager] Initialized")

func _process(delta: float) -> void:
	if _processing_gravity:
		return
	
	_gravity_timer += delta
	_roll_timer += delta
	
	if _gravity_timer >= gravity_tick_interval:
		_process_gravity()
		_gravity_timer = 0.0
	
	if _roll_timer >= roll_check_interval:
		_process_rolling()
		_roll_timer = 0.0

func _process_gravity() -> void:
	_processing_gravity = true
	
	var grid_width = _level_manager.get_grid_size().x
	var grid_height = _level_manager.get_grid_size().y
	var moved_stones: Array[Vector2i] = []
	var stones_processed = 0
	
	for x in range(grid_width):
		for y in range(grid_height - 2, -1, -1):
			if stones_processed >= max_stones_per_tick:
				break
			
			var pos = Vector2i(x, y)
			if _level_manager.is_stone(pos):
				var new_pos = _try_fall(pos)
				if new_pos != pos:
					moved_stones.append(pos)
					_level_manager.set_tile(pos, LevelManager.TILE_EMPTY)
					_level_manager.set_tile(new_pos, LevelManager.TILE_STONE)
					stone_fell.emit(pos, new_pos)
					AudioManager.play_stone_fall()
					stones_processed += 1
					
					# Taşın düştüğü pozisyondaki varlığı kontrol et (oyuncu ezilmesi)
					var entity_at = _check_entity_at(new_pos)
					if entity_at:
						stone_hit_entity.emit(new_pos, entity_at)
					
					# Taşın altındaki varlığı da kontrol et (yuvarlanma sonrası)
					var entity_below = _check_entity_at(new_pos + Vector2i(0, 1))
					if entity_below:
						stone_hit_entity.emit(new_pos, entity_below)
	
	_processing_gravity = false

func _try_fall(start_pos: Vector2i) -> Vector2i:
	var current = start_pos
	var grid_height = _level_manager.get_grid_size().y
	
	while current.y < grid_height - 1:
		var below = current + Vector2i(0, 1)
		var below_tile = _level_manager.get_tile(below)
		
		if below_tile == LevelManager.TILE_EMPTY:
			current = below
		elif below_tile in [LevelManager.TILE_STONE, LevelManager.TILE_DIAMOND, LevelManager.TILE_RARE_DIAMOND, LevelManager.TILE_BONUS_DIAMOND, LevelManager.TILE_SECRET_DIAMOND]:
			var roll_dir = _try_roll(current, below)
			if roll_dir != Vector2i(0, 0):
				var rolled_pos = current + roll_dir
				if _is_valid_position(rolled_pos) and _level_manager.get_tile(rolled_pos) == LevelManager.TILE_EMPTY:
					return rolled_pos
			break
		else:
			break
	
	return current

func _try_roll(stone_pos: Vector2i, blocking_pos: Vector2i) -> Vector2i:
	var left_pos = stone_pos + Vector2i(-1, 0)
	var right_pos = stone_pos + Vector2i(1, 0)
	var left_below = left_pos + Vector2i(0, 1)
	var right_below = right_pos + Vector2i(0, 1)
	
	var can_roll_left = _level_manager.get_tile(left_pos) == LevelManager.TILE_EMPTY && _level_manager.get_tile(left_below) == LevelManager.TILE_EMPTY
	var can_roll_right = _level_manager.get_tile(right_pos) == LevelManager.TILE_EMPTY && _level_manager.get_tile(right_below) == LevelManager.TILE_EMPTY
	
	if can_roll_left && can_roll_right:
		return Vector2i(randi() % 2 * 2 - 1, 0)
	elif can_roll_left:
		return Vector2i(-1, 0)
	elif can_roll_right:
		return Vector2i(1, 0)
	
	return Vector2i(0, 0)

func _process_rolling() -> void:
	var grid_width = _level_manager.get_grid_size().x
	var grid_height = _level_manager.get_grid_size().y
	
	for x in range(grid_width):
		for y in range(grid_height - 1):
			var pos = Vector2i(x, y)
			if _level_manager.is_stone(pos):
				var below = pos + Vector2i(0, 1)
				var below_tile = _level_manager.get_tile(below)
				
				if below_tile in [LevelManager.TILE_STONE, LevelManager.TILE_DIAMOND, LevelManager.TILE_RARE_DIAMOND, LevelManager.TILE_BONUS_DIAMOND, LevelManager.TILE_SECRET_DIAMOND]:
					var roll_dir = _try_roll(pos, below)
					if roll_dir != Vector2i(0, 0):
						var new_pos = pos + roll_dir
						if _is_valid_position(new_pos) && _level_manager.get_tile(new_pos) == LevelManager.TILE_EMPTY:
							_level_manager.set_tile(pos, LevelManager.TILE_EMPTY)
							_level_manager.set_tile(new_pos, LevelManager.TILE_STONE)
							stone_rolled.emit(pos, new_pos, roll_dir)
							AudioManager.play_stone_roll()
							
							var entity_at_new = _check_entity_at(new_pos)
							if entity_at_new:
								stone_hit_entity.emit(new_pos, entity_at_new)

func _check_entity_at(position: Vector2i) -> String:
	if _level_manager.get_tile(position) in [LevelManager.TILE_ENEMY_BASIC, LevelManager.TILE_ENEMY_EXPLOSIVE, LevelManager.TILE_ENEMY_ARMORED, LevelManager.TILE_ENEMY_BOSS]:
		return "enemy"
	
	var player = _get_player_at(position)
	if player:
		return "player"
	
	return ""

func _get_player_at(position: Vector2i) -> Node:
	var player_scene = get_tree().get_first_node_in_group("player")
	if player_scene && player_scene.has_method("get_grid_position"):
		if player_scene.get_grid_position() == position:
			return player_scene
	return null

func _is_valid_position(pos: Vector2i) -> bool:
	var size = _level_manager.get_grid_size()
	return pos.x >= 0 && pos.x < size.x && pos.y >= 0 && pos.y < size.y

func trigger_explosion(center: Vector2i, radius: int = 1) -> void:
	var affected = []
	var destroyed_diamonds: Array[Dictionary] = []
	var grid_size = _level_manager.get_grid_size()
	
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			var pos = center + Vector2i(x, y)
			if pos.x >= 0 && pos.x < grid_size.x && pos.y >= 0 && pos.y < grid_size.y:
				var distance = sqrt(x * x + y * y)
				if distance <= radius + 0.5:
					var tile = _level_manager.get_tile(pos)
					if tile != LevelManager.TILE_EMPTY && tile != LevelManager.TILE_WALL:
						affected.append(pos)
						
						# Elmas ise türünü kaydet
						if _level_manager.is_diamond(pos):
							var diamond_type = _level_manager.get_diamond_type(pos)
							destroyed_diamonds.append({"position": pos, "type": diamond_type})
						
						_level_manager.set_tile(pos, LevelManager.TILE_EMPTY)
	
	explosion_occurred.emit(center, radius, affected, destroyed_diamonds)
	AudioManager.play_explosion(min(1.0, radius / 2.0))

func push_stone(position: Vector2i, direction: Vector2i) -> bool:
	if !_level_manager.is_stone(position):
		return false
	
	var target = position + direction
	if !_is_valid_position(target):
		return false
	
	if _level_manager.get_tile(target) == LevelManager.TILE_EMPTY:
		_level_manager.set_tile(position, LevelManager.TILE_EMPTY)
		_level_manager.set_tile(target, LevelManager.TILE_STONE)
		stone_fell.emit(position, target)
		AudioManager.play_stone_roll()
		return true
	
	return false

func simulate_stone_fall(position: Vector2i) -> Vector2i:
	return _try_fall(position)

func get_stone_positions() -> Array[Vector2i]:
	var stones = []
	var grid = _level_manager.get_current_grid()
	var grid_size = _level_manager.get_grid_size()
	
	for y in range(grid_size.y):
		for x in range(grid_size.x):
			if grid[y][x] == LevelManager.TILE_STONE:
				stones.append(Vector2i(x, y))
	
	return stones

func is_position_stable(position: Vector2i) -> bool:
	if !_level_manager.is_stone(position):
		return true
	
	var below = position + Vector2i(0, 1)
	var below_tile = _level_manager.get_tile(below)
	
	if below_tile == LevelManager.TILE_EMPTY:
		return false
	
	if below_tile in [LevelManager.TILE_STONE, LevelManager.TILE_DIAMOND, LevelManager.TILE_RARE_DIAMOND, LevelManager.TILE_BONUS_DIAMOND, LevelManager.TILE_SECRET_DIAMOND]:
		var roll_dir = _try_roll(position, below)
		if roll_dir != Vector2i(0, 0):
			var new_pos = position + roll_dir
			if _is_valid_position(new_pos) && _level_manager.get_tile(new_pos) == LevelManager.TILE_EMPTY:
				return false
	
	return true

func force_update_all_stones() -> void:
	var stones = get_stone_positions()
	var grid_size = _level_manager.get_grid_size()
	
	stones.sort_custom(self, "_sort_stones_bottom_up")
	
	for pos in stones:
		var new_pos = _try_fall(pos)
		if new_pos != pos:
			_level_manager.set_tile(pos, LevelManager.TILE_EMPTY)
			_level_manager.set_tile(new_pos, LevelManager.TILE_STONE)
			stone_fell.emit(pos, new_pos)

func _sort_stones_bottom_up(a: Vector2i, b: Vector2i) -> int:
	return b.y - a.y

func set_gravity_enabled(enabled: bool) -> void:
	set_process(enabled)