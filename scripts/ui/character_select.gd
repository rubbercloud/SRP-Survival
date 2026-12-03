## Character select — lists every CharacterData from the registry as a card.
## Unlocked characters start a run; locked ones are disabled (buy in the shop).
extends Control

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const GAME := "res://scenes/game/main.tscn"

@onready var grid: Container = $Cards
@onready var back_button: Button = $BackButton
@onready var currency_label: Label = $TopBar/Row/CurrencyLabel

func _ready() -> void:
	get_tree().paused = false
	back_button.pressed.connect(func(): get_tree().change_scene_to_file(MAIN_MENU))
	currency_label.text = "영구 재화: %d" % MetaProgress.currency
	Art04.button(back_button, 9)
	_populate()

func _populate() -> void:
	for child in grid.get_children():
		child.queue_free()
	for character in ContentRegistry.characters.values():
		grid.add_child(_make_card(character))

func _make_card(character: CharacterData) -> Control:
	var unlocked := MetaProgress.is_character_unlocked(character.id)
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.custom_minimum_size = Vector2(250, 320)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)

	var name_l := Label.new()
	name_l.text = character.display_name
	name_l.add_theme_font_size_override("font_size", 30)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)

	var role_l := Label.new()
	role_l.text = character.role.to_upper()
	role_l.add_theme_font_size_override("font_size", 16)
	role_l.add_theme_color_override("font_color", Color(1, 0.69, 0.125))
	role_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(role_l)

	var stats := Label.new()
	stats.add_theme_font_size_override("font_size", 19)
	stats.add_theme_color_override("font_color", Color(0.58, 0.63, 0.72))
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var weapon := ContentRegistry.get_weapon(character.starting_weapon_id)
	var weapon_name := weapon.display_name if weapon != null else "—"
	stats.text = "HP %d   ·   SPD %d\n%s" % [
		int(character.max_health), int(character.move_speed), weapon_name]
	v.add_child(stats)

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(grow)

	var btn := Button.new()
	if unlocked:
		btn.text = "Select"
		btn.theme_type_variation = &"PrimaryButton"
		btn.pressed.connect(func(): _choose(character.id))
	else:
		btn.text = "해금 · %d" % MetaProgress.character_price(character)
		btn.disabled = not MetaProgress.can_buy_character(character)
		btn.pressed.connect(func():
			if MetaProgress.buy_character(character):
				currency_label.text = "영구 재화: %d" % MetaProgress.currency
				_populate())
	Art04.button(btn, 11 if unlocked else 14)
	if not unlocked:
		var progress := ProgressBar.new()
		progress.max_value = 1
		progress.value = MetaProgress._goal_progress(character.unlock_goals, MetaProgress.account.records)
		Art04.bar(progress, Color("#d85c94"))
		v.add_child(progress)
	v.add_child(btn)
	return card

var draft_character: StringName
var draft_weapon: StringName
var draft_mode := 0
var draft_seals: Array = []
var stage := 0
var setup: AcceptDialog
var fields: VBoxContainer
const MODES := ["보통", "어려움", "전문가", "악몽", "지옥"]

func _choose(id: StringName) -> void:
	if draft_character != id:
		draft_weapon = &""
	draft_character = id
	draft_seals = MetaProgress.account.seal.duplicate()
	stage = 0
	setup = AcceptDialog.new()
	setup.get_ok_button().hide()
	add_child(setup)
	fields = VBoxContainer.new()
	fields.custom_minimum_size.x = 560
	setup.add_child(fields)
	setup.close_requested.connect(setup.queue_free)
	setup.canceled.connect(setup.queue_free)
	_render_stage()
	setup.popup_centered()

func _eligible() -> Array[WeaponData]:
	var character := ContentRegistry.get_character(draft_character)
	if character == null:
		return []
	var ids := character.starting_weapons.duplicate()
	if ids.is_empty():
		ids.append(character.starting_weapon_id)
	var weapons: Array[WeaponData] = []
	for id in ids:
		var item := ContentRegistry.get_weapon(id)
		if item and item.tier == 1 and (item.unlock_goals.is_empty() or MetaProgress.account.weapons.has(str(id))) \
				and item.exclusive_character in [&"", draft_character]:
			weapons.append(item)
	if weapons.is_empty():
		var fallback := ContentRegistry.get_weapon(&"script")
		if fallback:
			weapons.append(fallback)
	return weapons

func _action(title: String, callback: Callable, enabled := true, icon: Texture2D = null) -> void:
	var button := Button.new()
	button.text = title
	button.icon = icon
	button.expand_icon = true
	button.custom_minimum_size.y = 88
	button.add_theme_constant_override("icon_max_width", 48)
	button.disabled = not enabled
	button.pressed.connect(callback)
	fields.add_child(button)

func _render_stage() -> void:
	for old in fields.get_children():
		fields.remove_child(old)
		old.queue_free()
	setup.title = ["시작 무기 선택", "난이도 선택", "아이템 금지 설정", "최종 출전 확인"][stage]
	var snapshot := MetaProgress.snapshot()
	match stage:
		0:
			for weapon in _eligible():
				_action(("✓ " if weapon.id == draft_weapon else "") + weapon.display_name, func():
					draft_weapon = weapon.id
					stage = 1
					_render_stage(), true, weapon.display_icon())
		1:
			for mode in mini(5, int(snapshot.difficulty) + 1):
				_action(("✓ " if draft_mode == mode else "") + MODES[mode], func():
					draft_mode = mode
					stage = 2
					_render_stage())
		2:
			var count := Label.new()
			count.text = "사용 %d / %d" % [draft_seals.size(), snapshot.seal_limit]
			fields.add_child(count)
			var ids: Array = ["trial_vitality", "trial_luck"]
			for id in snapshot.items:
				if id not in ids:
					ids.append(id)
			var scroll := ScrollContainer.new()
			scroll.custom_minimum_size = Vector2(560, 320)
			fields.add_child(scroll)
			var list := VBoxContainer.new()
			list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			scroll.add_child(list)
			for id in ids:
				var choice := CheckButton.new()
				choice.text = str(id)
				choice.custom_minimum_size.y = 88
				choice.button_pressed = id in draft_seals
				choice.toggled.connect(func(selected):
					if selected and draft_seals.size() >= MetaProgress.snapshot().seal_limit:
						choice.set_pressed_no_signal(false)
						return
					if selected:
						draft_seals.append(id)
					else:
						draft_seals.erase(id)
					count.text = "사용 %d / %d" % [draft_seals.size(), MetaProgress.snapshot().seal_limit])
				list.add_child(choice)
			_action("확인", func():
				stage = 3
				_render_stage())
		3:
			var label := Label.new()
			var weapon := ContentRegistry.get_weapon(draft_weapon)
			label.text = "%s · %s\n금지 아이템 %d개" % [weapon.display_name if weapon else "", MODES[draft_mode], draft_seals.size()]
			fields.add_child(label)
			_action("출전", _confirm_sortie)
	_action("뒤로", func():
		if stage == 0:
			setup.queue_free()
		else:
			stage -= 1
			_render_stage())

func _confirm_sortie() -> void:
	var snapshot := MetaProgress.snapshot()
	if not MetaProgress.active.is_empty() or not MetaProgress.store.error.is_empty() or not MetaProgress.is_character_unlocked(draft_character) \
			or draft_mode > snapshot.difficulty or not _eligible().any(func(weapon): return weapon.id == draft_weapon) \
			or draft_seals.size() > snapshot.seal_limit or not MetaProgress.set_seal(draft_seals):
		setup.title = "출전 조건을 다시 확인하세요"
		return
	RunState.character_id = draft_character
	RunState.difficulty = draft_mode
	RunState.starting_weapon = draft_weapon
	get_tree().change_scene_to_file(GAME)
