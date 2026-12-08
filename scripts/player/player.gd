extends CharacterBody2D

class_name Player

## BOULDER QUEST - Oyuncu Karakteri
## Grid tabanlı hareket, kazma, animasyonlar, durum yönetimi

signal moved(new_position: Vector2i)
signal dug(position: Vector2i, tile_type: int)
signal diamond_collected(diamond_type: String)
signal bomb_placed(position: Vector2i)
signal hurt(damage: int)
signal died()
signal animation_finished(anim_name: String)

@export var move_speed: float = 8.0
@export var move_duration: float = 0.15
@export var dig_duration: float = 0.2
@export var invincibility_duration: float = 1.0

@export_group("Animation Names")
@export var anim_idle: String = "idle"
@export var anim_walk_up: String = "walk_up"
@export var anim_walk_down: String = "walk_down"
@export var anim_walk_left: String = "walk_left"
@export var anim_walk_right: String = "walk_right"
@export var anim_dig_up: String = "dig_up"
@export var anim_dig_down: String = "dig_down"
@export var anim_dig_left: String = "dig_left"
@export var anim_dig_right: String = "dig_right"
@export var anim_hurt: String = "hurt"
@export var anim_death: String = "death"
@export var anim_bomb_place: String = "bomb_place"

var grid_position: Vector2i = Vector2i(1, 1)
var target_position: Vector2i = Vector2i(1, 1)
var is_moving: bool = false
var is_digging: bool = false
var is_invincible: bool = false
var move_timer: float = 0.0
var dig_timer: float = 0.0
var invincibility_timer: float = 0.0
var last_move_direction: Vector2i = Vector2i(1, 0)
var pending_direction: Vector2i = Vector2i(0, 0)
var _animation_player: AnimationPlayer = null
var _sprite: AnimatedSprite2D = null
var _collision_shape: CollisionShape2D = null

func _ready() -> void:
	_animation_player = get_node_or_null("AnimationPlayer")
	_sprite = get_node_or_null("AnimatedSprite2D")
	_collision_shape = get_node_or_null("CollisionShape2D")
	
	if not _animation_player && not _sprite:
		_create_placeholder_graphics()
	
	add_to_group("player")
	set_process(false)
	set_physics_process(false)
	print("[Player] Initialized at grid: ", grid_position)

func _create_placeholder_graphics() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "AnimatedSprite2D"
	_sprite.centered = true
	add_child(_sprite)
	
	var sprite_frames = SpriteFrames.new()
	
	for anim in [anim_idle, anim_walk_up, anim_walk_down, anim_walk_left, anim_walk_right,
				 anim_dig_up, anim_dig_down, anim_dig_left, anim_dig_right,
				 anim_hurt, anim_death, anim_bomb_place]:
		sprite_frames.add_animation(anim)
		sprite_frames.set_animation_loop(anim, anim.begins_with("walk") || anim.begins_with("idle"))
		sprite_frames.set_animation_speed(anim, 8.0)
	
	_sprite.sprite_frames = sprite_frames
	_sprite.play(anim_idle)
	
	_collision_shape = CollisionShape2D.new()
	_collision_shape.name = "CollisionShape2D"
	var rect_shape = RectangleShape2D.new()
	rect_shape.size = Vector2(28, 28)
	_collision_shape.shape = rect_shape
	add_child(_collision_shape)
	
	_animation_player = AnimationPlayer.new()
	_animation_player.name = "AnimationPlayer"
	add_child(_animation_player)

func _physics_process(delta: float) -> void:
	if is_moving:
		_update_movement(delta)
	elif is_digging:
		_update_digging(delta)
	
	if invincibility_timer > 0:
		invincibility_timer -= delta
		if invincibility_timer <= 0:
			is_invincible = false
			modulate = Color(1, 1, 1, 1)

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
		moved.emit(grid_position)
		
		if LevelManager.check_exit_reached(grid_position):
			GameManager.level_complete()
		
		_check_pending_move()

func _update_digging(delta: float) -> void:
	dig_timer += delta
	if dig_timer >= dig_duration:
		is_digging = false
		dig_timer = 0.0
		_play_idle_animation()

func _check_pending_move() -> void:
	if pending_direction != Vector2i(0, 0):
		var dir = pending_direction
		pending_direction = Vector2i(0, 0)
		try_move(dir)

func try_move(direction: Vector2i) -> bool:
	if is_moving || is_digging:
		pending_direction = direction
		return false
	
	var new_pos = grid_position + direction
	
	if !_is_valid_position(new_pos):
		_play_wall_hit_animation(direction)
		return false
	
	var tile = LevelManager.get_tile(new_pos)
	
	if tile == LevelManager.TILE_WALL:
		_play_wall_hit_animation(direction)
		return false
	
	if tile == LevelManager.TILE_STONE:
		if PhysicsManager.push_stone(new_pos, direction):
			_execute_move(new_pos, direction)
			return true
		else:
			_play_wall_hit_animation(direction)
			return false
	
	if tile in [LevelManager.TILE_DIRT, LevelManager.TILE_DIAMOND, LevelManager.TILE_RARE_DIAMOND, 
				LevelManager.TILE_BONUS_DIAMOND, LevelManager.TILE_SECRET_DIAMOND]:
		try_dig(new_pos)
		return false
	
	if LevelManager.is_walkable(new_pos):
		_execute_move(new_pos, direction)
		return true
	
	return false

func _execute_move(new_pos: Vector2i, direction: Vector2i) -> void:
	last_move_direction = direction
	target_position = new_pos
	is_moving = true
	move_timer = 0.0
	_play_walk_animation(direction)

func try_dig(target_pos: Vector2i) -> bool:
	if is_moving || is_digging:
		return false
	
	var direction = target_pos - grid_position
	if direction.length() > 1.5:
		return false
	
	last_move_direction = direction
	is_digging = true
	dig_timer = 0.0
	_play_dig_animation(direction)
	
	var tile = LevelManager.get_tile(target_pos)
	
	if tile == LevelManager.TILE_DIRT:
		LevelManager.set_tile(target_pos, LevelManager.TILE_EMPTY)
		dug.emit(target_pos, tile)
		AudioManager.play_dig_sound()
		return true
	
	elif LevelManager.is_diamond(target_pos):
		var diamond_type = LevelManager.collect_diamond(target_pos)
		diamond_collected.emit(diamond_type)
		AudioManager.play_diamond_collect(diamond_type)
		GameManager.add_diamond(diamond_type)
		dug.emit(target_pos, tile)
		return true
	
	elif tile == LevelManager.TILE_BOMB_PICKUP:
		LevelManager.set_tile(target_pos, LevelManager.TILE_EMPTY)
		GameManager.add_bomb(1)
		dug.emit(target_pos, tile)
		AudioManager.play_dig_sound()
		return true
	
	elif tile == LevelManager.TILE_LIFE_PICKUP:
		LevelManager.set_tile(target_pos, LevelManager.TILE_EMPTY)
		GameManager.add_bomb(0)
		GameManager.lives = min(GameManager.lives + 1, GameManager.max_lives)
		GameManager.lives_changed.emit(GameManager.lives)
		dug.emit(target_pos, tile)
		AudioManager.play_dig_sound()
		return true
	
	elif tile == LevelManager.TILE_KEY:
		LevelManager.set_tile(target_pos, LevelManager.TILE_EMPTY)
		AudioManager.play_key_collect()
		dug.emit(target_pos, tile)
		return true
	
	return false

func place_bomb() -> bool:
	if GameManager.use_bomb():
		var bomb_id = ExplosionManager.place_bomb(grid_position)
		if bomb_id != -1:
			bomb_placed.emit(grid_position)
			_play_animation(anim_bomb_place)
			return true
	return false

func take_damage(amount: int = 1) -> void:
	if is_invincible || GameManager.get_state() != GameManager.GameState.PLAYING:
		return
	
	is_invincible = true
	invincibility_timer = invincibility_duration
	modulate = Color(1, 0.5, 0.5, 0.7)
	
	_play_animation(anim_hurt)
	AudioManager.play_player_hurt()
	
	GameManager.lose_life()
	hurt.emit(amount)

func die() -> void:
	_play_animation(anim_death)
	AudioManager.play_player_death()
	set_process(false)
	set_physics_process(false)
	_collision_shape.disabled = true
	died.emit()

func respawn() -> void:
	grid_position = LevelManager.get_player_start_grid()
	target_position = grid_position
	global_position = LevelManager.grid_to_world(grid_position)
	is_moving = false
	is_digging = false
	is_invincible = true
	invincibility_timer = invincibility_duration
	modulate = Color(1, 1, 1, 1)
	_collision_shape.disabled = false
	set_process(true)
	set_physics_process(true)
	_play_idle_animation()

func _play_walk_animation(direction: Vector2i) -> void:
	var anim = match direction:
		Vector2i(0, -1): anim_walk_up
		Vector2i(0, 1): anim_walk_down
		Vector2i(-1, 0): anim_walk_left
		Vector2i(1, 0): anim_walk_right
		_: anim_idle
	_play_animation(anim)

func _play_dig_animation(direction: Vector2i) -> void:
	var anim = match direction:
		Vector2i(0, -1): anim_dig_up
		Vector2i(0, 1): anim_dig_down
		Vector2i(-1, 0): anim_dig_left
		Vector2i(1, 0): anim_dig_right
		_: anim_dig_down
	_play_animation(anim)

func _play_idle_animation() -> void:
	var anim = match last_move_direction:
		Vector2i(0, -1): anim_walk_up
		Vector2i(0, 1): anim_walk_down
		Vector2i(-1, 0): anim_walk_left
		Vector2i(1, 0): anim_walk_right
		_: anim_idle
	
	if _sprite && _sprite.sprite_frames.has_animation(anim.replace("walk_", "idle_")):
		anim = anim.replace("walk_", "idle_")
	
	_play_animation(anim)

func _play_wall_hit_animation(direction: Vector2i) -> void:
	_play_dig_animation(direction)
	AudioManager.play_wall_hit()

func _play_animation(anim_name: String) -> void:
	if _animation_player && _animation_player.has_animation(anim_name):
		_animation_player.play(anim_name)
	elif _sprite && _sprite.sprite_frames.has_animation(anim_name):
		_sprite.play(anim_name)

func _is_valid_position(pos: Vector2i) -> bool:
	var size = LevelManager.get_grid_size()
	return pos.x >= 0 && pos.x < size.x && pos.y >= 0 && pos.y < size.y

func get_grid_position() -> Vector2i:
	return grid_position

func set_grid_position(pos: Vector2i) -> void:
	grid_position = pos
	target_position = pos
	global_position = LevelManager.grid_to_world(pos)

func activate() -> void:
	set_process(true)
	set_physics_process(true)
	_collision_shape.disabled = false
	_play_idle_animation()

func deactivate() -> void:
	set_process(false)
	set_physics_process(false)
	_collision_shape.disabled = true

func get_last_move_direction() -> Vector2i:
	return last_move_direction