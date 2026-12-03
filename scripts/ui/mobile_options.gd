class_name MobileOptions
extends RefCounted

static func apply() -> void:
	Engine.max_fps = 30 if MetaProgress.settings.get("low_fps", false) else 60
	for pair in [["bgm", "BGM", 70], ["sfx", "SFX", 80]]:
		var index := AudioServer.get_bus_index(pair[1])
		if index < 0:
			AudioServer.add_bus()
			index = AudioServer.get_bus_count() - 1
			AudioServer.set_bus_name(index, pair[1])
		var volume: float = MetaProgress.settings.get(pair[0], pair[2])
		AudioServer.set_bus_mute(index, volume == 0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(1, volume) / 100.0))
	var theme := ThemeDB.get_project_theme()
	if theme:
		var scale: float = MetaProgress.settings.get("text_scale", 100) / 100.0
		theme.default_font_size = roundi(30 * scale)
		theme.set_font_size("font_size", "Label", roundi(26 * scale))
		theme.set_font_size("font_size", "Button", roundi(30 * scale))

static func change(key: String, value: Variant) -> bool:
	var next: Dictionary = MetaProgress.settings.duplicate(true)
	next[key] = value
	if not MetaProgress.store.write("settings", next):
		return false
	MetaProgress.settings = next
	apply()
	return true

static func populate(root: Container) -> void:
	for option in [["low_fps","저사양 · 30 FPS",false], ["damage_numbers","피해 숫자",true],
			["shake","화면 흔들림",true], ["flash","피격 점멸",true], ["aura","무기 등급 오라",true],
			["joystick_right","오른쪽 조이스틱",false]]:
		var toggle := CheckButton.new()
		toggle.text = option[1]
		toggle.custom_minimum_size.y = 88
		toggle.add_theme_color_override("font_color", Color("#53263c"))
		toggle.button_pressed = MetaProgress.settings.get(option[0], option[2])
		toggle.toggled.connect(func(enabled):
			if not change(option[0], enabled):
				toggle.set_pressed_no_signal(not enabled))
		root.add_child(toggle)
	for option in [["bgm","BGM",0,100,70], ["sfx","효과음",0,100,80], ["effects","효과 표시량",25,100,100],
			["joystick_size","조이스틱 크기",70,120,100], ["joystick_alpha","조이스틱 투명도",20,100,60],
			["text_scale","글자 크기",100,130,100], ["hud_scale","HUD 크기",80,120,100]]:
		var title := Label.new()
		var slider := HSlider.new()
		slider.min_value = option[2]
		slider.max_value = option[3]
		slider.value = MetaProgress.settings.get(option[0], option[4])
		slider.custom_minimum_size.y = 88
		title.add_theme_color_override("font_color", Color("#53263c"))
		title.text = "%s · %d%%" % [option[1], slider.value]
		slider.value_changed.connect(func(value):
			if change(option[0], value):
				title.text = "%s · %d%%" % [option[1], value]
			else:
				slider.set_value_no_signal(MetaProgress.settings.get(option[0], option[4])))
		root.add_child(title)
		root.add_child(slider)
	var reset := Button.new()
	reset.text = "환경 설정 초기화"
	Art04.button(reset, 16)
	reset.pressed.connect(func():
		if MetaProgress.reset_settings():
			apply()
			for child in root.get_children():
				if child != reset:
					root.remove_child(child)
					child.queue_free()
			root.remove_child(reset)
			reset.queue_free()
			populate(root))
	root.add_child(reset)
