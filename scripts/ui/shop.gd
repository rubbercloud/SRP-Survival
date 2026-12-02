## Permanent upgrade shop (Layer B / meta loop). Spend currency on gentle,
## permanent boosts and unlocks. This is the carrot that drives "one more run".
##
## Each row is built from an UpgradeData; buying calls MetaProgress.purchase().
## Unlock-type upgrades (characters, and later weapons) live here too — that's
## what gates the run-card pool (see the upgrade gating rule).
extends Control

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"

@onready var currency_label: Label = $TopBar/Row/CurrencyLabel
@onready var list: Container = $Scroll/List
@onready var back_button: Button = $BackButton

## One closure per row; called whenever currency changes so every row updates
## its affordability/level, not just the one that was clicked.
var _refreshers: Array[Callable] = []

func _ready() -> void:
	get_tree().paused = false
	back_button.pressed.connect(func(): get_tree().change_scene_to_file(MAIN_MENU))
	MetaProgress.currency_changed.connect(_on_currency_changed)
	_set_currency_label(MetaProgress.currency)
	_build_rows()

func _on_currency_changed(amount: int) -> void:
	_set_currency_label(amount)
	for refresh in _refreshers:
		refresh.call()

func _set_currency_label(amount: int) -> void:
	currency_label.text = "Coins: %d" % amount

func _build_rows() -> void:
	_refreshers.clear()
	for child in list.get_children():
		child.queue_free()
	for upgrade in ContentRegistry.get_permanent_upgrades():
		list.add_child(_make_row(upgrade))

func _make_row(upgrade: UpgradeData) -> Control:
	var row := PanelContainer.new()
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 16)
	row.add_child(hbox)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 4)
	var title := Label.new()
	title.add_theme_font_size_override("font_size", 30)
	var desc := Label.new()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 21)
	desc.add_theme_color_override("font_color", Color(0.58, 0.63, 0.72))
	desc.text = upgrade.description
	info.add_child(title)
	info.add_child(desc)
	hbox.add_child(info)

	var buy := Button.new()
	buy.custom_minimum_size = Vector2(160, 0)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.theme_type_variation = &"PrimaryButton"
	hbox.add_child(buy)

	# Buying emits currency_changed, which refreshes every row (incl. this one).
	buy.pressed.connect(func(): MetaProgress.purchase(upgrade))

	var refresh := func(): _refresh_row(upgrade, title, buy)
	_refreshers.append(refresh)
	refresh.call()
	return row

func _refresh_row(upgrade: UpgradeData, title: Label, buy: Button) -> void:
	var level := MetaProgress.get_permanent_level(upgrade.id)
	var maxed := upgrade.max_level > 0 and level >= upgrade.max_level
	var tier := "Lv %d/%d" % [level, upgrade.max_level] if upgrade.max_level > 0 \
		else "Lv %d" % level
	title.text = "%s   (%s)" % [upgrade.display_name, tier]
	if maxed:
		buy.text = "MAX"
		buy.disabled = true
	else:
		buy.text = "Buy — %d" % upgrade.cost
		buy.disabled = MetaProgress.currency < upgrade.cost
