## The level-up draft: shows up to 3 run cards and emits the chosen one.
## Works while the tree is paused (process mode = Always set in the scene).
extends Control

signal card_chosen(card: UpgradeData)

@onready var card_container: HBoxContainer = $Panel/CardContainer

func show_cards(cards: Array[UpgradeData]) -> void:
	for child in card_container.get_children():
		child.queue_free()
	for card in cards:
		card_container.add_child(_make_button(card))
	visible = true

func _make_button(card: UpgradeData) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(180, 240)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 22)
	b.text = "%s\n\n%s" % [card.display_name, card.description]
	b.pressed.connect(func(): card_chosen.emit(card))
	return b
