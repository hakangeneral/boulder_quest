extends Node

class_name LevelManager

## BOULDER QUEST - Bölüm Yöneticisi
## Bölüm verilerini yükler, sahne oluşturur, grid yönetimi

signal level_loaded(level_data: Dictionary)
signal level_unloaded()
signal tile_changed(position: Vector2i, tile_type: int, layer: String)
signal grid_ready(grid_size: Vector2i)

@export var tile_size: Vector2i = Vector2i(32, 32)
@export var grid_width: int = 20
@export var grid_height: int = 15

const TILE_EMPTY = 0
const TILE_DIRT = 1
const TILE_STONE = 2
const TILE_WALL = 3
const TILE_DIAMOND = 4
const TILE_RARE_DIAMOND = 5
const TILE_BONUS_DIAMOND = 6
const TILE_SECRET_DIAMOND = 7
const TILE_EXIT_CLOSED = 8
const TILE_EXIT_OPEN = 9
const TILE_PLAYER_START = 10
const TILE_ENEMY_BASIC = 11
const TILE_ENEMY_EXPLOSIVE = 12
const TILE_ENEMY_ARMORED = 13
const TILE_ENEMY_BOSS = 14
const TILE_BOMB_PICKUP = 15
const TILE_LIFE_PICKUP = 16
const TILE_KEY = 17
const TILE_DOOR = 18
const TILE_HIDDEN_WALL = 19
const TILE_LAVA = 20
const TILE_WATER = 21

var current_level_scene: Node = null
var current_grid: Array = []
var current_level_data: Dictionary = {}
var tilemap: TileMap = null
var player_start_pos: Vector2i = Vector2i(1, 1)
var exit_position: Vector2i = Vector2i(-1, -1)
var exit_opened: bool = false
var diamonds_required: int = 0
var diamonds_collected: int = 0

var _level_cache: Dictionary = {}
var _tileset: TileSet = null

func _ready() -> void:
	_load_all_level_data()
	print("[LevelManager] Initialized with ", _level_cache.size(), " levels")

func _load_all_level_data() -> void:
	var dir = DirAccess.open("res://scripts/data/levels/")
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if file_name.ends_with(".json") or file_name.ends_with(".tres"):
				var level_id = _extract_level_id(file_name)
				if level_id > 0:
					_level_cache[level_id] = file_name
			file_name = dir.get_next()
		dir.list_dir_end()
	
	if _level_cache.is_empty():
		_create_default_levels()

func _extract_level_id(file_name: String) -> int:
	var match = RegEx.new().search("level_(\\d+)", file_name)
	if match:
		return int(match.get_string(1))
	return -1

func _create_default_levels() -> void:
	for i in range(1, 31):
		_level_cache[i] = "default_level_" + str(i)

func load_level(level_id: int) -> void:
	if current_level_scene:
		unload_level()
	
	current_level_data = _get_level_data(level_id)
	
	if not current_level_data:
		current_level_data = _generate_procedural_level(level_id)
	
	diamonds_required = current_level_data.get("diamonds_required", GameManager.get_required_diamonds(level_id))
	diamonds_collected = 0
	exit_opened = false
	
	_create_level_scene(current_level_data)
	level_loaded.emit(current_level_data)

func _get_level_data(level_id: int) -> Dictionary:
	var file_path = _level_cache.get(level_id)
	if file_path and file_path.ends_with(".json"):
		var file = FileAccess.open("res://scripts/data/levels/" + file_path, FileAccess.READ)
		if file:
			var json = JSON.parse_string(file.get_as_text())
			file.close()
			if json.error == OK:
				return json.result
	elif file_path and file_path.ends_with(".tres"):
		return ResourceLoader.load("res://scripts/data/levels/" + file_path)
	
	return {}

func _generate_procedural_level(level_id: int) -> Dictionary:
	var grid = []
	for y in range(grid_height):
		var row = []
		for x in range(grid_width):
			row.append(TILE_EMPTY)
		grid.append(row)
	
	for x in range(grid_width):
		grid[0][x] = TILE_WALL
		grid[grid_height - 1][x] = TILE_WALL
	for y in range(grid_height):
		grid[y][0] = TILE_WALL
		grid[y][grid_width - 1] = TILE_WALL
	
	player_start_pos = Vector2i(1, 1)
	grid[1][1] = TILE_EMPTY
	grid[1][2] = TILE_EMPTY
	grid[2][1] = TILE_EMPTY
	
	var exit_x = grid_width - 2
	var exit_y = grid_height - 2
	exit_position = Vector2i(exit_x, exit_y)
	grid[exit_y][exit_x] = TILE_EXIT_CLOSED
	
	var dirt_count = (grid_width - 2) * (grid_height - 2) * 0.6
	for _ in range(int(dirt_count)):
		var rx = randi_range(1, grid_width - 2)
		var ry = randi_range(1, grid_height - 2)
		if grid[ry][rx] == TILE_EMPTY and (rx != 1 or ry != 1) and (rx != exit_x or ry != exit_y):
			grid[ry][rx] = TILE_DIRT
	
	var stone_count = (grid_width - 2) * (grid_height - 2) * 0.15
	for _ in range(int(stone_count)):
		var rx = randi_range(1, grid_width - 2)
		var ry = randi_range(1, grid_height - 2)
		if grid[ry][rx] == TILE_EMPTY:
			grid[ry][rx] = TILE_STONE
	
	var diamond_count = diamonds_required
	for _ in range(diamond_count):
		var rx = randi_range(1, grid_width - 2)
		var ry = randi_range(1, grid_height - 2)
		if grid[ry][rx] == TILE_DIRT:
			grid[ry][rx] = TILE_DIAMOND
	
	# Düşman dağılımı seviye bazlı
	var enemy_config = _get_enemy_config_for_level(level_id)
	var enemy_count = enemy_config.count
	
	for _ in range(enemy_count):
		var rx = randi_range(2, grid_width - 3)
		var ry = randi_range(2, grid_height - 3)
		if grid[ry][rx] == TILE_EMPTY:
			var enemy_type = _pick_enemy_type(enemy_config)
			grid[ry][rx] = enemy_type
	
	# Boss seviyelerinde boss ekle (her 10. seviye)
	if level_id % 10 == 0 && level_id > 0:
		var boss_x = grid_width - 3
		var boss_y = grid_height - 3
		if grid[boss_y][boss_x] == TILE_EMPTY:
			grid[boss_y][boss_x] = TILE_ENEMY_BOSS
	
	current_grid = grid
	
	return {
		"level_id": level_id,
		"grid": grid,
		"grid_width": grid_width,
		"grid_height": grid_height,
		"tile_size": tile_size,
		"player_start": player_start_pos,
		"exit_position": exit_position,
		"diamonds_required": diamonds_required,
		"time_limit": GameManager.get_level_time_limit(level_id),
		"enemy_speed_multiplier": GameManager.get_enemy_speed_multiplier(level_id)
	}

func _get_enemy_config_for_level(level_id: int) -> Dictionary:
	# Seviye bazlı düşman konfigürasyonu
	if level_id <= 3:
		return {"count": 2, "weights": {TILE_ENEMY_BASIC: 1.0}}
	elif level_id <= 6:
		return {"count": 3, "weights": {TILE_ENEMY_BASIC: 0.8, TILE_ENEMY_EXPLOSIVE: 0.2}}
	elif level_id <= 10:
		return {"count": 4, "weights": {TILE_ENEMY_BASIC: 0.6, TILE_ENEMY_EXPLOSIVE: 0.3, TILE_ENEMY_ARMORED: 0.1}}
	elif level_id <= 15:
		return {"count": 5, "weights": {TILE_ENEMY_BASIC: 0.5, TILE_ENEMY_EXPLOSIVE: 0.3, TILE_ENEMY_ARMORED: 0.2}}
	elif level_id <= 20:
		return {"count": 6, "weights": {TILE_ENEMY_BASIC: 0.4, TILE_ENEMY_EXPLOSIVE: 0.3, TILE_ENEMY_ARMORED: 0.3}}
	elif level_id <= 25:
		return {"count": 7, "weights": {TILE_ENEMY_BASIC: 0.3, TILE_ENEMY_EXPLOSIVE: 0.3, TILE_ENEMY_ARMORED: 0.4}}
	else:
		return {"count": 8, "weights": {TILE_ENEMY_BASIC: 0.2, TILE_ENEMY_EXPLOSIVE: 0.3, TILE_ENEMY_ARMORED: 0.5}}

func _pick_enemy_type(config: Dictionary) -> int:
	var weights = config.weights
	var total_weight = 0.0
	for w in weights.values():
		total_weight += w
	
	var rand_val = randf() * total_weight
	var cumulative = 0.0
	for enemy_type in weights:
		cumulative += weights[enemy_type]
		if rand_val <= cumulative:
			return enemy_type
	
	# Fallback
	return TILE_ENEMY_BASIC

func _create_level_scene(level_data: Dictionary) -> void:
	current_level_scene = Node.new()
	current_level_scene.name = "Level_" + str(level_data.level_id)
	get_tree().root.add_child(current_level_scene)
	
	tilemap = TileMap.new()
	tilemap.name = "TileMap"
	current_level_scene.add_child(tilemap)
	
	_setup_tileset()
	
	var grid_data = level_data.grid
	current_grid = grid_data
	grid_width = level_data.grid_width
	grid_height = level_data.grid_height
	player_start_pos = level_data.player_start
	exit_position = level_data.exit_position
	
	for y in range(grid_height):
		for x in range(grid_width):
			var tile_id = grid_data[y][x]
			if tile_id != TILE_EMPTY:
				_set_tile(Vector2i(x, y), tile_id)
	
	var speed_mult = level_data.get("enemy_speed_multiplier", 1.0)
	_spawn_enemies_from_grid(grid_data, speed_mult)
	
	grid_ready.emit(Vector2i(grid_width, grid_height))

func _spawn_enemies_from_grid(grid_data: Array, speed_multiplier: float = 1.0) -> void:
	var enemy_scenes = {
		TILE_ENEMY_BASIC: preload("res://scenes/enemies/enemy_basic.tscn"),
		TILE_ENEMY_EXPLOSIVE: preload("res://scenes/enemies/enemy_explosive.tscn"),
		TILE_ENEMY_ARMORED: preload("res://scenes/enemies/enemy_armored.tscn"),
		TILE_ENEMY_BOSS: preload("res://scenes/enemies/enemy_boss.tscn"),
	}
	
	for y in range(grid_height):
		for x in range(grid_width):
			var tile_id = grid_data[y][x]
			if enemy_scenes.has(tile_id):
				var enemy_scene = enemy_scenes[tile_id]
				var enemy = enemy_scene.instantiate()
				enemy.set_grid_position(Vector2i(x, y))
				# Hız çarpanını uygula
				enemy.move_duration = enemy.move_duration / speed_multiplier
				enemy.activate()
				current_level_scene.add_child(enemy)
				_set_tile(Vector2i(x, y), TILE_EMPTY)

func _setup_tileset() -> void:
	if _tileset:
		tilemap.tile_set = _tileset
		return
	
	_tileset = TileSet.new()
	
	var atlas_texture = _create_atlas_texture()
	_tileset.create_atlas(0, atlas_texture, Vector2i(32, 32), Vector2i(16, 10))
	
	for i in range(22):
		var atlas_coords = _get_atlas_coords(i)
		_tileset.atlas_set_tile(0, Vector2i(i % 16, i / 16), 0, atlas_coords)
	
	tilemap.tile_set = _tileset

func _create_atlas_texture() -> Texture2D:
	var image = Image.create(512, 320, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(image)

func _get_atlas_coords(tile_id: int) -> Vector2i:
	return Vector2i(tile_id % 16, tile_id / 16)

func _set_tile(position: Vector2i, tile_id: int, layer: int = 0) -> void:
	if tilemap && _tileset:
		var atlas_coords = _get_atlas_coords(tile_id)
		tilemap.set_cell(layer, position, 0, atlas_coords)
		tile_changed.emit(position, tile_id, "layer_" + str(layer))

func get_tile(position: Vector2i) -> int:
	if position.x < 0 or position.x >= grid_width or position.y < 0 or position.y >= grid_height:
		return TILE_WALL
	return current_grid[position.y][position.x]

func set_tile(position: Vector2i, tile_id: int) -> void:
	if position.x >= 0 and position.x < grid_width and position.y >= 0 and position.y < grid_height:
		current_grid[position.y][position.x] = tile_id
		_set_tile(position, tile_id)

func is_walkable(position: Vector2i) -> bool:
	var tile = get_tile(position)
	return tile in [TILE_EMPTY, TILE_DIAMOND, TILE_RARE_DIAMOND, TILE_BONUS_DIAMOND, TILE_SECRET_DIAMOND, TILE_EXIT_OPEN, TILE_BOMB_PICKUP, TILE_LIFE_PICKUP, TILE_KEY]

func is_diggable(position: Vector2i) -> bool:
	var tile = get_tile(position)
	return tile in [TILE_DIRT]

func is_pushable(position: Vector2i) -> bool:
	var tile = get_tile(position)
	return tile in [TILE_STONE]

func is_stone(position: Vector2i) -> bool:
	return get_tile(position) == TILE_STONE

func is_diamond(position: Vector2i) -> bool:
	var tile = get_tile(position)
	return tile in [TILE_DIAMOND, TILE_RARE_DIAMOND, TILE_BONUS_DIAMOND, TILE_SECRET_DIAMOND]

func get_diamond_type(position: Vector2i) -> String:
	var tile = get_tile(position)
	match tile:
		TILE_DIAMOND: return "normal"
		TILE_RARE_DIAMOND: return "rare"
		TILE_BONUS_DIAMOND: return "bonus"
		TILE_SECRET_DIAMOND: return "secret"
		_: return "normal"

func collect_diamond(position: Vector2i) -> String:
	var diamond_type = get_diamond_type(position)
	set_tile(position, TILE_EMPTY)
	diamonds_collected += 1
	return diamond_type

func open_exit() -> void:
	if not exit_opened and exit_position != Vector2i(-1, -1):
		set_tile(exit_position, TILE_EXIT_OPEN)
		exit_opened = true

func check_exit_reached(position: Vector2i) -> bool:
	return exit_opened and position == exit_position

func unload_level() -> void:
	if current_level_scene:
		current_level_scene.queue_free()
		current_level_scene = null
	tilemap = null
	current_grid = []
	current_level_data = {}
	level_unloaded.emit()

func reload_current_level() -> void:
	var level_id = current_level_data.get("level_id", 1)
	load_level(level_id)

func get_total_levels() -> int:
	return max(30, _level_cache.size())

func get_current_grid() -> Array:
	return current_grid

func get_grid_size() -> Vector2i:
	return Vector2i(grid_width, grid_height)

func world_to_grid(world_pos: Vector2) -> Vector2i:
	return Vector2i(int(world_pos.x / tile_size.x), int(world_pos.y / tile_size.y))

func grid_to_world(grid_pos: Vector2i) -> Vector2:
	return Vector2(grid_pos.x * tile_size.x, grid_pos.y * tile_size.y) + Vector2(tile_size.x / 2, tile_size.y / 2)

func get_player_start_world() -> Vector2:
	return grid_to_world(player_start_pos)

func get_player_start_grid() -> Vector2i:
	return player_start_pos

func get_exit_position() -> Vector2i:
	return exit_position

func is_exit_open() -> bool:
	return exit_opened

func get_diamonds_collected() -> int:
	return diamonds_collected

func get_diamonds_required() -> int:
	return diamonds_required

func apply_explosion(center: Vector2i, radius: int = 1) -> void:
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			var pos = center + Vector2i(x, y)
			if pos.x >= 0 and pos.x < grid_width and pos.y >= 0 and pos.y < grid_height:
				var tile = get_tile(pos)
				if tile in [TILE_DIRT, TILE_STONE, TILE_DIAMOND, TILE_RARE_DIAMOND, TILE_BONUS_DIAMOND, TILE_SECRET_DIAMOND, TILE_HIDDEN_WALL, TILE_ENEMY_BASIC, TILE_ENEMY_EXPLOSIVE, TILE_ENEMY_ARMORED]:
					set_tile(pos, TILE_EMPTY)