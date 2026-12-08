extends Node

class_name SaveManager

## BOULDER QUEST - Kayıt Sistemi
## JSON tabanlı, güvenli kayıt/yükleme, Android/PC uyumlu

signal save_completed(success: bool)
signal load_completed(success: bool, data: Dictionary)

const SAVE_FILE_NAME = "boulder_quest_save.json"
const SAVE_VERSION = 1

var _save_path: String
var _level_progress: Dictionary = {}
var _settings: Dictionary = {}

func _ready() -> void:
	_save_path = _get_save_path()
	_load_settings()
	_load_level_progress()
	print("[SaveManager] Initialized. Save path: ", _save_path)

func _get_save_path() -> String:
	return OS.get_user_data_dir() + "/" + SAVE_FILE_NAME

func _load_settings() -> void:
	var settings_file = FileAccess.open(_save_path + ".settings", FileAccess.READ)
	if settings_file:
		var json = JSON.parse_string(settings_file.get_as_text())
		settings_file.close()
		if json.error == OK:
			_settings = json.result
		else:
			_settings = _get_default_settings()
	else:
		_settings = _get_default_settings()

func _get_default_settings() -> Dictionary:
	return {
		"master_volume": 1.0,
		"music_volume": 0.7,
		"sfx_volume": 0.8,
		"vibration_enabled": true,
		"control_scheme": "touch_joystick",
		"language": "tr",
		"show_fps": false,
		"screen_shake": true,
		"particle_quality": "high",
		"fullscreen": false,
		"joystick_size": 1.0
	}

func _load_level_progress() -> void:
	var progress_file = FileAccess.open(_save_path + ".progress", FileAccess.READ)
	if progress_file:
		var json = JSON.parse_string(progress_file.get_as_text())
		progress_file.close()
		if json.error == OK:
			_level_progress = json.result
		else:
			_level_progress = {}
	else:
		_level_progress = {}

func save_game(data: Dictionary) -> void:
	var save_data = {
		"version": SAVE_VERSION,
		"timestamp": Time.get_datetime_dict_from_system(),
		"playtime": data.get("total_play_time", 0),
		"current_level": data.get("current_level", 1),
		"score": data.get("score", 0),
		"lives": data.get("lives", 3),
		"bombs": data.get("bombs", 3),
		"level_progress": data.get("level_progress", _level_progress)
	}
	
	var json_string = JSON.stringify(save_data, "\t")
	var file = FileAccess.open(_save_path, FileAccess.WRITE)
	if file:
		file.store_string(json_string)
		file.close()
		save_completed.emit(true)
		_save_level_progress(data.get("level_progress", _level_progress))
	else:
		push_error("[SaveManager] Failed to save game!")
		save_completed.emit(false)

func load_game() -> Dictionary:
	var file = FileAccess.open(_save_path, FileAccess.READ)
	if not file:
		return {}
	
	var json_string = file.get_as_text()
	file.close()
	
	var json = JSON.parse_string(json_string)
	if json.error != OK:
		push_error("[SaveManager] Failed to parse save file: ", json.error_string)
		return {}
	
	var data = json.result
	if data.get("version", 0) != SAVE_VERSION:
		push_warning("[SaveManager] Save version mismatch, migrating...")
		data = _migrate_save(data)
	
	load_completed.emit(true, data)
	return data

func _migrate_save(old_data: Dictionary) -> Dictionary:
	return old_data

func _save_level_progress(progress: Dictionary) -> void:
	_level_progress = progress
	var json_string = JSON.stringify(_level_progress, "\t")
	var file = FileAccess.open(_save_path + ".progress", FileAccess.WRITE)
	if file:
		file.store_string(json_string)
		file.close()

func update_level_progress(level_id: int, progress_data: Dictionary) -> void:
	var key = str(level_id)
	if not _level_progress.has(key):
		_level_progress[key] = {}
	
	var current = _level_progress[key]
	current["completed"] = progress_data.get("completed", current.get("completed", false))
	current["best_score"] = max(progress_data.get("score", 0), current.get("best_score", 0))
	current["best_time"] = min(progress_data.get("time_elapsed", 9999), current.get("best_time", 9999))
	current["diamonds_collected"] = max(progress_data.get("diamonds_collected", 0), current.get("diamonds_collected", 0))
	current["last_played"] = Time.get_datetime_string_from_system()
	
	_save_level_progress(_level_progress)

func get_level_progress() -> Dictionary:
	return _level_progress.duplicate(true)

func is_level_unlocked(level_id: int) -> bool:
	if level_id <= 1:
		return true
	var prev_key = str(level_id - 1)
	return _level_progress.has(prev_key) and _level_progress[prev_key].get("completed", false)

func get_level_stars(level_id: int) -> int:
	var key = str(level_id)
	if not _level_progress.has(key):
		return 0
	var progress = _level_progress[key]
	var stars = 0
	if progress.get("completed", false):
		stars += 1
	if progress.get("diamonds_collected", 0) >= progress.get("diamonds_required", 0):
		stars += 1
	if progress.get("best_time", 9999) <= progress.get("par_time", 9999):
		stars += 1
	return stars

func get_total_stars() -> int:
	var total = 0
	for key in _level_progress:
		total += get_level_stars(int(key))
	return total

func get_best_score(level_id: int) -> int:
	var key = str(level_id)
	if _level_progress.has(key):
		return _level_progress[key].get("best_score", 0)
	return 0

func get_best_time(level_id: int) -> float:
	var key = str(level_id)
	if _level_progress.has(key):
		return _level_progress[key].get("best_time", 9999.0)
	return 9999.0

func save_settings() -> void:
	var json_string = JSON.stringify(_settings, "\t")
	var file = FileAccess.open(_save_path + ".settings", FileAccess.WRITE)
	if file:
		file.store_string(json_string)
		file.close()

func get_setting(key: String, default: Variant = null) -> Variant:
	return _settings.get(key, default)

func set_setting(key: String, value: Variant) -> void:
	_settings[key] = value
	save_settings()

func get_all_settings() -> Dictionary:
	return _settings.duplicate()

func reset_all_data() -> void:
	_level_progress = {}
	_settings = _get_default_settings()
	
	var files = [_save_path, _save_path + ".progress", _save_path + ".settings"]
	for f in files:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	
	save_completed.emit(true)

func backup_save() -> bool:
	var backup_path = _save_path + ".backup"
	if FileAccess.file_exists(_save_path):
		return DirAccess.copy_absolute(_save_path, backup_path)
	return false

func restore_backup() -> bool:
	var backup_path = _save_path + ".backup"
	if FileAccess.file_exists(backup_path):
		return DirAccess.copy_absolute(backup_path, _save_path)
	return false

func get_save_info() -> Dictionary:
	var info = {
		"save_exists": FileAccess.file_exists(_save_path),
		"save_path": _save_path,
		"backup_exists": FileAccess.file_exists(_save_path + ".backup"),
		"total_levels_played": _level_progress.size(),
		"total_stars": get_total_stars()
	}
	
	if info.save_exists:
		var file = FileAccess.open(_save_path, FileAccess.READ)
		if file:
			var json = JSON.parse_string(file.get_as_text())
			file.close()
			if json.error == OK:
				info["last_save"] = json.result.get("timestamp", {})
				info["playtime"] = json.result.get("playtime", 0)
				info["current_level"] = json.result.get("current_level", 1)
	
	return info