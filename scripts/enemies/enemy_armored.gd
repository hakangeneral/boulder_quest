extends EnemyBase

class_name EnemyArmored

## BOULDER QUEST - Zırhlı Yaratık
## Normal patlamalara dayanıklı, daha yüksek can, yavaş, kalkan mekanizması

@export var armor_reduction: int = 1
@export var shield_recharge_time: float = 10.0

var _shield_active: bool = true
var _shield_timer: float = 0.0

func _ready() -> void:
	super._ready()
	hp = 3
	score_value = 300
	move_duration = 0.35
	detection_range = 7
	immune_to_normal_explosion = true
	knockback_resistance = 0.5
	patrol_wait_time = 2.0
	patrol_randomness = 0.2
	chase_persistence = 5.0
	lose_target_distance = 12
	name = "EnemyArmored"
	print("[EnemyArmored] Ready")

func _physics_process(delta: float) -> void:
	if !_shield_active:
		_shield_timer -= delta
		if _shield_timer <= 0:
			_shield_active = true
			_play_animation("alert")
			AudioManager.play_bomb_tick()
	
	super._physics_process(delta)

func take_damage(amount: int, source: String = "unknown") -> void:
	if source == "explosion" && immune_to_normal_explosion && _shield_active:
		_shield_active = false
		_shield_timer = shield_recharge_time
		_play_animation("hurt")
		AudioManager.play_wall_hit()
		_sprite.modulate = Color(0.5, 0.5, 1)
		call_deferred("_reset_shield_color")
		return
	
	if source == "stone_crush":
		super.take_damage(amount, source)
		return
	
	var actual_damage = max(1, amount - armor_reduction)
	super.take_damage(actual_damage, source)

func _reset_shield_color() -> void:
	_sprite.modulate = Color(1, 1, 1)

func _update_ai(delta: float) -> void:
	# Base class AI kullan
	super._update_ai(delta)
	
	# Zırhlı yaratık daha agresif takip eder
	if current_state == "patrol":
		var player = _get_player()
		if player:
			var distance = (player.get_grid_position() - grid_position).length()
			if distance <= detection_range + 2:
				_set_state("chase")

func die(killer: String = "unknown") -> void:
	PhysicsManager.trigger_explosion(grid_position, 1)
	super.die(killer)