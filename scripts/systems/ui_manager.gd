extends Node

class_name UIManager

## BOULDER QUEST - UI Yöneticisi
## Menüler, HUD, oyun sonu ekranları, geçiş animasyonları

signal menu_opened(menu_name: String)
signal menu_closed(menu_name: String)
signal button_pressed(button_name: String, menu_name: String)
signal setting_changed(setting_name: String, value: Variant)

@export var transition_duration: float = 0.3
@export var hud_update_interval: float = 0.1

var _current_menu: String = ""
var _menu_stack: Array[String] = []
var _hud_update_timer: float = 0.0
var _menus: Dictionary = {}
var _hud: CanvasLayer = null
var _transition_tween: Tween = null

func _ready() -> void:
	_create_menus()
	_create_hud()
	
	# GameManager sinyalleri
	GameManager.chain_depth_changed.connect(_on_chain_depth_changed)
	
	print("[UIManager] Initialized")

func _on_chain_depth_changed(depth: int) -> void:
	if _hud && _hud.visible:
		var chain_label = _hud.get_node_or_null("HBoxContainer/VBoxContainer2/HBoxContainer3/Label")
		if chain_label:
			if depth > 0:
				chain_label.text = "⚡ %d" % depth
				chain_label.add_theme_color_override("font_color", Color(1, 0.8, 0.2))
				# Animasyon
				var tween = chain_label.create_tween()
				tween.tween_property(chain_label, "scale:x", 1.3, 0.1)
				tween.tween_property(chain_label, "scale:y", 1.3, 0.1)
				tween.tween_property(chain_label, "scale:x", 1.0, 0.1)
				tween.tween_property(chain_label, "scale:y", 1.0, 0.1)
			else:
				chain_label.text = "⚡ 0"
				chain_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))

func _create_menus() -> void:
	_menus = {
		"main": _create_main_menu(),
		"pause": _create_pause_menu(),
		"level_select": _create_level_select_menu(),
		"settings": _create_settings_menu(),
		"how_to_play": _create_how_to_play_menu(),
		"credits": _create_credits_menu(),
		"game_over": _create_game_over_screen(),
		"level_complete": _create_level_complete_screen()
	}
	
	for menu_name in _menus:
		var menu = _menus[menu_name]
		menu.visible = false
		add_child(menu)

func _create_main_menu() -> Control:
	var container = VBoxContainer.new()
	container.name = "MainMenu"
	container.anchors_preset = Control.PRESET_FULL_RECT
	container.alignment_mode = BoxContainer.ALIGNMENT_CENTER
	container.theme_type_variation = "menu"
	
	var title = Label.new()
	title.text = "BOULDER QUEST"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(1, 0.9, 0.3))
	container.add_child(title)
	
	var subtitle = Label.new()
	subtitle.text = "A Classic Mining Adventure"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 18)
	subtitle.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	container.add_child(subtitle)
	
	container.add_child(HSeparator.new())
	
	var buttons = [
		("Yeni Oyun", "new_game"),
		("Devam Et", "continue_game"),
		("Bölüm Seç", "level_select"),
		("Ayarlar", "settings"),
		("Nasıl Oynanır", "how_to_play"),
		("Krediler", "credits"),
		("Çıkış", "quit")
	]
	
	for text, action in buttons:
		var btn = Button.new()
		btn.text = text
		btn.custom_minimum_size = Vector2(300, 50)
		btn.pressed.connect(_on_menu_button_pressed.bind("main", action))
		container.add_child(btn)
	
	return container

func _create_pause_menu() -> Control:
	var panel = Panel.new()
	panel.name = "PauseMenu"
	panel.anchors_preset = Control.PRESET_FULL_RECT
	
	var container = VBoxContainer.new()
	container.anchors_preset = Control.PRESET_FULL_RECT
	container.alignment_mode = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(container)
	
	var bg = ColorRect.new()
	bg.color = Color(0, 0, 0, 0.7)
	bg.anchors_preset = Control.PRESET_FULL_RECT
	panel.add_child(bg)
	bg.move_child(bg, 0)
	
	var title = Label.new()
	title.text = "DURAKLATILDI"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	container.add_child(title)
	
	var buttons = [
		("Devam Et", "resume"),
		("Bölümü Yeniden Başlat", "restart"),
		("Ayarlar", "settings"),
		("Ana Menü", "main_menu")
	]
	
	for text, action in buttons:
		var btn = Button.new()
		btn.text = text
		btn.custom_minimum_size = Vector2(300, 50)
		btn.pressed.connect(_on_menu_button_pressed.bind("pause", action))
		container.add_child(btn)
	
	return panel

func _create_level_select_menu() -> Control:
	var panel = Panel.new()
	panel.name = "LevelSelectMenu"
	panel.anchors_preset = Control.PRESET_FULL_RECT
	
	var bg = ColorRect.new()
	bg.color = Color(0.1, 0.1, 0.15, 0.95)
	bg.anchors_preset = Control.PRESET_FULL_RECT
	panel.add_child(bg)
	
	var container = VBoxContainer.new()
	container.anchors_preset = Control.PRESET_FULL_RECT
	panel.add_child(container)
	
	var title = Label.new()
	title.text = "BÖLÜM SEÇ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	container.add_child(title)
	
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 400)
	container.add_child(scroll)
	scroll.set_v_size_flags(Control.SIZE_EXPAND_FILL)
	
	var grid = GridContainer.new()
	grid.columns = 5
	grid.horizontal_spacing = 10
	grid.vertical_spacing = 10
	scroll.add_child(grid)
	
	for i in range(1, 31):
		var btn = Button.new()
		btn.text = str(i)
		btn.custom_minimum_size = Vector2(60, 60)
		btn.disabled = !SaveManager.is_level_unlocked(i)
		
		var stars = SaveManager.get_level_stars(i)
		if stars > 0:
			btn.text = str(i) + "\n" + "★" * stars
		
		btn.pressed.connect(_on_level_selected.bind(i))
		grid.add_child(btn)
	
	var back_btn = Button.new()
	back_btn.text = "Geri"
	back_btn.custom_minimum_size = Vector2(200, 50)
	back_btn.pressed.connect(_on_menu_button_pressed.bind("level_select", "back"))
	container.add_child(back_btn)
	
	return panel

func _create_settings_menu() -> Control:
	var panel = Panel.new()
	panel.name = "SettingsMenu"
	panel.anchors_preset = Control.PRESET_FULL_RECT
	
	var container = VBoxContainer.new()
	container.anchors_preset = Control.PRESET_FULL_RECT
	container.alignment_mode = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(container)
	
	var title = Label.new()
	title.text = "AYARLAR"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	container.add_child(title)
	
	var settings = [
		("Ana Ses", "master_volume", 0.0, 1.0, 0.1),
		("Müzik", "music_volume", 0.0, 1.0, 0.1),
		("Ses Efektleri", "sfx_volume", 0.0, 1.0, 0.1),
	]
	
	for name, key, min_val, max_val, step in settings:
		var hbox = HBoxContainer.new()
		hbox.alignment_mode = BoxContainer.ALIGNMENT_CENTER
		
		var label = Label.new()
		label.text = name
		label.custom_minimum_size = Vector2(150, 0)
		hbox.add_child(label)
		
		var slider = HSlider.new()
		slider.min_value = min_val
		slider.max_value = max_val
		slider.step = step
		slider.value = SaveManager.get_setting(key, 1.0)
		slider.custom_minimum_size = Vector2(300, 0)
		slider.value_changed.connect(_on_setting_changed.bind(key))
		hbox.add_child(slider)
		
		container.add_child(hbox)
	
	var control_scheme_hbox = HBoxContainer.new()
	control_scheme_hbox.alignment_mode = BoxContainer.ALIGNMENT_CENTER
	var control_label = Label.new()
	control_label.text = "Kontrol Şeması"
	control_label.custom_minimum_size = Vector2(150, 0)
	control_scheme_hbox.add_child(control_label)
	
	var control_option = OptionButton.new()
	control_option.add_item("Dokunmatik Joystick")
	control_option.add_item("Yön Tuşları")
	control_option.add_item("Klavye (WASD)")
	control_option.selected = ["touch_joystick", "dpad", "wasd"].find(SaveManager.get_setting("control_scheme", "touch_joystick"))
	control_option.item_selected.connect(_on_setting_changed.bind("control_scheme"))
	control_scheme_hbox.add_child(control_option)
	container.add_child(control_scheme_hbox)
	
	# Mobil ayarlar
	var mobile_settings = [
		("Tam Ekran", "fullscreen", false),
		("Ekran Sallama", "screen_shake", true),
		("Parçacık Kalitesi", "particle_quality", "high"),
	]
	
	for name, key, default_val in mobile_settings:
		var hbox = HBoxContainer.new()
		hbox.alignment_mode = BoxContainer.ALIGNMENT_CENTER
		
		var label = Label.new()
		label.text = name
		label.custom_minimum_size = Vector2(150, 0)
		hbox.add_child(label)
		
		if typeof(default_val) == TYPE_BOOL:
			var check = CheckButton.new()
			check.button_pressed = SaveManager.get_setting(key, default_val)
			check.toggled.connect(_on_bool_setting_changed.bind(key))
			hbox.add_child(check)
		elif typeof(default_val) == TYPE_STRING:
			var option = OptionButton.new()
			option.add_item("Düşük")
			option.add_item("Orta")
			option.add_item("Yüksek")
			option.selected = ["low", "medium", "high"].find(SaveManager.get_setting(key, default_val))
			option.item_selected.connect(_on_setting_changed.bind(key))
			option.custom_minimum_size = Vector2(300, 0)
			hbox.add_child(option)
		
		container.add_child(hbox)
	
	# Joystick ayarları
	var joystick_size_hbox = HBoxContainer.new()
	joystick_size_hbox.alignment_mode = BoxContainer.ALIGNMENT_CENTER
	var js_label = Label.new()
	js_label.text = "Joystick Boyutu"
	js_label.custom_minimum_size = Vector2(150, 0)
	joystick_size_hbox.add_child(js_label)
	
	var js_slider = HSlider.new()
	js_slider.min_value = 0.5
	js_slider.max_value = 2.0
	js_slider.step = 0.1
	js_slider.value = SaveManager.get_setting("joystick_size", 1.0)
	js_slider.custom_minimum_size = Vector2(300, 0)
	js_slider.value_changed.connect(_on_setting_changed.bind("joystick_size"))
	joystick_size_hbox.add_child(js_slider)
	container.add_child(joystick_size_hbox)
	
	var back_btn = Button.new()
	back_btn.text = "Geri"
	back_btn.custom_minimum_size = Vector2(200, 50)
	back_btn.pressed.connect(_on_menu_button_pressed.bind("settings", "back"))
	container.add_child(back_btn)
	
	return panel

func _create_how_to_play_menu() -> Control:
	var panel = Panel.new()
	panel.name = "HowToPlayMenu"
	panel.anchors_preset = Control.PRESET_FULL_RECT
	
	var container = VBoxContainer.new()
	container.anchors_preset = Control.PRESET_FULL_RECT
	panel.add_child(container)
	
	var scroll = ScrollContainer.new()
	scroll.set_v_size_flags(Control.SIZE_EXPAND_FILL)
	container.add_child(scroll)
	
	var content = RichTextLabel.new()
	content.bbcode_enabled = true
	content.text = """
[center][b]NASIL OYNANIR[/b][/center]

[b]Amaç:[/b] Mağaralarda elmas toplayın, kayalardan kaçın ve çıkışa ulaşın.

[b]Kontroller:[/b]
• [color=yellow]Yön Tuşları / WASD[/color] - Hareket
• [color=yellow]Boşluk / X[/color] - Kazma
• [color=yellow]B / C[/color] - Patlayıcı Yerleştir
• [color=yellow]ESC / P[/color] - Duraklat

[b]Mobil:[/color]
• Sol ekran - Sanal Joystick
• Sağ alt - Kazma Butonu
• Sağ üst - Patlayıcı Butonu
• Sağ üst köşe - Duraklat

[b]Mekanikler:[/color]
• Toprak: Kazılabilir
• Kaya: İtilir, düşer, yuvarlanır
• Elmas: Toplanır (çeşitli türlerde)
• Düşmanlar: Farklı davranışlarda
• Patlayıcı: 3 saniye gecikmeli, zincirleme

[b]İpuçları:[/color]
• Kayalar yuvarlanabilir - kenarlardan itin
• Düşmanları kayalarla ezin
• Gizli alanları keşfedin
• Zamanı yönetin
"""
	scroll.add_child(content)
	
	var back_btn = Button.new()
	back_btn.text = "Geri"
	back_btn.custom_minimum_size = Vector2(200, 50)
	back_btn.pressed.connect(_on_menu_button_pressed.bind("how_to_play", "back"))
	container.add_child(back_btn)
	
	return panel

func _create_credits_menu() -> Control:
	var panel = Panel.new()
	panel.name = "CreditsMenu"
	panel.anchors_preset = Control.PRESET_FULL_RECT
	
	var container = VBoxContainer.new()
	container.anchors_preset = Control.PRESET_FULL_RECT
	container.alignment_mode = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(container)
	
	var title = Label.new()
	title.text = "KREDİLER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	container.add_child(title)
	
	var credits = RichTextLabel.new()
	credits.bbcode_enabled = true
	credits.text = """
[center]
[b]BOULDER QUEST[/b]

[color=yellow]Geliştirici:[/color] AI Assistant
[color=yellow]Motor:[/color] Godot Engine 4.x
[color=yellow]İlham:[/color] Boulder Dash (1984)

[color=yellow]Özel Teşekkürler:[/color]
Godot Topluluğu
Pixel Art Topluluğu
Klasik Oyun Severler

[color=green]Version 1.0.0[/color]
[/center]
"""
	credits.custom_minimum_size = Vector2(400, 300)
	container.add_child(credits)
	
	var back_btn = Button.new()
	back_btn.text = "Geri"
	back_btn.custom_minimum_size = Vector2(200, 50)
	back_btn.pressed.connect(_on_menu_button_pressed.bind("credits", "back"))
	container.add_child(back_btn)
	
	return panel

func _create_game_over_screen() -> Control:
	var panel = Panel.new()
	panel.name = "GameOverScreen"
	panel.anchors_preset = Control.PRESET_FULL_RECT
	
	var container = VBoxContainer.new()
	container.anchors_preset = Control.PRESET_FULL_RECT
	container.alignment_mode = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(container)
	
	var bg = ColorRect.new()
	bg.color = Color(0, 0, 0, 0.85)
	bg.anchors_preset = Control.PRESET_FULL_RECT
	panel.add_child(bg)
	bg.move_child(bg, 0)
	
	var title = Label.new()
	title.name = "GameOverTitle"
	title.text = "OYUN BİTTİ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
	container.add_child(title)
	
	var stats = RichTextLabel.new()
	stats.name = "GameOverStats"
	stats.bbcode_enabled = true
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	container.add_child(stats)
	
	var buttons = [
		("Yeniden Oyna", "retry"),
		("Ana Menü", "main_menu")
	]
	
	for text, action in buttons:
		var btn = Button.new()
		btn.text = text
		btn.custom_minimum_size = Vector2(300, 50)
		btn.pressed.connect(_on_menu_button_pressed.bind("game_over", action))
		container.add_child(btn)
	
	return panel

func _create_level_complete_screen() -> Control:
	var panel = Panel.new()
	panel.name = "LevelCompleteScreen"
	panel.anchors_preset = Control.PRESET_FULL_RECT
	
	var container = VBoxContainer.new()
	container.anchors_preset = Control.PRESET_FULL_RECT
	container.alignment_mode = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(container)
	
	var bg = ColorRect.new()
	bg.color = Color(0, 0.2, 0, 0.85)
	bg.anchors_preset = Control.PRESET_FULL_RECT
	panel.add_child(bg)
	bg.move_child(bg, 0)
	
	var title = Label.new()
	title.name = "LevelCompleteTitle"
	title.text = "BÖLÜM TAMAMLANDI!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(0.3, 1, 0.3))
	container.add_child(title)
	
	var stats = RichTextLabel.new()
	stats.name = "LevelCompleteStats"
	stats.bbcode_enabled = true
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	container.add_child(stats)
	
	# Star display
	var star_container = HBoxContainer.new()
	star_container.alignment_mode = BoxContainer.ALIGNMENT_CENTER
	star_container.add_theme_constant_override("separation", 5)
	container.add_child(star_container)
	
	var star_label = Label.new()
	star_label.name = "StarDisplay"
	star_label.text = ""
	star_label.add_theme_font_size_override("font_size", 36)
	star_container.add_child(star_label)
	
	var buttons = [
		("Sonraki Bölüm", "next_level"),
		("Yeniden Oyna", "retry"),
		("Ana Menü", "main_menu")
	]
	
	for text, action in buttons:
		var btn = Button.new()
		btn.text = text
		btn.custom_minimum_size = Vector2(300, 50)
		btn.pressed.connect(_on_menu_button_pressed.bind("level_complete", action))
		container.add_child(btn)
	
	return panel

func _create_mobile_controls() -> Control:
	var panel = Panel.new()
	panel.name = "MobileControls"
	panel.anchors_preset = Control.PRESET_BOTTOM_WIDE
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_END
	
	var container = HBoxContainer.new()
	container.anchors_preset = Control.PRESET_BOTTOM_WIDE
	panel.add_child(container)
	
	# Sol: Sanal Joystick alanı
	var joystick_area = TextureButton.new()
	joystick_area.name = "JoystickArea"
	joystick_area.custom_minimum_size = Vector2(150, 150)
	joystick_area.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	joystick_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	joystick_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_area.theme_type_variation = "joystick"
	container.add_child(joystick_area)
	joystick_area.set_h_size_flags(Control.SIZE_EXPAND_FILL)
	
	# Ortalama boşluk
	container.add_child(Control.new()).set_h_size_flags(Control.SIZE_EXPAND_FILL)
	
	# Sağ: Aksiyon butonları
	var action_panel = VBoxContainer.new()
	action_panel.alignment_mode = BoxContainer.ALIGNMENT_END
	action_panel.add_theme_constant_override("separation", 10)
	container.add_child(action_panel)
	
	# Kazma butonu
	var dig_btn = Button.new()
	dig_btn.name = "DigButton"
	dig_btn.text = "⛏"
	dig_btn.custom_minimum_size = Vector2(80, 80)
	dig_btn.add_theme_font_size_override("font_size", 32)
	dig_btn.pressed.connect(_on_mobile_dig_pressed)
	dig_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	action_panel.add_child(dig_btn)
	
	# Patlayıcı butonu
	var bomb_btn = Button.new()
	bomb_btn.name = "BombButton"
	bomb_btn.text = "💣"
	bomb_btn.custom_minimum_size = Vector2(80, 80)
	bomb_btn.add_theme_font_size_override("font_size", 32)
	bomb_btn.pressed.connect(_on_mobile_bomb_pressed)
	bomb_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	action_panel.add_child(bomb_btn)
	
	# Sadece mobilde görünür
	panel.visible = OS.has_touchscreen_ui_hint() or "Android" in OS.get_name()
	
	return panel

func _create_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.name = "HUD"
	_hud.layer = 100
	add_child(_hud)
	
	var container = HBoxContainer.new()
	container.anchors_preset = Control.PRESET_TOP_WIDE
	container.alignment_mode = BoxContainer.ALIGNMENT_BEGIN
	_hud.add_child(container)
	
	var left_panel = VBoxContainer.new()
	left_panel.add_theme_constant_override("separation", 5)
	container.add_child(left_panel)
	
	var diamond_hbox = HBoxContainer.new()
	var diamond_icon = TextureRect.new()
	diamond_icon.custom_minimum_size = Vector2(24, 24)
	diamond_hbox.add_child(diamond_icon)
	
	var diamond_label = Label.new()
	diamond_label.name = "DiamondCount"
	diamond_label.text = "0/0"
	diamond_label.add_theme_font_size_override("font_size", 20)
	diamond_hbox.add_child(diamond_label)
	left_panel.add_child(diamond_hbox)
	
	var score_label = Label.new()
	score_label.name = "Score"
	score_label.text = "Skor: 0"
	score_label.add_theme_font_size_override("font_size", 18)
	left_panel.add_child(score_label)
	
	var time_label = Label.new()
	time_label.name = "Time"
	time_label.text = "Süre: 5:00"
	time_label.add_theme_font_size_override("font_size", 18)
	left_panel.add_child(time_label)
	
	container.add_child(Control.new()).set_h_size_flags(Control.SIZE_EXPAND_FILL)
	
	var right_panel = VBoxContainer.new()
	right_panel.alignment_mode = BoxContainer.ALIGNMENT_END
	right_panel.add_theme_constant_override("separation", 5)
	container.add_child(right_panel)
	
	var lives_hbox = HBoxContainer.new()
	var lives_label = Label.new()
	lives_label.name = "Lives"
	lives_label.text = "❤ 3"
	lives_label.add_theme_font_size_override("font_size", 20)
	lives_hbox.add_child(lives_label)
	right_panel.add_child(lives_hbox)
	
	var bombs_hbox = HBoxContainer.new()
	var bombs_label = Label.new()
	bombs_label.name = "Bombs"
	bombs_label.text = "💣 3"
	bombs_label.add_theme_font_size_override("font_size", 20)
	bombs_hbox.add_child(bombs_label)
	right_panel.add_child(bombs_hbox)
	
	# Zincirleme reaksiyon göstergesi
	var chain_hbox = HBoxContainer.new()
	var chain_label = Label.new()
	chain_label.name = "ChainCount"
	chain_label.text = "⚡ 0"
	chain_label.add_theme_font_size_override("font_size", 18)
	chain_label.add_theme_color_override("font_color", Color(1, 0.8, 0.2))
	chain_hbox.add_child(chain_label)
	right_panel.add_child(chain_hbox)
	
	var pause_btn = Button.new()
	pause_btn.name = "PauseButton"
	pause_btn.text = "⏸"
	pause_btn.custom_minimum_size = Vector2(50, 50)
	pause_btn.pressed.connect(_on_pause_pressed)
	right_panel.add_child(pause_btn)
	
	# Mobil dokunmatik kontroller (alt panel)
	var mobile_controls = _create_mobile_controls()
	_hud.add_child(mobile_controls)
	
	_hud.visible = false

func _process(delta: float) -> void:
	if _hud.visible:
		_hud_update_timer += delta
		if _hud_update_timer >= hud_update_interval:
			_update_hud()
			_hud_update_timer = 0.0

func _update_hud() -> void:
	if not _hud:
		return
	
	var stats = GameManager.get_stats()
	
	var diamond_label = _hud.get_node_or_null("HBoxContainer/VBoxContainer/HBoxContainer/Label")
	if diamond_label:
		diamond_label.text = "%d/%d" % [stats.diamonds_collected, stats.diamonds_required]
	
	var score_label = _hud.get_node_or_null("HBoxContainer/VBoxContainer/Label")
	if score_label:
		score_label.text = "Skor: %d" % stats.score
	
	var time_label = _hud.get_node_or_null("HBoxContainer/VBoxContainer/Label2")
	if time_label:
		var minutes = int(stats.time_remaining / 60)
		var seconds = int(stats.time_remaining) % 60
		time_label.text = "Süre: %d:%02d" % [minutes, seconds]
	
	var lives_label = _hud.get_node_or_null("HBoxContainer/VBoxContainer2/HBoxContainer/Label")
	if lives_label:
		lives_label.text = "❤ %d" % stats.lives
	
	var bombs_label = _hud.get_node_or_null("HBoxContainer/VBoxContainer2/HBoxContainer2/Label")
	if bombs_label:
		bombs_label.text = "💣 %d" % stats.bombs
	
	var chain_label = _hud.get_node_or_null("HBoxContainer/VBoxContainer2/HBoxContainer3/Label")
	if chain_label:
		var stats = GameManager.get_stats()
		var chain_depth = stats.get("chain_depth", 0)
		if chain_depth > 0:
			chain_label.text = "⚡ %d" % chain_depth
			chain_label.add_theme_color_override("font_color", Color(1, 0.8, 0.2))
		else:
			chain_label.text = "⚡ 0"
			chain_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))

func show_menu(menu_name: String) -> void:
	if menu_name == "hud":
		_hud.visible = true
		return
	
	if _current_menu != "":
		hide_menu(_current_menu)
	
	if _menus.has(menu_name):
		var menu = _menus[menu_name]
		menu.visible = true
		menu.modulate = Color(1, 1, 1, 0)
		
		_transition_tween = menu.create_tween()
		_transition_tween.tween_property(menu, "modulate:a", 1.0, transition_duration)
		
		_current_menu = menu_name
		_menu_stack.append(menu_name)
		menu_opened.emit(menu_name)

func hide_menu(menu_name: String = "") -> void:
	var target = menu_name if menu_name != "" else _current_menu
	if target == "" || !_menus.has(target):
		return
	
	var menu = _menus[target]
	
	_transition_tween = menu.create_tween()
	_transition_tween.tween_property(menu, "modulate:a", 0.0, transition_duration)
	_transition_tween.tween_callback(menu.hide.bind())
	
	if target == _current_menu:
		_current_menu = ""
		_menu_stack.erase(target)
	
	menu_closed.emit(target)

func show_game_over(stats: Dictionary) -> void:
	var screen = _menus["game_over"]
	var title = screen.get_node("GameOverTitle")
	var stats_label = screen.get_node("GameOverStats")
	
	if stats.victory:
		title.text = "TEBRİKLER!"
		title.add_theme_color_override("font_color", Color(0.3, 1, 0.3))
	else:
		title.text = "OYUN BİTTİ"
		title.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
	
	stats_label.text = """
[b]Skor:[/b] %d
[b]Bölüm:[/b] %d
[b]Toplanan Elmas:[/b] %d / %d
[b]Süre:[/b] %d:%02d
[b]Kalan Can:[/b] %d
[b]Kalan Patlayıcı:[/b] %d
""" % [stats.score, stats.level, stats.diamonds_collected, stats.diamonds_required,
		int(stats.time_elapsed / 60), int(stats.time_elapsed) % 60,
		stats.lives_remaining, stats.bombs_remaining]
	
	show_menu("game_over")

func show_level_complete(stats: Dictionary) -> void:
	var screen = _menus["level_complete"]
	var stats_label = screen.get_node("LevelCompleteStats")
	var star_label = screen.get_node("StarDisplay")
	
	# Calculate stars earned
	var stars = 0
	var star_text = ""
	if stats.diamonds_collected >= stats.diamonds_required:
		stars += 1
		star_text += "★ "
	if stats.time_elapsed <= stats.get("par_time", stats.time_elapsed):
		stars += 1
		star_text += "★ "
    if stats.lives_remaining == 3:  # No deaths
		stars += 1
		star_text += "★ "
	
	star_label.text = star_text if star_text != "" else "☆ ☆ ☆"
	star_label.add_theme_color_override("font_color", Color(1, 0.9, 0.2) if stars > 0 else Color(0.5, 0.5, 0.5))
	
	stats_label.text = """
[b]Skor:[/b] %d
[b]Bölüm:[/b] %d
[b]Toplanan Elmas:[/b] %d / %d
[b]Süre:[/b] %d:%02d
[b]Zaman Bonusu:[/b] +%d
[b]Kalan Can:[/b] %d
[b]Kalan Patlayıcı:[/b] %d
[b]Kazanılan Yıldız:[/b] %d / 3
""" % [stats.score, stats.level, stats.diamonds_collected, stats.diamonds_required,
		int(stats.time_elapsed / 60), int(stats.time_elapsed) % 60,
		stats.time_bonus, stats.lives_remaining, stats.bombs_remaining, stars]
	
	show_menu("level_complete")

func update_diamonds(collected: int, required: int) -> void:
	var diamond_label = _hud.get_node_or_null("HBoxContainer/VBoxContainer/HBoxContainer/Label")
	if diamond_label:
		diamond_label.text = "%d/%d" % [collected, required]

func _on_menu_button_pressed(menu: String, action: String) -> void:
	AudioManager.play_button_click()
	button_pressed.emit(action, menu)
	
	match action:
		"new_game":
			hide_menu(menu)
			GameManager.start_new_game()
		"continue_game":
			hide_menu(menu)
			GameManager.continue_game()
		"level_select":
			show_menu("level_select")
		"settings":
			show_menu("settings")
		"how_to_play":
			show_menu("how_to_play")
		"credits":
			show_menu("credits")
		"quit":
			get_tree().quit()
		"resume":
			hide_menu(menu)
			GameManager.resume_game()
		"restart":
			hide_menu(menu)
			GameManager.restart_level()
		"main_menu":
			hide_menu(menu)
			GameManager.return_to_menu()
		"back":
			hide_menu(menu)
			if _menu_stack.size() > 0:
				show_menu(_menu_stack[_menu_stack.size() - 1])
		"retry":
			hide_menu(menu)
			GameManager.restart_level()
		"next_level":
			hide_menu(menu)
			GameManager.level_complete()

func _on_level_selected(level_id: int) -> void:
	AudioManager.play_button_click()
	hide_menu("level_select")
	GameManager.current_level_id = level_id
	GameManager.start_new_game()

func _on_setting_changed(setting: String, value: Variant) -> void:
	if setting == "master_volume":
		AudioManager.set_master_volume(value)
	elif setting == "music_volume":
		AudioManager.set_music_volume(value)
	elif setting == "sfx_volume":
		AudioManager.set_sfx_volume(value)
	elif setting == "control_scheme":
		var schemes = ["touch_joystick", "dpad", "wasd"]
		if value < schemes.size():
			SaveManager.set_setting("control_scheme", schemes[value])
	elif setting == "particle_quality":
		var qualities = ["low", "medium", "high"]
		if value < qualities.size():
			SaveManager.set_setting("particle_quality", qualities[value])
	elif setting == "joystick_size":
		SaveManager.set_setting("joystick_size", value)
		InputManager.set_joystick_scale(value)
	elif setting == "fullscreen":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)
		SaveManager.set_setting("fullscreen", value)
	
	setting_changed.emit(setting, value)

func _on_bool_setting_changed(setting: String, value: bool) -> void:
	if setting == "screen_shake":
		ExplosionManager.enable_screen_shake = value
		SaveManager.set_setting("screen_shake", value)
	elif setting == "fullscreen":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)
		SaveManager.set_setting("fullscreen", value)
	
	setting_changed.emit(setting, value)

func _on_mobile_dig_pressed() -> void:
	if GameManager.get_state() == GameManager.GameState.PLAYING:
		InputManager.action_dig_pressed.emit()

func _on_mobile_bomb_pressed() -> void:
	if GameManager.get_state() == GameManager.GameState.PLAYING:
		InputManager.action_bomb_pressed.emit()

func _on_pause_pressed() -> void:
	if GameManager.get_state() == GameManager.GameState.PLAYING:
		GameManager.pause_game()
		show_menu("pause")

func get_current_menu() -> String:
	return _current_menu

func is_menu_open() -> bool:
	return _current_menu != ""