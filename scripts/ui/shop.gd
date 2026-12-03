extends Control

var rows: VBoxContainer
var balance: Label

func _ready() -> void:
	for child in get_children():
		child.hide()
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"ArtInfo"
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	panel.add_child(root)
	balance = Label.new()
	balance.add_theme_font_size_override("font_size", 40)
	balance.add_theme_color_override("font_color", Color("#53263c"))
	root.add_child(balance)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	var back := Button.new()
	back.text = "메인 메뉴"
	Art04.button(back, 8)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))
	root.add_child(back)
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
	balance.text = "영구 강화 · 보유 %d" % MetaProgress.currency
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 16)
	rows.add_child(grid)
	for index in 16:
		var level := int(MetaProgress.account.levels.get(str(index), 0))
		var card := Button.new()
		card.text = "%s\n%d/5" % [WaveGrowth.NAMES[index], level]
		card.icon = Art04.stat_icon(index)
		card.expand_icon = true
		card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		card.add_theme_constant_override("icon_max_width", 44)
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.clip_text = true
		card.custom_minimum_size = Vector2(170, 146)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(_upgrade_detail.bind(index))
		grid.add_child(card)
	button("편의 강화 · 제거", _upgrade_detail.bind(16))
	button("편의 강화 · 금지", _upgrade_detail.bind(17))
	button("구매형 강화 환불", func():
		var dialog := ConfirmationDialog.new()
		dialog.dialog_text = "구매형 강화 비용을 환불할까요? 마스터리 보상은 유지됩니다."
		add_child(dialog)
		dialog.confirmed.connect(func():
			if MetaProgress.refund():
				render()
			dialog.queue_free())
		dialog.canceled.connect(dialog.queue_free)
		dialog.popup_centered())

	var snapshot := MetaProgress.snapshot()
	for id in ["trial_vitality", "trial_luck"]:
		var selected: bool = id in snapshot.seal
		button(("금지 해제 · " if selected else "금지 · ") + ("임시 생명력" if id == "trial_vitality" else "임시 행운"), func():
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

func _upgrade_detail(index: int) -> void:
	var level := int(MetaProgress.account.levels.get(str(index), 0))
	var step: float = MetaProgress.VALUES[index] if index < 16 else 1
	var cost := 5 * (level + 1)
	var dialog := ConfirmationDialog.new()
	dialog.title = (WaveGrowth.NAMES + ["제거", "금지"])[index]
	dialog.dialog_text = "구매 보너스 %.2f · %d/5" % [step * level, level]
	if level < 5:
		dialog.dialog_text += "\n다음 %.2f · 비용 %d" % [step * (level + 1), cost]
	if index < 16:
		dialog.dialog_text += "\n마스터리 기본 보상 +%.2f (난이도 보정 별도)" % MetaProgress.MASTERY[index]
	dialog.ok_button_text = "강화"
	add_child(dialog)
	dialog.get_ok_button().disabled = level >= 5 or MetaProgress.currency < cost
	dialog.confirmed.connect(func():
		if MetaProgress.purchase_level(index):
			render()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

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
