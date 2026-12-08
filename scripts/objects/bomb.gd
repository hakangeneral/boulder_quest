extends Node2D

class_name Bomb

## BOULDER QUEST - Patlayıcı Nesnesi
## Geri sayım, görsel efektler, patlama animasyonu, partiküller

signal timer_updated(remaining: float)
signal exploded(position: Vector2i, radius: int)

@export_group("Timing")
@export var timer_duration: float = 3.0
@export var blink_threshold: float = 1.0
@export var pulse_speed: float = 2.0

@export_group("Visual Effects")
@export var enable_particles: bool = true
@export var enable_screen_shake: bool = true
@export var scale_pulse_amount: float = 0.15

var _timer: float = 0.0
var _grid_position: Vector2i = Vector2i(0, 0)
var _radius: int = 1
var _animation_player: AnimationPlayer = null
var _sprite: AnimatedSprite2D = null
var _particles: GPUParticles2D = null
var _timer_label: Label = null
var _active: bool = false
var _pulse_phase: float = 0.0

func _ready() -> void:
	_animation_player = get_node_or_null("AnimationPlayer")
	_sprite = get_node_or_null("AnimatedSprite2D")
	
	if not _animation_player && not _sprite:
		_create_placeholder_graphics()
	
	_create_timer_label()
	_create_particles()
	
	set_process(false)
	print("[Bomb] Ready")

func _create_placeholder_graphics() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "AnimatedSprite2D"
	_sprite.centered = true
	add_child(_sprite)
	
	var sprite_frames = SpriteFrames.new()
	sprite_frames.add_animation("idle")
	sprite_frames.add_animation("tick")
	sprite_frames.add_animation("warning")
	sprite_frames.add_animation("explode")
	
	sprite_frames.set_animation_loop("idle", true)
	sprite_frames.set_animation_speed("idle", 2.0)
	sprite_frames.set_animation_speed("tick", 4.0)
	sprite_frames.set_animation_speed("warning", 8.0)
	sprite_frames.set_animation_speed("explode", 12.0)
	sprite_frames.set_animation_loop("explode", false)
	
	_sprite.sprite_frames = sprite_frames
	_sprite.play("idle")
	
	_animation_player = AnimationPlayer.new()
	_animation_player.name = "AnimationPlayer"
	add_child(_animation_player)

func _create_timer_label() -> void:
	_timer_label = Label.new()
	_timer_label.name = "TimerLabel"
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timer_label.add_theme_font_size_override("font_size", 18)
	_timer_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_timer_label.add_theme_color_override("outline_color", Color(0, 0, 0))
	_timer_label.add_theme_constant_override("outline_size", 2)
	_timer_label.custom_minimum_size = Vector2(32, 24)
	_timer_label.visible = false
	add_child(_timer_label)

func _create_particles() -> void:
	if !enable_particles:
		return
	
	_particles = GPUParticles2D.new()
	_particles.name = "FuseParticles"
	_particles.emitting = false
	_particles.one_shot = false
	_particles.amount = 8
	_particles.lifetime = 0.5
	_particles.explosiveness = 0.3
	_particles.speed_scale = 20.0
	_particles.gravity = Vector2(0, -30)
	_particles.spread = PI
	_particles.local_coords = false
	add_child(_particles)

func activate(grid_pos: Vector2i, duration: float, radius: int) -> void:
	_grid_position = grid_pos
	_timer = duration
	_radius = radius
	_active = true
	_pulse_phase = 0.0
	global_position = LevelManager.grid_to_world(grid_pos)
	set_process(true)
	_sprite.play("idle")
	_timer_label.visible = true
	
	if _particles:
		_particles.emitting = true

func _process(delta: float) -> void:
	if !_active:
		return
	
	_timer -= delta
	_pulse_phase += delta * pulse_speed
	timer_updated.emit(_timer)
	
	# Timer label güncelle
	_timer_label.text = str(ceil(_timer))
	
	# Pulse animasyonu (scale)
	var pulse = sin(_pulse_phase * PI * 2) * scale_pulse_amount + 1.0
	_sprite.scale = Vector2(pulse, pulse)
	_timer_label.scale = Vector2(pulse, pulse)
	
	# Son saniyelerde uyarı modu
	if _timer <= blink_threshold && _timer > 0:
		_sprite.play("warning")
		_timer_label.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
		
		# Hızlı yanıp sönme
		var blink_speed = lerp(4.0, 16.0, 1.0 - _timer / blink_threshold)
		var alpha = (sin(_pulse_phase * blink_speed * PI * 2) * 0.5 + 0.5) * 0.5 + 0.5
		_sprite.modulate = Color(1, 1, 1, alpha)
		_timer_label.modulate = Color(1, 1, 1, alpha)
		
		# Partikül hızı artır
		if _particles:
			_particles.amount = 16
			_particles.speed_scale = 40.0
	else:
		_timer_label.add_theme_color_override("font_color", Color(1, 1, 1))
		_sprite.modulate = Color(1, 1, 1, 1)
		_timer_label.modulate = Color(1, 1, 1, 1)
	
	if _timer <= 0:
		_explode()

func update_timer(remaining: float) -> void:
	_timer = remaining

func _explode() -> void:
	_active = false
	set_process(false)
	_timer_label.visible = false
	
	if _particles:
		_particles.emitting = false
		_particles.one_shot = true
		_particles.amount = 30
		_particles.lifetime = 0.8
		_particles.speed_scale = 150.0
		_particles.explosiveness = 1.0
		_particles.emitting = true
	
	_sprite.play("explode")
	_sprite.scale = Vector2(1.5, 1.5)
	
	# Ekran sallama
	if enable_screen_shake:
		ExplosionManager._trigger_screen_shake(15.0, 0.4)
	
	if _animation_player && _animation_player.has_animation("explode"):
		_animation_player.play("explode")
		await _animation_player.animation_finished
	else:
		await get_tree().create_timer(0.4).timeout
	
	# Patlama partikülleri
	_create_explosion_particles()
	
	exploded.emit(_grid_position, _radius)
	queue_free()

func _create_explosion_particles() -> void:
	if !enable_particles:
		return
	
	var explosion_particles = GPUParticles2D.new()
	explosion_particles.emitting = true
	explosion_particles.one_shot = true
	explosion_particles.amount = 50
	explosion_particles.lifetime = 1.0
	explosion_particles.explosiveness = 1.0
	explosion_particles.speed_scale = 200.0
	explosion_particles.spread = PI * 2
	explosion_particles.gravity = Vector2(0, 50)
	explosion_particles.local_coords = false
	explosion_particles.global_position = global_position
	get_tree().root.add_child(explosion_particles)

func get_grid_position() -> Vector2i:
	return _grid_position

func get_remaining_time() -> float:
	return _timer

func pause() -> void:
	set_process(false)
	if _particles:
		_particles.emitting = false

func resume() -> void:
	if _active:
		set_process(true)
		if _particles:
			_particles.emitting = true