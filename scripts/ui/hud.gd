## Minimal in-run HUD: health bar, level, XP bar and a run timer.
extends Control

@onready var health_bar: ProgressBar = $HealthBar
@onready var xp_bar: ProgressBar = $XpBar
@onready var level_label: Label = $LevelLabel
@onready var time_label: Label = $TimeLabel

func _ready() -> void:
	Art04.bar(health_bar, Color("#df5474"))
	Art04.bar(xp_bar, Color("#58bd91"))
	var coin := Art04.texture(Art04.CRYSTAL)
	add_child(coin)
	coin.position = Vector2(512, 20)
	coin.size = Vector2(32, 32)
	var balance := Label.new()
	balance.position = Vector2(550, 19)
	add_child(balance)
	currency = balance
	RunState.xp_changed.connect(_on_xp_changed)
	RunState.leveled_up.connect(_on_level_up)
	# The player wires its health signal here once it's set up.
	call_deferred("_connect_player")

func _connect_player() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_signal("health_changed"):
		player.health_changed.connect(_on_health_changed)

var currency: Label

func _process(_delta: float) -> void:
	if RunState.active:
		currency.text = str(RunState.currency)
		var total := int(RunState.elapsed)
		time_label.text = "%02d:%02d" % [total / 60, total % 60]

func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current

func _on_xp_changed(current: int, needed: int) -> void:
	xp_bar.max_value = needed
	xp_bar.value = current

func _on_level_up(new_level: int) -> void:
	level_label.text = "Lv %d" % new_level
