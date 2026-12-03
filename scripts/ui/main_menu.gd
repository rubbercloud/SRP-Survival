extends Control

const CHARACTER_SELECT := "res://scenes/ui/character_select.tscn"
const GAME := "res://scenes/game/main.tscn"

@onready var currency_label: Label = $Center/Card/Menu/CurrencyLabel
@onready var play_button: Button = $Center/Card/Menu/PlayButton
@onready var shop_button: Button = $Center/Card/Menu/ShopButton
@onready var quit_button: Button = $Center/Card/Menu/QuitButton

func _ready() -> void:
	get_tree().paused = false
	MobileOptions.apply()
	_setup_artwork()
	Art04.button(play_button, 1, &"PrimaryButton")
	Art04.button(shop_button, 3, &"PositiveButton")
	quit_button.text = "도감"
	Art04.button(quit_button, 4)
	var menu := play_button.get_parent()
	var secondary := GridContainer.new()
	secondary.columns = 2
	secondary.add_theme_constant_override("h_separation", 12)
	secondary.add_theme_constant_override("v_separation", 12)
	menu.add_child(secondary)
	for button in [shop_button, quit_button]:
		button.reparent(secondary)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_button.pressed.connect(_new_game)
	shop_button.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/shop.tscn"))
	quit_button.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/ui/dev05_codex.tscn"))
	for title in ["업적", "기록실", "환경 설정"]:
		var entry := Button.new()
		entry.text = title
		Art04.button(entry, {"업적":5, "기록실":6, "환경 설정":7}[title])
		entry.pressed.connect(_open_account_panel.bind(title))
		if title == "환경 설정":
			menu.add_child(entry)
		else:
			secondary.add_child(entry)
		entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MetaProgress.currency_changed.connect(_update_currency)
	_update_currency(MetaProgress.currency)
	if not MetaProgress.store.error.is_empty():
		currency_label.text = MetaProgress.store.error
		play_button.disabled = true
		shop_button.disabled = true
		return
	if not MetaProgress.active.is_empty():
		var button := Button.new()
		button.text = "이어하기"
		Art04.button(button, 2, &"EmphasisButton")
		button.pressed.connect(_continue_game)
		play_button.get_parent().add_child(button)
		play_button.get_parent().move_child(button, play_button.get_index())

func _continue_game() -> void:
	if not MetaProgress.store.error.is_empty() or MetaProgress.active.is_empty():
		return
	if RunCheckpoint.valid(MetaProgress.active):
		MetaProgress.resume = true
		get_tree().change_scene_to_file(GAME)
	else:
		_confirm_abandon(true)

func _new_game() -> void:
	if not MetaProgress.recover():
		currency_label.text = "미정산 결과 복구 실패"
		return
	if MetaProgress.active.is_empty():
		get_tree().change_scene_to_file(CHARACTER_SELECT)
		return
	_confirm_abandon(false)

func _confirm_abandon(incompatible: bool) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = "기존 게임을 포기하고 마지막 체크포인트 기준으로 정산합니다."
	var data: Dictionary = MetaProgress.active.duplicate(true)
	if incompatible:
		dialog.title = "이어하기 불가"
		dialog.dialog_text = "이 저장본의 콘텐츠를 현재 버전에서 불러올 수 없습니다. 마지막 체크포인트를 포기로 정산할까요?"
	if not RunCheckpoint.can_abandon(data):
		dialog.dialog_text = "정산에 필요한 기록을 읽을 수 없습니다. 저장본을 보존합니다."
		dialog.get_ok_button().disabled = true
	add_child(dialog)
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		if MetaProgress.active != data or not MetaProgress.store.error.is_empty():
			return
		if not RunCheckpoint.can_abandon(data):
			currency_label.text = "유효한 정산 기록을 확인할 수 없어 저장본을 보존합니다."
			return
		if MetaProgress.settle(RunCheckpoint.record(data.id, data.run, "abandon").merged({"holdings_history": data.get("holdings_history", [])})):
			get_tree().change_scene_to_file(CHARACTER_SELECT)
		else:
			currency_label.text = "기존 게임 정산 실패")
	Art04.button(dialog.get_ok_button(), 11, &"WarningButton")
	dialog.popup_centered()

func _update_currency(amount: int) -> void:
	currency_label.text = "영구 재화: %d" % amount

func _setup_artwork() -> void:
	var logo := Art04.texture(preload("res://assets/ui/art04/menu/game_logo.png"))
	var title_plate := PanelContainer.new()
	title_plate.theme_type_variation = &"ArtTitle"
	title_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_plate)
	title_plate.position = Vector2(230, 27)
	title_plate.size = Vector2(260, 260)
	add_child(logo)
	logo.position = Vector2(108, 56)
	logo.size = Vector2(504, 252)
	var badge := Art04.texture(Art04.MEDAL)
	currency_label.add_child(badge)
	badge.position = Vector2(24, 0)
	badge.size = Vector2(36, 36)
	currency_label.add_theme_color_override("font_color", Color("#53263c"))

	var character_id := StringName(MetaProgress.active.get("run", {}).get("character_id", ""))
	if character_id == &"" and not MetaProgress.history.is_empty():
		character_id = StringName(MetaProgress.history.front().get("character", ""))
	var character := ContentRegistry.get_character(character_id)
	if character == null:
		for id in [&"ch001", &"CH001", &"sysadmin"]:
			character = ContentRegistry.get_character(id)
			if character != null:
				break
	if character == null:
		return
	var portrait := character.menu_portrait if character.menu_portrait else character.sprite
	if portrait == null and character.id in [&"ch001", &"CH001", &"sysadmin"]:
		portrait = preload("res://assets/characters/ch001/ch001_portrait.png")
	if portrait == null:
		return
	var figure := Art04.texture(portrait)
	add_child(figure)
	var rabbit := character.id in [&"ch001", &"CH001", &"sysadmin"]
	figure.position = (Vector2(96, 314) if rabbit else Vector2(210, 314)) + character.menu_portrait_offset
	figure.size = Vector2(300, 300)
	var representative := character.menu_representative_weapon
	if representative == null and rabbit:
		representative = load("res://assets/weapons/wp001/wp001_menu.png")
	if representative:
		var weapon := Art04.texture(representative)
		add_child(weapon)
		weapon.position = Vector2(360, 314) if rabbit else Vector2(360, 314) + character.menu_weapon_offset
		weapon.size = Vector2(264, 300) if rabbit else Vector2(180, 300)
		if rabbit and character.menu_representative_weapon == null:
			# Match the visible height of the CH001 portrait while preserving the source PNG.
			var menu_frame := AtlasTexture.new()
			menu_frame.atlas = representative
			menu_frame.region = Rect2(12, 16, 744, 992)
			weapon.texture = menu_frame
	var breath := create_tween().set_loops()
	breath.tween_property(figure, "position:y", figure.position.y - 5, 1.5).set_trans(Tween.TRANS_SINE)
	breath.tween_property(figure, "position:y", figure.position.y, 1.5).set_trans(Tween.TRANS_SINE)

func _open_account_panel(title: String) -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"ArtInfo"
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	panel.add_child(layout)
	layout.add_child(_account_label(title, 40))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var back := Button.new()
	back.text = "메인 메뉴"
	Art04.button(back, 9)
	back.pressed.connect(panel.queue_free)
	layout.add_child(back)
	if title == "환경 설정":
		MobileOptions.populate(list, true)
	elif title == "기록실":
		var search := LineEdit.new()
		search.placeholder_text = "캐릭터·난이도·결과 검색"
		search.custom_minimum_size.y = 88
		list.add_child(search)
		var records := VBoxContainer.new()
		list.add_child(records)
		search.text_changed.connect(func(query): _show_history(records, query))
		_show_history(records, "")
	else:
		for goal: AccountGoal in ContentRegistry.account_goals.values():
			if goal.kind != AccountGoal.Kind.ACHIEVEMENT:
				continue
			var progress := roundi(100 * MetaProgress.account.records.get("goal_progress:" + str(goal.id), 0))
			list.add_child(_account_label("업적 · %s · %d%% · 보상 %d" % [
				"달성" if progress >= 100 else "진행 중", progress, goal.reward]))
		if list.get_child_count() == 0:
			list.add_child(_account_label("등록된 업적이 없습니다."))

func _account_label(value: String, points := 26) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", Color("#53263c"))
	return label

func _show_history(list: VBoxContainer, query: String) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var records: Dictionary = MetaProgress.account.records
	list.add_child(_account_label("최근 기록 %d건 · 누적 영구 재화 %d" % [
		MetaProgress.history.size(), records.get("permanent_earned", 0)]))
	for i in mini(100, MetaProgress.history.size()):
		var entry: Dictionary = MetaProgress.history[i]
		var outcome: String = {"defeat": "패배", "abandon": "포기", "boss_victory": "승리",
			"survival_victory": "승리"}.get(entry.get("outcome", ""), "기타")
		var character := ContentRegistry.get_character(StringName(entry.get("character", "")))
		var name := character.display_name if character else "캐릭터 정보 없음"
		var mode: String = ["보통", "어려움", "전문가", "악몽", "지옥"][clampi(int(entry.get("mode", 0)), 0, 4)]
		if not ("%s %s %s" % [name, mode, outcome]).containsn(query.strip_edges()):
			continue
		var card := Button.new()
		card.text = "%s · %s · %s · 웨이브 %d" % [outcome, name, mode, entry.get("wave", 0)]
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Art04.button(card, 6)
		list.add_child(card)
		var detail := _account_label("레벨 %d · %d초 · 처치 %d · 영구 재화 +%d" % [
			entry.get("level", 0), entry.get("seconds", 0), entry.get("kills", 0), entry.get("earned", 0)])
		var starter := ContentRegistry.get_weapon(StringName(entry.get("starting_weapon", "")))
		if starter:
			detail.text += "\n시작 무기: " + starter.display_name
		detail.hide()
		list.add_child(detail)
		card.pressed.connect(func(): detail.visible = not detail.visible)
	if list.get_child_count() == 1:
		list.add_child(_account_label("표시할 기록이 없습니다."))
