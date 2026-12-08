extends Node

class_name InputManager

## BOULDER QUEST - Girdi Yöneticisi
## Klavye, oyun kolu, dokunmatik joystick ve mobil kontroller

signal move_input(direction: Vector2i)
signal action_dig_pressed()
signal action_dig_released()
signal action_bomb_pressed()
signal action_bomb_released()
signal action_pause_pressed()
signal touch_joystick_moved(vector: Vector2)
signal touch_joystick_released()

@export var joystick_deadzone: float = 0.3
@export var joystick_sensitivity: float = 1.0
@export var double_tap_time: float = 0.3
@export var joystick_scale: float = 1.0

var _last_move_time: float = 0.0
var _last_move_direction: Vector2i = Vector2i(0, 0)
var _touch_joystick_active: bool = false
var _touch_joystick_center: Vector2 = Vector2(0, 0)
var _touch_joystick_current: Vector2 = Vector2(0, 0)
var _touch_joystick_id: int = -1
var _pending_tap_position: Vector2 = Vector2(0, 0)
var _pending_tap_time: float = 0.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	print("[InputManager] Initialized")

func _unhandled_input(event: InputEvent) -> void:
	if GameManager.get_state() == GameManager.GameState.PLAYING:
		_process_gameplay_input(event)
	
	_process_ui_input(event)

func _process_gameplay_input(event: InputEvent) -> void:
	if event is InputEventKey && event.pressed && !event.echo:
		_handle_key_input(event)
	
	elif event is InputEventJoypadButton && event.pressed:
		_handle_joypad_input(event)
	
	elif event is InputEventScreenTouch:
		_handle_touch_input(event)
	
	elif event is InputEventScreenDrag:
		_handle_touch_drag(event)

func _handle_key_input(event: InputEventKey) -> void:
	match event.keycode:
		KEY_W, KEY_UP:
			move_input.emit(Vector2i(0, -1))
		KEY_S, KEY_DOWN:
			move_input.emit(Vector2i(0, 1))
		KEY_A, KEY_LEFT:
			move_input.emit(Vector2i(-1, 0))
		KEY_D, KEY_RIGHT:
			move_input.emit(Vector2i(1, 0))
		KEY_SPACE, KEY_X:
			action_dig_pressed.emit()
		KEY_B, KEY_C:
			action_bomb_pressed.emit()
		KEY_ESCAPE, KEY_P:
			action_pause_pressed.emit()

func _handle_joypad_input(event: InputEventJoypadButton) -> void:
	match event.button_index:
		JOY_DPAD_UP:
			move_input.emit(Vector2i(0, -1))
		JOY_DPAD_DOWN:
			move_input.emit(Vector2i(0, 1))
		JOY_DPAD_LEFT:
			move_input.emit(Vector2i(-1, 0))
		JOY_DPAD_RIGHT:
			move_input.emit(Vector2i(1, 0))
		JOY_A, JOY_B:
			action_dig_pressed.emit()
		JOY_X, JOY_Y:
			action_bomb_pressed.emit()
		JOY_START:
			action_pause_pressed.emit()

func _handle_touch_input(event: InputEventScreenTouch) -> void:
	if event.pressed:
		_on_touch_pressed(event.position, event.index)
	else:
		_on_touch_released(event.position, event.index)

func _on_touch_pressed(position: Vector2, finger_index: int) -> void:
	var viewport_size = get_viewport_rect().size
	var left_area = Rect2(0, 0, viewport_size.x * 0.5, viewport_size.y)
	var right_area = Rect2(viewport_size.x * 0.5, 0, viewport_size.x * 0.5, viewport_size.y)
	var bottom_ui = Rect2(0, viewport_size.y * 0.7, viewport_size.x, viewport_size.y * 0.3)
	
	if left_area.has_point(position) && !bottom_ui.has_point(position):
		_start_joystick(position, finger_index)
	elif right_area.has_point(position) || bottom_ui.has_point(position):
		_handle_action_touch(position)

func _start_joystick(position: Vector2, finger_index: int) -> void:
	_touch_joystick_active = true
	_touch_joystick_center = position
	_touch_joystick_current = position
	_touch_joystick_id = finger_index
	
	_pending_tap_position = position
	_pending_tap_time = Time.get_ticks_msec() / 1000.0

func _handle_action_touch(position: Vector2) -> void:
	var current_time = Time.get_ticks_msec() / 1000.0
	var viewport_size = get_viewport_rect().size
	
	var bomb_button_rect = Rect2(viewport_size.x * 0.7, viewport_size.y * 0.6, viewport_size.x * 0.25, viewport_size.y * 0.25)
	var dig_button_rect = Rect2(viewport_size.x * 0.5, viewport_size.y * 0.6, viewport_size.x * 0.2, viewport_size.y * 0.2)
	var pause_button_rect = Rect2(viewport_size.x * 0.9, 0, viewport_size.x * 0.1, viewport_size.y * 0.1)
	
	if bomb_button_rect.has_point(position):
		action_bomb_pressed.emit()
	elif dig_button_rect.has_point(position):
		action_dig_pressed.emit()
	elif pause_button_rect.has_point(position):
		action_pause_pressed.emit()
	else:
		if (current_time - _pending_tap_time) < double_tap_time && _pending_tap_position.distance_to(position) < 50:
			action_dig_pressed.emit()
		else:
			_pending_tap_position = position
			_pending_tap_time = current_time

func _on_touch_released(position: Vector2, finger_index: int) -> void:
	if finger_index == _touch_joystick_id && _touch_joystick_active:
		_stop_joystick()
	
	if finger_index != _touch_joystick_id:
		var viewport_size = get_viewport_rect().size
		var bomb_button_rect = Rect2(viewport_size.x * 0.7, viewport_size.y * 0.6, viewport_size.x * 0.25, viewport_size.y * 0.25)
		var dig_button_rect = Rect2(viewport_size.x * 0.5, viewport_size.y * 0.6, viewport_size.x * 0.2, viewport_size.y * 0.2)
		
		if bomb_button_rect.has_point(position):
			action_bomb_released.emit()
		elif dig_button_rect.has_point(position):
			action_dig_released.emit()

func _stop_joystick() -> void:
	_touch_joystick_active = false
	_touch_joystick_id = -1
	touch_joystick_released.emit()

func _handle_touch_drag(event: InputEventScreenDrag) -> void:
	if event.index == _touch_joystick_id && _touch_joystick_active:
		_touch_joystick_current = event.position
		var delta = _touch_joystick_current - _touch_joystick_center
		
		if delta.length() > joystick_deadzone * 50:
			var direction = _get_joystick_direction(delta)
			if direction != Vector2i(0, 0):
				move_input.emit(direction)
				touch_joystick_moved.emit(delta.normalized())

func _get_joystick_direction(delta: Vector2) -> Vector2i:
	var angle = atan2(delta.y, delta.x)
	var degrees = rad_to_deg(angle)
	
	if degrees >= -45 && degrees < 45:
		return Vector2i(1, 0)
	elif degrees >= 45 && degrees < 135:
		return Vector2i(0, 1)
	elif degrees >= 135 || degrees < -135:
		return Vector2i(-1, 0)
	else:
		return Vector2i(0, -1)

func _process_ui_input(event: InputEvent) -> void:
	if event is InputEventKey && event.pressed && !event.echo:
		if event.keycode == KEY_ESCAPE || event.keycode == KEY_P:
			if GameManager.get_state() == GameManager.GameState.PLAYING:
				GameManager.pause_game()
			elif GameManager.get_state() == GameManager.GameState.PAUSED:
				GameManager.resume_game()

func get_joystick_state() -> Dictionary:
	return {
		"active": _touch_joystick_active,
		"center": _touch_joystick_center,
		"current": _touch_joystick_current,
		"delta": _touch_joystick_current - _touch_joystick_center,
		"direction": _get_joystick_direction(_touch_joystick_current - _touch_joystick_center) if _touch_joystick_active else Vector2i(0, 0)
	}

func is_joystick_active() -> bool:
	return _touch_joystick_active

func get_joystick_vector() -> Vector2:
	if _touch_joystick_active:
		return (_touch_joystick_current - _touch_joystick_center).normalized()
	return Vector2(0, 0)

func simulate_key_press(keycode: int) -> void:
	var event = InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	Input.parse_input_event(event)

func set_mouse_visible(visible: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_HIDDEN

func set_joystick_scale(scale: float) -> void:
	joystick_scale = clamp(scale, 0.5, 2.0)
	SaveManager.set_setting("joystick_size", joystick_scale)