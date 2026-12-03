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

func _choose(id: StringName) -> void:
	var snapshot := MetaProgress.snapshot()
	if snapshot.seal.size() > snapshot.seal_limit:
		currency_label.text = "금지 목록을 허용 수량 이하로 조정하세요."
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "출전 설정"
	var fields := VBoxContainer.new()
	dialog.add_child(fields)
	var difficulty := OptionButton.new()
	for i in range(int(snapshot.difficulty) + 1):
		difficulty.add_item(["보통", "어려움", "전문가", "악몽", "지옥"][i], i)
	fields.add_child(difficulty)
	var weapons := OptionButton.new()
	var character := ContentRegistry.get_character(id)
	var ids: Array[StringName] = character.starting_weapons.duplicate()
	if ids.is_empty():
		ids.append(character.starting_weapon_id)
	var eligible: Array[StringName] = []
	for weapon_id in ids:
		var weapon := ContentRegistry.get_weapon(weapon_id)
		if weapon == null or weapon.tier != 1:
			continue
		if (weapon.unlock_goals.is_empty() or snapshot.weapons.has(str(weapon_id))) and (weapon.exclusive_character == &"" or weapon.exclusive_character == id):
			eligible.append(weapon_id)
			var icon := weapon.display_icon()
			if icon:
				weapons.add_icon_item(icon, weapon.display_name)
				weapons.get_popup().set_item_icon_max_width(weapons.item_count - 1, 40)
			else:
				weapons.add_item(weapon.display_name)
	if eligible.is_empty():
		eligible.append(&"script")
		weapons.add_item("기본 무기")
	fields.add_child(weapons)
	add_child(dialog)
	dialog.confirmed.connect(func():
		RunState.character_id = id
		RunState.difficulty = difficulty.get_selected_id()
		RunState.starting_weapon = eligible[weapons.selected]
		get_tree().change_scene_to_file(GAME))
	dialog.popup_centered()
