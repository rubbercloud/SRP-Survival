## The player avatar. Movement is the ONLY player input (design pillar #1).
## Everything else — weapons, passives — happens automatically.
class_name Player
extends CharacterBody2D

signal health_changed(current: float, maximum: float)
signal died

@export var pickup_radius: float = 90.0

var data: CharacterData
var max_health: float = 100.0
var health: float = 100.0
var move_speed: float = 220.0
var regen_per_second: float = 0.0

## Provided by the input layer (virtual joystick on mobile, WASD on desktop).
## A normalized direction vector; zero means "stand still".
var input_direction: Vector2 = Vector2.ZERO

@onready var weapon_system: Node = $WeaponSystem
@onready var magnet: Area2D = $Magnet

func setup(character: CharacterData) -> void:
	data = character
	max_health = character.max_health
	move_speed = character.move_speed
	# Apply permanent (Layer B) stat bonuses before the run starts.
	UpgradeService.apply_permanent_stats(self)
	health = max_health
	health_changed.emit(health, max_health)
	if magnet != null:
		_set_magnet_radius(pickup_radius)
	if weapon_system != null and weapon_system.has_method("equip"):
		weapon_system.equip(ContentRegistry.get_weapon(character.starting_weapon_id))

func _physics_process(delta: float) -> void:
	velocity = input_direction.limit_length(1.0) * move_speed
	move_and_slide()
	if regen_per_second > 0.0 and health < max_health:
		heal(regen_per_second * delta)

func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health = max(0.0, health - amount)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		died.emit()

func heal(amount: float) -> void:
	health = min(max_health, health + amount)
	health_changed.emit(health, max_health)

func add_max_health(amount: float, heal_too: bool = true) -> void:
	max_health += amount
	if heal_too:
		health += amount
	health_changed.emit(health, max_health)

func _set_magnet_radius(r: float) -> void:
	pickup_radius = r
	var shape := magnet.get_node_or_null("CollisionShape2D")
	if shape != null and shape.shape is CircleShape2D:
		shape.shape.radius = r
