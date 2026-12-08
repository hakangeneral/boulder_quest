extends EnemyBase

class_name EnemyBasic

## BOULDER QUEST - Temel Mağara Yaratığı
## Oyuncuyu basit takip eder, rastgele dolaşır

@export var wander_chance: float = 0.3

func _ready() -> void:
	super._ready()
	hp = 1
	score_value = 100
	move_duration = 0.25
	detection_range = 5
	patrol_wait_time = 1.5
	patrol_randomness = 0.4
	chase_persistence = 2.0
	lose_target_distance = 8
	name = "EnemyBasic"
	print("[EnemyBasic] Ready")

func _update_ai(delta: float) -> void:
	# Base class AI kullan, sadece state transitions override et
	super._update_ai(delta)
	
	# Ekstra: Yakın mesafede rastgele hareket etme şansı
	if current_state == "chase" && randf() < 0.05:
		_try_random_move()