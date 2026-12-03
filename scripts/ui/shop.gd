extends Control

var rows: VBoxContainer

func _ready() -> void:
	for child in get_children():
		child.hide()
	Art04.panel_background(self, &"ArtContent")
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rows = VBoxContainer.new()
	rows.custom_minimum_size.x = 680
	scroll.add_child(rows)
	render()

func button(title: String, action: Callable, enabled := true) -> void:
	var node := Button.new()
	node.text = title
	node.disabled = not enabled
	Art04.button(node, 8 if title == "메인 메뉴" else (20 if title.begins_with("금지") else 3))
	if title.begins_with("전체 진행"):
		Art04.button(node, 10, &"WarningButton")
	node.pressed.connect(action)
	rows.add_child(node)

func render() -> void:
	for node in rows.get_children():
		rows.remove_child(node)
		node.queue_free()
	button("메인 메뉴", func(): get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))
	var label := Label.new()
	label.add_theme_color_override("font_color", Color("#53263c"))
	label.text = "영구 재화 %d" % MetaProgress.currency
	rows.add_child(label)
	var medal := Art04.texture(Art04.MEDAL)
	label.add_child(medal)
	medal.position = Vector2(240, 0)
	medal.size = Vector2(32, 32)
	for index in 18:
		var level := int(MetaProgress.account.levels.get(str(index), 0))
		var title: String = (WaveGrowth.NAMES + ["제거", "금지"])[index]
		button("%s · %d/5 · %d" % [title, level, 5 * (level + 1)], func():
			if MetaProgress.purchase_level(index):
				render(), level < 5 and MetaProgress.currency >= 5 * (level + 1))
	button("구매형 강화 환불", func():
		if MetaProgress.refund():
			render())

	var snapshot := MetaProgress.snapshot()
	for id in ["trial_vitality", "trial_luck"]:
		var selected: bool = id in snapshot.seal
		button(("금지 해제 · " if selected else "금지 · ") + id, func():
			var ids: Array = MetaProgress.account.seal.duplicate()
			if selected:
				ids.erase(id)
			else:
				ids.append(id)
			if MetaProgress.set_seal(ids):
				render(), selected or snapshot.seal.size() < snapshot.seal_limit)
	button("환경 설정 초기화", func():
		if MetaProgress.reset_settings():
			render())
	button("전체 진행 초기화", _confirm_reset)

func _confirm_reset() -> void:
	var first := ConfirmationDialog.new()
	add_child(first)
	first.dialog_text = "현재 게임과 영구 진행 기록을 지웁니다."
	first.confirmed.connect(func():
		var second := ConfirmationDialog.new()
		add_child(second)
		second.dialog_text = "전체 진행 초기화를 최종 확인하세요."
		second.confirmed.connect(func():
			if MetaProgress.reset_progress(true):
				render())
		second.popup_centered())
	first.popup_centered()
