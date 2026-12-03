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

static func _section(root: Container, title: String) -> void:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 32)
	label.add_theme_color_override("font_color", Color("#53263c"))
	root.add_child(label)

static func populate(root: Container, include_progress_reset := false) -> void:
	_section(root, "그래픽")
	for option in [["low_fps","저사양 · 30 FPS",false], ["damage_numbers","피해 숫자",true],
			["shake","화면 흔들림",true], ["flash","피격 점멸",true], ["aura","무기 등급 오라",true],
			["joystick_right","오른쪽 조이스틱",false]]:
		if option[0] == "joystick_right":
			_section(root, "조작")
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
		match option[0]:
			"bgm": _section(root, "사운드")
			"effects": _section(root, "효과")
			"joystick_size": _section(root, "조이스틱")
			"text_scale": _section(root, "인터페이스")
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
			populate(root, include_progress_reset))
	root.add_child(reset)

	if include_progress_reset:
		var wipe := Button.new()
		wipe.text = "전체 진행 초기화"
		Art04.button(wipe, 10, &"WarningButton")
		wipe.pressed.connect(func(): _confirm_progress_reset(root, false))
		root.add_child(wipe)

static func _confirm_progress_reset(root: Container, final_step: bool) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = "진행 기록을 지웁니다. 환경 설정은 유지됩니다." if not final_step else "전체 진행 초기화를 최종 확인하세요."
	root.add_child(dialog)
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		if not final_step:
			_confirm_progress_reset(root, true)
		elif MetaProgress.reset_progress(true):
			root.get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))
	dialog.popup_centered()
