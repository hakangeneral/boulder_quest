extends Node

class_name ExplosionManager

## BOULDER QUEST - Patlama Yöneticisi
## Patlayıcı yerleştirme, geri sayım, zincirleme reaksiyonlar, partikül efektler, görsel geri bildirim

signal bomb_placed(position: Vector2i, timer: float)
signal bomb_tick(position: Vector2i, remaining: float)
signal bomb_exploded(position: Vector2i, radius: int, chain_count: int)
signal chain_explosion(start_pos: Vector2i, chain_positions: Array[Vector2i], depth: int)
signal explosion_visual(position: Vector2i, radius: int, intensity: float)
signal chain_ended()

@export_group("Bomb Settings")
@export var default_timer: float = 3.0
@export var default_radius: int = 1

@export_group("Chain Reaction")
@export var chain_reaction_delay: float = 0.15
@export var max_chain_depth: int = 10
@export var chain_visual_delay: float = 0.05

@export_group("Visual Effects")
@export var enable_explosion_particles: bool = true
@export var enable_chain_lines: bool = true
@export var enable_screen_shake: bool = true
@export var screen_shake_base_intensity: float = 10.0

var _active_bombs: Dictionary = {}
var _bomb_id_counter: int = 0
var _chain_reaction_queue: Array = []
var _processing_chain: bool = false
var _chain_line_nodes: Array[Node2D] = []

func _ready() -> void:
	print("[ExplosionManager] Initialized")

func place_bomb(position: Vector2i, timer: float = -1, radius: int = -1, owner: String = "player") -> int:
	if timer < 0:
		timer = default_timer
	if radius < 0:
		radius = default_radius
	
	if LevelManager.get_tile(position) != LevelManager.TILE_EMPTY:
		return -1
	
	_bomb_id_counter += 1
	var bomb_id = _bomb_id_counter
	
	var bomb_data = {
		"id": bomb_id,
		"position": position,
		"timer": timer,
		"radius": radius,
		"owner": owner,
		"active": true,
		"visual_node": null
	}
	
	_active_bombs[bomb_id] = bomb_data
	
	_create_bomb_visual(bomb_id, position, timer)
	
	bomb_placed.emit(position, timer)
	AudioManager.play_bomb_place()
	
	return bomb_id

func _create_bomb_visual(bomb_id: int, position: Vector2i, timer: float) -> void:
	var bomb_scene = _get_bomb_scene()
	if not bomb_scene:
		return
	
	var bomb_instance = bomb_scene.instantiate()
	bomb_instance.name = "Bomb_" + str(bomb_id)
	bomb_instance.global_position = LevelManager.grid_to_world(position)
	
	if bomb_instance.has_method("set_timer"):
		bomb_instance.set_timer(timer)
	
	get_tree().root.add_child(bomb_instance)
	_active_bombs[bomb_id]["visual_node"] = bomb_instance

func _get_bomb_scene() -> PackedScene:
	return preload("res://scenes/objects/bomb.tscn")

func _process(delta: float) -> void:
	_update_bomb_timers(delta)
	_process_chain_reactions(delta)
	_update_chain_lines(delta)

func _update_bomb_timers(delta: float) -> void:
	var to_remove = []
	
	for bomb_id in _active_bombs:
		var bomb = _active_bombs[bomb_id]
		if not bomb.active:
			continue
		
		bomb.timer -= delta
		
		if bomb.visual_node && bomb.visual_node.is_inside_tree():
			if bomb.visual_node.has_method("update_timer"):
				bomb.visual_node.update_timer(bomb.timer)
		
		bomb_tick.emit(bomb.position, bomb.timer)
		
		if bomb.timer <= 0:
			to_remove.append(bomb_id)
	
	for bomb_id in to_remove:
		_explode_bomb(bomb_id)

func _explode_bomb(bomb_id: int) -> void:
	if not _active_bombs.has(bomb_id):
		return
	
	var bomb = _active_bombs[bomb_id]
	bomb.active = false
	
	var chain_positions = _calculate_explosion(bomb.position, bomb.radius)
	var chain_count = _trigger_chain_reactions(chain_positions, bomb.position)
	
	# Görsel patlama efekti
	_create_explosion_visual(bomb.position, bomb.radius, chain_count)
	
	bomb_exploded.emit(bomb.position, bomb.radius, chain_count)
	
	if bomb.visual_node && bomb.visual_node.is_inside_tree():
		bomb.visual_node.queue_free()
	
	_active_bombs.erase(bomb_id)

func _create_explosion_visual(center: Vector2i, radius: int, chain_count: int) -> void:
	# Ekran sallama
	if enable_screen_shake:
		var intensity = screen_shake_base_intensity * (1.0 + chain_count * 0.3)
		_trigger_screen_shake(intensity, 0.3 + chain_count * 0.1)
	
	# Patlama partikülleri
	if enable_explosion_particles:
		_create_explosion_particles(center, radius)
	
	# Zincirleme varsa görsel çizgiler
	if chain_count > 0 && enable_chain_lines:
		_create_chain_visual(center, chain_count)
	
	# Ses
	var audio_intensity = clamp(0.5 + chain_count * 0.15, 0.5, 1.5)
	AudioManager.play_explosion(audio_intensity)
	
	explosion_visual.emit(center, radius, audio_intensity)

func _create_explosion_particles(center: Vector2i, radius: int) -> void:
	if !enable_explosion_particles:
		return
	
	var world_pos = LevelManager.grid_to_world(center)
	
	var explosion_particles = GPUParticles2D.new()
	explosion_particles.name = "ExplosionParticles_" + str(randi())
	explosion_particles.emitting = true
	explosion_particles.one_shot = true
	explosion_particles.amount = 40 + radius * 10
	explosion_particles.lifetime = 0.8
	explosion_particles.explosiveness = 1.0
	explosion_particles.speed_scale = 180.0
	explosion_particles.spread = PI * 2
	explosion_particles.gravity = Vector2(0, 80)
	explosion_particles.local_coords = false
	explosion_particles.global_position = world_pos
	get_tree().root.add_child(explosion_particles)
	
	# İkinci dalga partikülleri (duman)
	var smoke_particles = GPUParticles2D.new()
	smoke_particles.name = "SmokeParticles_" + str(randi())
	smoke_particles.emitting = true
	smoke_particles.one_shot = true
	smoke_particles.amount = 20
	smoke_particles.lifetime = 1.5
	smoke_particles.explosiveness = 0.5
	smoke_particles.speed_scale = 50.0
	smoke_particles.spread = PI * 2
	smoke_particles.gravity = Vector2(0, -20)
	smoke_particles.local_coords = false
	smoke_particles.global_position = world_pos
	get_tree().root.add_child(smoke_particles)

func _create_chain_visual(origin: Vector2i, chain_count: int) -> void:
	if !enable_chain_lines:
		return
	
	# Basit zincir görselleştirmesi - ileride genişletilebilir
	var line = Line2D.new()
	line.name = "ChainLine_" + str(randi())
	line.width = 3.0
	line.default_color = Color(1, 0.5, 0, 0.8)
	line.points = [Vector2(0, 0)]
	line.global_position = LevelManager.grid_to_world(origin)
	get_tree().root.add_child(line)
	
	_chain_line_nodes.append(line)
	
	# Animasyon
	var tween = line.create_tween()
	tween.tween_property(line, "width", 0.0, 0.5)
	tween.tween_property(line, "default_color:a", 0.0, 0.5)
	tween.tween_callback(line.queue_free.bind())
	tween.finished.connect(_on_chain_line_finished.bind(line))

func _on_chain_line_finished(line: Node2D) -> void:
	if _chain_line_nodes.has(line):
		_chain_line_nodes.erase(line)

func _update_chain_lines(delta: float) -> void:
	# Gelecekte chain line animasyonları için
	pass

func _calculate_explosion(center: Vector2i, radius: int) -> Array[Vector2i]:
	var affected = []
	var grid_size = LevelManager.get_grid_size()
	
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			var pos = center + Vector2i(x, y)
			if pos.x >= 0 && pos.x < grid_size.x && pos.y >= 0 && pos.y < grid_size.y:
				var distance = sqrt(x * x + y * y)
				if distance <= radius + 0.5:
					affected.append(pos)
	
	return affected

func _trigger_chain_reactions(affected_positions: Array[Vector2i], origin: Vector2i) -> int:
	var chain_count = 0
	var chain_positions = []
	
	for pos in affected_positions:
		var tile = LevelManager.get_tile(pos)
		
		if tile == LevelManager.TILE_STONE:
			PhysicsManager.trigger_explosion(pos, 1)
			chain_positions.append(pos)
			chain_count += 1
		
		elif tile in [LevelManager.TILE_ENEMY_BASIC, LevelManager.TILE_ENEMY_EXPLOSIVE, LevelManager.TILE_ENEMY_ARMORED, LevelManager.TILE_ENEMY_BOSS]:
			_trigger_enemy_explosion(pos)
			chain_positions.append(pos)
			chain_count += 1
		
		elif tile in [LevelManager.TILE_DIAMOND, LevelManager.TILE_RARE_DIAMOND, LevelManager.TILE_BONUS_DIAMOND, LevelManager.TILE_SECRET_DIAMOND]:
			LevelManager.set_tile(pos, LevelManager.TILE_EMPTY)
			chain_positions.append(pos)
		
		elif tile == LevelManager.TILE_BOMB_PICKUP:
			LevelManager.set_tile(pos, LevelManager.TILE_EMPTY)
			chain_positions.append(pos)
		
		elif tile == LevelManager.TILE_DIRT:
			LevelManager.set_tile(pos, LevelManager.TILE_EMPTY)
			chain_positions.append(pos)
	
	if chain_positions.size() > 0:
		_chain_reaction_queue.append({
			"positions": chain_positions,
			"origin": origin,
			"delay": chain_reaction_delay,
			"depth": 1,
			"visual_delay": chain_visual_delay
		})
	
	return chain_count

func _trigger_enemy_explosion(position: Vector2i) -> void:
	var enemy = _get_enemy_at(position)
	if enemy && enemy.has_method("die"):
		enemy.die(true)

func _get_enemy_at(position: Vector2i) -> Node:
	var enemies = get_tree().get_nodes_in_group("enemies")
	for e in enemies:
		if e.has_method("get_grid_position") && e.get_grid_position() == position:
			return e
	return null

func _process_chain_reactions(delta: float) -> void:
	if _processing_chain:
		return
	
	if _chain_reaction_queue.is_empty():
		return
	
	var next_reaction = _chain_reaction_queue[0]
	next_reaction.delay -= delta
	next_reaction.visual_delay -= delta
	
	# Görsel tetikleme (biraz önce)
	if next_reaction.visual_delay <= 0 && not next_reaction.get("visual_triggered", false):
		next_reaction.visual_triggered = true
		chain_explosion.emit(next_reaction.origin, next_reaction.positions, next_reaction.depth)
	
	if next_reaction.delay <= 0:
		_chain_reaction_queue.remove_at(0)
		_execute_chain_reaction(next_reaction)

func _execute_chain_reaction(reaction: Dictionary) -> void:
	_processing_chain = true
	
	var positions = reaction.positions
	var origin = reaction.origin
	var depth = reaction.depth
	
	var new_chain_positions = []
	
	for pos in positions:
		var tile = LevelManager.get_tile(pos)
		
		if tile == LevelManager.TILE_STONE:
			PhysicsManager.trigger_explosion(pos, 1)
			new_chain_positions.append(pos)
		
		elif tile in [LevelManager.TILE_ENEMY_BASIC, LevelManager.TILE_ENEMY_EXPLOSIVE, LevelManager.TILE_ENEMY_ARMORED, LevelManager.TILE_ENEMY_BOSS]:
			_trigger_enemy_explosion(pos)
			new_chain_positions.append(pos)
	
	if new_chain_positions.size() > 0 && depth < max_chain_depth:
		_chain_reaction_queue.append({
			"positions": new_chain_positions,
			"origin": origin,
			"delay": chain_reaction_delay,
			"depth": depth + 1,
			"visual_delay": chain_visual_delay,
			"visual_triggered": false
		})
	else:
		# Zincir bitti
		if _chain_reaction_queue.is_empty():
			chain_ended.emit()
	
	_processing_chain = false

func remove_bomb(bomb_id: int) -> bool:
	if _active_bombs.has(bomb_id) && _active_bombs[bomb_id].active:
		var bomb = _active_bombs[bomb_id]
		bomb.active = false
		
		if bomb.visual_node && bomb.visual_node.is_inside_tree():
			bomb.visual_node.queue_free()
		
		_active_bombs.erase(bomb_id)
		return true
	return false

func get_bomb_at(position: Vector2i) -> int:
	for bomb_id in _active_bombs:
		var bomb = _active_bombs[bomb_id]
		if bomb.active && bomb.position == position:
			return bomb_id
	return -1

func get_active_bombs() -> Array[Dictionary]:
	var result = []
	for bomb_id in _active_bombs:
		var bomb = _active_bombs[bomb_id]
		if bomb.active:
			result.append({
				"id": bomb_id,
				"position": bomb.position,
				"timer": bomb.timer,
				"radius": bomb.radius
			})
	return result

func clear_all_bombs() -> void:
	for bomb_id in _active_bombs:
		var bomb = _active_bombs[bomb_id]
		if bomb.visual_node && bomb.visual_node.is_inside_tree():
			bomb.visual_node.queue_free()
	_active_bombs.clear()
	_chain_reaction_queue.clear()
	
	for line in _chain_line_nodes:
		if line.is_inside_tree():
			line.queue_free()
	_chain_line_nodes.clear()

func set_bomb_timer(bomb_id: int, timer: float) -> void:
	if _active_bombs.has(bomb_id):
		_active_bombs[bomb_id].timer = timer

func _trigger_screen_shake(intensity: float, duration: float) -> void:
	var camera = _get_game_camera()
	if camera:
		camera.shake(intensity, duration, 60.0, 0.5)

func _get_game_camera() -> Camera2D:
	var world = get_tree().root.find_child("World", true, false)
	if world:
		return world.find_child("GameCamera", true, false)
	return null