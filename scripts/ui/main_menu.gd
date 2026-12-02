## Main menu — the game's entry point. Shows the title and current currency,
## and routes to Play (character select), the Shop, or quits.
extends Control

const CHARACTER_SELECT := "res://scenes/ui/character_select.tscn"
const SHOP := "res://scenes/ui/shop.tscn"

@onready var currency_label: Label = $Center/Card/Menu/CurrencyLabel
@onready var play_button: Button = $Center/Card/Menu/PlayButton
@onready var shop_button: Button = $Center/Card/Menu/ShopButton
@onready var quit_button: Button = $Center/Card/Menu/QuitButton

func _ready() -> void:
	# Coming back from a paused run, make sure the tree runs again.
	get_tree().paused = false
	play_button.pressed.connect(func(): get_tree().change_scene_to_file(CHARACTER_SELECT))
	shop_button.pressed.connect(func(): get_tree().change_scene_to_file(SHOP))
	quit_button.pressed.connect(func(): get_tree().quit())
	MetaProgress.currency_changed.connect(_update_currency)
	_update_currency(MetaProgress.currency)

func _update_currency(amount: int) -> void:
	currency_label.text = "Coins: %d" % amount
