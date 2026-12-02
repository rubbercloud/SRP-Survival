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
	currency_label.text = "Coins: %d" % MetaProgress.currency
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
		btn.text = "Locked — Shop"
		btn.disabled = true
	v.add_child(btn)
	return card

func _choose(id: StringName) -> void:
	RunState.character_id = id
	get_tree().change_scene_to_file(GAME)
