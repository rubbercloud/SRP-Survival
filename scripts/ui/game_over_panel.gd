## End-of-run screen: shows survival time + currency earned, and offers a
## restart. (The meta shop is reached from the main menu.)
extends Control

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"

@onready var result_label: Label = $Panel/VBox/ResultLabel
@onready var retry_button: Button = $Panel/VBox/RetryButton
@onready var menu_button: Button = $Panel/VBox/MenuButton

func _ready() -> void:
	Art04.button(retry_button, 16, &"PositiveButton")
	Art04.button(menu_button, 8)
	var medal := Art04.texture(Art04.MEDAL)
	result_label.add_child(medal)
	medal.position = Vector2(8, 8)
	medal.size = Vector2(32, 32)
	retry_button.pressed.connect(_on_retry)
	menu_button.pressed.connect(_on_menu)

func show_result(survived: float, earned: int) -> void:
	var total := int(survived)
	result_label.text = "You went down.\n\nSurvived %02d:%02d\n+%d currency" % [
		total / 60, total % 60, earned]

func _on_retry() -> void:
	print("[GameOver] Retry pressed — reloading run.")
	if not MetaProgress.active.is_empty():
		return
	get_tree().paused = false
	# Defer the reload: reloading the scene mid-input while paused can be racy.
	get_tree().call_deferred("reload_current_scene")

func _on_menu() -> void:
	get_tree().paused = false
	get_tree().call_deferred("change_scene_to_file", MAIN_MENU)
