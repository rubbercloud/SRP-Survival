## A simple straight-line player projectile. Damages the first enemy it hits.
class_name Projectile
extends Area2D

var _direction: Vector2 = Vector2.RIGHT
var _speed: float = 500.0
var _damage: float = 5.0
var _max_distance: float = 400.0
var _traveled: float = 0.0

func setup(direction: Vector2, speed: float, damage: float, max_distance: float) -> void:
	_direction = direction
	_speed = speed
	_damage = damage
	_max_distance = max_distance if max_distance > 0.0 else 99999.0

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)

func _physics_process(delta: float) -> void:
	var step := _direction * _speed * delta
	global_position += step
	_traveled += step.length()
	if _traveled >= _max_distance:
		queue_free()

func _on_body_entered(body: Node) -> void:
	_try_hit(body)

func _on_area_entered(area: Node) -> void:
	_try_hit(area)

func _try_hit(node: Node) -> void:
	if node.is_in_group("enemies") and node.has_method("take_damage"):
		node.take_damage(_damage)
		queue_free()
