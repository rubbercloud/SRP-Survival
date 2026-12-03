## Minimal in-run HUD: health bar, level, XP bar and a run timer.
extends Control

@onready var health_bar: ProgressBar = $HealthBar
@onready var xp_bar: ProgressBar = $XpBar
@onready var level_label: Label = $LevelLabel
@onready var time_label: Label = $TimeLabel

func _ready() -> void:
	_build_mobile_hud()
	hp_text = Label.new()
	hp_text.position = Vector2(24, 52)
	hp_text.add_theme_font_size_override("font_size", 22)
	add_child(hp_text)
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
		_on_health_changed(player.health, player.max_health)
	_on_xp_changed(RunState.xp, RunState.xp_needed_for_next())
	_on_level_up(RunState.level)

var currency: Label
var hp_text: Label

func _process(_delta: float) -> void:
	_update_mobile_hud()
	if RunState.active:
		currency.text = str(RunState.currency)
		var total := int(RunState.elapsed)
		time_label.text = "%02d:%02d" % [total / 60, total % 60] if RunState.battle_active else ""

func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	hp_text.text = "생명력 %.0f / %.0f" % [current, maximum]

func _on_xp_changed(current: int, needed: int) -> void:
	xp_bar.max_value = needed
	xp_bar.value = current

func _on_level_up(new_level: int) -> void:
	level_label.text = "레벨 %d" % new_level

var weapon_grid: GridContainer
var boss_label: Label
var slot_labels: Array[Label] = []
var slot_icons: Array[TextureRect] = []
var portraits: Array[TextureRect] = []
var rims: Array[TextureRect] = []
var displayed: Array[WeaponData] = [null, null, null, null, null, null]
const ELEMENT_ICONS := ["res://assets/ui/art02/el01_water.png", "res://assets/ui/art02/el02_fire.png", "res://assets/ui/art02/el03_earth.png", "res://assets/ui/art02/el04_wind.png", "res://assets/ui/art02/el05_light.png", "res://assets/ui/art02/el06_dark.png", "res://assets/ui/art02/el07_divine.png"]

func _build_mobile_hud() -> void:
	weapon_grid = GridContainer.new()
	weapon_grid.columns = 3
	weapon_grid.position = Vector2(372, 1008)
	weapon_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(weapon_grid)
	for i in 6:
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(88, 94)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		weapon_grid.add_child(slot)
		var portrait := Art04.texture(null)
		portrait.position = Vector2(17, 4)
		portrait.size = Vector2(54, 54)
		slot.add_child(portrait)
		portraits.append(portrait)
		var rim := Art04.texture(null)
		rim.position = Vector2(14, 1)
		rim.size = Vector2(60, 60)
		slot.add_child(rim)
		rims.append(rim)
		var icon := Art04.texture(null)
		icon.position = Vector2(60, 42)
		icon.size = Vector2(22, 22)
		slot.add_child(icon)
		slot_icons.append(icon)
		var label := Label.new()
		label.position = Vector2(0, 65)
		label.size = Vector2(88, 25)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.add_theme_font_size_override("font_size", 16)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(label)
		slot_labels.append(label)
	boss_label = Label.new()
	boss_label.position = Vector2(24, 165)
	add_child(boss_label)

func _update_mobile_hud() -> void:
	var actor := get_tree().get_first_node_in_group("player") as Player
	if actor == null:
		return
	var right: bool = MetaProgress.settings.get("joystick_right", false)
	weapon_grid.position.x = 20 if right else 372
	var scale_factor: float = MetaProgress.settings.get("hud_scale", 100) / 100.0
	weapon_grid.scale = Vector2.ONE * clampf(scale_factor, 0.8, 1.2)
	for widget in [health_bar, xp_bar, level_label, time_label, currency, boss_label, hp_text]:
		widget.scale = weapon_grid.scale
	var slots: Array = actor.weapon_system.slots
	for i in slot_labels.size():
		var weapon: WeaponData = slots[i].data if i < slots.size() else null
		if displayed[i] != weapon or slot_labels[i].text.is_empty():
			displayed[i] = weapon
			slot_labels[i].text = weapon.display_name if weapon else "빈 슬롯"
			slot_icons[i].texture = Art05._icon(ELEMENT_ICONS[weapon.element - 1]) if weapon else null
			portraits[i].texture = weapon.display_icon() if weapon else null
			rims[i].texture = Art04.rarity_texture(weapon.tier) if weapon else null
	boss_label.text = ""
	for node in CombatGrid.membership:
		var enemy := node as Enemy
		if enemy and enemy.health > 0 and enemy.data.tier >= EnemyData.Tier.MID_BOSS:
			boss_label.text = "%s · %.0f / %.0f" % [enemy.data.display_name, enemy.health, enemy.max_health]
			break
