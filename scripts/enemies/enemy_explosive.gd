extends EnemyBase

class_name EnemyExplosive

## BOULDER QUEST - Patlayıcı Böcek
## Oyuncuya yaklaştığında patlar, çevresine hasar verir

@export var explosion_radius: int = 1
@export var explosion_damage: int = 2
@export var trigger_distance: int = 1
@export var fuse_time: float = 0.5

var _primed: bool = false
var _fuse_timer: float = 0.0

func _ready() -> void:
	super._ready()
	hp = 1
	score_value = 150
	move_duration = 0.2
	detection_range = 4
	immune_to_normal_explosion = true
	patrol_wait_time = 1.0
	patrol_randomness = 0.5
	chase_persistence = 4.0
	lose_target_distance = 10
	name = "EnemyExplosive"
	print("[EnemyExplosive] Ready")

func _physics_process(delta: float) -> void:
	if _primed:
		_fuse_timer -= delta
		if _fuse_timer <= 0:
			_explode()
		return
	
	super._physics_process(delta)

func _update_ai(delta: float) -> void:
	var player = _get_player()
	if player:
		var distance = (player.get_grid_position() - grid_position).length()
		
		if distance <= trigger_distance && !_primed:
			_prime()
			return
		
		# Base class AI handles chase/patrol states
		super._update_ai(delta)
	else:
		super._update_ai(delta)

func _prime() -> void:
	_primed = true
	_fuse_timer = fuse_time
	_set_state("idle")
	is_moving = false
	_play_animation("alert")
	AudioManager.play_bomb_tick()

func _explode() -> void:
	var affected = []
	var grid_size = LevelManager.get_grid_size()
	
	for y in range(-explosion_radius, explosion_radius + 1):
		for x in range(-explosion_radius, explosion_radius + 1):
			var pos = grid_position + Vector2i(x, y)
			if pos.x >= 0 && pos.x < grid_size.x && pos.y >= 0 && pos.y < grid_size.y:
				var distance = sqrt(x * x + y * y)
				if distance <= explosion_radius + 0.5:
					affected.append(pos)
	
	for pos in affected:
		var tile = LevelManager.get_tile(pos)
		
		if pos == grid_position:
			continue
		
		if tile in [LevelManager.TILE_STONE, LevelManager.TILE_DIRT, LevelManager.TILE_DIAMOND, LevelManager.TILE_RARE_DIAMOND, LevelManager.TILE_BONUS_DIAMOND, LevelManager.TILE_SECRET_DIAMOND]:
			LevelManager.set_tile(pos, LevelManager.TILE_EMPTY)
		
		var enemy = _get_enemy_at(pos)
		if enemy && enemy != self:
			enemy.take_damage(explosion_damage, "explosion")
		
		var player = _get_player()
		if player && player.get_grid_position() == pos:
			player.take_damage(explosion_damage)
	
	PhysicsManager.trigger_explosion(grid_position, explosion_radius)
	AudioManager.play_explosion(0.8)
	
	die("self_destruct")

func take_damage(amount: int, source: String = "unknown") -> void:
	if source == "explosion" && immune_to_normal_explosion:
		return
	
	super.take_damage(amount, source)
	
	if hp > 0 && !_primed && randf() < 0.5:
		_prime()

func die(killer: String = "unknown") -> void:
	if _primed:
		_explode()
		return
	
	super.die(killer)