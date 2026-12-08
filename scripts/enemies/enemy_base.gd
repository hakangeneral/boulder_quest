extends CharacterBody2D

class_name EnemyBase

## BOULDER QUEST - Düşman Temel Sınıfı
## Grid tabanlı hareket, yol bulma, durum yönetimi, gelişmiş AI

signal enemy_moved(new_position: Vector2i)
signal enemy_died(killer: String)
signal player_detected(player_position: Vector2i)
signal state_changed(new_state: String)

@export_group("Movement")
@export var move_speed: float = 6.0
@export var move_duration: float = 0.2
@export var detection_range: int = 6
@export var patrol_wait_time: float = 1.0

@export_group("Combat")
@export var hp: int = 1
@export var score_value: int = 100
@export var immune_to_normal_explosion: bool = false
@export var can_break_walls: bool = false
@export var knockback_resistance: float = 0.0

@export_group("AI Behavior")
@export var patrol_randomness: float = 0.3
@export var chase_persistence: float = 3.0
@export var lose_target_distance: int = 10

var grid_position: Vector2i = Vector2i(0, 0)
var target_position: Vector2i = Vector2i(0, 0)
var is_moving: bool = false
var move_timer: float = 0.0
var patrol_timer: float = 0.0
var current_state: String = "idle"
var last_move_direction: Vector2i = Vector2i(0, 0)
var patrol_points: Array[Vector2i] = []
var patrol_index: int = 0
var _animation_player: AnimationPlayer = null
var _sprite: AnimatedSprite2D = null
var _collision_shape: CollisionShape2D = null
var _stunned: bool = false
var _stun_timer: float = 0.0
var _last_known_player_pos: Vector2i = Vector2i(-1, -1)
var _chase_timer: float = 0.0
var _path: Array[Vector2i] = []
var _path_index: int = 0
var _last_player_check: float = 0.0

enum EnemyState {
	IDLE,
	PATROL,
	CHASE,
	INVESTIGATE,
	STUNNED,
	DEAD
}

func _ready() -> void:
	_animation_player = get_node_or_null("AnimationPlayer")
	_sprite = get_node_or_null("AnimatedSprite2D")
	_collision_shape = get_node_or_null("CollisionShape2D")
	
	if not _animation_player && not _sprite:
		_create_placeholder_graphics()
	
	add_to_group("enemies")
	set_process(false)
	set_physics_process(false)
	print("[Enemy] Initialized at grid: ", grid_position)

func _create_placeholder_graphics() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "AnimatedSprite2D"
	_sprite.centered = true
	add_child(_sprite)
	
	var sprite_frames = SpriteFrames.new()
	
	for anim in ["idle", "walk_up", "walk_down", "walk_left", "walk_right", "hurt", "death", "alert", "investigate"]:
		sprite_frames.add_animation(anim)
		sprite_frames.set_animation_loop(anim, anim.begins_with("walk") || anim == "idle" || anim == "investigate")
		sprite_frames.set_animation_speed(anim, 6.0)
	
	_sprite.sprite_frames = sprite_frames
	_sprite.play("idle")
	
	_collision_shape = CollisionShape2D.new()
	_collision_shape.name = "CollisionShape2D"
	var rect_shape = RectangleShape2D.new()
	rect_shape.size = Vector2(26, 26)
	_collision_shape.shape = rect_shape
	add_child(_collision_shape)
	
	_animation_player = AnimationPlayer.new()
	_animation_player.name = "AnimationPlayer"
	add_child(_animation_player)

func _physics_process(delta: float) -> void:
	if _stunned:
		_stun_timer -= delta
		if _stun_timer <= 0:
			_stunned = false
		return
	
	if is_moving:
		_update_movement(delta)
	else:
		_update_ai(delta)

func _update_movement(delta: float) -> void:
	move_timer += delta
	var progress = clamp(move_timer / move_duration, 0.0, 1.0)
	
	var start_world = LevelManager.grid_to_world(grid_position)
	var target_world = LevelManager.grid_to_world(target_position)
	global_position = start_world.lerp(target_world, progress)
	
	if progress >= 1.0:
		global_position = target_world
		grid_position = target_position
		is_moving = false
		move_timer = 0.0
		_play_idle_animation()
		enemy_moved.emit(grid_position)

func _update_ai(delta: float) -> void:
	_last_player_check += delta
	
	# Oyuncu pozisyonunu periyodik kontrol et
	if _last_player_check >= 0.5:
		_last_player_check = 0.0
		_check_player_visibility()
	
	match current_state:
		"patrol":
			_update_patrol(delta)
		"chase":
			_update_chase(delta)
		"investigate":
			_update_investigate(delta)
		"idle":
			patrol_timer += delta
			if patrol_timer >= patrol_wait_time:
				_set_state("patrol")
				patrol_timer = 0.0

func _check_player_visibility() -> void:
	var player = _get_player()
	if not player:
		return
	
	var player_pos = player.get_grid_position()
	var distance = (player_pos - grid_position).length()
	
	if distance <= detection_range && _has_line_of_sight(player_pos):
		_last_known_player_pos = player_pos
		_chase_timer = chase_persistence
		if current_state != "chase":
			_set_state("chase")
	elif current_state == "chase":
		_chase_timer -= 0.5
		if _chase_timer <= 0:
			if _last_known_player_pos != Vector2i(-1, -1):
				_set_state("investigate")
			else:
				_set_state("patrol")
				_last_known_player_pos = Vector2i(-1, -1)

func _has_line_of_sight(target: Vector2i) -> bool:
	# Basit LOS: duvar engeller mi kontrol et
	var diff = target - grid_position
	var steps = max(abs(diff.x), abs(diff.y))
	if steps == 0:
		return true
	
	for i in range(1, steps + 1):
		var check_pos = grid_position + Vector2i(
			int(diff.x * i / steps),
			int(diff.y * i / steps)
		)
		var tile = LevelManager.get_tile(check_pos)
		if tile == LevelManager.TILE_WALL:
			return false
	return true

func _update_patrol(delta: float) -> void:
	if patrol_points.is_empty():
		_generate_patrol_points()
		if patrol_points.is_empty():
			_set_state("idle")
			return
	
	var target = patrol_points[patrol_index]
	var direction = _get_direction_to(target)
	
	if direction != Vector2i(0, 0):
		if !try_move(direction):
			# Engelli - alternatif yolu dene veya sonraki noktaya geç
			if randf() < patrol_randomness:
				_try_random_move()
			else:
				patrol_index = (patrol_index + 1) % patrol_points.size()
				patrol_timer = patrol_wait_time
	else:
		patrol_index = (patrol_index + 1) % patrol_points.size()
		patrol_timer = patrol_wait_time

func _generate_patrol_points() -> void:
	var points = []
	var grid_size = LevelManager.get_grid_size()
	var attempts = 0
	
	while points.size() < 4 && attempts < 20:
		var x = randi_range(1, grid_size.x - 2)
		var y = randi_range(1, grid_size.y - 2)
		var pos = Vector2i(x, y)
		if LevelManager.is_walkable(pos) && (pos - grid_position).length() > 2:
			points.append(pos)
		attempts += 1
	
	patrol_points = points
	patrol_index = 0

func _try_random_move() -> void:
	var directions = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	directions.shuffle()
	
	for dir in directions:
		if try_move(dir):
			return

func _update_chase(delta: float) -> void:
	var player = _get_player()
	if not player:
		_set_state("patrol")
		return
	
	var player_pos = player.get_grid_position()
	var distance = (player_pos - grid_position).length()
	
	# Oyuncu çok uzaktaysa takibi bırak
	if distance > lose_target_distance:
		_last_known_player_pos = player_pos
		_chase_timer = chase_persistence
		return
	
	# Yol bulma kullan
	if _path.is_empty() || _path_index >= _path.size() || randf() < 0.1:
		_path = _find_path(grid_position, player_pos)
		_path_index = 0
	
	if _path.size() > 0 && _path_index < _path.size():
		var next_pos = _path[_path_index]
		var direction = next_pos - grid_position
		if direction.length() <= 1:
			if try_move(direction):
				_path_index += 1
				_last_known_player_pos = player_pos
				player_detected.emit(player_pos)
			else:
				_path.clear()
		else:
			_path.clear()
	else:
		# Basit yön takibi fallback
		var simple_dir = _get_direction_to(player_pos)
		if !try_move(simple_dir):
			_try_alternative_path(player_pos)

func _update_investigate(delta: float) -> void:
	if _last_known_player_pos == Vector2i(-1, -1):
		_set_state("patrol")
		return
	
	var direction = _get_direction_to(_last_known_player_pos)
	
	if direction != Vector2i(0, 0):
		if try_move(direction):
			if grid_position == _last_known_player_pos:
				# Son bilinen konuma ulaştı, oyuncu yok
				_last_known_player_pos = Vector2i(-1, -1)
				_set_state("patrol")
		else:
			_try_random_move()
	else:
		_last_known_player_pos = Vector2i(-1, -1)
		_set_state("patrol")

func _find_path(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	# Basit A* pathfinding
	var open_set = [start]
	var came_from = {}
	var g_score = {start: 0}
	var f_score = {start: _heuristic(start, goal)}
	
	while open_set.size() > 0:
		var current = open_set[0]
		var lowest_f = f_score[current]
		for pos in open_set:
			if f_score.has(pos) && f_score[pos] < lowest_f:
				current = pos
				lowest_f = f_score[pos]
		
		if current == goal:
			return _reconstruct_path(came_from, current)
		
		open_set.remove(current)
		
		for neighbor in _get_neighbors(current):
			if LevelManager.get_tile(neighbor) == LevelManager.TILE_WALL:
				continue
			
			var tentative_g = g_score[current] + 1
			if not g_score.has(neighbor) || tentative_g < g_score[neighbor]:
				came_from[neighbor] = current
				g_score[neighbor] = tentative_g
				f_score[neighbor] = tentative_g + _heuristic(neighbor, goal)
				if neighbor not in open_set:
					open_set.append(neighbor)
	
	return []

func _heuristic(a: Vector2i, b: Vector2i) -> float:
	return abs(a.x - b.x) + abs(a.y - b.y)

func _get_neighbors(pos: Vector2i) -> Array[Vector2i]:
	var neighbors = []
	var dirs = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for dir in dirs:
		var n = pos + dir
		if _is_valid_position(n):
			neighbors.append(n)
	return neighbors

func _reconstruct_path(came_from: Dictionary, current: Vector2i) -> Array[Vector2i]:
	var path = [current]
	while came_from.has(current):
		current = came_from[current]
		path.insert(0, current)
	return path

func _try_alternative_path(target: Vector2i) -> void:
	var diff = target - grid_position
	var alternatives = []
	
	if diff.x != 0:
		alternatives.append(Vector2i(0, sign(diff.y)))
		alternatives.append(Vector2i(0, -sign(diff.y)))
	if diff.y != 0:
		alternatives.append(Vector2i(sign(diff.x), 0))
		alternatives.append(Vector2i(-sign(diff.x), 0))
	
	for alt in alternatives:
		if try_move(alt):
			return

func try_move(direction: Vector2i) -> bool:
	if is_moving || _stunned:
		return false
	
	var new_pos = grid_position + direction
	
	if !_is_valid_position(new_pos):
		return false
	
	var tile = LevelManager.get_tile(new_pos)
	
	if tile == LevelManager.TILE_WALL:
		if can_break_walls:
			LevelManager.set_tile(new_pos, LevelManager.TILE_EMPTY)
			AudioManager.play_wall_hit()
		else:
			return false
	
	if tile == LevelManager.TILE_STONE:
		if PhysicsManager.push_stone(new_pos, direction):
			_execute_move(new_pos, direction)
			AudioManager.play_stone_roll()
			return true
		return false
	
	if LevelManager.is_walkable(new_pos) || tile in [LevelManager.TILE_DIRT, LevelManager.TILE_DIAMOND, LevelManager.TILE_RARE_DIAMOND, LevelManager.TILE_BONUS_DIAMOND, LevelManager.TILE_SECRET_DIAMOND]:
		_execute_move(new_pos, direction)
		AudioManager.play_enemy_move()
		return true
	
	return false

func _execute_move(new_pos: Vector2i, direction: Vector2i) -> void:
	last_move_direction = direction
	target_position = new_pos
	is_moving = true
	move_timer = 0.0
	_play_walk_animation(direction)

func take_damage(amount: int, source: String = "unknown") -> void:
	if _stunned || current_state == "dead":
		return
	
	# Knockback direnci
	if source == "explosion" && knockback_resistance > 0 && randf() < knockback_resistance:
		AudioManager.play_wall_hit()
		return
	
	hp -= amount
	
	if hp <= 0:
		die(source)
	else:
		_stunned = true
		_stun_timer = 0.3
		_play_animation("hurt")
		_sprite.modulate = Color(1, 0.5, 0.5)
		call_deferred("_reset_modulate")
		AudioManager.play_enemy_death()

func _reset_modulate() -> void:
	_sprite.modulate = Color(1, 1, 1)

func die(killer: String = "unknown") -> void:
	current_state = "dead"
	_play_animation("death")
	AudioManager.play_enemy_death()
	
	# Ölüm partikülü
	_create_death_particles()
	
	GameManager.add_score(score_value)
	enemy_died.emit(killer)
	
	call_deferred("queue_free")

func _create_death_particles() -> void:
	var particles = GPUParticles2D.new()
	particles.emitting = true
	particles.one_shot = true
	particles.amount = 10
	particles.lifetime = 0.5
	particles.explosiveness = 1.0
	particles.speed_scale = 50.0
	particles.global_position = global_position
	get_tree().root.add_child(particles)
	particles.emitting = true

func stun(duration: float = 1.0) -> void:
	_stunned = true
	_stun_timer = duration
	_play_animation("hurt")
	_sprite.modulate = Color(1, 1, 0.5)
	call_deferred("_reset_modulate")

func _set_state(new_state: String) -> void:
	if current_state != new_state:
		current_state = new_state
		state_changed.emit(new_state)
		if new_state == "chase":
			_play_animation("alert")
			AudioManager.play_bomb_tick()
		elif new_state == "investigate":
			_play_animation("investigate")

func _play_walk_animation(direction: Vector2i) -> void:
	var anim = match direction:
		Vector2i(0, -1): "walk_up"
		Vector2i(0, 1): "walk_down"
		Vector2i(-1, 0): "walk_left"
		Vector2i(1, 0): "walk_right"
		_: "idle"
	_play_animation(anim)

func _play_idle_animation() -> void:
	var anim = match last_move_direction:
		Vector2i(0, -1): "walk_up"
		Vector2i(0, 1): "walk_down"
		Vector2i(-1, 0): "walk_left"
		Vector2i(1, 0): "walk_right"
		_: "idle"
	
	if _sprite && _sprite.sprite_frames.has_animation(anim.replace("walk_", "idle_")):
		anim = anim.replace("walk_", "idle_")
	
	_play_animation(anim)

func _play_animation(anim_name: String) -> void:
	if _animation_player && _animation_player.has_animation(anim_name):
		_animation_player.play(anim_name)
	elif _sprite && _sprite.sprite_frames.has_animation(anim_name):
		_sprite.play(anim_name)

func _is_valid_position(pos: Vector2i) -> bool:
	var size = LevelManager.get_grid_size()
	return pos.x >= 0 && pos.x < size.x && pos.y >= 0 && pos.y < size.y

func _get_player() -> Player:
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		return players[0]
	return null

func get_grid_position() -> Vector2i:
	return grid_position

func set_grid_position(pos: Vector2i) -> void:
	grid_position = pos
	target_position = pos
	global_position = LevelManager.grid_to_world(pos)

func set_patrol_points(points: Array[Vector2i]) -> void:
	patrol_points = points
	patrol_index = 0
	_set_state("patrol" if points.size() > 0 else "idle")

func activate() -> void:
	set_process(true)
	set_physics_process(true)
	_collision_shape.disabled = false
	_set_state("patrol" if patrol_points.size() > 0 else "idle")
	_play_idle_animation()

func deactivate() -> void:
	set_process(false)
	set_physics_process(false)
	_collision_shape.disabled = true

func on_stone_fall_nearby(stone_pos: Vector2i) -> void:
	if (stone_pos - grid_position).length() <= 1:
		stun(0.5)

func _get_enemy_at(position: Vector2i) -> Node:
	var enemies = get_tree().get_nodes_in_group("enemies")
	for e in enemies:
		if e != self && e.has_method("get_grid_position") && e.get_grid_position() == position:
			return e
	return null