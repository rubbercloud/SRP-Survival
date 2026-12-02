## Experience orb dropped by enemies. Drifts toward the player when inside the
## magnet radius, then grants XP on touch.
class_name XpPickup
extends Area2D

@export var value: int = 1
@export var attract_speed: float = 320.0

var _target: Node2D
var _attracted: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	add_to_group("xp")

func attract_to(player: Node2D) -> void:
	_target = player
	_attracted = true

func _physics_process(delta: float) -> void:
	if _attracted and is_instance_valid(_target):
		global_position = global_position.move_toward(
			_target.global_position, attract_speed * delta)

func _on_body_entered(body: Node) -> void:
	if body is Player:
		RunState.add_xp(value)
		queue_free()
