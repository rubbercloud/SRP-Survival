## End-of-run screen: shows survival time + currency earned, and offers a
## restart. (The meta shop is reached from the main menu.)
extends Control

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"

@onready var result_label: Label = $Panel/VBox/Report/ResultLabel
@onready var retry_button: Button = $Panel/VBox/RetryButton
@onready var menu_button: Button = $Panel/VBox/MenuButton

func _ready() -> void:
	Art04.button(retry_button, 16, &"PositiveButton")
	Art04.button(menu_button, 8)
	retry_button.pressed.connect(_on_retry)
	menu_button.pressed.connect(_on_menu)

func show_result(survived: float, earned: int) -> void:
	var total := int(survived)
	result_label.text = "You went down.\n\nSurvived %02d:%02d\n+%d currency" % [
		total / 60, total % 60, earned]

func _on_retry() -> void:
	if not MetaProgress.active.is_empty():
		return
	RunState.retry_sortie = true
	get_tree().paused = false
	get_tree().call_deferred("change_scene_to_file", "res://scenes/ui/character_select.tscn")

func _on_menu() -> void:
	get_tree().paused = false
	get_tree().call_deferred("change_scene_to_file", MAIN_MENU)
