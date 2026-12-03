## Minimal in-run HUD: health bar, level, XP bar and a run timer.
extends Control

@onready var health_bar: ProgressBar = $HealthBar
@onready var xp_bar: ProgressBar = $XpBar
@onready var level_label: Label = $LevelLabel
@onready var time_label: Label = $TimeLabel

func _ready() -> void:
	_build_mobile_hud()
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
	_update_mobile_hud()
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

var weapon_grid: GridContainer
var boss_label: Label
var slot_labels: Array[Label] = []
var slot_icons: Array[TextureRect] = []
const ELEMENT_ICONS := ["res://assets/ui/art02/el01_water.png", "res://assets/ui/art02/el02_fire.png", "res://assets/ui/art02/el03_earth.png", "res://assets/ui/art02/el04_wind.png", "res://assets/ui/art02/el05_light.png", "res://assets/ui/art02/el06_dark.png", "res://assets/ui/art02/el07_divine.png"]

func _build_mobile_hud() -> void:
	weapon_grid = GridContainer.new()
	weapon_grid.columns = 3
	weapon_grid.position = Vector2(372, 1008)
	weapon_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(weapon_grid)
	for i in 6:
		var slot := Label.new()
		slot.custom_minimum_size = Vector2(104, 84)
		slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_font_size_override("font_size", 16)
		weapon_grid.add_child(slot)
		var icon := Art04.texture(null)
		icon.position = Vector2(42, 0)
		icon.size = Vector2(20, 20)
		slot.add_child(icon)
		slot_icons.append(icon)
		slot_labels.append(slot)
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
	weapon_grid.scale = Vector2.ONE * minf(scale_factor, 1.05)
	var slots: Array = actor.weapon_system.slots
	for i in slot_labels.size():
		var label := slot_labels[i]
		if i < slots.size():
			var weapon: WeaponData = slots[i].data
			var path: String = ELEMENT_ICONS[weapon.element - 1]
			if slot_icons[i].texture == null or slot_icons[i].texture.resource_path != path:
				slot_icons[i].texture = load(path)
			label.text = "\n%s\n%s · %s" % [weapon.display_name.left(9), ["I","II","III","IV"][weapon.tier - 1],
				["물","화염","땅","바람","빛","어둠","신"][weapon.element - 1]]
		else:
			label.text = "—"
			slot_icons[i].texture = null
	boss_label.text = ""
	for node in CombatGrid.membership:
		var enemy := node as Enemy
		if enemy and enemy.health > 0 and enemy.data.tier >= EnemyData.Tier.MID_BOSS:
			boss_label.text = "%s · %.0f / %.0f" % [enemy.data.display_name, enemy.health, enemy.max_health]
			break
