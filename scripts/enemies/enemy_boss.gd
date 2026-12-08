extends EnemyBase

class_name EnemyBoss

## BOULDER QUEST - Dev Mağara Canavarı
## Bölüm sonu düşmanı, çoklu fazlı, özel yetenekler

@export var phase1_hp: int = 10
@export var phase2_hp: int = 15
@export var phase3_hp: int = 20
@export var charge_speed_multiplier: float = 2.0
@export var summon_interval: float = 8.0
@export var ground_slam_cooldown: float = 5.0

var _current_phase: int = 1
var _max_hp: int = 0
var _summon_timer: float = 0.0
var _slam_timer: float = 0.0
var _charging: bool = false
var _charge_direction: Vector2i = Vector2i(0, 0)
var _charge_tiles: int = 0
var _enraged: bool = false

func _ready() -> void:
	super._ready()
	_current_phase = 1
	_max_hp = phase1_hp
	hp = _max_hp
	score_value = 2000
	move_duration = 0.3
	detection_range = 10
	immune_to_normal_explosion = true
	can_break_walls = true
	knockback_resistance = 1.0
	patrol_wait_time = 1.0
	chase_persistence = 10.0
	lose_target_distance = 20
	name = "EnemyBoss"
	print("[EnemyBoss] Ready - Phase 1")

func _physics_process(delta: float) -> void:
	if _charging:
		_update_charge(delta)
		return
	
	_summon_timer -= delta
	_slam_timer -= delta
	
	super._physics_process(delta)

func _update_ai(delta: float) -> void:
	var player = _get_player()
	if not player:
		_set_state("idle")
		return
	
	var distance = (player.get_grid_position() - grid_position).length()
	
	if distance <= 2 && _slam_timer <= 0:
		_ground_slam()
		return
	
	if distance <= 6 && _summon_timer <= 0 && _current_phase >= 2:
		_summon_minions()
		return
	
	if distance <= 8 && randf() < 0.02 && !_charging:
		_start_charge(player.get_grid_position())
		return
	
	# Base AI handles chase/patrol, but boss is always aggressive
	if distance <= detection_range:
		_set_state("chase")
	else:
		_set_state("patrol")
	
	super._update_ai(delta)

func _start_charge(target_pos: Vector2i) -> void:
	var diff = target_pos - grid_position
	
	if abs(diff.x) > abs(diff.y):
		_charge_direction = Vector2i(sign(diff.x), 0)
	else:
		_charge_direction = Vector2i(0, sign(diff.y))
	
	_charging = true
	_charge_tiles = 0
	_play_animation("alert")
	AudioManager.play_bomb_tick()

func _update_charge(delta: float) -> void:
	if _charge_tiles >= 5:
		_charging = false
		_charge_tiles = 0
		move_duration = 0.3
		return
	
	if try_move(_charge_direction):
		_charge_tiles += 1
		move_duration = 0.1 / charge_speed_multiplier
	else:
		_charging = false
		_charge_tiles = 0
		move_duration = 0.3

func _ground_slam() -> void:
	_slam_timer = ground_slam_cooldown
	
	var affected = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			var pos = grid_position + Vector2i(x, y)
			if _is_valid_position(pos):
				affected.append(pos)
	
	for pos in affected:
		var tile = LevelManager.get_tile(pos)
		if tile in [LevelManager.TILE_STONE, LevelManager.TILE_DIRT, LevelManager.TILE_DIAMOND, LevelManager.TILE_RARE_DIAMOND, LevelManager.TILE_BONUS_DIAMOND, LevelManager.TILE_SECRET_DIAMOND]:
			LevelManager.set_tile(pos, LevelManager.TILE_EMPTY)
		
		var enemy = _get_enemy_at(pos)
		if enemy && enemy != self:
			enemy.take_damage(2, "boss_slam")
		
		var player = _get_player()
		if player && player.get_grid_position() == pos:
			player.take_damage(2)
	
	PhysicsManager.trigger_explosion(grid_position, 1)
	AudioManager.play_explosion(1.0)
	_play_animation("hurt")

func _summon_minions() -> void:
	_summon_timer = summon_interval
	
	var spawn_positions = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			if x == 0 && y == 0:
				continue
			var pos = grid_position + Vector2i(x, y)
			if _is_valid_position(pos) && LevelManager.is_walkable(pos):
				spawn_positions.append(pos)
	
	spawn_positions.shuffle()
	
	for i in range(min(3, spawn_positions.size())):
		_spawn_minion(spawn_positions[i])

func _spawn_minion(position: Vector2i) -> void:
	var enemy_scene = preload("res://scenes/enemies/enemy_basic.tscn")
	var enemy = enemy_scene.instantiate()
	enemy.set_grid_position(position)
	enemy.activate()
	get_tree().root.add_child(enemy)

func take_damage(amount: int, source: String = "unknown") -> void:
	if source == "explosion" && immune_to_normal_explosion:
		return
	
	super.take_damage(amount, source)
	
	_check_phase_transition()

func _check_phase_transition() -> void:
	var hp_percent = hp / _max_hp
	
	if _current_phase == 1 && hp_percent <= 0.7:
		_enter_phase_2()
	elif _current_phase == 2 && hp_percent <= 0.4:
		_enter_phase_3()
	elif _current_phase == 3 && hp_percent <= 0.15 && !_enraged:
		_enter_rage_mode()

func _enter_phase_2() -> void:
	_current_phase = 2
	_max_hp = phase2_hp
	move_duration = 0.25
	detection_range = 12
	_summon_timer = 3.0
	_enraged = false
	_play_animation("alert")
	AudioManager.play_explosion(0.5)
	print("[EnemyBoss] Phase 2")

func _enter_phase_3() -> void:
	_current_phase = 3
	_max_hp = phase3_hp
	move_duration = 0.2
	detection_range = 15
	_slam_timer = 1.0
	_enraged = false
	_play_animation("alert")
	AudioManager.play_explosion(0.7)
	print("[EnemyBoss] Phase 3")

func _enter_rage_mode() -> void:
	_enraged = true
	move_duration = 0.15
	charge_speed_multiplier = 3.0
	summon_interval = 4.0
	ground_slam_cooldown = 3.0
	_play_animation("alert")
	modulate = Color(1, 0.2, 0.2)
	AudioManager.play_explosion(1.0)
	print("[EnemyBoss] RAGE MODE!")

func die(killer: String = "unknown") -> void:
	PhysicsManager.trigger_explosion(grid_position, 2)
	super.die(killer)